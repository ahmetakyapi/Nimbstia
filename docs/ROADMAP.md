# Nimbstia: kalanlar

Kod tarafı bitti, buradakiler gerçek Mac ister. Denemeyi [MAC-PROMPT.md](MAC-PROMPT.md) yürütür; iş bitince bu dosya,
o dosya ve [PROGRESS.md](PROGRESS.md) silinir (geçmişte kalırlar).

## 1. Gerçek Mac'te denenecekler

Sıra önem sırasıdır: önce veri kaybı ve takılma riski olanlar.

| # | Alan | Yapılacak | Görülmesi gereken |
|---|---|---|---|
| 1 | Güncelleme | Merkezden Güncelle | Yeniden yüklenir, yükleme hatası yok, ayarlar ve pano geçmişi yerinde |
| 2 | VPN | İki bağlantılı FortiClient'ta merkezden bağlan, kes, yeniden bağlan | Doğru bağlantı açılır; bu sırada kısayollar takılmaz; kart gerçeği söyler |
| 3 | Uzun kayıt | Mikrofon açık 15 dakika kaydet; arada duraklat, sürdür; bitir | Tek film, sesli, süresi doğru |
| 4 | Uyku ve ekran | Harici ekranda kaydederken uyut, ekranı çıkar, uyandır | Kayıt duraklamış; Sürdür "Kaydedilen ekran değişti" der; Bitir filmi kaydeder |
| 5 | Düzenleyici | Kısa bir kaydı kırp, MP4 olarak dışa aktar | Dosya açılır; değişiklik varken kapatınca sorar |
| 6 | Yakalama | Bölge seç, yazı üstünü bulanıklaştır, kopyala, yapıştır | Kenarda okunur yazı yok; dosya klasörde |
| 7 | Pastia | Denemede çekilen bir görüntüyü sil, ⌘Z; iki saat önceki bir linki ara ve yapıştır | Görüntü ve dosyası geri gelir; link doğru uygulamaya yapışır |
| 8 | Video İndir | Kısa bir video ve yalnız ses indir | İki dosya da klasörde ve açılıyor |
| 9 | Panestia | İki ekranda düzen uygula, oranı değiştir, geri al | Pencereler eski yerinde, gizlenen uygulamalar geri gelir |
| 10 | Repostia | Uzaktan Kontrol Et, bir projeyi yalnız klavyeyle aç | Ulaşılamayan repo adıyla görünür; her düğmeye Tab ile varılır |
| 11 | Küçük araçlar | Metin okuma, dönüştürme, kısaltma ve pencere geçişi | Pano eski içeriğine döner |
| 12 | Uyanık Tut | 30 dakika seç, kapağı kapat (kapak kurulumu varsa) | Süre dolana kadar uyanık, sonra uyur; `pmset -g` içinde `SleepDisabled 1` kalmaz |
| 13 | Ekran koruyucu | İki ekranda başlat, ekranı kilitle, aç | İki ekranı da kaplar, kilitte kapanır |
| 14 | İzinler | Mikrofon iznini kapatıp kısa kayıt, sonra izni geri ver | Eksik izin adıyla söylenir |
| 15 | Hız | Panel açılışı ve boşta işlemci kullanımı | Açılışta bekleme hissi yok; boşta sürekli iş yok |
| 16 | Görünüm | Merkezi %100 ölçekte ve düşük çözünürlüklü harici ekranda aç | İkincil metinler rahat okunur |

Zor olanlar, fırsat olursa: temiz bir Mac'te ilk kurulum, süresi geçmiş Claude oturumu, dolu disk, yavaş VPN, 60/120 Hz ölçümü.

## 2. Bilinen küçük eksikler

- Çekim çubuğunda mikrofon kapalı simgesi sessiz, geri sayım saniyesi yazmıyor.
- "En İyi" kalitenin QuickTime uyarısı yalnız altta; kartın üstünde işaret yok.
- Bölüm seçimi açıkken seçili kalite görünür alanın dışında kalabiliyor.
- Claude kartındaki sıfırlanma simgesi "yenile" simgesiyle aynı.
- Repostia'da "Güncelleme Var 2" ile "Tümünü Çek 1" farkı açıklanmıyor.
- Ayrı kaydedilen bölümler kartında düğmelerin hangi dosyaya ait olduğu yazmıyor.
- Videolar görünümünde Yeniden Adlandır düğmesi yazısız.
- Araç kısayolundan hemen sonra hızlı bırakılan ⌘C eski panoya dönebiliyor.
- Pano görseli dolu diskte atlanırsa söylenmiyor.
