// Joins the segments of a paused screen recording into one movie (rec.lua: Duraklat / Devam Et).
//   osascript -l JavaScript bin/rec-join.js <out.mov> <seg1.mov> <seg2.mov> ...
// Each segment's first video track and first audio track are appended, in order, to an
// AVMutableComposition; the composition is exported to a QuickTime movie with
// AVAssetExportPresetPassthrough (no re-encode) and, if that fails, AVAssetExportPresetHighestQuality.
// stdout (the return value of run): one JSON line
//   { "ok": true, "preset": "...", "durations": [s1, s2, ...], "total": s }
// durations are where each segment really sits in the joined movie (rec.lua shifts the event times
// with them); a value is null when the bridge cannot read CMTime seconds.
// Any failure throws: osascript prints "execution error: ..." on stderr and exits non-zero.
ObjC.import('Foundation');
ObjC.import('AVFoundation');
try { ObjC.import('CoreMedia'); } catch (e) { /* CMTimeGetSeconds is optional, see secs() */ }

// macOS 26 loads the framework but no longer puts its classes on `$` ($.AVMutableComposition is undefined);
// the runtime still knows them by name.
function cls(name) {
  var c = $[name] || $.NSClassFromString(name);
  if (!c) throw new Error(name + ' is not available');
  return c;
}

// A framework constant if the bridge knows it, else its documented string value.
function constant(name, value) {
  try { var v = $[name]; if (v && !v.isNil() && typeof v.js === 'string') return v.js; } catch (e) { /* not bridged */ }
  return value;
}

// CMTime -> seconds, NaN when neither CMTimeGetSeconds nor the struct fields are reachable.
function secs(t) {
  if (!t) return NaN;
  try { var s = $.CMTimeGetSeconds(t); if (typeof s === 'number' && isFinite(s)) return s; } catch (e) { /* no CoreMedia bridge */ }
  try { if (Number(t.timescale) > 0) return Number(t.value) / Number(t.timescale); } catch (e) { /* opaque struct */ }
  return NaN;
}

function errText(ref) {
  try { var e = ref[0]; if (e && !e.isNil()) return e.localizedDescription.js + ' (' + e.domain.js + ' ' + e.code + ')'; } catch (x) { /* none */ }
  return 'unknown error';
}

function exportWith(comp, out, preset, fileType) {
  var fm = $.NSFileManager.defaultManager;
  if (fm.fileExistsAtPath(out)) fm.removeItemAtPathError(out, Ref());
  var s = cls('AVAssetExportSession').alloc.initWithAssetPresetName(comp, preset);
  if (!s || s.isNil()) return preset + ': the export session could not be created';
  s.setOutputURL($.NSURL.fileURLWithPath(out));
  s.setOutputFileType(fileType);
  var done = false;
  s.exportAsynchronouslyWithCompletionHandler(function () { done = true; });
  // The handler runs on another queue; the status is polled as well, so the loop ends either way.
  var until = Date.now() + 30 * 60 * 1000;
  while (!done && Date.now() < until) {
    var st = Number(s.status);
    if (st === 3 || st === 4 || st === 5) break; // completed, failed, cancelled
    $.NSRunLoop.currentRunLoop.runUntilDate($.NSDate.dateWithTimeIntervalSinceNow(0.1));
  }
  var status = Number(s.status);
  if (status === 3) return null;
  var why = 'status ' + status;
  try { if (s.error && !s.error.isNil()) why += ': ' + s.error.localizedDescription.js + ' (' + s.error.domain.js + ' ' + s.error.code + ')'; } catch (e) { /* no error object */ }
  if (status !== 4 && status !== 5) { s.cancelExport; why += ' (timed out)'; }
  return preset + ': ' + why;
}

function run(argv) {
  if (!argv || argv.length < 3) throw new Error('usage: rec-join.js <out.mov> <seg1.mov> <seg2.mov> ...');
  var out = argv[0], segs = argv.slice(1);
  var fm = $.NSFileManager.defaultManager;
  var VIDEO = constant('AVMediaTypeVideo', 'vide'), AUDIO = constant('AVMediaTypeAudio', 'soun');
  var comp = cls('AVMutableComposition').composition;
  var vt = null, at = null, durations = [], ref;

  for (var i = 0; i < segs.length; i++) {
    var p = segs[i];
    if (!fm.fileExistsAtPath(p)) throw new Error('segment ' + (i + 1) + ' is missing: ' + p);
    var asset = cls('AVURLAsset').URLAssetWithURLOptions($.NSURL.fileURLWithPath(p), $({ AVURLAssetPreferPreciseDurationAndTimingKey: true }));
    var vids = asset.tracksWithMediaType(VIDEO), auds = asset.tracksWithMediaType(AUDIO);
    if (Number(vids.count) === 0) throw new Error('segment ' + (i + 1) + ' has no video track: ' + p);
    // Every segment starts where the composition ends so far (the longer of its video and audio).
    var before = secs(comp.duration), cursor = comp.duration;
    var sv = vids.objectAtIndex(0);
    if (!vt) {
      vt = comp.addMutableTrackWithMediaTypePreferredTrackID(VIDEO, 0); // 0 = kCMPersistentTrackID_Invalid: pick one
      if (!vt || vt.isNil()) throw new Error('could not add a video track to the composition');
      try { vt.setPreferredTransform(sv.preferredTransform); } catch (e) { /* identity for screen recordings anyway */ }
    }
    ref = Ref();
    if (!vt.insertTimeRangeOfTrackAtTimeError(sv.timeRange, sv, cursor, ref)) throw new Error('segment ' + (i + 1) + ' video: ' + errText(ref));
    if (Number(auds.count) > 0) {
      var sa = auds.objectAtIndex(0);
      if (!at) at = comp.addMutableTrackWithMediaTypePreferredTrackID(AUDIO, 0);
      ref = Ref();
      if (!at || at.isNil() || !at.insertTimeRangeOfTrackAtTimeError(sa.timeRange, sa, cursor, ref)) {
        console.log('segment ' + (i + 1) + ' audio skipped: ' + errText(ref)); // stderr; the video still joins
      }
    }
    var d = secs(comp.duration) - before;
    durations.push(isFinite(d) ? Math.round(d * 1000) / 1000 : null);
  }

  var QT = constant('AVFileTypeQuickTimeMovie', 'com.apple.quicktime-movie');
  var tries = [constant('AVAssetExportPresetPassthrough', 'AVAssetExportPresetPassthrough'),
    constant('AVAssetExportPresetHighestQuality', 'AVAssetExportPresetHighestQuality')];
  var errors = [];
  for (var k = 0; k < tries.length; k++) {
    var failed = exportWith(comp, out, tries[k], QT);
    if (!failed) {
      var total = secs(comp.duration);
      return JSON.stringify({ ok: true, preset: tries[k], durations: durations, total: isFinite(total) ? Math.round(total * 1000) / 1000 : null });
    }
    errors.push(failed);
    console.log('export failed: ' + failed);
  }
  throw new Error('export failed: ' + errors.join(' | '));
}
