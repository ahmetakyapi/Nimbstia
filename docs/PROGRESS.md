# Nimbstia puan kartı

Kural: 10 = kanıtı var, bilinen önemli kusur yok, iki bağımsız hakem önemli bir şey bulamıyor. Yalnız önizlemede görülen
işlevsel alan en çok 8 alır; gerçek Mac'te denenince yükselir. "Mac" sütunu alanın gerçek bir Mac'te denenip denenmediğini söyler.

## Şimdi (1–5. turlar sonunda)

Değerler önizleme ve testlerle verildi; hiçbir işlev bu turlarda gerçek Mac'te denenmedi.

| Alan | Puan | Kanıt | 10 için eksik | Mac |
|---|---|---|---|---|
| Merkez | 8 | İki kör hakem 8 ve 8,5; önemli bulgu yok. En küçük yazı 12 px, ağ diski açılışı bekletmiyor | Düşük çözünürlüklü ekranda gerçek görünüm | Görünüm evet |
| Pastia | 8 | Hakemler 8,5 ve 9. Silmede geri alma, taslak saklama, 5.000 kopya 2,8 s | Çöp Sepeti'nden geri alma | Hayır |
| Video İndir | 8 | Tek ana işlem; taşınamayan ses satırda kalıyor, yeniden yükleme sonrası klasöre dönüyor | Gerçek yt-dlp indirmesi | Hayır |
| Clipstia yakalama | 8 | Bulanıklık ve hata yolu testli; hakemler 8,5 ve 8 | İzin ve gerçek çekim | Hayır |
| Clipstia kayıt ve düzenleyici | 8 | tests/rec.lua uçtan uca: geç duruş, uzun film, uyku, dolu disk, açık düzenleme | Uzun kayıt, uyku, ses | Hayır |
| Panestia | 8 | Geri alma gizleneni ve çıkarılan ekranı biliyor; hakemler 9 ve 9 | Çoklu ekran | Hayır |
| Repostia | 8 | Her işlem klavyeyle; ulaşılamayan repo kendini söylüyor; worktree testleri | Gerçek repolarla deneme | Hayır |
| Lexstia, Twistia, Snipstia, Hopstia | 8 | tests/runtime.lua: geç kopya panoyu ezmiyor | Gerçek uygulamalarda deneme | Hayır |
| VPN | 8 | tests/connection.lua: iki kontrol; servis listesi en çok 2 s bekletiyor | İki bağlantılı FortiClient, yavaş VPN | Bağlı durumu evet |
| Claude kartı | 8 | tests/claude.lua; anahtar dosyaya düşmüyor, bayat dönem “—” gösteriyor | Süresi geçmiş oturum | Görünüm evet |
| Uyanık Tut ve pil | 8 | tests/power.lua; pil sınırı kapak ayarını da bırakıyor | Kapak, pil, uyku | Hayır |
| Ekran koruyucu | 8 | Görüntüler, tests/power.lua; kod incelemesi ekran, kilit ve uykuda kusur bulmadı | Çoklu ekran ve kilit | Hayır |
| Arama ve klavye | 8 | F6, Tab, Esc ve onay penceresi check.js'te | Gerçek Mac klavye odağı | Hayır |
| Paneller arası tutarlılık | 9 | Ortak düzeltmeler motion.js ve theme.css'te; iki hakem | Birkaç küçük cila | – |
| Açık ve koyu tema | 9 | İki hakem iki temada karşıtlık kusuru bulmadı | Gerçek ekranda bakış | Koyu evet |
| Hareket | 8 | motion.js, azaltılmış hareket denetimi | 60/120 Hz ölçümü | Hayır |
| TR/EN | 9 | İngilizce kör tur; dosya adları da dile uyuyor | İkinci bir İngilizce tur | Hayır |
| Açılış hızı ve boşta tüketim | 8 | Pastia 300 öğe 42 ms, Repostia 160 satır 18 ms (kapsayıcıda) | Mac'te ölçüm | Hayır |
| Hata ve kurtarma | 8 | Üç kod incelemesi; eksik izin adıyla söyleniyor | Kötü gün denemesi | Hayır |
| Kurulum ve ilk açılış | 7 | tests/test_setup.py | Temiz Mac | Hayır |
| Güncelleme | 8 | tests/test_update.py: bozuk güncellemeden dönüş | Gerçek güncelleme | Kısmen |
| Gizlilik | 8 | Bulanıklık kenarı kapandı; gizli pano testleri | Gerçek parola yöneticisiyle deneme | – |
| README ve belgeler | 8 | Renk, klavye ve görüntüler güncel; scripts/check.sh | Gerçek Mac sonuçları | – |

## Turlar

1. Veri kaybı: indirme, pano silme, taslak, bulanıklık, geri alma.
2. Denetlenmeyen silinmiyor ve kesinmiş gibi söylenmiyor: güncelleme, worktree, VPN, çevrimdışı kontrol.
3. Kayıt (geç duruş, uyku, dolu disk) ve Repostia'da tam klavye. Birinci kör tur ve kod incelemesi: dört gerçek bulgu.
4. O bulgular düzeldi. İkinci kör tur (İngilizce): bir önemli bulgu (Türkçe dosya adları) düzeldi.
5. Kötü gün incelemesi: dokuz bulgu (izinler, yarım film, değişen ekran, pil sınırı, anahtar dosyası) ve ardından son farkın
   incelemesi (durdurulamayan kayıt) düzeldi. Görsel tur bu tur için yapılmadı; son fark kodda incelendi.

Bilinen küçük eksikler: ⌘C çok hızlı bırakılırsa araç kısayolundan hemen sonraki kopya eski panoya dönebilir; mikrofon kapalı
simgesi çekim çubuğunda sessiz duruyor; “En İyi” kalitenin QuickTime uyarısı yalnız altta.

**Sıradaki ilk adım:** [ROADMAP.md](ROADMAP.md) içindeki Mac denemesi; [MAC-PROMPT.md](MAC-PROMPT.md) bunu yürütür.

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
