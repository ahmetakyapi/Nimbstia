// Interface language for every panel. The panels are written in Turkish; this file translates what they
// show into another language right in the DOM, so no render function needs to change.
//   Language: window.NB_LANG (panel.lua sets it from config.language), else ?lang=xx, else "tr".
//   "tr" does nothing at all. "en" translates text nodes and a few attributes that hold visible text.
// Safety: only strings found in the tables below (exact entries or rules) are ever replaced, and the
// containers that hold user data (clipboard text, project names, commit subjects, window titles…) are
// skipped, so user data is never translated.
(function () {
  'use strict';
  var W = window, D = document;
  var lang = W.NB_LANG;
  if (!lang) { var qm = /[?&]lang=([A-Za-z-]+)/.exec(location.search || ''); lang = qm ? qm[1] : 'tr'; }
  lang = String(lang).toLowerCase().slice(0, 2);
  if (lang !== 'en') return;
  W.NB_LANG = 'en';
  D.documentElement.lang = 'en';

  // ---------------------------------------------------------------- locale: 'tr' / 'tr-TR' -> 'en-GB'
  var isTR = function (l) { return typeof l === 'string' && /^tr([-_]|$)/i.test(l); };
  var fixLoc = function (l) {
    if (isTR(l)) return 'en-GB';
    if (Array.isArray(l)) return l.map(function (x) { return isTR(x) ? 'en-GB' : x; });
    return l;
  };
  ['toLocaleDateString', 'toLocaleTimeString', 'toLocaleString'].forEach(function (k) {
    var o = Date.prototype[k];
    Date.prototype[k] = function (l, opt) { return o.call(this, fixLoc(l), opt); };
  });
  var numLoc = Number.prototype.toLocaleString;
  Number.prototype.toLocaleString = function (l, opt) { return numLoc.call(this, fixLoc(l), opt); };
  ['DateTimeFormat', 'NumberFormat', 'RelativeTimeFormat', 'PluralRules', 'ListFormat'].forEach(function (k) {
    var O = W.Intl && Intl[k];
    if (!O) return;
    var F = function (l, opt) { return new O(fixLoc(l), opt); };
    F.prototype = O.prototype;
    if (O.supportedLocalesOf) F.supportedLocalesOf = O.supportedLocalesOf.bind(O);
    Intl[k] = F;
  });
  // Upper-casing English with Turkish rules turns "i" into "İ" (FRİDAY). Lower-casing stays Turkish:
  // the panels use it for search, on user data and query alike.
  var upLoc = String.prototype.toLocaleUpperCase;
  String.prototype.toLocaleUpperCase = function (l) { return upLoc.call(this, isTR(l) ? 'en' : l); };

  // ---------------------------------------------------------------- strings
  // Exact Turkish UI strings -> English (whole text node / attribute value, trimmed).
  var EN = {
    // shared chrome
    'Aramayı Temizle': 'Clear Search',
    'Kapat': 'Close', 'Kapat · Esc': 'Close · Esc', 'kapat': 'close',
    'Açık Tema': 'Light Theme', 'Koyu Tema': 'Dark Theme',
    'Sıfırlandı': 'Reset', 'Bu Hızla': 'Full by', '’de Dolar': '\u00a0at This Pace', '’da Dolar': '\u00a0at This Pace', '’te Dolar': '\u00a0at This Pace', '’ta Dolar': '\u00a0at This Pace', '/sa': '/h', 'Birkaç dakikada bir Claude’dan ve her Claude Code yanıtından sonra güncellenir': 'Refreshed from Claude every few minutes and after every Claude Code response', 'Son 45 dakikanın hızıyla': 'At the pace of the last 45 minutes',
    'Türe Göre Gruplu': 'Grouped by Kind', 'Tarihe Göre Gruplu': 'Grouped by Date',
    'Filtreleri Temizle': 'Clear Filters', 'Filtreleri Kaldır': 'Remove Filters', 'Filtreyi Kaldır': 'Remove Filter',
    'Farklı bir kelime dene ya da Esc ile aramayı temizle.': 'Try another word, or press Esc to clear the search.',
    'Bugün': 'Today', 'Dün': 'Yesterday', 'dün': 'yesterday', 'Yarın': 'Tomorrow', 'Bu Hafta': 'This Week', 'Daha Eski': 'Older',
    'şimdi': 'now', 'az önce': 'just now', 'Tümü': 'All', 'Sonuçlar': 'Results', 'Yükleniyor…': 'Loading…',
    'Bilinmiyor': 'Unknown', 'Bilinmiyor (eski kayıt)': 'Unknown (old entry)',
    'Kopyala': 'Copy', 'Yapıştır': 'Paste', 'Kaydet': 'Save', 'Vazgeç': 'Cancel', 'Düzenle': 'Edit', 'Aç': 'Open',
    'Sil': 'Delete', 'Çöpe At': 'Move to Trash', 'Sabitle': 'Pin', 'Sabitli': 'Pinned', 'Sabitlenenler': 'Pinned',
    'Geri': 'Back', 'Geri Al': 'Undo', 'Yinele': 'Redo', 'Filtre': 'Filter', 'Ad': 'Name', 'Renk': 'Color',
    'Metin': 'Text', 'Görsel': 'Image', 'Ekran Görüntüsü': 'Screenshot', 'Bağlantı': 'Connection',

    // Pastia (clipboard.html, clipboard.lua)
    'Pano geçmişinde ara…': 'Search clipboard history…',
    'Satır Kaydırma': 'Wrap Lines', 'Çok Satırlı Metin': 'Multi-Line Text', 'E-Posta': 'Email', 'Dosya Yolu': 'File Path', 'Sayı': 'Number',
    'Kopyalanan Görsel': 'Copied Image', 'Her Zaman': 'Any Time', '7 Gün': '7 Days', '30 Gün': '30 Days',
    'Pano Geçmişi Boş': 'Clipboard History Is Empty', 'Bir şey kopyaladığında burada görünür.': 'Anything you copy shows up here.',
    'Tür': 'Type', 'Boyut': 'Size', 'Dosya': 'File', 'Uzunluk': 'Length', 'Kaynak': 'Source',
    'Çekildi': 'Captured', 'Güncellendi': 'Updated', 'Kopyalandı': 'Copied', 'Öğe': 'Items', 'Finder': 'Finder',
    'Bu metin düzenlemek için çok uzun': 'This text is too long to edit', 'Boş metin kaydedilmez': 'Empty text is not saved',
    'iCloud’dan indiriliyor · Birazdan yeniden dene': 'Downloading from iCloud · Try again shortly',
    'Öğe okunamadı': 'Could not read the item', 'Panoya kopyalandı': 'Copied to clipboard',
    'Çöp Kutusu’na taşındı': 'Moved to Trash', 'Silindi': 'Deleted', 'Çizimler silinecek · Kapatmak için bir daha': 'Drawings will be lost · To close, press again', 'Kaydedilemedi · Boş alanı kontrol edip yeniden dene': 'Could not save · Check the free space and try again', 'Taslak saklandı': 'Draft kept', 'Taslağa Dön': 'Resume Draft',
    'Bağlantı listede yok, yeniden yapıştır': 'The link is no longer in the list, paste it again',
    'Silinemedi': 'Could not delete', 'Seçili öğe yok': 'Nothing selected',

    // Repostia (projects.html, projects.lua)
    'Projelerde ara: ad, dal, son commit…': 'Search projects: name, branch, last commit…',
    'Ara: dal, klasör, son commit…': 'Search: branch, folder, last commit…',
    'Commit’lenmemiş': 'Uncommitted', 'Push Bekleyen': 'Unpushed', 'Geride': 'Behind',
    'Bütün projeler': 'All projects', 'Commit’lenmemiş değişikliği ya da yeni dosyası olanlar': 'Uncommitted changes or new files',
    'Uzak dala gönderilmemiş commit’i olanlar': 'Commits not pushed to the remote yet',
    'Uzak dalda henüz çekilmemiş commit olanlar': 'The remote has commits not pulled yet',
    'Commit’lenmemiş Değişiklikler': 'Uncommitted Changes', 'Değişen Dosya': 'Changed Files', 'Yeni Dosya': 'New Files',
    'Hesaplanıyor…': 'Calculating…', 'Değişiklik yok': 'No changes', 'Ana Klon': 'Main Clone', 'Klon (Kopya)': 'Clone (Copy)', 'Kopya': 'Copy',
    'Worktree': 'Worktree', 'Satır farkı yok (yalnız izin/mod değişikliği olabilir).': 'No line changes (maybe only mode changes).',
    'Yenileniyor…': 'Refreshing…', 'Tüm Projeler': 'All Projects', 'Değişiklik Var': 'Has Changes',
    'Ana Kopyalar': 'Main Clones', 'PR/Çalışma Kopyaları': 'PR/Work Copies', 'Son Kullanılan': 'Last Used',
    'Projeler Taranıyor…': 'Scanning Projects…', 'Proje Bulunamadı': 'No Projects Found',
    '~/Projects altındaki git kopyaları burada listelenir.': 'Git repositories under ~/Projects are listed here.',
    'Değişiklik': 'Changes', 'Yolu Kopyala': 'Copy Path', 'Temiz': 'Clean', 'Yukarı Akış Yok': 'No Upstream',
    'Güncel': 'Up to Date', "VS Code'da Aç": 'Open in VS Code', 'Çalışma Kopyası · Worktree': 'Work Copy · Worktree',
    'Çalışma Kopyası · Klon': 'Work Copy · Clone', 'Ana Kopya': 'Main Clone', 'Temizlenebilir': 'Can Be Cleaned',
    'Commit bulunamadı.': 'No commits found.', 'Dal': 'Branch', 'Durum': 'Status', 'Yukarı Akış': 'Upstream',
    'Son Commit': 'Last Commit', 'Dizin Değişimi': 'Folder Changed', 'Panelden Açılış': 'Opened from Panel',
    'Hiç Açılmadı': 'Never Opened', 'Özet': 'Summary', 'Son Commit’ler': 'Recent Commits', "Son Commit'ler": 'Recent Commits',
    'Konum': 'Location', 'Proje': 'Projects', 'Yol kopyalandı': 'Path copied',
    "Bugün Açılan PR'lar": 'PRs Opened Today', "Bugünkü Commit'ler": "Today's Commits",
    'Commit': 'Commits', 'Bugün PR açılmadı.': 'No PRs opened today.', 'Bugün commit yok.': 'No commits today.',
    'İnceleme Bekleyen': 'Awaiting Review', 'Bekleyen inceleme yok.': 'No reviews waiting.',
    "Açık PR'larım": 'My Open PRs', 'İnceleme': 'Reviews', "PR'larım": 'My PRs', 'Açık PR yok.': 'No open PRs.', 'Açan:': 'By:', 'Taslak': 'Draft',
    'Senin Hareketlerin': 'Your Activity', 'Açılan PR': 'PRs Opened', 'Eklenen Satır': 'Lines Added',
    'Silinen Satır': 'Lines Deleted', "GitHub'da Gör": 'View on GitHub',
    "PR'lar için GitHub CLI (gh) gerekiyor": 'PRs need the GitHub CLI (gh)',

    // Panestia (layouts.html, layouts.lua)
    'Düzen veya uygulama ara…': 'Search layouts or apps…', 'Diğerlerini Gizler': 'Hides Others', 'Özel Oran': 'Custom Ratio',
    'Oranı ayarlamak için sürükle': 'Drag to set the ratio', 'Ortada': 'Centered',
    'Öndeki solda · önceki sağda': 'Front left · previous right', 'Bu Pencere': 'This Window',
    'Odakta Pencere Yok': 'No Focused Window', 'Eşleşen Düzen Yok': 'No Matching Layout', 'Uygula': 'Apply',
    'Hızlı Seç': 'Quick Pick', 'Oran': 'Ratio', 'Sıfırla': 'Reset',
    'İki Uygulama': 'Two Apps', 'Üç Uygulama': 'Three Apps', 'Odak': 'Focus',
    'Son İki Pencere': 'Last Two Windows', 'Tarayıcı Ağırlıklı': 'Browser Focus',
    'Kod Ağırlıklı': 'Code Focus', 'Yarı Yarıya': 'Half and Half', 'Claude Yanında': 'Claude Alongside',
    'Terminal Yanında': 'Terminal Alongside', 'Toplantı': 'Meeting', 'Teams Yanında': 'Teams Alongside',
    'Geliştirme': 'Development', 'Kod': 'Code', 'Tarayıcı': 'Browser', 'İletişim': 'Communication',
    'Sol Yarı': 'Left Half', 'Sağ Yarı': 'Right Half', 'Üst Yarı': 'Top Half', 'Alt Yarı': 'Bottom Half',
    'Tam Ekran': 'Full Screen', 'Ortala': 'Center', 'Sol Üçte Bir': 'Left Third', 'Orta Üçte Bir': 'Center Third',
    'Sağ Üçte Bir': 'Right Third', 'Sol Üçte İki': 'Left ⅔', 'Sağ Üçte İki': 'Right ⅔',
    'Sol Üst': 'Top Left', 'Sağ Üst': 'Top Right', 'Sol Alt': 'Bottom Left', 'Sağ Alt': 'Bottom Right',
    'Diğer Ekrana': 'Next Screen',

    // Clipstia (shot.html)
    'Alan seçmek için sürükle': 'Drag to select an area', 'Kalem': 'Pen', 'Çizgi': 'Line', 'Dikdörtgen': 'Rectangle',
    'Elips': 'Ellipse', 'İşaretleyici': 'Highlighter', 'Bulanıklaştır': 'Blur', 'Numara': 'Number',
    'Küçük': 'Small', 'Orta': 'Medium', 'Büyük': 'Large',

    // Clipstia video: overlay video mode (shot.html) and the editor (rec.html) (studio round)
    'Fotoğraf': 'Photo', 'Tüm Ekran': 'Full Screen', 'İmleci Göster': 'Show Pointer', 'Geri Sayım: 3 sn': 'Countdown: 3 s',
    'Kaydı Başlat': 'Start Recording', 'Kaydedilecek alanı sürükle ya da': 'Drag the area to record, or',
    'Ham Kaydı Sakla': 'Save Raw Recording', 'Dışa Aktar': 'Export', 'Görünüm': 'Look', 'Hareket': 'Motion',
    'Arka Plan': 'Background', 'Çerçeve': 'Frame', 'Kenar Boşluğu': 'Padding', 'Köşe Yuvarlaklığı': 'Corner Radius', 'Gölge': 'Shadow',
    'En Boy Oranı': 'Aspect Ratio', 'Otomatik': 'Auto', 'Yakınlaştırma': 'Zoom', 'Tıklamalara Göre Otomatik': 'Auto From Clicks',
    'İmleç': 'Pointer', 'Yumuşak İmleç': 'Smooth Pointer', 'İmleç Boyutu': 'Pointer Size', 'Tıklama Halkaları': 'Click Ripples',
    'İmleç kayda işlendi. Yumuşak imleç için bir dahaki sefere İmleci Göster kapalıyken kaydet.': 'The pointer is baked into this recording. For a smooth pointer, record with Show Pointer off next time.',
    'Bu kayıtta imleç hareketi yok.': 'This recording has no pointer movement.',
    'İmleç kayda işlenmedi; düzenleyici onu hareket yolundan pürüzsüz çizer.': 'The pointer is not baked in; the editor draws it smoothly along its path.',
    'Oynat': 'Play', 'Duraklat': 'Pause', 'Parça Hızı': 'Clip Speed', '1,5×': '1.5×', 'Kırp': 'Trim',
    'Oynatma Başlığına Yakınlaştırma Ekle': 'Add Zoom at Playhead', 'Oynatma Başlığında Böl': 'Split at Playhead',
    'Seçili Parçayı ya da Bölümü Sil': 'Delete Selected Clip or Segment', 'Seçili Bölüm': 'Selected Segment', 'Yakınlık': 'Zoom Level',
    'İmleci Takip Et': 'Follow Pointer', 'Bölümü Kapat': 'Turn Off', 'Bölümü Aç': 'Turn On',
    'Ayarlamak için zaman çizelgesinde bir bölüm seç. Oynatma başlığına eklemek için': 'Select a segment on the timeline to adjust it. To add one at the playhead, press',
    'Henüz yakınlaştırma yok. Oynatma başlığına eklemek için': 'No zoom yet. To add one at the playhead, press',
    'Yakınlaştırma kapalı': 'Zoom is off', 'Yakınlaştırma bölümü yok · Z ile ekle': 'No zoom segments · press Z to add',
    'Yakınlaştırma bölümü yok': 'No zoom segments', 'Z ile ekle': 'press Z to add',
    'Parçanın kenarına çok yakın': 'Too close to the edge of the clip', 'Son parça silinemez; uçlarından kırp': 'The last clip cannot be deleted; trim its ends',
    'Ham kayıt saklandı': 'Raw recording saved', 'Kayıt açılamadı': 'Could not open the recording',
    'Düzenlediğin video gerçek zamanlı işlenir; süre kadar sürer.': 'Your edit renders in real time; it takes as long as the video.',
    'Biçim': 'Format', 'Çözünürlük': 'Resolution', 'Kare Hızı': 'Frame Rate', 'En fazla 960 px': 'Up to 960 px',
    'Bu sistem MP4 kaydedemiyor; video WebM olarak kaydedilir.': 'This system cannot write MP4; the video is saved as WebM.',
    'Bu sistemde video dışa aktarılamıyor. Ham kaydı saklayabilirsin.': 'Video export is not available on this system. You can save the raw recording.',
    'Dışa Aktarılıyor': 'Exporting', 'Pencereyi açık tut; video oynatılarak işleniyor.': 'Keep the window open; the video is rendered as it plays.',
    'Kayıt Hazırlanıyor': 'Preparing Recording', 'GIF İçin İşleniyor': 'Rendering for GIF', 'Kalan Süre': 'Time Left', 'Kaydediliyor…': 'Saving…',
    'GIF Hazırlanıyor': 'Making GIF', 'Birkaç saniye': 'A few seconds', 'Dışa Aktarılamadı': 'Export Failed',
    'Dışa aktarma tamamlanamadı. Ham kaydı saklayabilirsin.': 'The export could not finish. You can save the raw recording.',
    'Dosya yazılamadı. Ham kaydı saklayabilirsin.': 'The file could not be written. You can save the raw recording.',
    'Kayıt Kapatılsın mı?': 'Close the Recording?', 'Dışa aktarmadığın düzenlemeler kaybolur. Ham kaydı olduğu gibi saklayabilirsin.': 'Edits you have not exported are lost. You can keep the raw recording as it is.',
    'Sil ve Kapat': 'Delete and Close', 'Sakla ve Kapat': 'Keep and Close', 'GIF Kaydedildi': 'GIF Saved', 'Video Kaydedildi': 'Video Saved',
    'Dosya panoya da kopyalandı; istediğin yere yapıştırabilirsin.': 'The file is on the clipboard too; paste it wherever you like.',
    'Düzenlemeye Dön': 'Back to Editing', 'Finder’da Göster': 'Show in Finder', 'Bitti': 'Done',
    'Gök': 'Sky', 'Şafak': 'Dawn', 'Nane': 'Mint', 'Leylak': 'Lilac', 'Kum': 'Sand', 'Şeftali': 'Peach', 'Okyanus': 'Ocean', 'Gece': 'Night',
    'Alacakaranlık': 'Dusk', 'Orman': 'Forest', 'Grafit': 'Graphite', 'Gök Mavisi': 'Sky Blue', 'Bulanık': 'Blurred', 'Porselen': 'Porcelain',
    'Mürekkep': 'Ink', 'Yok': 'None',

    // Pulstia hub (pulstia.html, status.lua, claude.lua)
    'Ekran Koruyucu Ayarları': 'Screen Saver Settings', 'Uyanık Kalma Süresi': 'Keep Awake Duration',
    'Seçilen Süre': 'Selected Duration', 'Şu Anda Kapalı': 'Currently Off', 'Süre Sınırı Yok': 'No Time Limit',
    'Süresiz': 'Indefinite', 'Varsayılan': 'Default', 'Bitiş': 'Ends', 'Oturum Sınırı': 'Session Limit',
    'Yeni süre şu andan itibaren geçerli olur.': 'The new duration starts now.',
    'Mac ve ekran seçtiğin süre boyunca uyumaz.': 'Your Mac and display stay awake for the selected duration.',
    'Pil Koruması': 'Battery Protection', 'Şimdi Kapat': 'Turn Off Now', 'Süreyi Uygula': 'Apply Duration',
    'Pil sınıra indiğinde normal uyku düzenine dönülür.': 'Normal sleep resumes when the battery reaches this level.',
    'Kapalı kapakta çalışma, sistem kurulumuna bağlıdır.': 'Operation with the lid closed depends on your system setup.',
    'Ay Işığı': 'Moonlight', 'Kızıl Zirve': 'Alpenglow', 'Kuzey Işıkları': 'Northern Lights',
    'Koi Bahçesi': 'Koi Garden', 'Sis Ormanı': 'Misty Forest', 'Altın Kumlar': 'Golden Dunes',
    'Şakayık': 'Peonies', 'İpek': 'Silk', 'Yıldız Tozu': 'Stardust', 'Ana Panelde Göster': 'Show in Hub',
    'Saati Gizle': 'Hide Clock', 'Saati Göster': 'Show Clock', 'Önceki Görsel': 'Previous Scene', 'Sonraki Görsel': 'Next Scene',
    'İstanbul': 'Istanbul', 'Gece Mavisi': 'Midnight', 'Masaüstü': 'Desktop', 'Şimdi Başlat': 'Start Now',
    'Başlatınca masaüstü resmin gösterilir.': 'Uses your desktop wallpaper when started.',
    'Ekranı kilitlemez. Çıkmak için fareyi hareket ettir, tıkla veya bir tuşa bas.': 'The screen stays unlocked. Move the mouse, click or press any key to exit.',
    'Otomatik Başlat': 'Start Automatically', 'Varsayılana Dön': 'Reset to Default',
    'Mac boşta kaldığında başlar. Ekran uyanık tutuluyorsa bekler.': 'Starts when your Mac is idle. Pauses while the display is kept awake.',
    'Günlük Durum Paneli': 'Daily Status Panel', 'Daralt': 'Collapse', 'Genişlet': 'Expand', 'Geliştirme Sunucuları': 'Dev Servers', 'Daha Az Göster': 'Show Less', 'Durdur': 'Stop',
    'Koyu Görünüm': 'Dark Mode', 'Ekran Koruyucu': 'Screen Saver', 'Açık Görünüm': 'Light Mode', 'Sıfırlanma': 'Resets', 'Son Güncelleme': 'Last Updated', 'Son kontrol': 'Checked', 'Son Kontrol': 'Checked', 'Çevrimiçi': 'Online', 'Her Şey Yolunda': 'All Good',
    'Bağlantı Yok': 'No Connection', 'Dikkat': 'Attention', 'Bağlı': 'Online', 'Bağlı Değil': 'Offline',
    'Yanıt Vermiyor': 'Not Responding', 'Kontrol Ediliyor…': 'Checking…', 'Bağlantıyı Kes': 'Disconnect', 'Başka Bağlantı Seç': 'Pick Another Connection', 'Bağlantı Süresi': 'Connected For', 'sa': 'h', 'dk': 'min',
    'Bağlan': 'Connect', 'Bağlanıyor…': 'Connecting…', 'Bağlantı Kesiliyor…': 'Disconnecting…',
    'Yeniden Kontrol Et': 'Check Again', 'VPN Bağlantısı': 'VPN Connection', 'VPN Kapalı': 'VPN Off',
    'Mikrofon Kapalı': 'Microphone Off', 'Kullanım': 'Usage', 'Günlük': 'Daily', 'Haftalık': 'Weekly', 'Oturum': 'Session',
    'Haftalık Kullanım': 'Weekly Usage', 'Oturum Kullanımı': 'Session Usage', 'Haftalık Limit': 'Weekly Limit', 'Oturum Limiti': 'Session Limit', '5 Saatlik': '5-Hour', '5 Saatlik Limit': '5-Hour Limit',
    'aktif': 'active', 'oturum': 'session', 'boşta': 'idle', 'Başlat': 'Start', 'Başlatıcıyı Çalıştır': 'Run Launcher',
    'Yakalama': 'Capture', 'Kullanılamıyor': 'Unavailable', 'Hemen Kilitle': 'Lock Now', 'Çalışıyor': 'Running', 'Araçlar': 'Tools', 'Pano': 'Clipboard', 'Ekran Al': 'Screenshot', 'Düzen': 'Layouts', 'Projeler': 'Projects',
    'Metin Oku': 'Read Text', 'Hızlı Ayarlar': 'Quick Settings', 'Uyanık Tut': 'Keep Awake', 'Mikrofon': 'Microphone',
    'Kilitle': 'Lock', 'Boş': 'Free', 'Kilit Ekranı': 'Lock Screen', 'Açık': 'On', 'Kapalı': 'Off', 'Sessiz': 'Muted', 'Sistem': 'System',
    'Pil': 'Battery', 'Şarj': 'Charging', 'Şarjda': 'Charging', 'Bellek': 'Memory', 'Boş Disk': 'Free Disk', 'Disk': 'Disk', 'Kullanılan': 'Used', 'Kalan': 'Left',
    'Pil Ayarları': 'Battery Settings', 'Depolama Ayarları': 'Storage Settings',
    'Disk Temizliği': 'Disk Cleanup', 'Güvenle Silinebilir · Yeniden Oluşur': 'Safe to Remove · Rebuilt When Needed', 'Gözden Geçir': 'Review', 'Çöp Kutusu': 'Trash',
    'Ulaşılamadı': 'Not Reached', 'Yeniden Tara': 'Scan Again', 'Süre Seç': 'Choose a Duration', 'Taranıyor…': 'Scanning…', 'Temizleniyor…': 'Cleaning…', 'Bir Şey Seçilmedi': 'Nothing Selected', 'Çöp Kutusu Kalıcı Silinecek · Onayla': 'Trash Is Emptied for Good · Confirm',
    'Disk taranıyor…': 'Scanning the disk…', 'Henüz tarama yapılmadı.': 'No scan yet.', 'Temizlenecek bir şey yok. Disk derli toplu.': 'Nothing to clean. The disk is tidy.', 'Temizlendi.': 'Cleaned.',
    'Neyin ne kadar kullandığını gör': 'See what uses how much', 'Uygulamalar okunuyor…': 'Reading apps…',
    'Okunamadı.': 'Could not read.', 'Uygulama': 'Application',
    'Sistem ve uygulamalar farklı zaman aralıklarında ölçülür.': 'System and app readings cover different time intervals.',
    'Paylaşılan bellek birden fazla uygulamada görünebilir.': 'Shared memory can appear under more than one app.',
    'Bellek Kullanımı': 'Memory Usage', 'Diğer': 'Other', 'Uzak Dal': 'Remote Branch', 'Uzak Dal Yok': 'No Remote Branch', 'Son Değişiklik': 'Last Change', 'Son Açılış': 'Last Opened', 'Ana Depo': 'Main Repo', 'Ana Depolar': 'Main Repos', 'Çalışma Kopyaları': 'Work Copies', 'Bugün Yaptıkların': 'Your Day', 'Seçili Pencere Yok': 'No Focused Window', 'Kullanım Verisi Yok': 'No Usage Data Yet', 'Claude Code’da oturum açınca gelir': 'Appears once you sign in to Claude Code',
    // Repostia: today / week / month and the commit history
    'Bu Hafta Yaptıkların': 'Your Week', 'Bu Ay Yaptıkların': 'Your Month', 'Hafta': 'Week', 'Ay': 'Month', 'Bu Ay': 'This Month', "Bu Hafta Açılan PR'lar": 'PRs Opened This Week', "Bu Ay Açılan PR'lar": 'PRs Opened This Month', "Bu Haftaki Commit'ler": "This Week's Commits", "Bu Ayki Commit'ler": "This Month's Commits", 'Bu hafta PR açılmadı.': 'No PRs opened this week.', 'Bu ay PR açılmadı.': 'No PRs opened this month.', 'Bu hafta commit yok.': 'No commits this week.', 'Bu ay commit yok.': 'No commits this month.', 'Günlük Commit': 'Daily Commits', 'Commit Geçmişi': 'Commit History', 'Gün gün geçmiş': 'Day-by-day history', 'Geçen Ay': 'Last Month', 'Son 90 Gün': 'Last 90 Days', 'Tüm Repolar': 'All Repos', 'Repo': 'Repo', 'Commit ara…': 'Search commits…', 'Aktif Gün': 'Active Days', 'Günlük Ortalama': 'Daily Average', 'En Çok Commit': 'Most Commits', 'Geçen ay commit yok.': 'No commits last month.', 'Son 90 günde commit yok.': 'No commits in the last 90 days.', 'Bu filtrelerle commit yok.': 'No commits match these filters.', 'Aramayı ya da repoyu değiştirmeyi dene.': 'Try another search or repo.', 'Geri · Esc': 'Back · Esc',
    // Repostia: filters and the Claude action
    'Claude': 'Claude',
    'Push Edilmemiş': 'Unpushed', 'Güncelleme Var': 'Updates Available', 'Ara: repo, dal, son commit…': 'Search: repo, branch, last commit…',
    'Commit’lenmemiş değişikliği olan repolar': 'Repos with uncommitted changes', 'Commit’i var ama GitHub’a gönderilmemiş repolar': 'Repos with commits not pushed to GitHub yet',
    'GitHub’da yeni commit’i olan repolar (son uzaktan kontrole göre)': 'Repos with new commits on GitHub (as of the last remote check)',
    // Repostia: pull / remote check, status card, commit authors
    'Tümünü Çek': 'Pull All', 'Çekiliyor…': 'Pulling…', 'Pull': 'Pull', 'Bütün güncellemeleri çeker': 'Pulls every update',
    'Uzaktan Kontrol Et': 'Check Remotes', 'Uzaktan Kontrol Ediliyor…': 'Checking Remotes…', 'Uzak Kontrol': 'Remote Check', 'Uzaktan kontrol tamamlandı': 'Remote check finished',
    'Güncel, temiz': 'Up to date, clean', 'Uzak dal yok': 'No remote branch', 'Durum hesaplanıyor…': 'Calculating status…', 'Detached HEAD': 'Detached HEAD',
    'dallar ayrıştı': 'branches diverged', 'Bir dalda değil': 'Not on a branch', 'Ana klonun ek çalışma dizini': 'Extra working directory of the main clone',
    'Sen': 'You', 'Senin commit’in': 'Your commit', 'Commit’lenmemiş dosya sayısı': 'Uncommitted file count',
    'Güncellenecek repo yok': 'No repos to update',
    'commit’lenmemiş değişiklik var': 'uncommitted changes', 'push edilmemiş commit var': 'unpushed commits', 'durumu henüz bilinmiyor': 'status not known yet',
    'ileri sarma mümkün değil (dallar ayrışmış)': 'cannot fast-forward (branches diverged)', 'yerel değişiklik çakışıyor': 'local changes conflict',
    'uzak dal tanımlı değil': 'no upstream branch', 'zaman aşımı': 'timed out', 'git başlatılamadı': 'could not start git',
    // hub: CPU gauge and its detail
    'İşlemci': 'CPU', 'İşlemci Kullanımı': 'CPU Usage', 'Neyin ne kadar işlemci kullandığını gör': 'See what uses the CPU',
    // hub: VPN card
    'Durum Belirsiz': 'Unverified', 'Doğrulanıyor…': 'Verifying…',
    'Sunucu': 'Server', 'Son Kontrol': 'Last Check', 'Rota Farklı': 'Other Route', 'Rota Belirsiz': 'Route Unknown',
    'Gecikme': 'Latency', 'Çok İyi': 'Excellent', 'İyi': 'Good', 'Yavaş': 'Slow',
    "Etkinlik İzleyicisi'nde Aç": 'Open in Activity Monitor', 'Çalışıyor': 'Running', 'Boşta': 'Idle',
    "claude.ai'de aç": 'Open on claude.ai', 'Claude Oturumları': 'Claude Sessions', 'Açık oturum yok.': 'No open sessions.',
    "Bir oturuma tıklayınca claude.ai'de açılır.": 'Click a session to open it on claude.ai.',
    'Kısayollar': 'Shortcuts', 'Henüz kısayol yok.': 'No shortcuts yet.', 'Konsol': 'Console', 'Yeniden Yükle': 'Reload',
    'modül yüklenemedi': 'module failed to load',
    // hub: update banner (update.lua)
    'Yeni Sürüm Hazır': 'New Version Ready', 'Güncelle': 'Update', 'Güncelleniyor…': 'Updating…',
    'İndiriliyor, Ardından Yeniden Yüklenecek': 'Downloading, Then Reloading', 'Güncellenemedi': 'Update Failed',
    'Günaydın': 'Good Morning', 'İyi Günler': 'Good Afternoon', 'İyi Akşamlar': 'Good Evening', 'İyi Geceler': 'Good Night',
    'Yeni': 'New', 'Düzeltme': 'Fix', 'Hız': 'Speed', 'İyileştirme': 'Improvement', 'Sonra': 'Later',
    'Tek Tıkla Kur, Ayarların Yerinde Kalır': 'One Click to Install, Your Settings Stay',
    'Yeniden Dene': 'Try Again', 'Güncelleme Yalnız main Dalında Yapılır': 'Updates Only Run on the main Branch',
    'Depo Durumu Okunamadı': 'Could Not Read the Repository State',
    "Yerel Değişiklik Var · Önce Commit'le ya da Geri Al": 'Local Changes Found · Commit or Revert Them First',
    'Bağlantı Yok · Sonra Yeniden Dene': 'No Connection · Try Again Later',
    'Yeni Sürüm Açılmıyor · Eski Sürümde Kalındı': 'The New Version Does Not Load · Kept the Old One',
    'Güncelleme Uygulanamadı · Ayrıntı Konsolda': 'Update Could Not Be Applied · Details in the Console',
    // shortcut labels (init.lua HELP, tools.lua bind), shown in the hub's shortcuts view
    'Pano Geçmişi': 'Clipboard History', 'Pencere Düzenleri': 'Window Layouts',
    'Ekran Görüntüsü (⌘S Kaydet, ⌃C Kopyala)': 'Screenshot (⌘S Save, ⌃C Copy)',
    'Sola / Sağa Yasla (Tekrar Bas: ⅓ · ⅔)': 'Snap Left / Right (Press Again: ⅓ · ⅔)',
    'Üst Yarı / Alt Yarı / Tam Ekran': 'Top Half / Bottom Half / Full Screen',
    'Son Yerleşimi Geri Al': 'Undo Last Layout', 'Diğer Ekrana Taşı': 'Move to Other Screen',
    "Mac'i Uyanık Tut": 'Keep Mac Awake', 'Mikrofonu Kapat / Aç': 'Mute / Unmute Microphone',
    'Ekranı Kilitle': 'Lock Screen', '@ Yazar (Basılı Tut: Uygulamayı Kapatır)': 'Types @ (Hold: Quits the App)',
    'Ekrandan Metin Oku': 'Read Text from Screen', 'Metni Dönüştür (JSON, Base64, Tarih…)': 'Transform Text (JSON, Base64, Date…)',
    'Şablon Seç (ya da ;anahtar)': 'Pick Snippet (or ;key)', 'Jira Anahtarını Aç': 'Open Jira Key',
    'Tarayıcıdaki Videoyu İndir': 'Download the Video in the Browser',
    // Pastia İndir sheet and the downloads list
    'İndir': 'Download', 'KALİTE': 'QUALITY', 'En İyi': 'Best', 'Yalnızca Ses': 'Sound Only', 'otomatik': 'automatic', 'en fazla': 'at most',
    'Bir Bölümünü Al': 'Only a Part', 'Başlangıç': 'Start', 'Bitiş': 'End', 'Tüm Oynatma Listesi': 'Whole Playlist', 'Listeyi İndir': 'Download Playlist',
    'Video aranıyor…': 'Looking for the video…', 'Sayfa okunuyor, kalite seçenekleri geliyor': 'Reading the page, qualities are on the way',
    'İndirmek için yt-dlp gerekiyor': 'Downloading needs yt-dlp', 'Terminal’de Kur': 'Install in Terminal', 'Tekrar Dene': 'Try Again',
    'Videonun kendi sayfasının bağlantısını yapıştır.': 'Paste the link of the video’s own page.',
    'Bu bağlantıda indirilecek video bulunamadı': 'No video to download at this link', 'İndirmeler': 'Downloads', 'İndirilemedi': 'Download Failed',
    'Sırada': 'Queued', 'Başlıyor…': 'Starting…', 'Birleştiriliyor…': 'Merging…', 'İptal edildi': 'Canceled', 'Göster': 'Show', 'İptal': 'Cancel',
    'Finder’da Göster': 'Show in Finder', 'yt-dlp güncelleniyor…': 'Updating yt-dlp…', 'Ses M4A olarak kaydedilir': 'Sound is saved as M4A',
    'H.264 MP4: QuickTime, Fotoğraflar ve iPhone açar': 'H.264 MP4: opens in QuickTime, Photos and on iPhone',
    'Bu kalite VP9/AV1: QuickTime açamayabilir, tarayıcı ve VLC açar': 'This quality is VP9/AV1: QuickTime may not open it, browsers and VLC do',
    'ffmpeg yok: en iyi tek parça MP4 iner (brew install ffmpeg)': 'No ffmpeg: the best single-file MP4 is taken (brew install ffmpeg)',
    'Bölüm saatlerini 1:20 gibi yaz': 'Write the times like 1:20', 'Oynatma listesi': 'Playlist',
    // Pastia İndir page (button in the command bar, hub tile, nudge on video links)
    'Video İndir': 'Download Video', 'Video bağlantısını yapıştır…': 'Paste a video link…', 'Video bağlantısı': 'Video link', 'İncele': 'Look Up',
    'Bir video bağlantısı yapıştır': 'Paste a video link', 'YouTube, Instagram, X, TikTok, Vimeo ve 1.800 site daha': 'YouTube, Instagram, X, TikTok, Vimeo and 1,800 more sites',
    'Panondaki Bağlantılar': 'Links on Your Clipboard', 'Tarayıcıda izlerken': 'While watching in a browser,', 'videoyu doğrudan buraya getirir': 'brings the video straight here',
    'Panoya Dön': 'Back to Clipboard', 'Kalite': 'Quality', 'Altyazı': 'Subtitles', 'QuickTime açmayabilir; tarayıcı ve VLC açar': 'QuickTime may not open it; browsers and VLC do', 'QuickTime, Fotoğraflar ve iPhone açar': 'Opens in QuickTime, Photos and on iPhone',
    'İndirmeyi': 'The download is done by', 'yapar; ffmpeg görüntüyle sesi birleştirir, Deno YouTube’un kontrollerini çözer.': '; ffmpeg joins picture and sound, Deno solves YouTube’s checks.',
    'Bitenleri Temizle': 'Clear Finished', 'Henüz indirme yok': 'No downloads yet', 'Klasörü Aç': 'Open Folder', 'İndirme': 'Downloads', 'Bağlantıyı Yapıştır': 'Paste Link',
    'Bu bağlantıdaki videoyu indir': 'Download the video at this link', 'Kalite, yalnızca ses, altyazı ya da bir bölüm seçebilirsin.': 'Pick a quality, sound only, subtitles or a part.',
    'Bir kerelik kurulum gerekiyor': 'One-time setup needed', 'Kayıt yeri': 'Saved to', 'İndirildi': 'Downloaded',
    'İndirme başladı · İndir düğmesinden izleyebilirsin': 'Download started · follow it from the Download button',
    'Bu bir bağlantı değil: https:// ile başlayan bir adres yapıştır': 'Not a link: paste an address that starts with https://',
    // Pastia, Repostia, Panestia (studio round)
    'Seç': 'Select', 'VS Code’da aç': 'Open in VS Code', 'Net Değişim': 'Net Change',
    'Bu dal GitHub’a hiç push edilmedi': 'This branch was never pushed to GitHub',
    'Push edilene kadar karşılaştırılacak bir uzak dal yok.': 'Until it is pushed there is no remote branch to compare with.',
  };
  // Same Turkish word, different meaning per panel.
  var PAGE_EN = {
    clip: { 'Bağlantı': 'Link' },
    projects: { 'Son Kullanılan': 'Recent' },
    shot: { 'Ok': 'Arrow' },
  };
  // Extra strings (e.g. new hub copy): add them here, or call window.NB_I18N.add({ 'Türkçe': 'English' }).
  var EXTRA = {
    'Uygulamayı Aç': 'Open App',
    // hub: shortcut manager, battery view, calmer header (studio round)
    'Pencereler': 'Windows', 'Uygulamalar': 'Apps', 'Değiştirmek için satıra tıkla': 'Click a row to change it',
    // hub search
    'Ara ya da yazmaya başla': 'Search or start typing', 'Ara': 'Search', 'Araç, ayar ya da sunucu ara…': 'Search tools, settings and servers…', 'Kontroller': 'Controls', 'Sayfalar': 'Pages',
    'Görünüm': 'Appearance', 'Tuşları gör ve değiştir': 'See and change the keys', 'Claude Oturumları': 'Claude Sessions', 'Sonuç Yok': 'No Results', 'Başka bir kelime dene': 'Try another word',
    'Kısayol ara…': 'Search shortcuts…', 'Kısayol ara': 'Search shortcuts', 'Temizle': 'Clear', 'Tuşlara Bas…': 'Press Keys…',
    'Kaldır': 'Remove', 'Atanmadı': 'Not Assigned', 'Varsayılana Döndür': 'Reset to Default', 'şu an kullanılıyor:': 'is in use by',
    'Yine de Ata': 'Assign Anyway', 'Diğeri atanmamış olur': 'The other one is unassigned', 'Eşleşen Kısayol Yok': 'No Matching Shortcuts',
    'Başka bir kelime dene ya da tuş adı yaz: Ctrl, Cmd, Space…': 'Try another word or a key name: Ctrl, Cmd, Space…',
    'Tümünü Varsayılana Döndür': 'Reset All to Defaults', 'Bütün Kısayollar Sıfırlanır': 'Every Shortcut Is Reset', 'Onayla': 'Confirm',
    'Sola Yasla (Tekrar Bas: ⅓ · ⅔)': 'Snap Left (Press Again: ⅓ · ⅔)', 'Sağa Yasla (Tekrar Bas: ⅓ · ⅔)': 'Snap Right (Press Again: ⅓ · ⅔)',
    'Sonraki Ekrana Taşı': 'Move to Next Screen', 'Önceki Ekrana Taşı': 'Move to Previous Screen', 'İkinci Kısayol': 'Second Shortcut',
    'Ekran Kaydı': 'Screen Recording', 'Başlat / Durdur': 'Start / Stop',
    'Spotlight bu kısayolu kullanır': 'Spotlight uses this shortcut', 'Uygulama değiştirici bu kısayolu kullanır': 'The app switcher uses this shortcut',
    'Kopyala kısayolu, uygulamalarda çalışmaz olur': 'The Copy shortcut, it stops working in apps',
    'Yapıştır kısayolu, uygulamalarda çalışmaz olur': 'The Paste shortcut, it stops working in apps',
    'Kes kısayolu, uygulamalarda çalışmaz olur': 'The Cut shortcut, it stops working in apps',
    'Geri Al kısayolu, uygulamalarda çalışmaz olur': 'The Undo shortcut, it stops working in apps',
    "macOS giriş kaynağı kısayolu: Klavye Ayarları'nda kapatılmalı": 'macOS input source shortcut: switch it off in Keyboard Settings',
    'macOS ekran görüntüsü kısayolu': 'macOS screenshot shortcut',
    'Enerji': 'Energy', 'Her 10 saniyede yenilenir': 'Refreshes every 10 seconds', 'Okunuyor…': 'Reading…', 'Yenile': 'Refresh',
    'Şarj Oluyor': 'Charging', 'Pilde': 'On Battery', 'Tam Dolu': 'Fully Charged', 'Adaptörde': 'On Adapter',
    'Dolmasına': 'Full In', 'Dolma süresi hesaplanıyor…': 'Estimating time to full…', 'Kalan Süre': 'Time Left',
    'Kalan süre hesaplanıyor…': 'Estimating time left…', 'Şarj aleti takılı': 'Charger connected', 'Şarj aleti takılı, şarj beklemede': 'Charger connected, charging on hold',
    'Güç Kaynağı': 'Power Source', 'Güç Adaptörü': 'Power Adapter', 'W Adaptör': 'W Adapter', 'Anlık Güç': 'Power Now',
    'Pilden Harcanıyor': 'Drawn from Battery', 'Pile Giriyor': 'Going into Battery', 'Pil Sağlığı': 'Battery Health', 'Bakım Önerilir': 'Service Recommended',
    'Tam kapasiteye göre': 'Of design capacity', 'Şarj Döngüsü': 'Charge Cycles', 'Sıcaklık': 'Temperature', 'Sıcak': 'Hot', 'Normal': 'Normal',
    'Şarjdan Çıkalı': 'Off Charger For', 'Açık Kalma Süresi': 'Uptime', 'Son yeniden başlatmadan beri': 'Since the last restart', 'Son Uyanma': 'Last Wake',
    'Enerji Kullanan Uygulamalar': 'Apps Using Energy', 'Enerji Etkisi': 'Energy Impact',
    'Şu an belirgin enerji kullanan bir uygulama yok.': 'No app is using notable energy right now.', 'Etkinlik İzleyicisi': 'Activity Monitor',
    'gün': 'd', 'Pil ve enerji ayrıntıları': 'Battery and energy details', 'boşalır': 'to free', 'Yer Açılabilir': 'Can Be Freed',
    'Açık Kalma': 'Uptime', 'Enerji ve açık kalma süresi': 'Energy and uptime',
    'Yanıt Yok': 'No Reply',
    // ---- Clipstia capture + recorder + Videolar (capture round: shot.html, rec.hud.html, rec.html, clipboard.html Videolar)
    'Alan': 'Area', 'Pencere': 'Window', 'Kare': 'Square', 'Daire': 'Circle', 'Yakalama Biçimi': 'Capture Mode',
    'Doğrudan Al': 'Skip Editor', 'Doğrudan Al Açık': 'Skip Editor On', 'Doğrudan Al Kapalı': 'Skip Editor Off',
    'Mikrofon': 'Microphone', 'Mikrofon Açık': 'Microphone On', 'Mikrofon Kapalı': 'Microphone Off',
    'İmleç': 'Pointer', 'İmleç Kayıtta': 'Pointer Recorded', 'İmleç Gizli': 'Pointer Hidden',
    'Geri Sayım': 'Countdown', 'Geri Sayım 3 sn': 'Countdown 3 s', 'Geri Sayım Yok': 'No Countdown',
    'Dışa Aktarma': 'Export', 'Ham kayıt otomatik:': 'Raw recording saved to:', 'Kayıt Yeri:': 'Saved to:',
    'Sürükle': 'Drag', 'Tıkla': 'Click', 'Alan Seç': 'Select Area', 'Kare Seç': 'Select Square', 'Daire Seç': 'Select Circle',
    'Pencereyi Seç': 'Select Window', 'Bırakınca Hemen Al': 'Take on Release', 'Kaydı Başlat': 'Start Recording',
    'Kopyala ve Kaydet': 'Copy and Save', 'Yalnız Kaydet': 'Save Only', 'Kaydı durdurmak için': 'To stop recording, press',
    'ya da kırmızı düğme': 'or the red button', 'Düzenleyici MP4 Olarak Dışa Aktarır': 'The editor exports MP4',
    'Düzenleyici GIF Olarak Dışa Aktarır': 'The editor exports GIF', 'GIF İçin ffmpeg Gerekir': 'GIF needs ffmpeg',
    'Durdur': 'Stop', 'Silinsin mi?': 'Delete It?', 'ile durdur': 'to stop', 'Taşı': 'Move', 'Kayıt Kaydedildi': 'Recording Saved',
    'Finder’da Göster': 'Show in Finder', 'Videolar’da Aç': 'Open in Videos', 'Daire Maske': 'Circle Mask',
    'Düzenlemeler Kaybolsun mu?': 'Discard Your Edits?', 'Düzenlemeye Dön': 'Back to Editing', 'Bitti': 'Done',
    'Dışa aktardığın video duruyor. Sonradan yaptığın düzenlemeler kaybolur.': 'The video you exported stays. The edits you made after it are lost.',
    'Diskte yer kalmadı. Yer açıp yeniden dene; düzenlemelerin duruyor.': 'The disk is full. Free some space and try again; your edits are still here.',
    'Kayıt dışa aktarma için çok büyük. Ham kaydı saklayabilirsin.': 'The recording is too large to export. You can keep the raw recording.',
    'Pencere görünmüyor · bekliyor': 'Window not visible · waiting',
    'Kayıt Yarım Kalmış Olabilir': 'Recording May Be Cut Off', 'Film düzgün kapanmadı ve açılmayabilir. Dosya klasörde duruyor.': 'The movie was not closed properly and may not open. The file is in the folder.',
    'Ses Kaydedilmemiş Olabilir': 'Sound May Be Missing', 'Mikrofon izni kapalı. Sistem Ayarları › Gizlilik ve Güvenlik › Mikrofon’da Hammerspoon’u aç.': 'No microphone permission. Turn on Hammerspoon in System Settings › Privacy & Security › Microphone.',
    'Erişilebilirlik İzni Kapalı': 'No Accessibility Permission', 'Claude Code’u Açınca Yenilenir': 'Updates When You Open Claude Code',
    'Kayıt Kendiliğinden Bitti': 'Recording Ended by Itself', 'O ana kadarki kısım kaydedildi. Ekran çıkarılmış ya da izin değişmiş olabilir.': 'Everything up to that moment is saved. A display may have been removed or a permission changed.',
    'Yarım Kalan Kayıt Açılamadı': 'Unfinished Recording Cannot Be Opened', 'Kayıt sürerken Mac ya da Hammerspoon kapandı. Dosya duruyor; onarım araçları deneyebilir.': 'The Mac or Hammerspoon quit while recording. The file is kept; a repair tool may still read it.',
    'Ham kayıt Videolar’da duruyor. Yalnız dışa aktarmadığın düzenlemeler kaybolur.': 'The raw recording stays in Videos. Only the edits you have not exported are lost.',
    'Videolar': 'Videos', 'Video': 'Video', 'Kaydedildi': 'Saved', 'Konum': 'Location', 'Süre': 'Duration',
    'Henüz Ekran Kaydı Yok': 'No Screen Recordings Yet', 'Kayda Başla': 'Start Recording', 'Klasörü Aç': 'Open Folder',
    'Bu Aralıkta Video Yok': 'No Videos in This Range', 'Filtreleri Kaldır': 'Clear Filters', 'Seçili video yok': 'No video selected',
    'Yeniden Adlandır': 'Rename', 'Varsayılan Oynatıcıda Aç': 'Open in the Default Player', 'Bu video panelde oynatılamadı.': 'This video cannot play in the panel.',
    '↩ Kaydet · Esc Vazgeç': '↩ Save · Esc Cancel', 'Kopyala · ⌘C': 'Copy · ⌘C', 'Finder’da Göster · ⌘O': 'Show in Finder · ⌘O',
    'Yeniden Adlandır · ⌘R': 'Rename · ⌘R', 'Sil · ⌘⌫': 'Delete · ⌘⌫', 'Kopyalanamadı': 'Could not copy',
    'Ekran Kaydı · Tüm Ekranı Hemen Kaydet': 'Screen Recording · Record the Whole Screen Now',
    'Pastia · Videolar (Ekran Kayıtları)': 'Pastia · Videos (Screen Recordings)', 'menü çubuğundaki ● ile durdur': 'or ● in the menu bar to stop',
    // ---- recorder pause / resume, saving and failure (rec.hud.html; rec round, Aralık 2026) BEGIN
    'Duraklat': 'Pause', 'Devam Et': 'Resume', 'Bitir ve Kaydet': 'Finish and Save', 'Bitir': 'Finish', 'alttaki Bitir düğmesiyle durdur': 'stop with the Finish button below', 'Duraklatıldı': 'Paused',
    'Kaydediliyor…': 'Saving…', 'Kaydı Sil': 'Delete Recording', 'Silmek için tekrar bas': 'Press again to delete',
    'Kayıt Kaydedilemedi': 'Recording Not Saved', 'Kayıt Birleştirilemedi': 'Recording Not Joined', 'Günlüğü Kopyala': 'Copy Log',
    'Film dosyası boş kaldı. Ayrıntılar günlükte.': 'The movie file stayed empty. The log has the details.',
    "Kayıt başlamadı. Hammerspoon'un Ekran Kaydı iznini kontrol et.": "Recording did not start. Check Hammerspoon's Screen Recording permission.",
    'Bölümler Ayrı Kaydedildi': 'Parts Saved Separately',
    // ---- recorder pause / resume END
  };

  var DAYS = { 'Pazar': 'Sunday', 'Pazartesi': 'Monday', 'Salı': 'Tuesday', 'Çarşamba': 'Wednesday', 'Perşembe': 'Thursday', 'Cuma': 'Friday', 'Cumartesi': 'Saturday', 'Bugün': 'Today', 'Yarın': 'Tomorrow', 'Dün': 'Yesterday' };
  var MONTHS = { 'Ocak': 'January', 'Şubat': 'February', 'Mart': 'March', 'Nisan': 'April', 'Mayıs': 'May', 'Haziran': 'June', 'Temmuz': 'July', 'Ağustos': 'August', 'Eylül': 'September', 'Ekim': 'October', 'Kasım': 'November', 'Aralık': 'December',
    'Oca': 'Jan', 'Şub': 'Feb', 'Mar': 'Mar', 'Nis': 'Apr', 'May': 'May', 'Haz': 'Jun', 'Tem': 'Jul', 'Ağu': 'Aug', 'Eyl': 'Sep', 'Eki': 'Oct', 'Kas': 'Nov', 'Ara': 'Dec' };
  for (var dk in DAYS) if (!EN[dk]) EN[dk] = DAYS[dk];

  var N = function (s) { return parseFloat(String(s).replace(/,/g, '')); }; // "1,234" (en-GB) -> 1234
  var pl = function (n, one, many) { return n + ' ' + (N(n) === 1 ? one : many); };
  var tr = function (s) { var t = T(s); return t == null ? s : t; };
  var NUM = '(\\d[\\d,.]*)';
  var R = function (src, fn) { return [new RegExp(src), fn]; };
  // Dynamic strings: [pattern, replacement(match) -> string]. Tried after the exact table.
  var RULES = [
    // Pastia, Repostia, Panestia (studio round)
    R('^' + NUM + ' commit GitHub’a push edilmedi$', function (m) { return pl(m[1], 'commit', 'commits') + ' not pushed to GitHub'; }),
    R('^' + NUM + ' dosyada commit’lenmemiş değişiklik$', function (m) { return 'Uncommitted changes in ' + pl(m[1], 'file', 'files'); }),
    R('^(\\d+) sn önce$', function (m) { return m[1] + ' s ago'; }),
    R('^(\\d+) dk önce$', function (m) { return m[1] + ' min ago'; }),
    R('^(\\d+) sa önce$', function (m) { return m[1] + ' h ago'; }),
    R('^(\\d+) gün önce$', function (m) { return pl(m[1], 'day ago', 'days ago'); }),
    R('^(\\d+) hf önce$', function (m) { return m[1] + ' wk ago'; }),
    R('^(\\d+) ay önce$', function (m) { return m[1] + ' mo ago'; }),
    R('^(\\d+) yıl önce$', function (m) { return m[1] + ' yr ago'; }),
    // Panestia sizes: "%50 · %50 · sağda alt alta"
    R('^(%\\d+(?: · %\\d+)+)(?: · sağda (alt alta|üst üste))?$', function (m) { return m[1].replace(/%(\d+)/g, '$1%') + (m[2] ? ' · ' + (m[2] === 'alt alta' ? 'stacked' : 'in one spot') : ''); }),
    R('^%(\\d+)$', function (m) { return m[1] + '%'; }),
    R('^(\\d+) indiriliyor( · %(\\d+))?$', function (m) { return m[1] + ' downloading' + (m[3] ? ' · ' + m[3] + '%' : ''); }),
    R('^([\\d.,]+ ?[KMGT]?B)/sn$', function (m) { return m[1] + '/s'; }),
    R('^(\\d[\\d:]*(?: ?(?:sa|dk|sn))?) kaldı$', function (m) { return m[1].replace('sa', 'h').replace('dk', 'min').replace('sn', 's') + ' left'; }),
    R('^(\\d+) sa (\\d+) dk kaldı$', function (m) { return m[1] + ' h ' + m[2] + ' min left'; }),
    R('^' + NUM + ' sürüyor$', function (m) { return m[1] + ' in progress'; }),
    R('^(\\d+) dosya indirildi$', function (m) { return pl(m[1], 'file downloaded', 'files downloaded'); }),
    R('^(.+) oturumuyla dene$', function (m) { return 'Try with ' + m[1] + ' sign-in'; }),
    R('^%(\\d+) CPU$', function (m) { return m[1] + '% CPU'; }),
    R('^Claude %(\\d+)$', function (m) { return 'Claude ' + m[1] + '%'; }),
    R('^Bugün \\+%(\\d+)$', function (m) { return 'Today +' + m[1] + '%'; }),
    R('^(Bugün|Yarın|Dün|Pazartesi|Pazar|Salı|Çarşamba|Perşembe|Cumartesi|Cuma),? (\\d{1,2}[:.]\\d{2})$', function (m) { return DAYS[m[1]] + ' ' + m[2]; }),
    R('^dün (\\d\\d:\\d\\d)$', function (m) { return 'yesterday ' + m[1]; }),
    R('^(\\d{1,2}) (\\S+)( \\d{4})?$', function (m) { return MONTHS[m[2]] ? m[1] + ' ' + MONTHS[m[2]] + (m[3] || '') : null; }),
    R('^Sıfırlanma:? ([^·]+)$', function (m) { return 'Resets ' + tr(m[1]); }),
    R('^\\+%(\\d+)$', function (m) { return '+' + m[1] + '%'; }), // the pace: "+%6" next to "/sa"
    R('^' + NUM + ' [Öö]ğe$', function (m) { return pl(m[1], 'Item', 'Items'); }),
    R('^' + NUM + ' Proje$', function (m) { return pl(m[1], 'Project', 'Projects'); }),
    R('^' + NUM + ' çekirdeğin toplamı$', function (m) { return 'across all ' + m[1] + ' cores'; }),
    R('^' + NUM + ' [oO]turum$', function (m) { return pl(m[1], 'Session', 'Sessions'); }),
    R('^' + NUM + ' oturum çalışıyor$', function (m) { return pl(m[1], 'session', 'sessions') + ' running'; }),
    R('^' + NUM + ' [aA]ktif$', function (m) { return m[1] + ' Active'; }),
    R('^' + NUM + ' açık$', function (m) { return m[1] + ' open'; }),
    R('^' + NUM + ' çalışıyor$', function (m) { return m[1] + ' running'; }),
    R('^' + NUM + ' araç$', function (m) { return pl(m[1], 'tool', 'tools'); }),
    R('^' + NUM + ' kısayol$', function (m) { return pl(m[1], 'shortcut', 'shortcuts'); }),
    R('^\\+' + NUM + ' değişiklik daha$', function (m) { return '+' + pl(m[1], 'more change', 'more changes'); }),
    R('^' + NUM + ' Sunucu$', function (m) { return pl(m[1], 'Server', 'Servers'); }),
    R('^' + NUM + ' Aktif Oturum$', function (m) { return m[1] + ' Active ' + (N(m[1]) === 1 ? 'Session' : 'Sessions'); }),
    R('^' + NUM + ' değişiklik$', function (m) { return pl(m[1], 'change', 'changes'); }),
    R('^' + NUM + ' modül yüklenemedi$', function (m) { return pl(m[1], 'module', 'modules') + ' failed to load'; }),
    R('^' + NUM + ' Modül Yüklenemedi$', function (m) { return pl(m[1], 'Module', 'Modules') + ' Failed to Load'; }),
    R('^' + NUM + ' dosya$', function (m) { return pl(m[1], 'file', 'files'); }),
    R('^' + NUM + ' satır$', function (m) { return pl(m[1], 'line', 'lines'); }),
    R('^' + NUM + ' karakter$', function (m) { return pl(m[1], 'character', 'characters'); }),
    R('^' + NUM + ' kelime$', function (m) { return pl(m[1], 'word', 'words'); }),
    R('^… ve ' + NUM + ' karakter daha$', function (m) { return '… and ' + pl(m[1], 'more character', 'more characters'); }),
    R('^' + NUM + ' × ' + NUM + ' piksel$', function (m) { return m[1] + ' × ' + m[2] + ' pixels'; }),
    R('^' + NUM + ' Değişiklik$', function (m) { return pl(m[1], 'Change', 'Changes'); }),
    R('^' + NUM + ' ileride$', function (m) { return m[1] + ' ahead'; }),
    R('^' + NUM + ' geride$', function (m) { return m[1] + ' behind'; }),
    R('^' + NUM + ' Daha Göster$', function (m) { return 'Show ' + m[1] + ' More'; }),
    R('^' + NUM + ' tane daha$', function (m) { return m[1] + ' more'; }),
    R('^' + NUM + ' Push Bekliyor$', function (m) { return m[1] + ' to Push'; }),
    R('^' + NUM + ' yeni commit var$', function (m) { return pl(m[1], 'new commit', 'new commits') + ' to pull'; }),
    R('^' + NUM + ' commit push edilmedi$', function (m) { return pl(m[1], 'commit', 'commits') + ' not pushed'; }),
    R('^' + NUM + ' dosya commit’lenmedi$', function (m) { return pl(m[1], 'file', 'files') + ' not committed'; }),
    R('^son: (.+)$', function (m) { return 'last: ' + tr(m[1]); }),
    R('^' + NUM + ' repo çekilebilir; commit’lenmemiş ya da push edilmemiş değişikliği olanlar atlanır$', function (m) { return m[1] + ' can be pulled; repos with uncommitted or unpushed work are skipped'; }),
    R('^' + NUM + ' repo güncellendi(, .+)?$', function (m) { return m[1] + ' ' + (N(m[1]) === 1 ? 'repo' : 'repos') + ' updated' + (m[2] ? ', ' + tr(m[2].slice(2)) : ''); }),
    R('^' + NUM + ' atlandı: (.+?)(, .+)?$', function (m) { return m[1] + ' skipped: ' + m[2].split('; ').map(tr).join('; ') + (m[3] ? ', ' + tr(m[3].slice(2)) : ''); }),
    R('^' + NUM + ' çekilemedi(?: \\((.+)\\))?$', function (m) { return m[1] + ' failed' + (m[2] ? ' (' + tr(m[2]) + ')' : ''); }),
    R('^Çekilecek temiz repo yok, (.+)$', function (m) { return 'No clean repos to pull, ' + tr(m[1]); }),
    R('^Kontrol tamamlandı, ' + NUM + ' repo kontrol edilemedi$', function (m) { return 'Check finished, ' + m[1] + ' ' + (N(m[1]) === 1 ? 'repo' : 'repos') + ' could not be checked'; }),
    R('^(.+) zaten güncel$', function (m) { return m[1] + ' is already up to date'; }),
    R('^(.+) güncellendi$', function (m) { return m[1] + ' updated'; }),
    R('^' + NUM + ' commit$', function (m) { return pl(m[1], 'commit', 'commits'); }),
    R('^Filtreler kaldırılınca ' + NUM + ' öğe var\\.$', function (m) { return pl(m[1], 'item', 'items') + ' without filters.'; }),
    R('^Filtre kaldırılınca ' + NUM + ' proje var\\.$', function (m) { return pl(m[1], 'project', 'projects') + ' without the filter.'; }),
    // Empty-state headings (Title Case); the old sentence-case wording is still matched.
    R('^((?:“[^”]*”(?: \\+ )?)+) [Ff]iltresinde ([Ee]şleşen )?([Öö]ğe|[Pp]roje) [Yy]ok$', function (m) {
      var labels = m[1].replace(/“([^”]*)”/g, function (_, x) { return '“' + tr(x) + '”'; });
      return 'No ' + (m[2] ? 'Matching ' : '') + (/^[Öö]/.test(m[3]) ? 'Items' : 'Projects') + ' in ' + labels;
    }),
    R('^“([\\s\\S]*)” için [Ss]onuç [Yy]ok$', function (m) { return 'No Results for “' + m[1] + '”'; }),
    R('^Odak: ([^·]+)$', function (m) { return 'Focus: ' + m[1]; }),
    R('^Öndeki ([^·]+) solda$', function (m) { return m[1] + ' (front) on the left'; }),
    R('^([^·]+) %(\\d+)$', function (m) { return m[1] + ' ' + m[2] + '%'; }),
    R('^Kalınlık: ([^·]+)$', function (m) { return 'Size: ' + tr(m[1]); }),
    R('^([^·]+) bağlı değil$', function (m) { return m[1] + ' not connected'; }),
    R('^([^·]+) bağlı$', function (m) { return m[1] + ' connected'; }),
    R('^([^·]+) yanıt vermiyor$', function (m) { return m[1] + ' not responding'; }),
    R('^([^·]+) Yanıt Vermiyor$', function (m) { return m[1] + ' Not Responding'; }),
    R('^/ ([^·]+) kullanımda$', function (m) { return '/ ' + m[1] + ' in use'; }),
    R('^([^A-Za-zÀ-ɏ\\d]*)(\\d+),(\\d+) (B|KB|MB|GB|TB)$', function (m) { return m[1] + m[2] + '.' + m[3] + ' ' + m[4]; }), // "1,5 MB", "/ 16,0 GB"
    R('^(\\d+),(\\d)$', function (m) { return m[1] + '.' + m[2]; }), // decimal comma (free disk "0,4 TB")
    R('^' + NUM + ' kayıt var; filtreleri kaldırınca görünür\\.$', function (m) { return pl(m[1], 'recording', 'recordings') + ' without filters.'; }),
    R('^“([\\s\\S]*)” için Video Yok$', function (m) { return 'No Videos for “' + m[1] + '”'; }),
    R('^Birleştirilemedi, (\\d+) bölüm(?: \\((\\d+) bölüm clipdata/rec içinde\\))? · ayrıntı: last\\.log$', function (m) { return 'Could not join, ' + m[1] + ' parts' + (m[2] ? ' (' + m[2] + ' in clipdata/rec)' : '') + ' · details: last.log'; }),
    R('^“([\\s\\S]*)” Çöp Kutusu’na taşındı$', function (m) { return '“' + m[1] + '” moved to the Trash'; }),
    R('^Durdurduğun her kayıt kendiliğinden (.+?) klasörüne kaydedilir ve burada görünür\\.$', function (m) { return 'Every recording you stop is saved to ' + (m[1] === 'kayıt' ? 'the recordings folder' : m[1]) + ' on its own and shows up here.'; }),
    R('^boş · (.+) disk$', function (m) { return 'free · ' + tr(m[1]) + ' disk'; }),
    R('^(<?[\\d.,]+ [KMGT]?B) açıldı\\.$', function (m) { return tr(m[1]) + ' freed.'; }),
    R('^' + NUM + ' öğe temizlenemedi\\.$', function (m) { return pl(m[1], 'item', 'items') + ' could not be cleaned.'; }),
    R('^Son tarama:? (.+)$', function (m) { return 'Last scan ' + tr(m[1]); }),
    R('^Seçilenleri Temizle · (.+)$', function (m) { return 'Clean Selected · ' + tr(m[1]); }),
    R('^Hiçbir şey sen seçip onaylamadan silinmez\\. Her (\\d+) günde bir ve boş alan ([\\d.,]+) GB\\\'ın altına inince kendiliğinden taranır\\.$', function (m) { return 'Nothing is deleted until you pick and confirm it. It scans by itself every ' + m[1] + ' days and when free space drops below ' + m[2] + ' GB.'; }),
    R('^Hiçbir şey sen seçip onaylamadan silinmez\\. Otomatik tarama kapalı\\.$', function (m) { return 'Nothing is deleted until you pick and confirm it. Automatic scanning is off.'; }),
    R('^(\\d+)\\+ gündür dokunulmamış proje; npm install ile geri gelir$', function (m) { return 'Projects untouched for ' + m[1] + '+ days; npm install brings it back'; }),
    R('^İndirilenler · (\\d+)\\+ gündür açılmadı; Çöp Kutusu\\\'na taşınır$', function (m) { return 'Downloads · not opened for ' + m[1] + '+ days; goes to the Trash'; }),
    R('^(\\d+)\\+ gündür dokunulmamış proje; kurulum ya da derlemeyle geri gelir$', function (m) { return 'Project untouched for ' + m[1] + '+ days; an install or a build brings it back'; }),
    R('^Kurulum dosyası · (\\d+)\\+ gündür açılmadı; Çöp Kutusu\\\'na taşınır$', function (m) { return 'Installer · not opened for ' + m[1] + '+ days; goes to the Trash'; }),
    R('^(Yenileniyor|Uzaktan Kontrol) · (\\d+/\\d+)$', function (m) { return dict[m[1]] + ' · ' + m[2]; }),
    R('^“(.+)” silinsin mi\\?$', function (m) { return 'Remove “' + m[1] + '”?'; }),
    R('^' + NUM + ' worktree silinsin mi\\?$', function (m) { return 'Remove ' + pl(m[1], 'worktree', 'worktrees') + '?'; }),
    R('^' + NUM + ' Worktree’yi Sil$', function (m) { return 'Remove ' + pl(m[1], 'Worktree', 'Worktrees'); }),
    R('^Hepsini Sil \\((\\d+)\\)$', function (m) { return 'Remove All (' + m[1] + ')'; }),
    R('^GitHub’da silinmiş ' + NUM + ' yerel dal da temizlenir$', function (m) { return pl(m[1], 'local branch', 'local branches') + ' deleted on GitHub will be cleaned too'; }),
    R('^· (.+) kullanıldı$', function (m) { return '· used ' + tr(m[1]); }),
    R('^(.+) kullanıldı$', function (m) { return page !== 'projects' ? null : 'used ' + tr(m[1]); }),
    R('^Bir dalda değil, (\\d+) gündür kullanılmadı(\\. Değişiklik yok, her commit GitHub’da; silmek hiçbir işi kaybettirmez\\.)?$', function (m) { return 'Not on a branch, unused for ' + m[1] + ' days' + (m[2] ? '. No changes, every commit on GitHub; removing it loses no work.' : ''); }),
    R('^(.*?)(?:(\\d+) gündür kullanılmadı)$', function (m) { return m[1] ? null : 'Unused for ' + m[2] + ' days'; }),
    R('^(.+)\\. Değişiklik yok, her commit GitHub’da; silmek hiçbir işi kaybettirmez\\.$', function (m) { return tr(m[1]) + '. No changes, every commit on GitHub; removing it loses no work.'; }),
    R('^' + NUM + ' dosyada commit’lenmemiş değişiklik(?: var)?$', function (m) { return 'Uncommitted changes in ' + pl(m[1], 'file', 'files'); }),
    R('^(.+)\\. Önce commit’le ve push et\\.$', function (m) { return tr(m[1]) + '. Commit and push first.'; }),
    R('^Dallar ayrıştı: GitHub’da ' + NUM + ', burada ' + NUM + ' farklı commit var$', function (m) { return 'Branches diverged: ' + m[1] + ' different commits on GitHub, ' + m[2] + ' here'; }),
    R('^GitHub’da ' + NUM + ' yeni commit var$', function (m) { return pl(m[1], 'new commit', 'new commits') + ' on GitHub'; }),
    R('^klonunun ek çalışma klasörü \\(worktree\\)\\. Geçmişi ve GitHub bağlantısı ortak; dalı ve dosyaları ayrı\\.(?: Bu klonun ' + NUM + ' klasörü daha var\\.)?$', function (m) { return 'is the main clone; this is an extra working folder (worktree). They share history and the GitHub link; branch and files are separate.' + (m[1] ? ' The clone has ' + m[1] + ' more folders.' : ''); }),
    R('^(.+) klonunun ek çalışma klasörü$', function (m) { return 'Extra working folder of ' + tr(m[1]); }),
    R('^worktree klasörü var(;|\\. Her biri aynı geçmişi paylaşan ayrı bir çalışma klasörü\\.)$', function (m) { return m[1] === ';' ? 'worktree folders;' : 'worktree folders. Each is a separate working folder with the same history.'; }),
    R('^tanesi temizlenebilir\\. Her biri aynı geçmişi paylaşan ayrı bir çalışma klasörü\\.$', function (m) { return 'can be cleaned. Each is a separate working folder with the same history.'; }),
    R('^' + NUM + ' ikili dosya satır sayımına girmez$', function (m) { return pl(m[1], 'binary file', 'binary files') + ' not in the line count'; }),
    R('^yalnız burada olan dosya var: (.+)$', function (m) { return 'has a file that exists only here: ' + m[1]; }),
    R('^' + NUM + ' worktree silindi(, .+)?$', function (m) { return pl(m[1], 'worktree', 'worktrees') + ' removed' + (m[2] ? ', ' + tr(m[2].slice(2)) : ''); }),
    R('^' + NUM + ' silinemedi(?: \\((.+)\\))?$', function (m) { return m[1] + ' not removed' + (m[2] ? ' (' + tr(m[2]) + ')' : ''); }),
    R('^(.+) silindi$', function (m) { return page !== 'projects' ? null : m[1] + ' removed'; }),
    R('^(.+) oturumuyla$', function (m) { return 'with ' + m[1] + ' sign-in'; }),
    R('^Ham kayıt: (.+)$', function (m) { return 'Raw recording: ' + m[1]; }),
    R('^Bölümler duruyor: (.+)\\. Ayrıntılar günlükte\\.$', function (m) { return 'The parts are kept in ' + m[1] + '. Details are in the log.'; }),
    R('^([^:·\\s]+): (.+)$', function (m) { var t = T(m[2]); return t == null ? null : m[1] + ': ' + t; }), // "repo: reason" (pull errors)
  ];

  // ---------------------------------------------------------------- newer strings (every panel)
  var MORE = {
    "Paketler gerekince yeniden iner": "Packages download again when needed",
    "Python paketleri gerekince yeniden iner": "Python packages download again when needed",
    "Cmd + U: GitHub’daki yeni commit’leri indirir": "Cmd + U: downloads the new commits from GitHub",
    "Bu klasör diskten kaldırılır (": "This folder will be removed from the disk (",
    "Bu klasörler diskten kaldırılır (": "These folders will be removed from the disk (",
    "Önbelleği": "Cache",
    "npm Önbelleği": "npm Cache",
    "uv Önbelleği": "uv Cache",
    "pip Önbelleği": "pip Cache",
    "Homebrew İndirmeleri": "Homebrew Downloads",
    "Kurulmuş paketlerin eski indirmeleri": "Old downloads of installed packages",
    "Yarn Önbelleği": "Yarn Cache",
    "Next.js Derleyici Önbelleği": "Next.js Compiler Cache",
    "İlk derlemede yeniden oluşur": "Rebuilt on the next build",
    "Go Derleme Önbelleği": "Go Build Cache",
    "Xcode Derleme Artıkları": "Xcode Build Leftovers",
    "DerivedData: ilk derlemede yeniden oluşur": "DerivedData: rebuilt on the next build",
    "Chrome Önbelleği": "Chrome Cache",
    "Opera GX Önbelleği": "Opera GX Cache",
    "Brave Önbelleği": "Brave Cache",
    "Firefox Önbelleği": "Firefox Cache",
    "Arc Önbelleği": "Arc Cache",
    "Oturumlar ve geçmiş kalır; siteler ilk açılışta biraz yavaş yüklenir": "Sign-ins and history stay; sites load a little slower the first time",
    "Oturumlar ve geçmiş kalır": "Sign-ins and history stay",
    "Derleme Önbelleği (ccache)": "Build Cache (ccache)",
    "Cargo İndirmeleri": "Cargo Downloads",
    "Electron İndirmeleri": "Electron Downloads",
    "Bun Önbelleği": "Bun Cache",
    "node-gyp Önbelleği": "node-gyp Cache",
    "TypeScript Önbelleği": "TypeScript Cache",
    "electron-builder Önbelleği": "electron-builder Cache",
    "CocoaPods Önbelleği": "CocoaPods Cache",
    "Gradle Önbelleği": "Gradle Cache",
    "Edge Önbelleği": "Edge Cache",
    "Swift Paket Önbelleği": "Swift Package Cache",
    "Simülatör Önbelleği": "Simulator Cache",
    "Simülatör açılınca yeniden oluşur": "Rebuilt when the simulator opens",
    "npx Paketleri": "npx Packages",
    "npx ile çalışan araçlar bir sonraki açılışta yeniden iner": "Tools run with npx download again the next time",
    "pnpm Deposu": "pnpm Store",
    "Projeler çalışmaya devam eder; yeni kurulumda paketler yeniden iner": "Projects keep working; the next install downloads packages again",
    "İlk derlemede yeniden iner": "Downloads again on the next build",
    "Playwright Tarayıcıları": "Playwright Browsers",
    "npx playwright install ile geri gelir": "npx playwright install brings them back",
    "Puppeteer Tarayıcıları": "Puppeteer Browsers",
    "npx puppeteer browsers install ile geri gelir": "npx puppeteer browsers install brings them back",
    "Cypress Sürümleri": "Cypress Versions",
    "npx cypress install ile geri gelir": "npx cypress install brings them back",
    "Hugging Face Modelleri": "Hugging Face Models",
    "İndirilmiş yapay zekâ modelleri; gerekince yeniden iner": "Downloaded AI models; download again when needed",
    "iOS Aygıt Destek Dosyaları": "iOS Device Support Files",
    "iPhone yeniden bağlanınca Xcode kopyalar": "Xcode copies them again when the iPhone is connected",
    "Oturumun ve verilerin kalır; önce uygulamayı kapatman iyi olur": "Your sign-in and data stay; better to quit the app first",
    "Library/Caches klasöründe; uygulama gerekince yeniden oluşturur": "In Library/Caches; the app makes it again when needed",
    "Açık Tut · ⌘⇧P": "Keep Open · ⌘⇧P",
    "Açık Tutuluyor · ⌘⇧P": "Staying Open · ⌘⇧P",
    "Esc’e basana kadar açık kalır · Üstten tutup taşı": "Stays open until Esc · Drag it by the top bar",
    "Başka yere tıklayınca kapanır": "Closes when you click elsewhere",
    "Uygulama Güncelleme Artıkları": "App Update Leftovers",
    "Güncelleme sonrası kalan eski kurulum dosyaları": "Old installers left after updates",
    "Kalıcı olarak silinir, geri alınamaz": "Deleted for good, cannot be undone",
    "Önce tarama gerekli": "Scan first",
    "Temizlik tamamlanamadı": "The cleanup did not finish",
    "Otomatik tarama kapalı.": "Automatic scanning is off.",
    "Temizlendi.": "Cleaned.",
    "Bazıları indirilemedi": "Some failed",
    "Kalanları Tekrar Dene": "Try the Rest Again",
    "Geri alındı": "Undone",
    "Geri alınamadı": "Could not undo",
    "Dosya bulunamadı": "File not found",
    "GIF düzenlenemez: önce kaydı aç": "A GIF cannot be edited: open the recording first",
    "Video panoya kopyalandı": "Video copied",
    "Ad boş olamaz": "The name cannot be empty",
    "Bu adda bir video var": "A video with this name exists",
    "Yeniden adlandırıldı": "Renamed",
    "Yeniden adlandırılamadı": "Could not rename",
    "İndirme modülü yüklenemedi": "The download module did not load",
    "Başlatılamadı": "Could not start",
    "Bu bir video bağlantısı değil": "This is not a video link",
    "Kopyalanamadı": "Could not copy",
    "Öğe okunamadı": "Could not read the item",
    "Tarayıcı ve Teams Sağda": "Browser and Teams on the Right",
    "worktree değil": "not a worktree",
    "durum okunamadı": "could not read its status",
    "GitHub ile karşılaştırılamadı": "could not compare with GitHub",
    "durumu hesaplanıyor": "its status is being checked",
    "Dalı GitHub’da silinmiş (PR birleşmiş ya da kapanmış olabilir)": "Its branch is deleted on GitHub (the PR may be merged or closed)",
    "dal da silinir": "branch too",
    "ana klon": "main clone",
    "ana klonu ve GitHub’daki her şey olduğu gibi kalır.": "(the main clone) and everything on GitHub stay as they are.",
    "Commit’lenmemiş değişiklik yok": "No uncommitted changes",
    "Her commit GitHub’da; hiçbir iş kaybolmaz": "Every commit is on GitHub; no work is lost",
    "Yerel dallar yerinde kalır": "Local branches stay",
    "Silmeden hemen önce her klasör yeniden kontrol edilir; bir şey değiştiyse o klasör atlanır": "Every folder is checked again right before removal; one that changed is skipped",
    "Worktree’yi Sil": "Remove Worktree",
    "Bütün projeler": "All projects",
    "Kaydedilmemiş dosya değişikliği olan klasörler": "Folders with uncommitted file changes",
    "Dosyalarında henüz commit’lenmemiş değişiklik olan klasörler. Commit’le ya da geri al; aksi halde bu değişiklikler yalnız bu Mac’te durur.": "Folders with uncommitted changes. Commit or discard them; until then they exist only on this Mac.",
    "Commit’lenmiş ama GitHub’a gönderilmemiş işler": "Work committed but not sent to GitHub",
    "Bu Mac’te commit’lenmiş ama GitHub’a push edilmemiş işler. Push edilene kadar yalnız burada durur; ekip göremez.": "Work committed on this Mac but not pushed. Until it is pushed it exists only here; the team cannot see it.",
    "GitHub’da bu klasörde olmayan yeni commit’ler var": "GitHub has new commits this folder does not have",
    "GitHub’da bu klasörlerde olmayan yeni commit’ler var (son uzaktan kontrole göre). Pull onları indirir; “Tümünü Çek” yalnız temiz ve ayrışmamış olanlara dokunur.": "GitHub has new commits these folders do not have (as of the last remote check). Pull downloads them; “Pull All” only touches clean folders that have not diverged.",
    "Silmesi güvenli, kullanılmayan worktree’ler": "Unused worktrees that are safe to remove",
    "Silmesi güvenli, kullanılmayan worktree’leri göster": "Show unused worktrees that are safe to remove",
    "Silmesi güvenli worktree’ler: commit’lenmemiş değişiklik yok, her commit GitHub’da, uzun süredir kullanılmıyor ya da dalı GitHub’da silinmiş. Ana klon ve diğer dallar etkilenmez.": "Worktrees that are safe to remove: no uncommitted changes, every commit on GitHub, and unused for a long time or with a branch deleted on GitHub. The main clone and other branches are not affected.",
    "dal silinmiş": "branch deleted",
    "Otomatik pull yapılamaz. GitHub Desktop’ta birleştir (merge ya da rebase), sonra push et.": "It cannot be pulled automatically. Combine them in GitHub Desktop (merge or rebase), then push.",
    "Pull bunları indirir; commit’lenmemiş değişiklik aynı dosyalara dokunuyorsa git durdurur, hiçbir şey kaybolmaz.": "Pull downloads them; if uncommitted changes touch the same files git stops, and nothing is lost.",
    "Pull bunları bu klasöre indirir (yalnız ileri sarma, birleştirme yapmaz). Aşağıda neler geleceği listeleniyor.": "Pull brings them into this folder (fast-forward only, no merging). What will arrive is listed below.",
    "Güncel ve temiz": "Up to date and clean",
    "Son kontrole göre GitHub ile aynı; commit’lenmemiş değişiklik yok.": "Same as GitHub at the last check; no uncommitted changes.",
    "Commit’lenmemiş değişiklik yok.": "No uncommitted changes.",
    "Dalı GitHub’da silinmiş": "Its branch is deleted on GitHub",
    "Genelde PR birleşince olur. İş GitHub’daysa bu klasör artık gerekmeyebilir.": "Usually this follows a merged PR. If the work is on GitHub, this folder may no longer be needed.",
    "Bir dalda değil (detached HEAD)": "Not on a branch (detached HEAD)",
    "Bir dalda değil": "Not on a branch",
    "Belli bir commit açık. Burada yapılan yeni commit’ler bir dala ait olmaz; çalışacaksan önce dal oluştur.": "A single commit is checked out. New commits made here belong to no branch; create one before you work.",
    "Yalnız merge commit’leri geliyor.": "Only merge commits will arrive.",
    "GitHub’da Olup Burada Olmayan": "On GitHub, Not Here",
    "Pull ile Gelecek": "Arrives With Pull",
    "Silinebilir mi, hesaplanıyor…": "Checking whether it can be removed…",
    "Silinemez:": "Cannot be removed:",
    "Temizlenebilir:": "Can be cleaned:",
    "Güvenle silinebilir": "Safe to remove",
    "(değişiklik yok, her commit GitHub’da) ama yakın zamanda kullanılmış.": "(no changes, every commit on GitHub), but it was used recently.",
    "Bu klona bağlı": "This clone has",
    "tanesi temizlenebilir": "can be cleaned",
    "Temizlenebilirleri Göster": "Show Cleanable",
    "yeni dosyaların satırları sayılmaz": "lines of new files are not counted",
    "Yeni dosyaların satırları sayılmaz": "Lines of new files are not counted",
    "Enter: seçili projeyi VS Code’da açar": "Enter: opens the selected project in VS Code",
    "Option + Enter: projede Terminal açıp Claude Code başlatır": "Option + Enter: opens Terminal in the project and starts Claude Code",
    "Cmd + Enter: projede Terminal açar": "Cmd + Enter: opens Terminal in the project",
    "Cmd + C: klasör yolunu panoya kopyalar": "Cmd + C: copies the folder path",
    "Sayılar alınamadı": "Could not get the numbers",
    "Ayrıntı Hammerspoon konsolunda (status: dev-stats).": "Details are in the Hammerspoon console (status: dev-stats).",
    "Commit ve satır sayıları hesaplanıyor…": "Counting commits and lines…",
    "İlk hesap birkaç saniye sürer; sonra anında gelir.": "The first count takes a few seconds; later ones are instant.",
    "Yol kopyalandı": "Path copied",
    "Uzaktan Kontrol": "Remote Check",
    "Yenileniyor": "Refreshing",
    "Bölümü Kapat": "Turn Section Off",
    "Bölümü Aç": "Turn Section On",
    "Ayarlamak için zaman çizelgesinde bir bölüm seç.": "Pick a section on the timeline to adjust it.",
    "Henüz yakınlaştırma yok.": "No zooms yet.",
    "Dışa aktarma tamamlanamadı. Ham kaydı saklayabilirsin.": "The export did not finish. You can keep the raw recording.",
  };

  // ---------------------------------------------------------------- lookup
  var page = null, dict = EN, cache = new Map(), outs = new Set();
  function setPage(p) {
    page = p; dict = Object.assign({}, MORE, EN, PAGE_EN[p] || {}, EXTRA);
    cache.clear();
  }
  setPage(null);
  W.NB_I18N = {
    lang: 'en',
    add: function (map) { for (var k in map) EXTRA[k] = map[k]; setPage(page); if (D.body) walk(D.body, 0); },
    t: function (s) { return tr(String(s)); },
  };

  var trUpper = function (s) { return upLoc.call(s, 'tr'); };
  var titleCase = function (s) { return s.split(' ').map(function (w) { return w ? trUpper(w.charAt(0)) + w.slice(1) : w; }).join(' '); };
  // "All Good" -> "All good"; acronyms (VPN, DEV) and names in the first word stay as they are.
  var sentenceCase = function (s) { return s.split(' ').map(function (w, i) { return i && w !== w.toUpperCase() ? w.toLowerCase() : w; }).join(' '); };

  // Split "a · b · c" at the top level only (never inside parentheses); separators are kept.
  function splitDots(s) {
    var parts = [], depth = 0, last = 0;
    for (var i = 0; i < s.length; i++) {
      var c = s[i];
      if (c === '(') depth++;
      else if (c === ')') depth = Math.max(0, depth - 1);
      else if (c === '·' && !depth) {
        var a = i, b = i + 1;
        while (a > last && s[a - 1] === ' ') a--;
        while (b < s.length && s[b] === ' ') b++;
        parts.push(s.slice(last, a), s.slice(a, b)); last = b; i = b - 1;
      }
    }
    if (!parts.length) return null;
    parts.push(s.slice(last));
    return parts;
  }

  var depth = 0;
  function T(s) {
    if (!s) return null;
    if (cache.has(s)) return cache.get(s);
    if (outs.has(s) || depth > 6) return null;
    depth++;
    var r = null;
    try { r = lookup(s); } finally { depth--; }
    if (r === s) r = null;
    if (cache.size > 4000) cache.clear();
    cache.set(s, r);
    if (r != null) outs.add(r);
    return r;
  }
  function lookup(s) {
    if (Object.prototype.hasOwnProperty.call(dict, s)) return dict[s];
    if (!/[A-Za-zÀ-ɏ%]/.test(s) && !/^\d+,\d/.test(s)) return null;
    for (var i = 0; i < RULES.length; i++) {
      var m = RULES[i][0].exec(s);
      if (m) { var v = RULES[i][1](m); if (v != null) return v; }
    }
    var parts = splitDots(s);
    if (parts) {
      var changed = false;
      for (var j = 0; j < parts.length; j += 2) {
        if (!parts[j]) continue;
        var t = T(parts[j]);
        if (t != null) { parts[j] = t; changed = true; }
      }
      return changed ? parts.join('') : null;
    }
    var pm = /^(.+?) \(([^()]+)\)$/.exec(s); // "Kopyala (⌘C)"
    if (pm) { var pt = T(pm[1]); if (pt != null) return pt + ' (' + pm[2] + ')'; }
    var em = /^([\s\S]+?)([.:])$/.exec(s); // trailing full stop / colon
    if (em) { var et = T(em[1]); if (et != null) return et + em[2]; }
    if (/ \S/.test(s)) { // sentence case ("Her şey yolunda") -> look up the title case form
      var tc = titleCase(s);
      if (tc !== s) { var tt = T(tc); if (tt != null) return sentenceCase(tt); }
    }
    return null;
  }

  // ---------------------------------------------------------------- where not to translate
  // 1 = skip the subtree (user data), 2 = exact table entries only (mixed UI + user data).
  var BASE_SKIP = 'script,style,textarea,input,select,code,pre,kbd,svg,mark,[contenteditable]';
  var FIELDS = 'input,textarea,select'; // their values are user data, their placeholders are not
  var dtIs = function (el, names) { var dt = el.previousElementSibling; return dt && names.indexOf(dt.textContent.trim()) >= 0; };
  var PAGES = {
    // Pastia: item titles and the preview text are clipboard contents. Image/screenshot rows show a
    // UI fallback title ("Görsel"), so those titles allow exact entries.
    clip: { sel: '.dk .nm,.ti,.pv-text,.pv-code ol,.pv-url,.pv-big,dd', mode: function (el) {
      if (el.matches('dd')) return dtIs(el, ['Ad', 'Kaynak', 'Name', 'Source']) ? 1 : 0;
      if (el.matches('.ti')) { var row = el.closest('.row'); return row && row.querySelector('[data-tid]') ? 2 : 1; }
      return 1;
    } },
    // Repostia: names, paths, commit subjects, PR titles, repos, authors, branch.
    projects: { sel: '.ti,.pv-name,.pv-path,.commit .s,.pt,.rp,.av,.a b,dd,.br,.who', mode: function (el) {
      if (el.matches('dd')) return dtIs(el, ['Dal', 'Branch']) ? 1 : 0;
      return 1;
    } },
    // Panestia: the focused window (app + title) and app names in the previews.
    layouts: { sel: '#target,#target b,.win b,.app-ic,.eyebrow em', mode: function (el) { return el.id === 'target' || el.tagName === 'EM' ? 2 : 1; } },
    // Hub: launcher title, host, process names, session names, dev server commands.
    hub: { sel: '.lt,.hostin,.pn,.ss-tx b,.pp small,.drow b', mode: function (el) { return el.matches('.drow b') ? 2 : 1; } },
    shot: { sel: '#editor,#pill', mode: function () { return 1; } },
  };
  function detect() {
    if (!D.body) return;
    var p = D.getElementById('stage') ? 'shot' : D.getElementById('scroll') ? 'hub' : D.getElementById('sorts') ? 'projects'
      : D.getElementById('times') ? 'clip' : D.getElementById('target') ? 'layouts' : null;
    if (p) setPage(p);
  }
  function localMode(el) {
    if (el.matches(BASE_SKIP)) return 1;
    var P = page && PAGES[page];
    return P && el.matches(P.sel) ? P.mode(el) : 0;
  }
  function modeOf(el) {
    var m = 0;
    for (var e = el; e && e.nodeType === 1; e = e.parentElement) { var x = localMode(e); if (x > m) m = x; if (m === 1) break; }
    return m;
  }

  // ---------------------------------------------------------------- DOM
  var ATTRS = ['placeholder', 'title', 'aria-label', 'data-tip', 'data-label', 'alt'];
  var changedAny = false;
  function exactOnly(s) { return Object.prototype.hasOwnProperty.call(dict, s) ? dict[s] : null; }
  function text(node, mode) {
    var v = node.data, s = v.trim();
    if (!s || s.length > 400) return;
    var t = mode === 2 ? exactOnly(s) : T(s);
    if (t == null || t === s) return;
    var lead = v.slice(0, v.indexOf(s)), trail = v.slice(v.indexOf(s) + s.length);
    node.data = lead + t + trail; changedAny = true;
  }
  function attr(el, name, mode) {
    var v = el.getAttribute(name);
    if (!v) return;
    var s = v.trim(), t = mode === 2 ? exactOnly(s) : T(s);
    if (t != null && t !== s) { el.setAttribute(name, t); changedAny = true; }
  }
  function attrs(el, mode) {
    if (!el.hasAttributes()) return;
    for (var i = 0; i < ATTRS.length; i++) if (el.hasAttribute(ATTRS[i])) attr(el, ATTRS[i], mode);
  }
  // Attributes are translated even inside user-data containers (tooltips on rows are UI), except on
  // the skipped elements' own data; text only where the mode allows it.
  function walk(node, mode) {
    if (node.nodeType === 3) { if (mode !== 1) text(node, mode); return; }
    if (node.nodeType !== 1) return;
    var lm = localMode(node), m = lm > mode ? lm : mode;
    if (lm === 1 && node.matches(BASE_SKIP)) { if (node.matches(FIELDS)) attrs(node, mode); return; }
    attrs(node, m === 1 ? 2 : m);
    for (var c = node.firstChild; c; c = c.nextSibling) walk(c, m);
  }
  function process(records) {
    if (!page) detect();
    changedAny = false;
    for (var i = 0; i < records.length; i++) {
      var r = records[i], tg = r.target;
      if (r.type === 'childList') {
        if (!r.addedNodes.length) continue;
        var pm = modeOf(tg.nodeType === 1 ? tg : tg.parentElement);
        for (var j = 0; j < r.addedNodes.length; j++) { var n = r.addedNodes[j]; if (n.parentNode === tg) walk(n, pm); }
      } else if (r.type === 'characterData') {
        var pe = tg.parentElement;
        if (pe) { var cm = modeOf(pe); if (cm !== 1) text(tg, cm); }
      } else if (r.type === 'attributes' && tg.nodeType === 1) {
        var am = modeOf(tg); attr(tg, r.attributeName, am === 1 ? 2 : am);
      }
    }
    // Hub: the panel reports its height right after rendering; English text can wrap differently.
    if (changedAny && typeof W.postSize === 'function') { try { W.postSize(); } catch (e) {} }
  }
  var mo = new MutationObserver(function (recs) {
    process(recs);
    mo.takeRecords(); // drop the records our own edits just produced
  });
  mo.observe(D.documentElement, { childList: true, subtree: true, characterData: true, attributes: true, attributeFilter: ATTRS });
  D.addEventListener('DOMContentLoaded', function () {
    detect();
    if (D.body) walk(D.body, 0);
    mo.takeRecords();
  });

  // CSS-generated text (::before content) cannot be reached through the DOM.
  var st = D.createElement('style');
  st.textContent = 'html #preview:empty::before{content:"Nothing selected"}';
  (D.head || D.documentElement).appendChild(st);
})();
