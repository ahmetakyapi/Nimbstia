<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/hero-tr-dark.webp"><img src="assets/hero-tr-light.webp" width="1000" alt="Nimbstia · Mac’in menü çubuğunda beş araç"></picture>
</p>

<p align="center">
  <a href="README.md">English</a> · <a href="#kurulum">Kurulum</a> · <a href="#tools">Araçlar</a> · <a href="#saver">Ekran Koruyucu</a> · <a href="#keys">Kısayollar</a> · <a href="#ayarlar">Ayarlar</a> · <a href="#privacy">Gizlilik</a>
</p>

# Nimbstia

Bir hata mesajını ekrandan kopyala, ilgili projeyi aç ve hatayı kısa bir videoyla göster. Nimbstia bu işlemleri [Hammerspoon](https://www.hammerspoon.org) üzerinden menü çubuğuna ve klavyene getirir.

**macOS 13.3+** · Türkçe ve İngilizce · Açık ve koyu tema · [Turu izle](assets/tour-tr.mp4) · [MIT](LICENSE)

<p align="center">
  <a href="assets/tour-tr.mp4"><picture><source media="(prefers-reduced-motion: reduce)" srcset="assets/tour-tr.jpg"><img src="assets/tour-tr.webp" width="100%" alt="Merkez menü çubuğundan açılıyor, Mac’i uyanık tutuyor, mikrofonu kapatıyor ve arama yapıyor"></picture></a>
</p>

<a id="tools"></a>

## Beş Araç

| | Araç | Kısayol | İlk Yapabileceğin İş |
|---|---|---|---|
| <img src="assets/ui/pastia.svg" width="36" alt=""> | **Pastia** | <kbd>⌃ V</kbd> | Pano geçmişinde bir metin ara ve **Enter** ile yapıştır. |
| <img src="assets/ui/clipstia.svg" width="36" alt=""> | **Clipstia** | <kbd>⌘ .</kbd> | Alanı seçip işaretle veya **V** ile video moduna geç. |
| <img src="assets/ui/panestia.svg" width="36" alt=""> | **Panestia** | <kbd>⌃ Space</kbd> | Birkaç uygulamayı hazır düzene ya da öndeki pencereyi yerine yerleştir. Oranı çizgiyi sürükleyerek ayarla. |
| <img src="assets/ui/repostia.svg" width="36" alt=""> | **Repostia** | <kbd>⌃ ⇧ P</kbd> | Bir Git deposu bul ve son değişikliklere bak. |
| <img src="assets/ui/indir.svg" width="36" alt=""> | **Video İndir** | <kbd>⌃ ⌥ D</kbd> | Bağlantıyı yapıştır veya izlediğin sayfadayken tuşlara bas. |

Lexstia ekrandaki metni okur, Twistia dönüştürür, Snipstia kısaltmaları açar. Hepsi [Klavye Araçları](#klavye-araçları) bölümünde.

## Kurulum

**Başlamadan önce** varsayılan genel kısayolları kontrol et. **⌘ L** ekranı kilitler. **⌘ Q** kısa basıldığında `@` yazar, basılı tutulduğunda uygulamadan çıkar. **⌃ Space** klavye diliyle, **⌘ .** bazı editörlerle çakışabilir. Clipstia yüklendiğinde açık olan veya sonradan başlatılan Lightshot kapanır. Tuşları **N › Kısayollar** bölümünden değiştirebilirsin.

### Terminalden Kur

```bash
curl -fsSL https://raw.githubusercontent.com/ahmetakyapi/Nimbstia/main/install.sh | bash
```

[Kurulum betiği](install.sh) Hammerspoon eksikse Homebrew ile kurar. Başka bir yapılandırma varsa `~/.hammerspoon.backup-<tarih>` adıyla yedekler. Nimbstia’yı `~/.hammerspoon` içine kurar ve Dock’tan açabileceğin **Nimbstia.app** başlatıcısını oluşturur. Aynı komutu yeniden çalıştırırsan mevcut Nimbstia kurulumunu günceller.

1. **Sistem Ayarları › Gizlilik ve Güvenlik** altında Hammerspoon için **Erişilebilirlik** iznini aç.
2. Ekran görüntüsü, video ve metin tanıma için **Ekran Kaydı** iznini ver. Sesini kaydedeceksen **Mikrofon** iznini de aç. macOS isterse Hammerspoon’u yeniden başlat.
3. Hammerspoon tercihlerinde **Launch Hammerspoon at login** seçeneğini aç. Menü çubuğundaki **N** simgesine tıkla. Bir satır kopyalayıp **⌃ V** ile geçmişte göründüğünü kontrol et.

<details>
<summary>Claude Code, Codex veya Cursor ile Kur</summary>

Terminal komutu çalıştırabilen bir ajana şu metni gönder.

```text
Bu Mac’e https://github.com/ahmetakyapi/Nimbstia/blob/main/AGENTS.md adımlarını izleyerek Nimbstia kur.
Mevcut Hammerspoon yapılandırmamı yedeklemeden, kişisel ayarlarımı yazmadan ve Claude Code ayarlarını
değiştirmeden önce onayımı al. İzinleri nasıl açacağımı Türkçe anlat ve kurulumu doğrula.
```

[Kurulum kılavuzu](AGENTS.md) VPN istemcilerini, Claude durum satırını ve olası kısayol çakışmalarını denetler. `bin/setup.py apply` onayladığın ayarları yedek alarak `config.local.lua` içindeki işaretli alana yazar.

</details>

## Menü Çubuğu

**N** simgesinin üzerinde bekleyerek mikrofon durumunu, varsa VPN bağlantısını ve uyanık kalma süresinin bitiş saatini görebilirsin. Simgeye tıklayarak merkezi aç. Saat ve tarih İstanbul manzarasının üzerinde görünür. Güneş veya ay düğmesiyle temayı değiştirebilirsin.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/screens/tr/pulstia-dark.webp"><img src="assets/screens/tr/pulstia-light.webp" width="365" alt="VPN, Claude ve geliştirme sunucuları"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/screens/pulstia-art-dark.webp"><img src="assets/screens/pulstia-art-light.webp" width="365" alt="Kuzey Işıkları başlıklı kişisel görünüm"></picture>
</p>

- **Bağlantı** kartı VPN durumunu ve sunucunun TCP yanıtını ayrı gösterir. Denetim 30 saniyede bir, ağ değişiminde ve uyanışta çalışır. Kopma bildirimi için en az üç saniye arayla iki olumsuz kontrol gerekir. Grafik son 24 başarılı ölçümü gösterir.
- **Claude** kartında kullanım yüzdesini, sıfırlanma zamanını, verinin yaşını ve varsa açık oturumları görürsün. Tek sınır geniş bir kadranda, birden fazla sınır karşılaştırmalı çubuklarda görünür.
- **Geliştirme Sunucuları** üzerinden bir portu tarayıcıda açabilir veya sunucuyu onay vererek durdurabilirsin. Nimbstia durdurmadan önce süreç kimliğini, komutunu ve portunu tekrar denetler.
- **Arama**, merkezde yazmaya başladığın anda (ya da **/** ile) açılır. Araçları, anahtarları, kısayolları, sunucuları ve sistem ayrıntılarını bulur. Seçili olanı **Return** açar.
- **İşlemci**, **Bellek** ve **Pil** kartları uygulama ayrıntılarını açar. Pil görünümünde tüketim, döngü sayısı, sağlık ve şarj gücü de yer alır.

### Hızlı İşlemler

| | Kart | Kartı Tıklayınca |
|---|---|---|
| <img src="assets/ui/awake.png" width="36" alt=""> | **Uyanık Tut** | Uyku engelini açar veya kapatır. Saat simgesinden 30 dakika, 1 saat, 2 saat veya süresiz çalışma seçebilirsin. |
| <img src="assets/ui/lock.png" width="36" alt=""> | **Kilit Ekranı** | Mac’i hemen kilitler. |
| <img src="assets/ui/mic.png" width="36" alt=""> | **Mikrofon** | Varsayılan mikrofonu sessize alır veya açar. Sessizde simgenin üzeri çizilir. |
| <img src="assets/ui/saver.png" width="36" alt=""> | **Ekran Koruyucu** | Seçili sahneyi tam ekrana getirir. Ayar simgesinden galeriyi açabilirsin. |

<a id="saver"></a>

### Ekran Koruyucu

<p align="center">
  <a href="assets/saver/istanbul-5k.jpg"><img src="assets/saver/istanbul-preview.jpg" width="31%" alt="İstanbul"></a>
  <a href="assets/saver/moonsea-5k.jpg"><img src="assets/saver/moonsea-preview.jpg" width="31%" alt="Ay Işığı"></a>
  <a href="assets/saver/aurora-5k.jpg"><img src="assets/saver/aurora-preview.jpg" width="31%" alt="Kuzey Işıkları"></a>
</p>

Bir görsele tıklayarak **5120 × 2880** sürümünü açabilirsin. [On sahnenin](assets/saver/ARTWORK.md) 5K sürümleri önceden ölçeklendi. Galeri küçük önizlemeleri yükler. Tam ekran açıldığında Nimbstia, monitörlerin piksel boyutuna göre uygun dosyayı seçer ve aynı sahneyi ekranlar arasında paylaşır.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/screens/pulstia-saver-dark.webp"><img src="assets/screens/pulstia-saver-light.webp" width="355" alt="Ekran koruyucu galerisi ve boşta başlama seçenekleri"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/screens/pulstia-awake-dark.webp"><img src="assets/screens/pulstia-awake-light.webp" width="355" alt="Uyanık kalma süresi ve pil koruması"></picture>
</p>

Ok tuşlarıyla sahneler arasında gez. İstanbul ve dokuz sanat çalışmasına ek olarak **Gece Mavisi** veya **Masaüstü** seçebilirsin. Saati gizleyebilir, dokuz sahneden birini merkez başlığına taşıyabilir veya otomatik başlama süresini ayarlayabilirsin. Otomatik başlama varsayılan olarak kapalıdır. Panelden seçtiğin süre, sıfırlayana kadar `saverIdleMinutes` ayarının önüne geçer.

**Ekran koruyucu Mac’i kilitlemez.** Masaüstüne dönmek için fareyi belirgin şekilde hareket ettir, tıkla veya bir tuşa bas. Bilgisayarın başından ayrılırken **Kilit Ekranı** kartını kullan.

## Araçlarla Çalışma

### Pastia ve Clipstia

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/screens/tr/clipboard-dark.webp"><img src="assets/screens/tr/clipboard-light.webp" width="48%" alt="Pastia pano geçmişi"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/screens/tr/shot-dark.webp"><img src="assets/screens/tr/shot-light.webp" width="48%" alt="Clipstia işaretleme araçları"></picture>
</p>

**Pastia** metinleri, bağlantıları, renkleri ve görselleri türe veya güne göre gruplar. Kod önizlemesinde satır numaralarını görebilir, **Satır Kaydırma** ile uzun satırları pencereye sığdırabilirsin. İçeriği düzenle, sabitle veya paneli kapatmadan **⌘ C** ile kopyala. Pastia **Esc**’e basana kadar diğer uygulamaların yanında açık kalır; art arda yapıştırabilirsin. En son kullandığın uygulamaya yapıştırır, çalıştığın ekrana seninle gelir ve üst çubuğundan tutup taşınır. Başka yere tıklayınca kapansın istersen üstteki raptiyeyi kapat (**⌘ ⇧ P**). [Videolar](assets/screens/tr/clipboard-videos-dark.webp) bölümünde kayıtları izle, yeniden adlandır veya düzenle. Clipstia yalnızca kendi kaydettiği, sabitlenmemiş ve değişmemiş ekran görüntülerini 30 gün sonra Çöp Sepeti’ne taşır.

**Clipstia** açık menülerle birlikte ekranı dondurur. Alan, pencere, tam ekran, kare veya daire seç. Ok, yazı, numara veya bulanıklaştırma ekle. **⌃ C** kaydedip kopyalar, **⌘ S** yalnızca kaydeder.

1. **⌘ .** ile alan seç, **V** ile [video araçlarını](assets/screens/tr/shot-video-dark.webp) aç. Mikrofonu, imleci ve geri sayımı ayarla.
2. **Enter** ile başlat. Gerektiğinde duraklat. **⌘ .** ile bitir. Ham kayıt `~/Movies/Nimbstia` klasörüne gider. Varsayılan sınır 30 dakikadır.
3. [Düzenleyicide](assets/screens/tr/rec-dark.webp) kırp, yakınlaştırma ve tıklama efektleri ekle. MP4 olarak veya `ffmpeg` varsa GIF olarak dışa aktar. Kaydetme hatalarının günlüğü `clipdata/rec/last.log` dosyasındadır.

### Video İndir

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/screens/tr/clipboard-download-sheet-dark.webp"><img src="assets/screens/tr/clipboard-download-sheet-light.webp" width="70%" alt="Kalite seçenekleri ve kırpma çizgisiyle indirme sayfası"></picture>
</p>

Merkezdeki **İndir** kutusundan, Pastia’nın üstündeki düğmeden, kopyaladığın bağlantıda **⌘ D** ile veya tarayıcıda açık olan video için **⌃ ⌥ D** ile aç.

1. Bağlantıyı yapıştır ve **Return**’e bas. Kopyaladığın video bağlantıları öneri olarak çıkar.
2. **↑ ↓** ile kaliteyi seç, boyutları karşılaştır. QuickTime ve iPhone’un açabildiği dosyalar önceliklidir. Yalnızca sesi, altyazıyı veya tüm oynatma listesini de alabilirsin.
3. Yalnızca bir bölüm istiyorsan zaman çizgisinin uçlarını sürükle. Başlatmak için yeniden **Return**’e bas.

Aynı anda iki indirme çalışır. İlerlemeyi sayfada veya merkezdeki kutuda izle, biten dosyaları Videolar’da bul. Bir site değişirse Nimbstia `yt-dlp`’yi bir kez güncelleyip yeniden dener. Oturum isteyen bir videoyu tarayıcının kendi oturumuyla tekrar deneyebilirsin. İlk kullanımda gerekenleri kurmayı önerir: `brew install yt-dlp ffmpeg deno`. Yalnızca hakkın olan içeriği indir.

### Panestia ve Repostia

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/screens/tr/layouts-dark.webp"><img src="assets/screens/tr/layouts-light.webp" width="48%" alt="Panestia pencere düzenleri"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/screens/tr/projects-dark.webp"><img src="assets/screens/tr/projects-light.webp" width="48%" alt="Repostia depo ve değişiklik listesi"></picture>
</p>

**Panestia** birden fazla uygulamayı hazır düzene yerleştirir. **⌃ ⌥ ←** veya **⌃ ⌥ →** ile etkin pencereyi yana yasla. Tekrar basarak üçte bir ve üçte iki genişliklerini dene. **⌃ ⌥ Z** ile geri al.

**Repostia** `~/Projects` altındaki Git depolarını tarar. Dalı, yerel değişiklikleri ve son commit’leri incele. Proje yolunu yanındaki kopyalama düğmesiyle veya **⌘ C** ile kopyala. VS Code, Terminal, Claude Code, GitHub Desktop veya Finder’da aç. Üst şeritten günlük, haftalık ve aylık katkılara veya 90 günlük geçmişe ulaş.

### Klavye Araçları

Bunların merkezde kutusu yok. Her yerden kısayolla çalışırlar.

| Araç | Kısayol | Ne Yapar |
|---|---|---|
| **Lexstia** · metin oku | <kbd>Ctrl</kbd> <kbd>Shift</kbd> <kbd>O</kbd> | Görseldeki veya videodaki yazının çevresine kutu çiz. Türkçe veya İngilizce metin Mac’inde tanınır ve panoya kopyalanır. |
| **Twistia** · metin dönüştür | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>T</kbd> | Seçimin yerine yazar: JSON biçimlendir veya sıkıştır, JWT çöz, Base64, URL, zaman damgası ve tarih, harf dönüşümü, satır sırala veya tekilleştir, SQL `IN` listesi, UUID. |
| **Snipstia** · şablonlar | `;anahtar` · <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>S</kbd> | `;tarih`, `;daily` veya `;pr` yaz, metne dönüşsün. `snippets.lua` içinden düzenlenir. |
| **Hopstia** · uygulama tuşları | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>Cmd</kbd> + harf | V VS Code · C Chrome · A Claude · T Teams · X Terminal · O Outlook · W WhatsApp · G GitHub Desktop · F Finder. Tekrar basınca pencereleri arasında gezer. |
| **Jira** | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>J</kbd> | Seçimdeki veya panodaki iş anahtarını (`ABC-123`) açar. |

<a id="keys"></a>

## Tüm Kısayollar

**N › Kısayollar** bölümünde bir satıra tıkla ve yeni tuşlara bas. Aynı tuş başka bir Nimbstia işlemine atanmışsa değişiklikten önce uyarı görürsün. Merkezdeki tercihler yapılandırma dosyasından önceliklidir.

| Tuşlar | Eylem | Tuşlar | Eylem |
|---|---|---|---|
| <kbd>Ctrl</kbd> <kbd>V</kbd> | Pastia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>←</kbd> <kbd>→</kbd> | Sola / sağa yasla (tekrarla ⅓ · ⅔) |
| <kbd>Cmd</kbd> <kbd>.</kbd> | Clipstia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>↑</kbd> <kbd>↓</kbd> <kbd>↩</kbd> | Üst / alt / tam ekran |
| <kbd>Ctrl</kbd> <kbd>Space</kbd> | Panestia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>C</kbd> · <kbd>Z</kbd> | Ortala · yerleşimi geri al |
| <kbd>Ctrl</kbd> <kbd>Shift</kbd> <kbd>P</kbd> | Repostia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>Cmd</kbd> <kbd>←</kbd> <kbd>→</kbd> | Diğer ekrana taşı |
| <kbd>Ctrl</kbd> <kbd>Shift</kbd> <kbd>O</kbd> | Lexstia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>K</kbd> | Uyanık tut |
| <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>T</kbd> | Twistia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>M</kbd> | Mikrofonu kapat |
| <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>S</kbd> | Snipstia | <kbd>Cmd</kbd> <kbd>L</kbd> / <kbd>Ctrl</kbd> <kbd>Cmd</kbd> <kbd>L</kbd> | Ekranı kilitle |
| <kbd>Ctrl</kbd> <kbd>.</kbd> | Clipstia ikinci kısayol | <kbd>Cmd</kbd> <kbd>Q</kbd> | Dokununca @, basılı tutunca çıkış |

## Ayarlar

Kişisel ayarlar `~/.hammerspoon/config.local.lua` içinde kalır. Tüm alanlar isteğe bağlıdır. Yalnızca kullanacağın satırları [örnek yapılandırmadan](config.example.lua) al ve **Yeniden Yükle** düğmesini kullan.

<details>
<summary>Örnek Yapılandırma ve Kapalı Kapak Ayarları</summary>

```lua
return {
  jiraBase = "https://sirketin.atlassian.net/browse/",              -- Ctrl Opt J
  jiraProjects = { "ABC", "OPS" },                                    -- yalnız bu önekler
  devCheck = { name = "DEV", host = "10.0.0.10", port = 22,           -- bağlantı kartı
               vpn = { client = "forticlient", service = "Office" } },
  language = "en",                                                    -- arayüz dili (varsayılan "tr")
  screenshotDir = os.getenv("HOME") .. "/Documents/Screenshots",
  saverIdleMinutes = 10,                                              -- 10 dakika boşta kalınca ekran koruyucuyu başlat
  recordingDir = os.getenv("HOME") .. "/Movies/Nimbstia",            -- kayıtların aktarıldığı klasör
  downloadDir = os.getenv("HOME") .. "/Downloads",                   -- Pastia'nın indirdiği videoların klasörü
  diskGauge = "used",                                                 -- disk kutucuğu: boş yer yerine kullanılan
  hotkeys = { rec = "ctrl+shift+5", ["app.teams"] = false },          -- herhangi bir kısayolu değiştir ya da kapat
}
```

- `devCheck` için kurum içindeki bir sunucu ve VPN uygulamandaki profil adını kullan. Yalnız TCP denetimi istiyorsan `client = "none"` seç. [İstemci seçeneklerini incele](AGENTS.md).
- Metin şablonları [snippets.lua](snippets.lua), pencere düzenleri [layouts.lua](layouts.lua), uygulama tuşları [tools.lua](tools.lua) içindedir.
- **Uyanık Tut** yeniden yüklemeden sonra bitiş saatini korur. `awakeMaxHours` toplam süreyi sınırlar. `awakeRemindHours` varsayılan olarak 2, `awakeBatteryFloor` varsayılan olarak %20’dir.
- Kapak kapalıyken çalışmayı etkinleştirmek için isteğe bağlı [clamshell-setup.sh](scripts/clamshell-setup.sh) betiğini incele. Betik `pmset disablesleep 0|1` için bir sudoers kuralı ekler. `--uninstall` bu kuralı kaldırır. `batteryClamshell = true` pilde harici ekran bağlıyken de uyku engelini açar. [Uyku denetimi](scripts/sleep-guard.sh) Hammerspoon kapanırsa 15 saniyelik aralıklarla denetleyerek uykuyu geri açar.

</details>

**Claude kullanımı** için `python3 ~/.hammerspoon/bin/setup.py statusline` çalıştırabilirsin. Bu isteğe bağlı adım Claude Code ayarlarını `~/.claude/settings.json.nimbstia.bak` olarak yedekler ve mevcut durum satırı komutunu korur. Claude Code’a bir mesaj gönderdikten sonra kullanım verisi gelir.

**Güncellemeler** açılıştan 30 saniye sonra ve altı saatte bir denetlenir. Son başarılı denetimden 30 dakika geçmişse merkez açıldığında da kontrol edilir. **Güncelle** yalnızca `main` dalında ileri sarma yapar. İzlenen dosyalarda yerel değişiklik varsa durur. Çekim, kayıt veya düzenleme sırasında güncelleme ve yeniden yükleme bekler. Denetimi kapatmak için `updateCheck = false` kullan.

<a id="privacy"></a>

## Gizlilik

- Pano geçmişi Hammerspoon ayarlarında, görseller ve küçük resimler Git dışında tutulan `clipdata/` klasöründe saklanır. Parola yöneticilerinin gizli olarak işaretlediği içerikler geçmişe eklenmez.
- Claude kartı yerel oturum dosyalarını ve isteğe bağlı kullanım önbelleğini okur. Ayrıca 5 dakikada bir (`claudeUsageMinutes`, `0` kapatır) Claude Code’un anahtar zincirinde tuttuğu oturumla Claude’un kullanım servisine sorar; erişim anahtarı yalnızca o istek için okunur, yalnızca `api.anthropic.com`’a gönderilir, saklanmaz ve yenilenmez. VPN uygulamasında açtığın oturum kullanılır. Nimbstia’ya parola veya erişim anahtarı girmen gerekmez.
- Güncellemeler Git sunucusuna, Repostia uzak depolara ve GitHub’a, bağlantı denetimi seçtiğin sunucuya erişebilir.

## Tasarım ve Önizleme

Paneller [ortak stil dosyasını](theme.css), Geist ve Geist Mono yazı tiplerini kullanır. Pastia, Panestia ve Repostia’da **F6** araç çubuğuna, **Esc** aramaya geçer. **Tab** veya oklarla gezinip **Enter** ile seçebilirsin.

[İnceleme ve testler](REVIEW.tr.md) · [Görseller ve üretim istemleri](assets/saver/ARTWORK.md) · [Açık tema](assets/hero-tr-light.webp) · [Koyu tema](assets/hero-tr-dark.webp)

```sh
npm i -D playwright && npx playwright install chromium
node scripts/preview/check.js
node scripts/preview/shoot.js --readme
node scripts/preview/shoot.js --readme --lang tr
node scripts/preview/showcase.js        # merkezin çevrimdışı tek sayfası
node scripts/preview/tour.js            # yukarıdaki tur, iki dilde (ffmpeg gerekir)
```

## Kaldırma

Hammerspoon’dan çık. Saklamak istediğin ayarları ve pano verilerini yedekle. Nimbstia kurulumunu `~/.hammerspoon` yolundan taşı, varsa eski yedeğini geri koy ve Nimbstia.app’i kaldır. Claude durum satırını etkinleştirdiysen daha sonra yaptığın değişiklikleri koruyarak eski ayarlarını geri yükle.

## Lisans

[MIT](LICENSE) © Ahmet Akyapı
