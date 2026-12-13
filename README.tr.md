<p align="center">
  <img src="assets/logo.svg" width="112" height="112" alt="Nimbstia logosu">
</p>

<h1 align="center">Nimbstia</h1>

<p align="center">
  <b>macOS için sakin, klavye öncelikli bir çalışma tezgâhı.</b><br>
  Pano geçmişi, Lightshot tarzı ekran görüntüsü ve ekran kaydı, pencere düzenleri, proje açıcı ve bir durum panosu —<br>
  tek bir Hammerspoon yapılandırması, Apple Silicon'da yerel, varsayılan olarak gizli.
</p>

<p align="center">
  <a href="README.md">English</a>
</p>

<p align="center">
  <img src="assets/hero-dark.png" width="960" alt="Nimbstia: durum panosu ve paneller">
</p>

<p align="center">
  <a href="#kurulum">Kurulum</a> ·
  <a href="#araçlar">Araçlar</a> ·
  <a href="#tüm-kısayollar">Kısayollar</a> ·
  <a href="#ayarlar">Ayarlar</a> ·
  <a href="#gizlilik">Gizlilik</a>
</p>

---

**Neden.** macOS'ta bazı gündelik işler gereğinden fazla tıklama istiyor: bir saat önce kopyaladığın şeyi bulmak, iki pencereyi yan yana koymak, üstüne not düşülmüş bir ekran görüntüsü almak, doğru repoyu açmak. Nimbstia bunların her birini tek bir kısayola ve yolunu kesmeyen bir panele indiriyor.

- **Yerel ve hafif** — [Hammerspoon](https://www.hammerspoon.org) içinde çalışan Lua ve küçük HTML panelleri. Araç panelleri ihtiyaç anında yüklenir. Ekran koruyucunun tam boy görselleri yerel diskte tutulur.
- **Varsayılan olarak gizli** — her şey Mac'inde kalır. Parola yöneticisinden kopyalananlar hiç kaydedilmez.
- **Açık ve koyu tema** — Bir tema seçebilir veya macOS görünümünü izleyebilirsin. Her aracın kendine özgü bir simgesi var. Klavye odağını, seçili satırları ve ana işlemleri tüm panellerde turkuaz vurgu gösterir.

## Nimbstia — merkez

Menü çubuğundaki N simgesine tıklayarak VPN durumuna, geliştirme sunucularına, Claude kullanımına ve hızlı işlemlere ulaşabilirsin. [17 saniyelik turu izle](assets/screens/pulstia-demo.mp4).

<p align="center">
  <img src="assets/screens/pulstia-solo-dark.png" width="360" alt="Kişisel görünüm">
  <img src="assets/screens/pulstia-saver-dark.png" width="360" alt="Ekran koruyucu ayarları">
</p>

- **Bağlantı** — sunucun her 30 saniyede ve ağ değiştiğinde denetlenir. Grafik son 24 başarılı ölçümü gösterir. Bir kopma uyarısı için en az üç saniye arayla iki olumsuz kontrol gerekir. Sunucu yanıt vermediğinde VPN durumu ayrıca gösterilir. Yalnızca sunucu erişimini denetlemek için VPN istemcisini `none` seçebilirsin.
- **Claude kullanımı** — tek limitli geniş kartta dairesel gösterge, diğer düzenlerde kullanım çubukları, sıfırlanma zamanı ve açık oturumlar (oturumu claude.ai'de açar); Claude Code'un yerelde tuttuğu dosyalardan okunur.
- **Geliştirme sunucuları** — tanınan yerel sunucuları portu ve klasörüyle listeler. Tarayıcıda açabilir veya onaylayarak durdurabilirsin. Nimbstia, işlem kimliği, komut ve portu tekrar doğrular.
- **Hızlı İşlemler** — Kartın herhangi bir yerine tıklayarak mikrofonu <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>M</kbd> veya Her Zaman Uyanık özelliğini <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>K</kbd> açıp kapatabilirsin. Takvim simgesi toplantı uyarılarını yönetir.
- **Her Zaman Uyanık** — [Saat simgesinden](assets/screens/pulstia-awake-light.png) 30 dakika, 1 saat, 2 saat veya süre sınırı olmadan çalışmayı seçebilirsin. Yapılandırılmış `awakeMaxHours` üst sınırı ve pil koruması geçerli kalır. Yeniden yüklemek süreyi sıfırlamaz.
- **Ekran Koruyucu** — Kart tek tıkla başlatır. [Galeride](assets/screens/pulstia-saver-light.png) İstanbul, dokuz doğa ve sanat sahnesi, Gece Mavisi ve Masaüstü arasından seçim yapabilirsin. Ok tuşlarıyla gezin, **Saati Gizle** ile tarih ve saati kaldır. Yeni dokuz eserde **Ana Panelde Göster** seçeneği [başlığa](assets/screens/pulstia-art-dark.png) aynı görseli taşır. Kapalıyken Boğaz panoraması günün saatine göre değişir. Otomatik başlama varsayılan olarak kapalıdır. Paneldeki seçim yapılandırma değerinin önüne geçer. Varsayılana Dön ile yapılandırmaya dönülür. Çıkmak için bir tuşa bas veya tıkla. Ekran koruyucu ekranı kilitlemez. Kilitlemek için Kilit Ekranı kartını kullan.
- **Sistem** — işlemci ve bellek (dokununca onları kullanan uygulamalar), pil ve boş disk bir bakışta.
- **Pil** — pil kutucuğuna dokun: şu an en çok enerjiyi hangi uygulamalar çekiyor, Mac ne zamandır açık ve son uyanmadan beri ne kadar geçti, fişten çektiğinden beri pilde geçen süre, şarj döngüsü, pil sağlığı ve adaptörün gücü.
- **Kısayollar** — bütün kısayollar araçlar, pencereler, uygulamalar ve sistem diye gruplu, aranabilir tek listede. Satıra tıkla, yeni tuşlara bas, atanır; başka bir Nimbstia kısayoluyla çakışma varsa değişmeden önce gösterilir, her satır varsayılanına döner. Değişiklik anında geçerli olur, yeniden yükleme gerekmez.
- **Dil** — arayüz varsayılan olarak Türkçe; `config.local.lua` içinde `language = "en"` ile tamamen İngilizce.

## Araçlar

### Pastia · pano geçmişi — <kbd>Ctrl</kbd> <kbd>V</kbd>

<img src="assets/screens/clipboard-dark.png" width="880" alt="Pastia pano geçmişi">

Metin, bağlantı, renk, kopyalanan görseller ve ekran görüntüleri klasörü — türe göre gruplu (önce metin, sonra ekran görüntüsü, bağlantı ve görsel; tek tıkla günlere göre gruplamaya geçilir), her grupta en yeni üstte. Kod, sözdizimi renkleriyle gösterilir. Tür ve zamana göre filtrele, ara, sabitle, yerinde düzenle; paneli kapatmadan kopyala (<kbd>Cmd</kbd> <kbd>C</kbd>) ya da yapıştır (<kbd>↩</kbd>). Clipstia, bu sürümden itibaren kaydettiği ekran görüntülerini 30 gün sonra Çöp Sepeti’ne taşır. Sabitlenenler, değiştirilenler ve kaynağı doğrulanamayan eski dosyalar korunur. **Videolar** bütün ekran kayıtlarını günlere göre kapak görselli bir ızgarada listeler: yerinde oynat, üzerinde gezinerek önizle, yeniden adlandır, kopyala, düzenle ya da Çöp Sepeti'ne taşı (geri alınabilir).

### Clipstia · ekran görüntüsü ve ekran kaydı — <kbd>Cmd</kbd> <kbd>.</kbd>

<img src="assets/screens/screenshot-dark.png" width="720" alt="Clipstia ekran görüntüsü düzenleyicisi">

Ekranı dondurur — açık bir menü varken bile — sonra alanı sürükleyip işaretlersin: kalem, çizgi, ok, kutu, elips, işaretleyici, metin, bulanıklaştırma, numaralı adımlar. <kbd>Ctrl</kbd> <kbd>C</kbd> kaydeder **ve** kopyalar, <kbd>Cmd</kbd> <kbd>S</kbd> yalnız kaydeder.

**Çekim biçimleri.** Alan, Tam Ekran, Pencere, Kare ve Daire (yuvarlak kesim), fotoğrafta da videoda da; **Doğrudan Al** alanı bırakır bırakmaz çeker.

**Fotoğraf yerine video.** Aynı katmanı videoya çevir, bir biçim seç, mikrofonu ve imleci belirle; isteğe bağlı 3-2-1 geri sayımla kayıt başlar. İnce bir çerçeve alanı gösterir (videoya girmez), menü çubuğunda kırmızı nokta ve geçen süre durur. Alanın yanında küçük bir kontrol durur (videoya girmez): süre, **Duraklat**, **Bitir ve Kaydet**, **Vazgeç**; duraklatınca **Devam Et**, **Kaydet** ve **Sil** çıkar, parçalar tek videoda birleşir. <kbd>Cmd</kbd> <kbd>.</kbd> bitirip kaydeder. Kaydetme bir gün başarısız olursa kart, kopyalayabileceğin bir günlük gösterir (`clipdata/rec/last.log`). Ham kayıt hemen `~/Movies/Nimbstia` klasörüne kaydedilir, bir kart nereye kaydedildiğini gösterir: Düzenle, Kopyala, Finder'da Göster, Videolar'da Aç. Ardından düzenleyici açılır: kırp, tıklamalarını izleyen yakınlaştırmalar, tıklama halkaları ve yumuşak imleç ekle, zemin ve boşluk ver, MP4 (`ffmpeg` varsa GIF) olarak `~/Movies/Nimbstia` klasörüne aktar. Kayıt `recordMaxMinutes` (30) dakikada kendiliğinden biter.

### Panestia · pencere düzenleri — <kbd>Ctrl</kbd> <kbd>Space</kbd>

<img src="assets/screens/layouts-dark.png" width="880" alt="Panestia pencere düzenleri">

Tek tuşla çok uygulamalı düzenler, "son iki pencere yan yana", ayarlanabilir oran ve geri alma. Odaktaki pencereyi <kbd>Ctrl</kbd> <kbd>Opt</kbd> + oklarla yasla — tekrar basınca ⅓ → ⅔.

### Repostia · projeler — <kbd>Ctrl</kbd> <kbd>Shift</kbd> <kbd>P</kbd>

<img src="assets/screens/projects-dark.png" width="880" alt="Repostia proje açıcı">

`~/Projects` altındaki her repo: dal, değişiklikler, ileride/geride ve son commit'ler. VS Code, Terminal, Claude Code, GitHub Desktop ya da Finder'da açar. Üstteki şerit bugün, bu hafta ya da bu ay attığın commit'leri, açtığın PR'ları ve eklenen / silinen satırları gün gün çubuklarla gösterir; başlığa tıklayınca son 90 günün commit geçmişi repo ve arama filtreleriyle açılır.

### Küçük yardımcılar

| Araç | Kısayol | Ne yapar |
|---|---|---|
| **Lexstia** · ekrandan metin | <kbd>Ctrl</kbd> <kbd>Shift</kbd> <kbd>O</kbd> | Bir alan seç; içindeki yazı (Türkçe + İngilizce) panoya gelir. |
| **Twistia** · metin dönüştür | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>T</kbd> | JSON biçimlendir/sıkıştır, JWT çöz, Base64, URL, zaman damgası ↔ tarih, harf dönüşümü, satır sırala/tekilleştir, SQL `IN` listesi, UUID — seçimin yerine yazar. |
| **Snipstia** · şablonlar | `;anahtar` · <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>S</kbd> | `;tarih`, `;daily`, `;pr` yaz, metne dönüşsün. `snippets.lua` içinden düzenlenir. |
| **Hopstia** · uygulama tuşları | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>Cmd</kbd> + harf | V VS Code · C Chrome · A Claude · T Teams · X Terminal · O Outlook · W WhatsApp · G GitHub Desktop · F Finder. Tekrar basınca pencereleri arasında gezer. |
| **Jira** | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>J</kbd> | Seçimdeki ya da panodaki iş anahtarını (`ABC-123`) açar. |

<div align="center">
<details>
<summary><b>Açık tema</b>: her panel açık temada da gelir, güneş/ay butonuyla tek tıkla geçilir</summary>
<br>
<img src="assets/hero-light.png" width="880" alt="Nimbstia, light theme"><br><br>
<img src="assets/screens/popover-light.png" width="420" alt="Hub, light theme"><br><br>
<img src="assets/screens/clipboard-light.png" width="880" alt="Pastia, light theme"><br><br>
<img src="assets/screens/screenshot-light.png" width="720" alt="Clipstia, light theme"><br><br>
<img src="assets/screens/layouts-light.png" width="880" alt="Panestia, light theme"><br><br>
<img src="assets/screens/projects-light.png" width="880" alt="Repostia, light theme"><br><br>
</details>
</div>

## Tüm kısayollar

| Tuşlar | Eylem | Tuşlar | Eylem |
|---|---|---|---|
| <kbd>Ctrl</kbd> <kbd>V</kbd> | Pastia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>←</kbd> <kbd>→</kbd> | Sola / sağa yasla (tekrar: ⅓ · ⅔) |
| <kbd>Cmd</kbd> <kbd>.</kbd> | Clipstia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>↑</kbd> <kbd>↓</kbd> <kbd>↩</kbd> | Üst / alt / tam ekran |
| <kbd>Ctrl</kbd> <kbd>Space</kbd> | Panestia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>C</kbd> · <kbd>Z</kbd> | Ortala · yerleşimi geri al |
| <kbd>Ctrl</kbd> <kbd>Shift</kbd> <kbd>P</kbd> | Repostia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>Cmd</kbd> <kbd>←</kbd> <kbd>→</kbd> | Diğer ekrana taşı |
| <kbd>Ctrl</kbd> <kbd>Shift</kbd> <kbd>O</kbd> | Lexstia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>K</kbd> | Uyanık tut |
| <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>T</kbd> | Twistia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>M</kbd> | Mikrofonu kapat |
| <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>S</kbd> | Snipstia | <kbd>Cmd</kbd> <kbd>L</kbd> / <kbd>Ctrl</kbd> <kbd>Cmd</kbd> <kbd>L</kbd> | Ekranı kilitle |

## Kurulum

### Yapay zekâ ajanıyla (en kolayı)

Aşağıdaki metni Claude Code, Codex, Cursor ya da terminal komutu çalıştırabilen herhangi bir kodlama ajanına yapıştır:

```text
Install Nimbstia on this Mac by following https://github.com/ahmetakyapi/Nimbstia/blob/main/AGENTS.md
step by step. Ask me before backing up my current Hammerspoon config and before filling in any
personal settings, then walk me through the macOS permissions and verify that everything loaded.
Talk to me in Turkish.
```

[`AGENTS.md`](AGENTS.md) ajanlar için yazılmış bir kurulum kılavuzudur. Ajan önce `bin/setup.py detect` çalıştırır ve bu Mac'te ne olduğunu görür: VPN servisleri ve istemcileri (FortiClient, Cisco, GlobalProtect, WireGuard, Tailscale, Tunnelblick, OpenVPN, NordVPN), Claude Code ve durum satırı, aynı kısayolları kullanan başka uygulamalar. Sonra bunlarla seni kısaca sorguya çeker: hangi dil, hangi VPN ve geliştirme sunucusuna nasıl ulaşılıyor, Claude limitlerin görünsün mü, hangi kısayollar değişsin. "FortiClient" dersen merkezdeki bağlan düğmesi FortiClient'a bağlanır; bir tuş birleşimi söylersen atanır. `bin/setup.py apply` cevapları `config.local.lua` içinde işaretli bir bloğa yazar (yedekle) ve hiçbir zaman parola, belirteç ya da VPN kimlik bilgisi istemez, saklamaz. Ardından senin açacağın izinler, doğrulama adımı ve sık görülen sorunların çözümü gelir.

### Tek komutla

```bash
curl -fsSL https://raw.githubusercontent.com/ahmetakyapi/Nimbstia/main/install.sh | bash
```

Betik, Hammerspoon yoksa Homebrew ile kurar, mevcut `~/.hammerspoon` klasörünü `~/.hammerspoon.backup-<tarih>` olarak yedekler, Nimbstia'yı oraya klonlar ve başlatır. Önce kendin bakmak istersen:

```bash
git clone https://github.com/ahmetakyapi/Nimbstia.git ~/.hammerspoon
cp ~/.hammerspoon/config.example.lua ~/.hammerspoon/config.local.lua
open -a Hammerspoon
```

**Güncelleme.** Nimbstia açılıştan 30 saniye sonra ve altı saatte bir `main` dalını kontrol eder. Merkez açıldığında da son başarılı denetim en az 30 dakika önceyse kontrol edilir. Clipstia çekimi, kayıt veya düzenleme sürerken merkezden güncelleme ve yeniden yükleme bekler. Varsa merkezde "Yeni Sürüm Hazır" afişi çıkar; **Güncelle** düğmesi değişiklikleri çeker (yalnız fast-forward) ve yeniden yükler. Hiçbir şeyin üzerine yazmaz: izlenen dosyalarda yerel değişiklik varsa durur ve nedenini söyler, `config.local.lua` dosyana dokunmaz. Kapatmak için `updateCheck = false`.

Kurulum Applications klasörüne **Nimbstia.app** de ekler; Dock'ta tutarsan tek tıkla merkezi açar (`scripts/build-app.sh` yeniden üretir).

Ardından **Sistem Ayarları › Gizlilik ve Güvenlik** altında Hammerspoon'a izin ver: **Erişilebilirlik** (kısayollar, pencereler, şablonlar), **Ekran Kaydı** (ekran görüntüsü, kayıt, metin tanıma) ve yalnız sesini kaydedeceksen **Mikrofon**. Nimbstia Mac açılınca kendiliğinden başlar.

## Ayarlar

Kişisel değerler `config.local.lua` dosyasında durur (git'e girmez). Hepsi isteğe bağlıdır; değeri olmayan özellik kendini gizler.

```lua
return {
  jiraBase = "https://sirketin.atlassian.net/browse/",              -- Ctrl Opt J
  jiraProjects = { "ABC", "OPS" },                                    -- yalnız bu önekler
  devCheck = { name = "DEV", host = "10.0.0.10", port = 22,           -- bağlantı kartı
               vpn = { client = "forticlient" } },                    -- ya da "Ofis VPN", wireguard, tailscale…
  language = "en",                                                    -- arayüz dili (varsayılan "tr")
  screenshotDir = os.getenv("HOME") .. "/Documents/Screenshots",
  batteryClamshell = true,                                            -- pilde kapalı kapak + harici ekran
  saverIdleMinutes = 10,                                              -- 10 dakika boşta kalınca ekran koruyucuyu başlat
  recordingDir = os.getenv("HOME") .. "/Movies/Nimbstia",            -- kayıtların aktarıldığı klasör
  diskGauge = "used",                                                 -- disk kutucuğu: boş yer yerine kullanılan
  hotkeys = { rec = "ctrl+shift+5", ["app.teams"] = false },          -- herhangi bir kısayolu değiştir ya da kapat
}
```

- **Şablonlar:** `snippets.lua`, düz bir `{ key, label, text }` listesi; `text` bir fonksiyon da olabilir (tarihler için).
- **Düzenler ve uygulama tuşları:** `layouts.lua` ve `tools.lua` dosyalarının başındaki tablolar.
- **Kapalı kapak:** bir kez `scripts/clamshell-setup.sh` çalıştır: yalnız `pmset disablesleep 0|1` komutuna izin veren bir sudoers kuralı kurar (`--uninstall` kaldırır). Sonra **Her Zaman Uyanık** (<kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>K</kbd>) Mac'i kapak kapalıyken de çalışır tutar; ekran olsun olmasın, şarjda da pilde de. Remote Control, VPN ve uzun işler kesilmez. Uyanık kaldığı sürece her `awakeRemindHours` (2) saatte bir, pilde kapak kapalı ve ekran yokken 30 dakikada bir bildirimle hâlâ gerekip gerekmediğini sorar, pil %20'ye inince (`awakeBatteryFloor`, 5 puan önce uyarıyla) bırakır. İsteğe bağlı `awakeMaxHours` ile belirli süre sonra kendiliğinden kapanır (10 dk önce uyarır). `batteryClamshell = true` ile harici ekran bağlıyken de uyku kapanır (macOS kapalı kapak + ekrana yalnız şarjda izin verir). İkisi de geçerli değilse uyku hemen, Hammerspoon kapanır ya da çökerse 15 saniye içinde geri açılır (`scripts/sleep-guard.sh`); Mac çantada yine uyur. USB-C → DisplayPort adaptörü takılınca Nimbstia ekran hattını uyandırır, görüntü kapağı açmadan gelir.
- **Tema:** her panelin ve merkezin başlığındaki güneş/ay butonu.
- **Kısayollar:** merkezdeki **Kısayollar** görünümünden ya da yukarıdaki `hotkeys` ile değiştir (kimlikler [`AGENTS.md`](AGENTS.md) içinde). Merkezde atanan tuş dosyadakinin önüne geçer. <kbd>Ctrl</kbd> <kbd>V</kbd> Vim'in blok seçim tuşunun, <kbd>Ctrl</kbd> <kbd>Space</kbd> macOS'un "önceki giriş kaynağı" kısayolunun yerini alır; kurulum görüşmesi ikisini de denetler.
- **Claude limitleri:** `bin/setup.py statusline`, Claude Code'a plan limitlerini merkez için yerelde saklayan küçük bir durum satırı ekler (var olan durum satırın arkasına zincirlenip çalışmaya devam eder).

## Gizlilik

- Pano geçmişi Hammerspoon ayarlarında, kopyalanan görseller ve küçük resimler `clipdata/` klasöründe yerel olarak durur (git'e girmez).
- Parola yöneticilerinin işaretlediği kopyalar (`org.nspasteboard.ConcealedType`, 1Password, Bitwarden, KeePassXC…) hiç kaydedilmez; panoyu kısa süre ödünç alan araçlar da sırları yeniden yayınlamadan geri yükler.
- Claude kullanımı ve oturumlar, Claude Code'un Mac'inde tuttuğu dosyalardan okunur (`~/.claude.json`, `~/.claude/sessions` ve isteğe bağlı durum satırı köprüsünün yazdığı `~/.claude/cache/rate-limits.json`). Kullanım kartı yerel verilerle çalışır.
- Güncelleme denetimleri Git sunucusuna bağlanır. Repostia uzak depo işlemleri ve GitHub verileri için ağı kullanabilir. Bağlantı kartı yapılandırdığın sunucuyu TCP ile denetler. Toplantı uyarıları yalnızca etkinleştirildiğinde yerel takvimi okur.

## Tasarım ve önizleme

Panellerde renk, yazı ve hareket ayarlarını [ortak stil dosyası](theme.css) belirler. Arayüzde Geist, kod ve adreslerde Geist Mono kullanılır. İki yazı tipi ve altı SVG simgesi uygulamayla birlikte gelir. Lexstia’nın macOS bildirimi sistem yazı tipini ve aynı simgenin PNG sürümünü kullanır.

Pastia, Panestia ve Repostia’da arama alanındayken **F6** ile araç çubuğuna geçebilirsin. **Tab** veya sağ ve sol ok tuşlarıyla düğmeler arasında gezin. **Enter** seçili işlemi çalıştırır, **Esc** aramaya geri döner.

[İnceleme, testler ve doğrulama kapsamı](REVIEW.tr.md)

Arayüz üzerinde Mac olmadan çalışmak için panelleri demo veriyle tarayıcıda açabilirsin:

```bash
npm i -D playwright && npx playwright install chromium   # bir kez
node scripts/preview/check.js                            # arayüz etkileşimleri
node scripts/preview/shoot.js out clipboard pulstia      # out/<panel>-light.png ve -dark.png
node scripts/preview/shoot.js --readme                   # README görsellerini yeniden üret
```

## Kaldırma

Hammerspoon'dan çık, `~/.hammerspoon` klasörünü sil (ya da yedeğini geri koy) ve istersen Hammerspoon'u da kaldır.

## Lisans

[MIT](LICENSE) © Ahmet Akyapı
