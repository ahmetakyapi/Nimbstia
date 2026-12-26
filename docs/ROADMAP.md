# Nimbstia: kalanlar

Buradakiler gerçek Mac ister. Denemeyi [MAC-PROMPT.md](MAC-PROMPT.md) yürütür; iş bitince bu dosya,
o dosya ve [PROGRESS.md](PROGRESS.md) silinir (geçmişte kalırlar).

## 1. Gerçek Mac'te denenecekler

Aşağıdakiler kullanıcının eli, donanımı ya da izni olmadan denenemiyor. Denenenler [PROGRESS.md](PROGRESS.md) içinde.

| # | Yapılacak | Görülmesi gereken |
|---|---|---|
| 1 | FortiClient: merkezden kes, yeniden bağlan | Doğru bağlantı açılır, kısayollar takılmaz, kart gerçeği söyler |
| 2 | Mikrofon açık 15 dakika kaydet, arada duraklat ve sürdür, bitir | Tek film, sesli, süresi doğru |
| 3 | Kayıt sürerken Mac'i uyut, uyandır | Kayıt duraklamış; Bitir filmi kaydeder |
| 4 | Harici ekranda merkezi aç, Panestia düzeni uygula, geri al | Küçük yazılar okunur; pencereler eski yerine döner |
| 5 | Uyanık Tut'ta 30 dakika seç, kapağı kapat | Süre dolana kadar uyanık; sonra `pmset -g` içinde `SleepDisabled 1` kalmaz |
| 6 | Ekran koruyucuyu başlat, ekranı kilitle, aç | Bütün ekranları kaplar, kilitte kapanır |
| 7 | Mikrofon iznini kapat, kısa kayıt yap, izni geri ver | Eksik izin adıyla söylenir |
| 8 | PR alındıktan sonra merkezden Güncelle | Yeniden yüklenir, yükleme hatası yok, geçmiş yerinde |

Zor olanlar, fırsat olursa: temiz bir Mac'te ilk kurulum, süresi geçmiş Claude oturumu, dolu disk, asılan ağ diski.

## 2. Bilinen küçük eksikler

- Çekim çubuğunda mikrofon kapalı simgesi sessiz, geri sayım saniyesi yazmıyor.
- "En İyi" kalitenin QuickTime uyarısı yalnız altta; kartın üstünde işaret yok.
- Claude kartındaki sıfırlanma simgesi "yenile" simgesiyle aynı.
- Repostia'da "Güncelleme Var 2" ile "Tümünü Çek 1" farkı açıklanmıyor.
- Ayrı kaydedilen bölümler kartında düğmelerin hangi dosyaya ait olduğu yazmıyor.
- Videolar görünümünde Yeniden Adlandır düğmesi yazısız.
- Araç kısayolundan hemen sonra hızlı bırakılan ⌘C eski panoya dönebiliyor.
- Donmuş bir uygulamada kısaltma açılırsa 0,8 s sonra pano geri döndüğü için eski içerik yapışabiliyor.
- Tur filmi (assets/tour-*.mp4) tek sınırlı Claude kartını gösteriyor.
- Kayıt ve ekran görüntüsü klasörü ağ diskindeyse ve disk asılırsa kaydetme anı bekletebiliyor.
- Pano biçimini çok yavaş üreten bir uygulamada seçim araçları o okuma kadar bekliyor.
- Pano görseli dolu diskte atlanırsa söylenmiyor.
