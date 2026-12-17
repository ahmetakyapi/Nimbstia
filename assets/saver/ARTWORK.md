# Nimbstia Görsel Koleksiyonu

Ekran koruyucu sahneleri, Boğaz panoramaları, kart görselleri ve kapak arka planları yerleşik OpenAI ImageGen ile üretildi. Simgeler ve logo ise elle çizildi (aşağıda). Özgün istemler aşağıda yer alıyor. Bölüm başındaki ortak istem ve görsele ait konu birlikte kullanıldı. Uygulama çalışırken bu görselleri yerel diskten okur.

## Ekrana Göre Boyutlandırma

| Dosya | Piksel | Kullanım |
|---|---|---|
| `*-preview.jpg` | 960 × 540 | Galeri ve seçili panel başlığı |
| `*.png` | 1672 × 941 | Özgün ImageGen çıktısı, küçük ekran ve yedek |
| `*-5k.jpg` | 5120 × 2880 | Retina ve büyük ekranlar için önceden ölçeklenmiş sürüm |

[İstanbul](istanbul-5k.jpg) · [Ay Işığı](moonsea-5k.jpg) · [Kızıl Zirve](summit-5k.jpg) · [Sis Ormanı](forest-5k.jpg) · [Kuzey Işıkları](aurora-5k.jpg) · [Koi Bahçesi](koi-5k.jpg) · [Altın Kumlar](dunes-5k.jpg) · [Yıldız Tozu](nebula-5k.jpg) · [Şakayık](bloom-5k.jpg) · [İpek](silk-5k.jpg)

**Yalnızca koleksiyonu yeniden hazırlayanlar için.** Depo kökünden aşağıdaki komutları çalıştır. Dışa aktarma aracı Apple Silicon ve macOS 26 SDK'sı kullanır. İlk çalışmada gerekirse Apple'ın görüntü ölçekleme modelini indirir. VideoToolbox her sahneyi dört kat büyütür. Core Image, Lanczos örneklemesiyle 5K sRGB JPEG üretir. Hazır görseller kurulumla birlikte gelir. Nimbstia'nın bu aracı çalıştırması gerekmez.

```sh
clang -O2 -fobjc-arc -framework Foundation -framework VideoToolbox -framework CoreVideo \
  -framework CoreImage -framework CoreMedia -framework CoreGraphics -framework ImageIO \
  scripts/render-saver.m -o /tmp/nimbstia-render-saver
/tmp/nimbstia-render-saver assets/saver/*.png
```

## Ekran Koruyucu

Create a single extraordinary piece of finished fine art, full-bleed wide horizontal 16:9 landscape composition. Highest available image resolution, ideally 3840×2160. This will be used edge-to-edge as a premium Mac wallpaper. IMPORTANT: the top central third at x=32–68%, y=8–40% must be quiet, medium-dark to dark and low contrast, a naturally understated area for a white clock that will be added by software. Do not draw a clock. Rich tactile material, nuanced gradients, beautiful depth, fine surface detail that holds up on a big screen, strong art direction. No words, characters, lettering, logos, signatures, clock, UI, border, mat, mockup, people, cities, buildings or human-made structures. No flat graphic shapes, hard vector outlines, pixel art, low-poly, cartoon, repetitive patterns, plastic CGI, harsh sharpening or cheesy HDR. Show only the art.

### [istanbul.png](istanbul.png)

İlk İstanbul resmi için kullanılan istem

Istanbul, dreamlike Bosphorus twilight, in a beautifully moody blue-hour oil painting. Wide vista from water level on the strait, glistening dark cobalt waves with ribbons of gold reflections fill the bottom third. On the far LEFT BANK only the magnificent historic Ortaköy mosque with two slender minarets, warm windows and lit stone carving, small waterfront houses and cypress trees. In the distance beyond, the Bosphorus suspension bridge with two red-lit towers and arcs of fine lights spanning hazy hills gracefully, just below mid-height. A single small white Istanbul passenger ferry with cream yellow chimneys steaming at lower right. A tiny ivory crescent moon on the far right. Atmospheric luminous orange-pink dusk low on the horizon blending smoothly up to a calm, dark indigo sky. Leave the upper middle very calm and dark to make space for a clock which you DO NOT draw. Sophisticated, richly tactile brushwork, brilliant urban lights, deep painterly chiaroscuro, strokes of light catching the water. A collector's painting. No clock graphics, no text.

Son sürümde yukarıdaki görsel referans alınarak şu ayrı istem kullanıldı.

Use case: style-transfer
Asset type: full screen museum-quality desktop wallpaper, requested native 3840x2160 pixels, horizontal 16:9, 4K UHD output, maximum available resolution.
Input 1 is the reference composition to remaster. Re-render this exact Bosphorus composition at greatly increased optical resolution. Preserve the framing, position of every subject, scale, night lighting and hues, Ottoman Ortaköy Mosque with two elegant slim minarets on the far left, Bosphorus Suspension Bridge at center, pearl-white Istanbul steam ferry at right, small fine crescent. Keep large upper central sky dark and clear for an overlay clock. Increase the fine physical detail of the warm mosque architectural reliefs and railings, windows and stairways, far hillside pinpricks, bridge lighting, gently rippling dark sea and the finely painted warm and cool reflections. Luminous deep navy, terracotta sunset band. Smooth tonal gradients even in the shadows, no visible grain or pixelation. Sophisticated luminous high-definition fine art landscape, clear sharp edges at full screen. No text or clock or numbers, no UI, no borders, no added landmarks, no oversized moon, no blocky texture, no posterization, no mosaic, no crunchy outlines or sharpening halos.

### [moonsea.png](moonsea.png)

A dramatic nocturnal seascape in museum-quality romantic oil on linen. Seen from just above the ocean surface at midnight. One magnificent translucent turquoise cresting wave rolls in diagonally across the lower half from the right; its lip is traced with delicately broken ivory sea foam, mist and tiny silver droplets catching moonlight. On the far LEFT at x=23%, low over the horizon at y=46%, a pale luminous moon half veiled by curling clouds casts an exquisitely painted silver pathway across the choppy dark water. Deep ultramarine navy above, slightly luminous ocean teal underneath each wave, delicate echoes of muted gold. The light appears to come from within the water. Build depth with many thin transparent oil glazes, finish with tangible touches of thick impasto concentrated on sea spray and reflections. Sculptural, beautifully composed, powerful but calming. Avoid a whirlpool, avoid an exaggerated tsunami, and keep the top half dark and peaceful.

### [summit.png](summit.png)

The final alpenglow on a vast snow-clad Alpine massif, mirrored in a still dark cobalt lake with distant pines. A luminous cinematic landscape in the tradition of late nineteenth century naturalist landscape oil painting, sublime, romantic, tactile. The primary jagged mountain is off-centre to the RIGHT, warm coral, burnt vermilion and pale golden sunlight hitting just the craggy top ridges, lavender shadows on blue glaciers disappearing into mist at the base. Distant ranges recede in veils of powder blue, a low isolated bank of peach cloud snakes around the foot of the peak. A tiny silhouette of finely painted firs on a foreground spur at left. Water at the bottom 30% with the broken warm reflection of the peaks. A sumptuous dark indigo dusk sky fades softly to faded lilac at the horizon. A perfect balance of big simple masses and precise layered mineral textures. No stars, no sun disk. Real, understated, contemplative, glorious light.

### [forest.png](forest.png)

An immersive emerald rain forest of old-growth Japanese cedar and moss in the mist, painted by hand in a masterful combination of ink wash, opaque gouache, and dry-brush details on fine washi paper. Majestic enormous tree trunks rising at the left and far right, lots of air and receding layers of blue-green mist in the mid-distance. A little ribbon of gold afternoon light breaks through from the right, grazing exquisitely painted emerald fern fronds, a broken mossy log and wet moss-covered boulders beside a dark winding woodland stream in the lower third. Lush deep jade, smoked petrol, viridian, subdued yellow ochre. The upper centre is rich, dark canopy in silhouette with barely discernible layered foliage. Make it feel ancient, tactile, ethereal and meditative with extremely delicate atmospheric perspective. No glowing fantasy mushrooms or unnatural neon colors. Keep all light low in the frame.

### [dunes.png](dunes.png)

A luxurious, minimalist, very wide aerial landscape photograph of windswept Saharan sand dunes in the last raking sunlight, looking obliquely down so the dunes fill the entire frame, absolutely no sky. Extraordinary organic calligraphy in the land itself. One sinuous S-shaped sharp ridge curves from the bottom left across the lower centre and sweeps toward the right edge, catching a hairline of molten gold; soft echoing dunes beyond, layers of ochre, terracotta, deep burnt rust and rich plum-brown near-black shadow in the upper centre. Exquisite fine regular wind-carved sand ripples sharp in the near foreground. Fine dry sand drifting like translucent silk off one crest against shadow. Cinematic analogue medium format colour photography, subtle film grain, hushed and sculptural. Restrained dark editorial colour palette. The composition is about the sensation of texture, light and negative space. No tracks or footprints.

### [bloom.png](bloom.png)

A magnificent, refined Dutch Golden Age floral oil painting, an asymmetric, contemporary wallpaper composition. A few enormous luminous garden peony blooms in warm ivory and shell pink, a deep wine-red peony almost lost in shadow, each individually petalled with the delicate translucent edges lit by soft warm side light. Elegant dark green leaves, slender curling stems, a few exquisite small buds, little dewdrops on some petals. A sweeping botanical arrangement growing in from the lower right and through the lower third, and a very small counterpoint of delicate sprays and buds entering from the far left. The upper middle is generous, quiet dark space in a subtly textured warm black-green ground with a beautiful varnish patina. Hero ivory flower near x=73% and y=62%. Chiaroscuro, sumptuous velvety pigments, delicate visible painter's marks, shadow and extremely fine oil brush detail on satin highlights. Sophisticated modern art direction with Old Master craftsmanship. No vase, no table, no polka dots, no wallpaper pattern, no literal frame.

### [silk.png](silk.png)

Abstract studio macro photograph of a single flowing sheet of exceptionally fine, iridescent French silk. Expansive sensuous, sculptural folds, tactile satin, exquisite microscopic warp and weft appearing only where the fabric catches light in the foreground. The fabric sweeps diagonally through the bottom two thirds of the wide frame in gentle long interwoven arcs and curls, with an exquisitely thin pearly warm edge emerging at lower left and disappearing into twilight-purple and dark inky blue shadow near the right. Rich tonal range: midnight ink-blue, luminous periwinkle, deep violet, hints of pale opal and brushed champagne along just the most elevated curves. Deep diffused softbox lighting with delicate reflected color. Understated, quiet, premium design, harmonious negative space in the deep blue upper centre, hypnotic and beautiful. No obvious horizon, no hard reflective metal, no liquid, no noise or digital waves.

### [aurora.png](aurora.png)

A magnificent arctic night, looking into a serene fjord. A graceful arc of green-blue aurora with truly delicate vertical fine strands spills like silk in an ethereal S from the LEFT edge of the sky to the distant horizon on the right, wrapping AROUND a beautifully deep dark ink-blue area of sky high in the centre. Soft touches of violet along its edges. Brilliant pale cyan light reflected in the undisturbed, almost black fjord, backed by finely etched, snow-covered rocky peaks and a few near shore boulders on the right. Small stars. Authentic Icelandic atmospheric light, solemn, awe-inspiring and simple. Looks like exquisite long-exposure landscape photography on a fine-grained medium format negative. The aurora is translucent and wispy, not solid lines, no excessive neon, no moon, no buildings, no roads, no people.

### [koi.png](koi.png)

An exceptionally elegant contemporary Japanese Nihonga painting on dark oxidised gold-leaf paper, viewed from directly overhead. THREE beautifully and anatomically accurately painted Japanese koi carp drift in a harmonious slow arc with graceful flowing translucent fins through deep almost-black jade water. An ivory and vermilion koi swims diagonally near the lower right at x=71%, another gold koi to the lower left, and a smaller white koi at the far left. Silky fine scales, touches of hand-laid gold leaf, beautifully subtle concentric ripple marks and a restrained arrangement of real moss green water lily pads with a single soft white blossom at the extreme right edge. The middle top area is dark open pond water. Sparse irregular gold flecks suspended near the lower edges. Fine mineral pigment and gentle ink washes with the sophistication of antique Japanese folding screens, a completely unbroken image surface. Balanced asymmetry, sensuous textures and exquisite restraint. No frame, panels, inscriptions, stamps or calligraphy.

### [nebula.png](nebula.png)

An awe-inspiring astronomical landscape of a huge, softly glowing cloud of interstellar gas and dark dust in deep space. A long, asymmetrical path of pale rose-gold and opaline light stretching diagonally from the lower left across the lower third and curling up the far right side. The right third resembles a magnificent translucent billowing veil in rust, burnt amber and deep cool petrol with tiny delicate, finely resolved filament structures and a small luminous star nursery within. Tactile depth, microscopic distant stars of various sizes in atmospheric deep ink black space. The upper centre is predominantly dark open space. The sophistication and fidelity of an observatory photograph combined with the beauty of translucent layers of pigment blooming in ink. A luxurious sombre muted palette with very controlled luminous sparkle, not neon. No planets, moons, space ships, star trails, ground, text or lens flares.

## Boğaz Panoramaları

Create a cinematic, panoramic 2.8:1 horizontal full-bleed illustration of the Bosphorus strait in Istanbul, Turkey, a quiet, striking luxury travel editorial artwork. A very wide landscape; if 16:9, make sure central horizontal strip from y=20% to y=80% contains the ENTIRE scene. Low viewpoint from the water. Looking broadside at the iconic red steel towers of the Bosphorus Suspension Bridge spanning the middle third of the panorama, its two towers located at 36% and 65% of the width, up to y=37%, deck at y=56%. Perfect delicate curved cables, distant tiny houses on hills, just one tiny historic white Istanbul steam ferry on calm rippling seawater below the bridge in the center at y=68%. Romantic depth from layers of hills receding in haze. LEFT and RIGHT thirds are darker, low detail and quiet, the focal points are in the CENTER. Refined hand painted textures, sophisticated color harmony, glowing edge light, brilliant fine atmospheric detail and no hard outlines, no graphic design. No letters, words, typography, logos, UI, borders or watermark. No pixel art or polygon art.

### [night.jpg](../ui/night.jpg)

A moonlit night under a deep midnight blue sky. A glowing ivory full moon at x=52%, y=31% with wispy thin silvery clouds beneath it. The illuminated golden string of bridge lights and luminous teal and honey rippled reflections on the Bosphorus. Small ferry in the centre, elegant soft night. Brushwork like a gorgeous atmospheric oil painting.

### [day.jpg](../ui/day.jpg)

Bright late morning in rich Aegean blue, luminous turquoise water, wind and scattered high ivory clouds, glimmers of sunlight. A brilliant white Turkish ferry with two warm yellow chimneys near center, shadowy land. Soft Italian impressionist oil painting, blue and gold.

### [dusk.jpg](../ui/dusk.jpg)

The last minute before sunset. Glamorous apricot, lavender, and shell pink evening light and a warm glow around the little sun in the center of the bridge span at x=51% y=45%, clouds glowing rose, violet indigo shadows, gold city lights beginning to appear, peach ribbons reflected on the dark sea. Exceptional delicate impressionist oil painting.

## Kartlar

Horizontal ultrawide 2.8:1 edge-to-edge panoramic photographic texture for a very high end desktop application. No interface or typography, only the image.

### [copper.jpg](../ui/copper.jpg)

A serene and expensive abstract sculpture, very fine undulating warm terracotta and glowing orange copper silk fibres in a single flowing, sculptural ribbon emerging from the bottom edge at 38% of frame then swirling up to the right edge at 30% height. Subtle, soft and exquisite three dimensional hairline detail with coral and muted orange highlights, deep charcoal blue background almost black (#131923). The entire LEFT HALF must be empty shadow, no bright elements there, no visible text, no circles, no logos, no particles. The composition runs diagonally bottom center to upper right. The quiet elegance of editorial macro photography, clean and minimal, luminous sheen on individual threads and folded fabric.

### [coffee.jpg](../ui/coffee.jpg)

A single lustrous espresso cup, handmade rich amber and flame-orange glazed stoneware with hot coffee in it, seen a little from above in three-quarter view, delicate curved wisps of steam rising. Cup is on the RIGHT side of the composition centered at 78% across the frame. Cup height 56% of frame. Quiet smooth transitions, art directed still life with cinematic side light, deep midnight indigo negative space on the empty left 55% of the photo. Glowing late afternoon patches of amber sunlight and shadows fall across a dark walnut wood table on the right. Peace and focus. No lettering, text or logo, no beans or additional props.

## Simgeler ve Logo

Beş araç simgesi, Nimbstia logosu (Dock, panel ve bağımsız N), menü çubuğu şablonu ve dört hızlı işlem
görseli bir model tarafından üretilmiyor. Simgeler [`scripts/art/icons.js`](../../scripts/art/icons.js) içinde
SVG geometrisi olarak çizildi ve tek bir malzemeyi paylaşıyor:

- **Karo:** gerçek bir süperelips (macOS simgelerinin sürekli köşesi). Zemin, aracın renginde iki duraklı
  derin bir geçiş; sol üstten yumuşak bir ışık, altta koyulaşan bir taban ve ince, aydınlık bir kenar.
- **Nesne:** buzlu cam paneller ve üzerinde, aracın renginde yumuşak bir gölge bırakan tek bir inci beyazı
  parça. Kalın kontur yok; derinliği ışık ve katmanlar verir.
- **Renkler:** Lena portalı ailesinden mücevher tonları; her araç tanınan rengini korur (Pastia mavi,
  Clipstia yeşil, Panestia mor, Repostia turuncu, Lexstia camgöbeği).
- **Logo:** kendi betiğinde, [`scripts/art/logo.js`](../../scripts/art/logo.js): tek fırça darbesiyle
  çizilmiş bir N, krem kâğıt üstünde sıcak siyah mürekkep, altında kaymış camgöbeği baskı ve kuru fırça izleri.
- **Performans:** yalnızca renk geçişleri ve dosya başına tek bir küçük bulanıklık. WebKit bunları ucuza
  çizer ve 16 pikselden 1024 piksele kadar keskin kalırlar.

Değiştirmek için geometriyi düzenle ve yeniden üret (PNG'ler için önceden kurulu Playwright yeterli):

```sh
node scripts/art/icons.js --sheet /tmp/nimbstia-icons.png
node scripts/art/logo.js
```

Panoramalar, kart fotoğrafları, ekran koruyucu sahneleri ve README kapakları hâlâ aşağıdaki istemlerle
üretilmiş görsellerdir.

## README Kapakları

[Kapak şablonu](../hero.html) aşağıdaki iki arka planı, Nimbstia logosunu ve örnek verilerle açılan gerçek paneli birleştirir.

### [Koyu](../ribbon-dark.jpg)

Use case: stylized-concept
Asset type: luxurious macOS wallpaper for a software project's wide landscape cover image, 16:10. Only the full-bleed background art.
A very dark midnight petrol blue atmosphere with a single extraordinary broad abstract ribbon wave across the LOWER THIRD, the rippling silhouette of a calm strait. This huge rolling wave is made of layered translucent optical glass with fine satin parallel striations that catch the light along the curved crest, as if a mint-green aurora were poured into sculpted sea glass. A soft moving crest rises from the bottom left, dips toward the lower center, then sweeps toward the upper RIGHT edge in an elegant S-like arc. Concentrate the brightest mint-turquoise edge highlights at the bottom left, the glacial cyan and dark cobalt folds at the far right. Deep blacks with a subtle haze of teal, quiet technical sophistication, photorealistic specimen of sculptural glass, soft broad lighting. Keep the upper and central LEFT 55% of the image very calm, mostly empty smooth deep navy negative space, for overlay text that will be added later. Refined contrast, subtle texture. No objects, no lettering, no type, no marks, no app UI, no logo, no stars, no specks or particles, no literal water, no scenery, no borders, no mockup.

### [Açık](../ribbon-light.jpg)

Use case: precise-object-edit
Asset type: light-mode version of this landscape 16:10 wallpaper.
Input image 1 is the edit target. Keep the entire composition and every contour of the satin glass ribbon waves in exactly their current positions along the bottom and up the right side. Only change this wallpaper from dark mode to light mode. Replace the midnight navy backdrop with very pale cool porcelain white, barely shaded by a wash of ice-blue. Keep the top two thirds at left smooth, quiet and nearly white. Make the glass ribbon translucent aquamarine, luminous turquoise and azure with subtle blue shadows and crisp bright white highlights. Elegant, extremely clean, luminous airy morning light with saturated blue and teal at the low crest, beautiful clarity and delicate striations. No text, no letters, no icons, no specks, no figures, no logo, no borders.
