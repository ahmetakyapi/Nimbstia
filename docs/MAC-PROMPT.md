# Mac'te çalıştırılacak prompt

Mac'te Terminal'i aç, `cd ~/.hammerspoon && claude` yaz ve aşağıdaki kutunun tamamını yapıştır.

```text
Nimbstia'yı bu Mac'te benimle birlikte dene, sonra bulduğun eksikleri düzelt. Türkçe ve kısa konuş.

ÖNCE
- CLAUDE.md, docs/ROADMAP.md ve docs/PROGRESS.md dosyalarını oku. docs/ROADMAP.md yoksa bu klasör eski sürümdedir:
  `git fetch origin main` çalıştır ve dosyayı `git show origin/main:docs/ROADMAP.md` ile oku. Klasörü kendin güncelleme,
  çünkü ilk deneme merkezdeki Güncelle düğmesidir. Zaten güncelse 1. adımı "denenemedi" say.
- `uname -s` Darwin değilse dur. `git status` ile dala ve yerel değişikliğe bak; kaydedilmemiş değişikliğim varsa dokunma, bana sor.
- Bugünkü commit'i not et. config.local.lua, clipdata ve Hammerspoon ayarlarını (`defaults export
  org.hammerspoon.Hammerspoon`) ~/nimbstia-yedek-<tarih> klasörüne kopyala. Bu yedek depoya girmez.
- `hs -c 'return #LOAD_ERRORS == 0 and "ok" or hs.inspect(LOAD_ERRORS)'` sonucuna bak.

1. DENE
- docs/ROADMAP.md 1. bölümü sırayla uygula. Komutla bakabildiğini kendin yap (günlükler, dosyalar, `pmset -g`,
  clipdata/rec/last.log, ffprobe, işlemci kullanımı). Elle yapılacak adımda bana tek tek söyle: neye basacağım, ne görmem gerekiyor.
  Yanıtımı bekle.
- Uyutma, ekran çıkarma, VPN kesme ve izin kapatma adımlarından önce haber ver. Donanım ya da uygulama yoksa adımı
  "denenemedi" yaz ve geç; "çalışıyor" deme.
- Var olan pano geçmişimi, videolarımı ve ekran görüntülerimi silme. Yalnız denemede oluşan dosyaları kullan ve sil.
- Parola, anahtar, sunucu adı ya da kişisel içerik isteme; bunları depoya, commit'e ya da PR'a yazma.
- Her sonucu not et: geçti / kaldı / denenemedi, ne görüldü, kanıt. Deneme bitmeden kod değiştirme. Yalnız veri kaybı ya da
  Mac'i kullanılmaz bırakan bir hata çıkarsa dur, bana söyle.

2. SİL
- Bütün adımlar denenince sonuçları, ROADMAP 2. bölümdeki küçük eksikleri ve güncel puanları bana kısa bir tabloyla göster
  ve bu tabloyu sonraki adım için aklında tut. Depo herkese açık: tabloyu PR açıklamasına yazarken kişisel bilgi koyma.
- Merkez yalnız main'i güncellediği için düzeltmeleri ayrı bir klasörde yap: güncel origin/main'den `git worktree` ile yeni dal aç.
- O dalda docs/ROADMAP.md, docs/MAC-PROMPT.md ve docs/PROGRESS.md dosyalarını sil, bunlara verilen bağlantı kalmadığına bak,
  commit et. Başka dosya silme.

3. EKSİKLERİ BUL VE DÜZELT
- Kalan adımların kök nedenini bul. Sıra: veri kaybı > takılma > yanlış bilgi > yavaşlık > anlaşılmayan ekran > cila.
- Önce hatayı gösteren testi yaz, sonra düzelt. Ortak davranışı theme.css, motion.js, panel.lua ya da keep.lua'da çöz.
- Sonra ROADMAP'teki küçük eksikleri düzelt. Denemede ya da kodda gördüğün başka gerçek kusurları da ekle; yeni özellik ekleme.
- Yeni metin Türkçe ve İngilizce olsun. Var olan kısayollar, kullanıcı verisi ve config.local.lua korunur. Yeni ağ isteği ya da
  izin eklemeden önce sor.
- Görünümü değişen paneli shoot.js ile çek, bak; README'deki görüntüsünü yenile.
- Düzelttiğin her adımı bu Mac'te yeniden dene. Bunun için ~/.hammerspoon'u geçici olarak o commit'e alman gerekirse önce söyle,
  bitince main'e döndür.

4. TESLİM
- `scripts/check.sh` geçsin, tek PR aç. GitHub'daki kontrol geçince ve düzeltmeler bu Mac'te denenmişse main'e al.
  Denenemeyen bir kayıt, güncelleme, veri taşıma ya da VPN değişikliği varsa almadan önce bana sor.
- Merkezden Güncelle ile yeni sürümü al ve yükleme hatası olmadığına bak. Kendi açtığın worktree'yi kaldır.
- Kısa rapor ver: ne geçti, ne düzeldi, ne denenemedi. Yedek klasörünün yerini söyle, silmeyi bana bırak.
```
