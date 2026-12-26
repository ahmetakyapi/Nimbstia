# Nimbstia puan kartı

Kural: 10 = kanıtı var, bilinen önemli kusur yok, iki bağımsız hakem önemli bir şey bulamıyor. Yalnız önizlemede görülen
işlevsel alan en çok 8 alır; gerçek Mac'te denenince yükselir. "Mac" sütunu alanın gerçek bir Mac'te denenip denenmediğini söyler.

## Şimdi (7. tur sonunda)

Gerçek Mac: macOS 26.6, Apple silikon, tek Retina ekran. Tur içindeki hakem puanı, düzeltmeden önceki puandır.

| Alan | Puan | Kanıt | 10 için eksik | Mac |
|---|---|---|---|---|
| Merkez | 9 | Gerçek ekranda bakıldı; açılış 91 ms, veri 383 ms yerine 8 ms; hakem 8,5 | Düşük çözünürlüklü ekranda görünüm | Evet |
| Pastia | 9 | Merkezden açılınca da doğru uygulamaya yapıştırıyor; silme ve geri alma, bağlanan diskin yoklanması (3 ms) gerçek Mac'te denendi; hakem 8 | Asılan gerçek ağ diski | Evet |
| Video İndir | 9 | 480p video ve yalnız ses indi, ffprobe ile açıldı; bütün kaliteler kaydırmadan sığıyor; hakem 8 | Oturum isteyen site, uzun video | Evet |
| Clipstia yakalama | 9 | Bölge, çizim, bulanıklık ve kopya 104 ms, Retina çözünürlükte; hakem 8,5 | Çoklu ekran, izin kapalıyken deneme | Evet |
| Clipstia kayıt ve düzenleyici | 8 | Duraklat, sürdür, birleştir, dışa aktar ve 3,5 dakikalık kayıt denendi; durdurma 0,02 s, tıklama hizası kare kare ölçüldü; hakem 8,5 | Mikrofonlu uzun kayıt, uyku, ekran değişimi | Kısmen |
| Panestia | 9 | Sol yarım ve geri alma pencereyi aynen döndürdü; donan sayfa kendini yeniledi; hakem 9 | Çoklu ekran | Kısmen |
| Repostia | 9 | Gerçek repolarda klavyeyle açma, gezme, arama, kapama; odak geri dönüyor; hakem 8,5 | Çekme ve worktree silme | Kısmen |
| Lexstia, Twistia, Snipstia, Hopstia | 8 | Metin okuma gerçek görüntüde doğru; kısaltma yapıştı ve pano geri geldi; donan uygulama testli | Twistia ve Hopstia gerçek uygulamada | Kısmen |
| VPN | 8 | tests/connection.lua; bağlı durumu ekranda doğru | İki bağlantılı FortiClient, yavaş VPN | Bağlı durumu evet |
| Claude kartı | 9 | İki sınır gerçek hesapta doğru; tek sınır, gece yarısı ve bayat veri testli | Süresi geçmiş oturum | Evet |
| Uyanık Tut ve pil | 8 | tests/power.lua, tests/test_guard.py: oturum kapanınca uyku geri açılıyor | Kapak, pil, gerçek oturum kapatma | Kısmen |
| Ekran koruyucu | 9 | Gerçek ekranı tam kapladı, kapanınca masaüstü ve uyanık tutma aynen kaldı | Çoklu ekran ve kilit | Kısmen |
| Arama ve klavye | 9 | Panel açılınca odak aramada; Esc sırayla temizleyip kapatıyor; check.js | Bütün panellerde Tab turu | Kısmen |
| Paneller arası tutarlılık | 8 | Ortak dosyalar; hakem 7 | Kısayol yazımı (Ctrl / ⌃), kayıt adlarının dili | – |
| Açık ve koyu tema | 9 | İki kör turda iki tema 9 | İkinci ekranda bakış | Koyu evet |
| Hareket | 8 | Panellerde ortanca kare 17 ms; açılışın ilk anında birkaç kare 40–70 ms | Açılıştaki kare kaybı | Evet |
| TR/EN | 9 | Hakemler 9 ve 8,5; çevrilmemiş metin yok | Dosya adlarının dili | – |
| Açılış hızı ve boşta tüketim | 9 | Boşta işlemci %0–0,3; bellek 106 MB (top); yeniden yükleme sonrası ilk veri 190 ms | Bir günlük kullanım | Evet |
| Hata ve kurtarma | 8 | Ölü panel sayfası gerçek Mac'te kendini yeniledi | Dolu disk, kapalı izin | Kısmen |
| Kurulum ve ilk açılış | 7 | tests/test_setup.py | Temiz Mac | Hayır |
| Güncelleme | 8 | tests/test_update.py: yerel commit hiçbir durumda düşmüyor, bozuk güncellemeden dönüş | Gerçek güncelleme | Kısmen |
| Gizlilik | 8 | Bulanıklık gerçek dosyada doğrulandı; gizli pano testleri | Gerçek parola yöneticisi | Kısmen |
| README ve belgeler | 9 | Merkez, indirme ve tur filmi yeni; scripts/check.sh | Kalan Mac sonuçları | – |

## Turlar

1. Veri kaybı: indirme, pano silme, taslak, bulanıklık, geri alma.
2. Denetlenmeyen silinmiyor ve kesinmiş gibi söylenmiyor: güncelleme, worktree, VPN, çevrimdışı kontrol.
3. Kayıt (geç duruş, uyku, dolu disk) ve Repostia'da tam klavye. Birinci kör tur ve kod incelemesi: dört gerçek bulgu.
4. O bulgular düzeldi. İkinci kör tur (İngilizce): bir önemli bulgu (Türkçe dosya adları) düzeldi.
5. Kötü gün incelemesi: dokuz bulgu (izinler, yarım film, değişen ekran, pil sınırı, anahtar dosyası) ve ardından son farkın
   incelemesi (durdurulamayan kayıt) düzeldi. Görsel tur bu tur için yapılmadı; son fark kodda incelendi.
6. İlk gerçek Mac turu. Bulunan ve düzelen: dışa aktarılan filmin sonuna donuk bir bölüm ekleniyordu; macOS 26'da duraklatılan
   kaydın parçaları birleşmiyordu; merkez her bakışta 0,4 s takılıyordu; donan panel sayfası ölü kalıyordu; merkezden açılan
   Pastia yanlış yere yapıştırıyordu; asılan ağ diski klavyeyi tutabiliyordu; kaydı silen düğmede "Vazgeç" yazıyordu.
   Bağımsız kod denetimi dört önemli bulgu daha verdi ve düzeldi: aynı video başka kalitede istenince eski dosya "indirildi"
   sayılıyordu; ağ diski korumasının ve iCloud korumasının açık kapıları vardı; yenilenen sayfaya önizlemeler gelmiyordu.
7. Üçüncü kod denetimi ve yeni Mac denemeleri. Düzelen: güncelleme yerel commit'i düşürebiliyordu; oturum kapanınca Mac
   uyuyamaz kalabiliyordu; macOS 26'da film, durdurduktan sonra 2,2 s daha kaydediyor ve tıklamalar kayıyordu; donan uygulamada kısaltma panoyu kaybettiriyordu; bugün açılan arşiv eski indirme sayılıyordu.

Bilinen küçük eksikler: ⌘C çok hızlı bırakılırsa araç kısayolundan hemen sonraki kopya eski panoya dönebilir; mikrofon kapalı
simgesi çekim çubuğunda sessiz duruyor; “En İyi” kalitenin QuickTime uyarısı yalnız altta.

**Sıradaki ilk adım:** [ROADMAP.md](ROADMAP.md) 1. bölümdeki sekiz deneme; sonuçlara göre puanlar güncellenir, sonra PR main'e alınır.

## 0. tur (başlangıç, e915f9a)

| Alan | Puan | Kanıt | 10 için eksik | Mac |
|---|---|---|---|---|
| Merkez | 7 | 14 durumun görüntüsü, check.js | İkincil metinler 11–11,5 px; ağ diski asılınca açılış donabilir | Görünüm evet |
| Pastia | 5 | Görüntüler; kod incelemesi 6 kayıp yolu buldu | Silmede geri alma yok, taslak kayboluyor, boş ekranda simge eksik | Hayır |
| Video İndir | 5 | tests/download.lua | Taşıma başarısızsa ses dosyası siliniyor, "indirildi" deniyor | Hayır |
| Clipstia yakalama | 5 | tests/capture.lua | Bulanıklık kenarda gerçek pikseli bırakıyor; hatada çizim kayboluyor | Hayır |
| Clipstia kayıt ve düzenleyici | 5 | tests/rec.lua | Dolu disk, uyku, gizli pencerede dışa aktarma, kaydedilmemiş düzenleme | Hayır |
| Panestia | 7 | tests/layouts.lua, görüntüler | Geri alma gizlenen uygulamaları ve çıkarılan ekranı bilmiyor | Hayır |
| Repostia | 6 | tests/worktree.lua, görüntüler | Çevrimdışı kontrol başarılı sayılıyor; dünkü iş "Bugün" görünüyor | Hayır |
| Lexstia, Twistia, Snipstia, Hopstia | 6 | tests/runtime.lua | Kısaltma açılırken kopyalanan metin kayboluyor | Hayır |
| VPN | 7 | tests/connection.lua | Yavaş VPN'de yanlış "erişilemiyor"; bağlanırken ana iş parçacığı meşgul | Bağlı durumu evet |
| Claude kartı | 8 | tests/claude.lua, bayat ve süresi geçmiş durum görüntüleri | Süresi geçmiş oturum Mac'te denenmedi | Görünüm evet |
| Uyanık Tut ve pil | 7 | tests/power.lua | Kapak, pil ve uyku Mac'te denenmedi | Hayır |
| Ekran koruyucu | 7 | Görüntü, kod incelemesi | Çoklu ekran ve kilit denenmedi | Hayır |
| Arama ve klavye | 6 | check.js | Uzun metnin sonu aranmıyor; Repostia geçmişi klavyeyle açılmıyor | Hayır |
| Paneller arası tutarlılık | 8 | check.js komut çubuğu denetimi | Hakem turu | – |
| Açık ve koyu tema | 8 | Her durumun iki teması, karşıtlık denetimi | Hakem turu | Koyu evet |
| Hareket | 8 | motion.js, azaltılmış hareket denetimi | Gerçek 60/120 Hz ölçümü | Hayır |
| TR/EN | 7 | İki dilde bütün durumlar | Kayıt kartında çevrilmemiş cümle | Hayır |
| Açılış hızı ve boşta tüketim | 6 | bench.js; zamanlayıcı dökümü | 30 saniyede bir VPN yoklaması; her kopyada bütün geçmiş yazılıyor | Hayır |
| Hata ve kurtarma | 5 | Kod incelemesi | Bozuk güncellemeden dönüş yok; temizlik başarısızlığı söylenmiyor | Hayır |
| Kurulum ve ilk açılış | 7 | tests/test_setup.py | Temiz Mac'te denenmedi | Hayır |
| Güncelleme | 5 | Kod incelemesi | Amend edilen commit sessizce geri alınabiliyor; testi yok | Kısmen |
| Gizlilik | 7 | Kod incelemesi, gizli pano testleri | Bulanıklık kenarı | – |
| README ve belgeler | 7 | Okuma | Renk ve bölüm sırası eski; tek komutluk kontrol yok | – |
