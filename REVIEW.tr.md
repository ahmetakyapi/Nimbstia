# Nimbstia ürün ve teknik incelemesi

Kurulum, panel açılışları, bağlantı göstergeleri ve dosya işlemlerinde kullanıcıyı en çok etkileyen sorunlara öncelik verdim. Uygulamanın bu sürümünü günlük kullanıma hazır ilan etmeden önce gerçek kayıt, VPN ve pil senaryolarını ayrı bir macOS oturumunda doğrulamak gerekiyor.

## Görsel kararlar

[Gece görünümü](assets/screens/popover-dark.webp) · [Gündüz görünümü](assets/screens/popover-light.webp) · [Pano](assets/screens/clipboard-dark.webp) · [Pencereler](assets/screens/layouts-light.webp) · [Projeler](assets/screens/projects-dark.webp)

Merkezin üst bölümünde yerel saate göre üç farklı Boğaz panoraması gösteriliyor. Menü çubuğunda 16 puntoluk vektör N, Dock ve panelde renkli sürüm kullanılıyor. Simgenin bilgi balonunda mikrofon durumu, yapılandırılmışsa bağlantı bilgisi ve süreli uyanıklığın bitiş saati bulunuyor. Bu bilgiler mevcut denetimlerden alınıyor. Beş aracın simgeleri aynı 64 birimlik ızgarada çizildi. Hızlı işlemlerin her birinde ayrı bir görsel var. Mikrofon sessizdeyken simgenin üstüne bir çizgi ekleniyor. Araçları şekil ve renkleriyle ayırt edebilirsin. Arama odağı, seçili satır ve ana işlem için tüm paneller aynı maviyi kullanıyor (koyu temada `#9fbbff`, açık temada `#2453d6`). [Görseller ve ImageGen istemleri](assets/saver/ARTWORK.md) projede yer alıyor. Giriş hareketleri kısa tutuldu. Üstte bağlantı ve Claude kartları, altında beş araç, hızlı işlemler, geliştirme sunucuları ve sistem ölçümleri duruyor. Kartın tamamı tıklanabiliyor. Başlık ve eylemlerde Title Case kullanılıyor. Dar ekranlarda içerik kaydırılabiliyor. Bağlantının durumu, kayıt ve mikrofon gibi önemli bilgiler renk yanında metinle de gösteriliyor.

Pastia, Repostia ve Panestia aynı konumda arama, belirgin klavye odağı, seçili öğe vurgusu ve kısa önizleme geçişleri kullanıyor. Panel metinlerinde Geist, kod ve adreslerde Geist Mono kullanılıyor. F6 ile aramadan araç çubuğuna, Esc ile aramaya geçilebiliyor. Araç çubuğunda Kapat düğmesinden sonra Tab, Pastia’da kodun satır kaydırma düğmesine, Repostia’da GitHub şeridine, ardından seçili projenin düğmelerine geçiyor; commit geçmişi ve worktree silme dahil her işlem klavyeyle yapılabiliyor. Satır kaydırma panodaki metni değiştirmiyor. Türkçe arama için örneğin `kod agirlikli` yazmak yeterli. Hareketi azaltma tercihi korunuyor.

[Çekim çubuğu](assets/screens/shot-video-dark.webp) · [Video düzenleyici](assets/screens/rec-dark.webp) · [Video arşivi](assets/screens/clipboard-videos-dark.webp)

Görseller örnek verilerle üretildi. VPN süreleri, kullanım değerleri, projeler ve dosyalar gerçek kullanıcı bilgisi içermiyor.

Lexstia hızlı okumalarda yalnızca sonucu gösteriyor. Okuma 350 milisaniyeyi geçerse önce ilerleme bildirimi görünüyor. Sonuç geldiğinde bu bildirim kapanıyor. Okuma hatası, boş alan ve panoya yazma hatası ayrı mesajlarla bildiriliyor.

## Merkez ve Güç Ayarları

Takvim hatırlatıcıları ve arka plandaki takvim sorgusu kaldırıldı. Panestia’nın Toplantı düzeni yalnızca Teams ve Chrome pencerelerini yerleştirir. Ana paneldeki dört sistem ölçümü ortak bir yüzeyde ayrı düğmelerdir. Günlük Claude kullanımı değişmediyse artış etiketi gizlenir.

Ekran koruyucu fare hareketinin iki yöndeki toplamını izler. Tek bir sıçrama çıkışa yetmez. Yavaş kayma hareketten düşülür ve 450 milisaniyeden uzun duraklamada sayaç sıfırlanır. Bu hesap yalnız giriş olaylarında yapılır.

[Animasyonlu tur](assets/tour-tr.mp4) · [Kişisel görünüm](assets/screens/pulstia-solo-dark.webp) · [Açık tema](assets/screens/pulstia-solo-light.webp) · [Süre seçimi](assets/screens/pulstia-awake-dark.webp) · [Ekran koruyucu](assets/screens/pulstia-saver-dark.webp)

- Tek limit ve tam genişlikteki Claude kartında yüzde, sıfırlanma zamanı, günlük değişim ve verinin yaşı birlikte görünüyor. Dalga deseni dekoratif. Birden fazla limit veya VPN olduğunda karşılaştırılabilir çubuklar kullanılıyor.
- Uyanık kalma kartının saat düğmesi süre seçimini açıyor. Bitiş zamanı yeniden yüklediğinde de korunuyor. `awakeMaxHours` ilk başlama anından itibaren uygulanıyor. Yeni süre bu sınırı uzatmıyor.
- [Galeride](assets/screens/pulstia-saver-dark.webp) 12 seçenek bulunuyor. İstanbul sahnesi yenilendi. Dokuz doğa ve sanat eseri [ana panel başlığında](assets/screens/pulstia-art-dark.webp) da kullanılabiliyor. Gece Mavisi ve Masaüstü korunuyor. Seçilen görüntü dikey ve geniş ekranlara odak noktasına göre sığıyor. Saat gizlendiğinde tarih, karartma ve dakika zamanlayıcısı devreden çıkıyor. WebKit yalnızca gerekli önizlemeleri istiyor. Dinamik masaüstü resmi okunamazsa İstanbul çizimine dönülüyor. Denetim, daha önce açılmış başka bir uyku engelini kaldırmıyor. Şarj bağlı değilken pil alt sınırına gelinirse sahne açık kalsa bile normal uykuya izin veriliyor. Ekran koruyucu Mac’i kilitlemiyor.
- İşlemci ve bellek ayrıntılarında uygulama değerleri sistem toplamına uydurulmak için küçültülmüyor. Kısa çubuklar en yüksek uygulama değerine göre çiziliyor. Toplam ayrı ölçülüyor. Paylaşılan bellek ve ölçüm aralığı farkları nedeniyle satırların toplamı farklı olabilir.

## Bulgular ve uygulanan değişiklikler

| Alan | Bulgu ve sonuç |
| --- | --- |
| Kurulum ve başlatıcı | Önce indirme tamamlanıyor, sonra eski yapılandırma yedekleniyor. Kurucu macOS 13.3 sınırını, araçları, dalı ve izlenen dosyaları kontrol ediyor. Başlatıcı geçici dizinde oluşturuluyor. Aynı adlı başka uygulamanın üzerine yazılmıyor. |
| Yapılandırma | Kurulum yardımcısı sayı, bayrak, dizin, bağlantı noktası, istemci ve kısayol biçimlerini denetliyor. Çakışan çok satırlı ayarları yorumlayamadığında yazmayı durduruyor. Elle yazılan Lua alanlarında ek tür kontrolleri var. |
| Açılış ve güncelleme | Pastia bir kez yükleniyor. Panestia ve Repostia ilk kullanıma kadar WebKit penceresi oluşturmuyor. İlk açılışta kısa bir yükleme gecikmesi olabilir. Özel menü başlatılamazsa Hammerspoon menüsü erişilebilir kalıyor. Merkezden yeniden yükleme ve güncelleme, çekim veya düzenleme sırasında engelleniyor. |
| Pano ve dosyalar | Eski temizleme mantığı klasördeki kaynağı belirsiz görselleri de kapsıyordu. Yeni kayıtlar için dosya kimliği, boyutu ve değişiklik zamanı tutuluyor. Yalnızca doğrulanan, sabitlenmemiş ve 30 günü geçen görüntüler Çöp Sepeti’ne taşınabiliyor. Eski sürümden kalan dosyalar korunuyor. Liste yenilenirken metin taslağı korunuyor. |
| Fotoğraf | Doğrudan Al seçeneği çekim öncesinde görünür. Eski bir oturuma ait gecikmiş yanıtlar yok sayılıyor. Kırpma, yazma ve panoya aktarma hataları ayrı ele alınıyor. |
| Video | Mikrofon, imleç, geri sayım ve düzenleyicinin dışa aktarma biçimi seçim çubuğunda. GIF için ffmpeg gerekli. Ham kayıt ayrı tutuluyor. Dışa aktarmada parça sayısı ve gerçek dosya boyutu karşılaştırılıyor. Pastia kapanınca oynatma duruyor. |
| Claude Code | Kullanım kartı eski durum dosyası olmadan da yerel limit önbelleğini okuyabiliyor. Oturumların çalışıp çalışmadığı arka planda kontrol ediliyor. Algılama çıktısı mevcut durum satırı komutunu göstermiyor. Köprü mevcut komutu zincirliyor. Canlı değerler Claude Code’un son yanıtına bağlı. |
| VPN | Birden çok aday olduğunda otomatik seçim sınırlandı. `none` seçimi doğrudan TCP erişimini ölçüyor. Diğer profillerde macOS servis durumu, tünel rotası ve hedef erişimi birlikte değerlendiriliyor. Boş rota sonucu kopma sayılmıyor. Bir kopma uyarısı için en az üç saniye arayla iki olumsuz sonuç gerekiyor. Grafik en fazla 24 ardışık başarılı TCP ölçümünü gösteriyor. Yalnız uygulama açabilen istemciler bunu düğmede belirtiyor. |
| Geliştirme sunucuları | Liste açılışta ve merkez açıkken 30 saniyede bir yenileniyor. Durdurma için ikinci onay gerekiyor. Port, işlem kimliği ve komut eşleşmezse sinyal gönderilmiyor. Sinyalden sonra dinleyici yeniden kontrol ediliyor. Liste komut ve port tanıma kurallarına bağlı. |
| Pencereler ve projeler | Geçersiz sıra numarası seçili öğeyi çalıştırmıyor. Varsayılan pencere oranına dönülünce özel oran siliniyor. Repostia istatistikleri ihtiyaç anında yenileniyor. |
| Kısayollar ve metin | Merkezde ⌘K ile kısayol araması açılıyor. ⌘Q basılıyken ön uygulama değişirse sonradan odaklanan uygulamaya çıkış komutu gitmiyor. Twistia, kod adlarına dönüştürürken Türkçe harfleri koruyacak ASCII karşılıklarını kullanıyor. |

### Yoğunlukta Kısayol ve Bağlantı Kontrolü

- Clipstia için tuş eşleşmesi kaydedilirken hazırlanıyor. Dinleyici ekran yakalamayı ayrı bir çağrıya bırakıyor. macOS kısayol kaydı aynı tuş için yedek görevini üstleniyor. Tekrarlanan basışlar ve aynı olayın iki kez iletilmesi birleştiriliyor.
- Ekran görüntüsü yazılırken diğer kısayollar çalışmaya devam edebilir. Sekiz saniyede tamamlanmayan işlem sonlandırılıyor. Başarısız çekimde eski dosya açılmıyor.
- Taklit sistemle yapılan testler geciken VPN yanıtlarını, uyanma sırasındaki geçici değişiklikleri, doğrulanmış kopmayı ve bağlantının geri gelmesini kapsıyor. Gerçek VPN ve yüksek yükte fiziksel klavye denemesi ayrıca gerekli.

## Güç tüketimi ve performans

| İş | Önce | Şimdi |
| --- | --- | --- |
| Git ve GitHub istatistikleri | Açılış ve düzenli arka plan taraması | Repostia açıldığında, önbellek süresi dolduysa. Panel açık kaldığında 15 dakikalık yenileme |
| Video kapakları | Açılışta 24 kayda kadar, pano açıldığında tüm liste | Videolar görünümünde ekrana yakın kartlar ve tekil kayıt sonuç kartı |
| Kayıt çerçevesi | Kayıt boyunca saniyede 15 çizim tetiklemesi | Pilde sabit, adaptörde yaklaşık 4,5 saniye sonra sabit |
| Kayıt süresi | Saniyede dört zamanlayıcı çağrısı | Saniye değişimine hizalı tek çağrı, duraklatıldığında zamanlayıcı kapalı |
| Pano ve proje listeleri | Kapalıyken de 30 saniyelik zamanlayıcı | Yalnızca açıkken |
| Güncelleme | Merkez açılışlarında beş dakikalık alt sınır | Başarılı kontrolden sonra 30 dakika. Ağ hatasında bir dakika sonra tekrar denenebilir |
| Ekran koruyucu | Arka plan için 0,1 saniyede bir, saat için saniyede bir çağrı | Durağan sahne, saat görünürse dakika değişiminde saat ve konum yenileme. Giriş izleyicisini denetleyen zamanlayıcı etkin kaldığı sürece çalışıyor. |
| Uyanık Tut | Özellik kapalıyken de dakika denetimi | Etkin süre boyunca denetim ve bitişe göre son kısa zamanlayıcı |

### Ekran Koruyucu Çözünürlüğü

On sahnenin 1672 × 941 piksellik kaynaklarını Apple VideoToolbox ile dört kat büyütüp 5120 × 2880 boyutuna örnekledim. Galeri ve merkez başlığında 960 piksel genişliğindeki önizlemeler kullanılıyor. Tam ekranda yatay veya dikey piksel ihtiyacı kaynağı aşarsa 5K sürümü açılıyor. Bağlı ekranlar aynı sahneyi paylaşıyor. 5K sürüm okunamazsa özgün PNG açılıyor.

Tam çözünürlüklü JPEG dosyaları toplam yaklaşık 26 MiB. 5K bir kare dört baytlık piksel biçiminde yaklaşık 56 MiB yer tutuyor. Bu tahmin yalnızca piksel verisini kapsıyor. Panele tüm koleksiyon yüklenmiyor.

### Liste Performansı

Aynı Mac ve Chromium sürümünde, iki ısınma turundan sonra dokuz tekrarın ortancası alındı. Süreler milisaniye cinsinden. İlk değer `6fe81e6` sürümüne, ikinci değer güncel koda ait.

| Örnek | Hazır sayfada liste açılışı | Tüm satırlarla eşleşen arama | Bir alt satıra geçiş |
| --- | ---: | ---: | ---: |
| Pastia · 300 öğe | 44,1 → 11,9 | 22,6 → 13,5 | 1,2 → 1,0 |
| Repostia · 160 proje | 24,9 → 5,8 | 12,4 → 5,7 | 1,0 → 1,0 |

Test JavaScript çalışmasını ve eşzamanlı yerleşim hesabını kapsıyor. Disk erişimi, ilk yükleme, piksel çizimi ve yerel Hammerspoon işlemleri ölçümün dışında. Pil ömrü, gerçek bellek tüketimi ve uygulamanın soğuk açılışı ölçülmedi. Karşılaştırma için aynı Mac, güç kaynağı, ekran parlaklığı ve veri kümesinde iki sürümle 15 dakika boşta, 5 dakika merkez açık ve 5 dakika kayıt senaryoları tekrarlanmalı. Hammerspoon, WebKit ve çalışan yardımcı süreçler birlikte ölçülmeli. İlk açılışla tekrar açılış ayrı raporlanmalı.

## Tekrarlanabilir kontroller

Proje kökünde Python 3, Lua 5.4 ve Playwright kurulu bir geliştirme ortamından çalıştırılabilir. WebKit kontrolü macOS ve Swift gerektirir.

```bash
scripts/check.sh                 # hepsi birden: Lua, Python ve paneller (yaklaşık 12 sn)
scripts/check.sh --fast          # paneller hariç
node scripts/preview/bench.js
node scripts/preview/showcase.js
node scripts/preview/demo.js | swift scripts/preview/webkit.swift
node scripts/preview/shoot.js scripts/preview/out
```

`showcase.js`, `scripts/preview/out/Nimbstia.html` dosyasını oluşturur. Bu dosya çevrimdışı çalışır. Sistem eylemleri taklit edilir. Paneldeki kişisel ve geliştirici örnekleri arasında geçiş yapılabilir.

- Python testleri geçti. Kurucu geçici bir ev dizininde ve taklit sistem komutlarıyla denendi. Yerel Git taraması gerçek bir geçici depoda çalıştı. Claude köprüsü örnek girişle sınandı.
- Lua kontrolleri Hammerspoon’un LuaSkin çalışma zamanında, taklit sistem çağrılarıyla geçti. Zaman aşımı, güncelleme engelleri, bağlantı durumları, sunucu değişimi, ekran görüntüsü temizliği ve panel yaşam döngüsü kapsandı. Ek güç testlerinde zaman aşımı, pil eşiği, yeniden başlatma, iki kullanıcı özelliği arasında uyku yönetimi, kilitli ekran ve gecikmiş otomatik başlama yanıtı sınandı.
- Chromium’da panellerin bütün durumlarının açık ve koyu tema çıktıları üretildi. Ayrı etkileşim testlerinde arama, filtreler, onaylar, kısayollar, taslak, video seçenekleri, görünür kapaklar ve PNG şeffaflığı doğrulandı. On küçük önizleme ve on 5K dosya çözümlendi. Klavye seçimi, saat görünümü ve başlık eşleşmesi sınandı. Çevrimdışı demoda 2560 × 1440 boyutlu, 2× ölçekli bir görünümde tam ekran arka planının 5120 × 2880 olduğu doğrulandı.
- Chromium testleri tema başına 34 metin ve zemin renk çiftinde en az 4,5:1 kontrast arıyor. Bunlar düz renkler ve geçişlerin uç değerleri. Fotoğraf üstündeki metinler ve devre dışı düğmeler bu ölçümün dışında.
- macOS WebKit’te yedi sayfanın hazır sinyali, yerel yazı tipleri, simgelerin yüklenmesi ve temel arayüz kontrolleri geçti. Nimbstia.app geçici hedefte derlendi, Info.plist ve başlatıcı betiği kontrol edildi.

## Sürüm öncesi gerçek cihaz kontrolleri

1. Temiz bir macOS hesabında oturum açılışı, Dock’tan ilk açılış, izin reddi ve yeniden yükleme. Güncellemeyi temiz, yerel değişiklikli ve çevrimdışı durumlarda deneme.
2. Retina ve harici ekranlarda farklı ölçeklerle alan, pencere, tam ekran, kare ve daire çekimi. Mikrofonlu kayıt, duraklatma, birleştirme, ses eşleşmesi, disk dolması ve MP4/GIF çıktısının başka oynatıcıda açılması.
3. Kullanıcının VPN istemcisiyle bağlantı, kopma, uyanma ve hedef erişilememe. Claude Code yanıtı sonrası güncellik, mevcut durum satırı ve oturum bağlantılarının denetlenmesi.
4. Gerçek kısayol çakışmaları, OCR, şablonlar, Jira, çoklu ekran yerleşimi, ekran koruyucu, kapalı kapak ve pil eşiği. Disk temizliği yalnızca atılabilir test verileriyle denenmeli. Ekran koruyucu macOS kilidinin sağladığı erişim korumasını sağlamaz.
