# Nimbstia puan kartı

Kural: 10 = kanıtı var, bilinen önemli kusur yok, iki bağımsız hakem önemli bir şey bulamıyor. Yalnız önizlemede görülen
işlevsel alan en çok 8 alır; gerçek Mac'te denenince yükselir. "Mac" sütunu alanın gerçek bir Mac'te denenip denenmediğini söyler.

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
