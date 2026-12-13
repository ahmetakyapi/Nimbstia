// Maintainer-only export for assets/saver (macOS 26, Apple silicon).
// Each frame is processed locally. The application only opens the finished JPEG.
#import <Foundation/Foundation.h>
#import <VideoToolbox/VideoToolbox.h>
#import <CoreImage/CoreImage.h>
#import <ImageIO/ImageIO.h>

static CVPixelBufferRef buffer(size_t width, size_t height) {
    CVPixelBufferRef pixels = NULL;
    NSDictionary *options = @{ (NSString *)kCVPixelBufferIOSurfacePropertiesKey: @{} };
    CVReturn status = CVPixelBufferCreate(NULL, width, height, kCVPixelFormatType_64RGBAHalf,
                                         (__bridge CFDictionaryRef)options, &pixels);
    if (status != kCVReturnSuccess) { NSLog(@"Pixel buffer failed (%d)", status); exit(1); }
    return pixels;
}

static BOOL exportScene(CIContext *context, NSURL *url, CGColorSpaceRef space) {
    CIImage *image = [CIImage imageWithContentsOfURL:url];
    if (!image) return NO;
    // Keep the original samples. Crop less than a pixel to 16:9 after super resolution.
    NSInteger w = image.extent.size.width, h = image.extent.size.height;
    VTSuperResolutionScalerConfiguration *config = [[VTSuperResolutionScalerConfiguration alloc]
        initWithFrameWidth:w frameHeight:h scaleFactor:4
        inputType:VTSuperResolutionScalerConfigurationInputTypeImage usePrecomputedFlow:NO
        qualityPrioritization:VTSuperResolutionScalerConfigurationQualityPrioritizationNormal
        revision:VTSuperResolutionScalerConfigurationRevision1];
    if (!config) { NSLog(@"Unsupported source dimensions"); return NO; }
    if (config.configurationModelStatus != VTSuperResolutionScalerConfigurationModelStatusReady) {
        NSLog(@"Preparing Apple's super resolution model for this Mac");
        dispatch_semaphore_t done = dispatch_semaphore_create(0);
        [config downloadConfigurationModelWithCompletionHandler:^(NSError *error) {
            if (error) NSLog(@"Model download: %@", error);
            dispatch_semaphore_signal(done);
        }];
        if (dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, 180LL * NSEC_PER_SEC)) ||
            config.configurationModelStatus != VTSuperResolutionScalerConfigurationModelStatusReady) {
            NSLog(@"Model unavailable. Retry when the asset has finished downloading.");
            return NO;
        }
    }
    VTFrameProcessor *processor = [VTFrameProcessor new];
    NSError *error = nil;
    if (![processor startSessionWithConfiguration:config error:&error]) {
        NSLog(@"Could not start processor: %@", error);
        return NO;
    }
    CVPixelBufferRef src = buffer(w,h), dst = buffer(w*4,h*4);
    [context render:image toCVPixelBuffer:src bounds:image.extent colorSpace:space];
    VTFrameProcessorFrame *input = [[VTFrameProcessorFrame alloc] initWithBuffer:src presentationTimeStamp:kCMTimeZero];
    VTFrameProcessorFrame *output = [[VTFrameProcessorFrame alloc] initWithBuffer:dst presentationTimeStamp:kCMTimeZero];
    VTSuperResolutionScalerParameters *params = [[VTSuperResolutionScalerParameters alloc]
        initWithSourceFrame:input previousFrame:nil previousOutputFrame:nil opticalFlow:nil
        submissionMode:VTSuperResolutionScalerParametersSubmissionModeRandom destinationFrame:output];
    BOOL ok = params && [processor processWithParameters:params error:&error];
    [processor endSession];
    if (ok) {
        CIImage *hi = [CIImage imageWithCVPixelBuffer:dst options:@{kCIImageColorSpace:(__bridge id)space}];
        CGFloat scale = MAX(5120./(4*w), 2880./(4*h));
        CIImage *scaled = [[hi imageByClampingToExtent] imageByApplyingFilter:@"CILanczosScaleTransform"
            withInputParameters:@{kCIInputScaleKey:@(scale), kCIInputAspectRatioKey:@1}];
        CIImage *target = [scaled imageByCroppingToRect:CGRectMake(0,0,5120,2880)];
        NSURL *out = [NSURL fileURLWithPath:[url.path.stringByDeletingPathExtension stringByAppendingString:@"-5k.jpg"]];
        ok = [context writeJPEGRepresentationOfImage:target toURL:out colorSpace:space
            options:@{(__bridge NSString *)kCGImageDestinationLossyCompressionQuality:@0.94} error:&error];
    }
    CVPixelBufferRelease(src);
    CVPixelBufferRelease(dst);
    if (!ok) NSLog(@"Processing failed: %@", error);
    return ok;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc < 2) return 1;
        CIContext *context = [CIContext contextWithOptions:@{kCIContextCacheIntermediates:@NO}];
        CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        for (int i=1; i<argc; i++) @autoreleasepool {
            NSURL *url = [NSURL fileURLWithPath:@(argv[i])];
            if (![url.pathExtension.lowercaseString isEqualToString:@"png"]) {
                NSLog(@"Expected a PNG source: %@", url.lastPathComponent);
                return 1;
            }
            NSLog(@"Rendering %@", url.lastPathComponent);
            if (!exportScene(context, url, space)) return 1;
        }
        CGColorSpaceRelease(space);
    }
    return 0;
}
