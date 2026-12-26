-- English for the text macOS draws itself: toasts, notifications, the recording menu, the two pickers.
-- The panels are translated by i18n.js. The code is written in Turkish; N.t(text) returns the English form
-- when config.language is "en", and anything it does not know unchanged (names, git's own messages).
local N = {}

function N.english()
  local ok, C = pcall(require, "config")
  return ok and type(C) == "table" and C.language == "en"
end

local EN = {
  -- hub, VPN, Uyanık Tut
  ["Nimbstia hazır · menü çubuğundaki simgeye tıkla"] = "Nimbstia is ready · click its menu bar icon",
  ["VPN bağlanamadı"] = "The VPN did not connect", ["VPN bağlantısı kesilemedi"] = "The VPN did not disconnect",
  ["VPN hizmeti bulunamadı"] = "VPN service not found", ["VPN bağlandı"] = "VPN connected",
  ["VPN bağlı"] = "VPN connected", ["VPN kapalı"] = "VPN off",
  ["⚠︎ VPN bağlantısı koptu"] = "⚠︎ VPN connection lost", ["⚠︎ VPN rotası kayboldu"] = "⚠︎ VPN route lost",
  ["Hammerspoon için Erişilebilirlik izni kapalı"] = "Accessibility is off for Hammerspoon",
  ["Bu bağlantıyla bağlan ve hatırla"] = "Connect with this one and remember it", ["Hangi VPN bağlantısı?"] = "Which VPN connection?",
  ["FortiClient şifreni bekliyor · yazıp Connect’e bas"] = "FortiClient needs your password · type it and press Connect",
  ["FortiClient’te bağlantıyı seçip Connect’e bas"] = "Pick the connection in FortiClient and press Connect",
  ["FortiClient açıldı · bağlantıyı oradan başlatın"] = "FortiClient is open · connect from there",
  ["Tailscale komutu bulunamadı"] = "Tailscale command not found",
  ["Tunnelblick için profile ayarı gerekli"] = "Tunnelblick needs the profile setting", ["Tunnelblick yanıt vermedi"] = "Tunnelblick did not answer",
  ["Mac uyanık tutuluyor"] = "Keeping the Mac awake", ["Uyanık Tut kapandı · Harici ekranla kapak kapalı çalışır"] = "Keep Awake is off · still runs closed with the external display",
  ["Mikrofon izni kapalı · Ses kaydedilmeyebilir"] = "No microphone permission · sound may be missing",
  ["Kaydedilen ekran değişti · Kaydı bitir, yeni kayıt başlat"] = "The recorded display changed · finish this recording and start a new one",
  ["Ekran Kaydı izni kapalı · Sistem Ayarları › Gizlilik ve Güvenlik"] = "No Screen Recording permission · System Settings › Privacy & Security",
  ["Ekran Kaydı izni kapalı: görüntüde pencereler eksik olabilir"] = "No Screen Recording permission: windows may be missing in the picture",
  ["Uyku normale döndü"] = "Normal sleep is back",
  ["Uyanık Tut"] = "Keep Awake", ["Uyanık Tut kapatıldı"] = "Keep Awake Turned Off", ["Uyanık Tut Kapatıldı"] = "Keep Awake Turned Off",
  ["Süre doldu. Mac artık normal uyuyabilir."] = "Time is up. The Mac can sleep normally again.",
  ["Hâlâ gerekiyor mu? Gerekmiyorsa kapatalım."] = "Still needed? If not, turn it off.",
  ["Kapat"] = "Turn Off", ["Açık Kalsın"] = "Keep It On",
  ["Mikrofon kullanılamıyor"] = "Microphone unavailable", ["Mikrofon durumu değiştirilemedi"] = "Could not switch the microphone",
  ["🎙̸  Mikrofon KAPALI"] = "🎙̸  Microphone MUTED", ["🎙  Mikrofon açık"] = "🎙  Microphone on",
  ["Sunucu durumu doğrulanamadı"] = "Could not verify the server", ["Sunucu durdurulamadı"] = "Could not stop the server",
  ["Sunucu hâlâ çalışıyor"] = "The server is still running", ["Sunucu durduruldu"] = "Server stopped",
  ["Sunucu değişti · liste yenilendi"] = "The server changed · list refreshed",
  ["Güncelleme sürüyor"] = "Update in progress", ["Güncelleme kontrolü sürüyor"] = "Already checking for updates",
  ["Önce Clipstia işlemini tamamla"] = "Finish with Clipstia first", ["Önce video indirmesi bitsin"] = "Let the video download finish first",
  ["Güncelleme hazır · işin bitince Yeniden Yükle’ye bas"] = "Update ready · press Reload when you are done",
  ["Kapak kapalıyken çalışmak için kurulum gerekli: scripts/clamshell-setup.sh"] = "Working with the lid closed needs setup: scripts/clamshell-setup.sh",
  ["Güvenle silinebilecek büyük bir şey bulunamadı. Depolama Ayarları'na göz atmak için tıkla."] = "Nothing big can be removed safely. Click to look at Storage Settings.",
  ["Ekran koruyucu açılamadı"] = "Could not start the screen saver",
  -- windows
  ["Tek ekran var"] = "Only one display", ["Panoda · ⌘V ile yapıştır"] = "Copied · press ⌘V to paste", ["Geri alınacak yerleşim yok"] = "No layout to undo", ["Yerleşim geri alındı"] = "Layout undone",
  ["Yan yana koymak için iki pencere gerekiyor"] = "Side by side needs two windows", ["Bazı pencereler açılamadı"] = "Some windows did not open",
  ["Yerleştirilecek pencere yok"] = "No window to place",
  -- Clipstia
  ["Ekran görüntüsü kaydedilemedi"] = "Could not save the screenshot", ["Ekran görüntüsü alınamadı"] = "Could not take the screenshot",
  ["Ekran görüntüsü kaydedilemedi · zaman aşımı"] = "Could not save the screenshot · timed out",
  ["Ekran görüntüsü aracı açılamadı"] = "Could not open the screenshot tool", ["Görüntü işlenemedi"] = "Could not process the image",
  ["Görsel açılamadı"] = "Could not open the image", ["Kaydedilemedi · boş disk alanını kontrol et"] = "Not saved · check the free disk space",
  ["Panoda · dosya kaydedilemedi, klasörü ve boş alanı kontrol et"] = "Copied · the file was not saved, check the folder and free space",
  ["Kayıt uykuda duraklatıldı · Sürdür ya da bitir"] = "Recording paused by sleep · resume or finish it",
  ["Önce açık dışa aktarma bitsin"] = "Let the open export finish first", ["Önce açık düzenlemeyi bitir ya da kapat"] = "Finish or close the open edit first",
  ["Kayıt klasöre taşınamadı · dosya Finder'da gösteriliyor"] = "Could not move the recording to its folder · showing the file in Finder",
  ["Ham kayıt saklanamadı · Boş alanı kontrol et"] = "Could not keep the raw recording · check the free space",
  ["Önce ekran kaydını bitir"] = "Finish the screen recording first",
  ["Ekran Kaydı"] = "Screen Recording", ["Ekran Resmi"] = "Screenshot", ["Bölüm"] = "Part", -- file names
  ["Ekran Kaydı Kaydedildi"] = "Screen Recording Saved", ["Finder'da Göster"] = "Show in Finder", ["Kopyalanamadı"] = "Could not copy",
  ["Günlük bulunamadı"] = "Log not found", ["En uzun kayıt süresine ulaşıldı: kaydediliyor"] = "Longest recording reached: saving",
  ["En uzun kayıt süresine ulaşıldı"] = "Longest recording reached", ["Kayıt alanı çok küçük"] = "The recording area is too small",
  ["Kayıt klasöre taşınamadı: düzenleyicide açılıyor"] = "Could not move the recording to its folder: opening it in the editor",
  ["Kayıt silindi"] = "Recording deleted", ["Ham kayıt saklanamadı"] = "Could not keep the raw recording", ["Kayıt açılamadı"] = "Could not open the recording",
  ["Ham kayıt klasöre yazılamadı · dosya Finder'da gösteriliyor"] = "The folder could not be written · showing the raw file in Finder",
  ["Yarım kalan ekran kaydı kurtarıldı · Pastia › Videolar"] = "Recovered an interrupted recording · Pastia › Videos",
  ["Kaydediliyor…"] = "Saving…", ["Devam Et"] = "Resume", ["Duraklat"] = "Pause", ["Bitir ve Kaydet"] = "Finish and Save", ["Vazgeç"] = "Discard",
  ["Kaydı Sil"] = "Delete Recording", ["Silmeyi Onayla"] = "Confirm Delete",
  ["Esc vazgeç · ↩ hemen başla"] = "Esc cancels · ↩ starts now", ["alttaki Bitir düğmesiyle durdur"] = "Stop with the Finish button below",
  -- Pastia
  ["iCloud’dan indiriliyor · Birazdan yeniden dene"] = "Downloading from iCloud · Try again shortly",
  ["Görsel geçmişe eklenemedi · Boş alanı kontrol et"] = "Could not add the image to the history · Check the free space",
  ["Öğe okunamadı"] = "Could not read the item", ["İndirildi"] = "Downloaded", ["Videolar'da Aç"] = "Open in Videos",
  ["İndirilemedi · ayrıntı Pastia'da"] = "Download failed · details in Pastia",
  ["Video bağlantısı yok · tarayıcıda videonun sayfasını aç ya da bağlantıyı kopyala"] = "No video link · open the video's page in a browser or copy its link",
  -- text tools
  ["Dönüştürücü çalışmadı"] = "The converter did not run", ["Üretici seç…"] = "Choose a generator…", ["Şablon seç…"] = "Choose a snippet…",
  ["Jira adresi ayarlı değil: config.local.lua → jiraBase"] = "No Jira address: config.local.lua → jiraBase",
  ["Seçimde ya da panoda Jira anahtarı yok"] = "No Jira key in the selection or on the clipboard",
  ["Bu şablon hatalı: snippets.lua"] = "This snippet has an error: snippets.lua",
  ["JSON biçimlendir"] = "Format JSON", ["JSON sıkıştır (tek satır)"] = "Minify JSON (one line)", ["JWT çöz (header + payload)"] = "Decode JWT (header + payload)",
  ["Zaman damgası → tarih (İstanbul)"] = "Timestamp → date (Istanbul)", ["Tarih → zaman damgası (sn)"] = "Date → timestamp (s)",
  ["Base64 çöz"] = "Decode Base64", ["Base64 kodla"] = "Encode Base64", ["URL çöz"] = "Decode URL", ["URL kodla"] = "Encode URL",
  ["URL parametrelerini aç"] = "Expand URL parameters", ["Hex çöz"] = "Decode hex", ["BÜYÜK HARF"] = "UPPERCASE", ["küçük harf"] = "lowercase",
  ["Baş Harfler Büyük"] = "Title Case", ["Boşlukları temizle"] = "Trim spaces", ["Tek satıra indir"] = "Join into one line",
  ["Satırları sırala"] = "Sort lines", ["Tekrarlanan satırları sil"] = "Remove duplicate lines", ["Satırları virgülle birleştir"] = "Join lines with commas",
  ["SQL IN listesi"] = "SQL IN list", ["Say: karakter / kelime / satır"] = "Count: characters / words / lines",
  ["Şimdiki zaman damgası (sn)"] = "Timestamp now (s)", ["Şimdi (ISO 8601)"] = "Now (ISO 8601)", ["Bugünün tarihi"] = "Today's date",
}

-- Sentences around a number or a name. %1, %2… are the captures; a function may translate a part itself.
local RULES = {
  -- these carry the user's own text or a file name to the end: they come first
  { "^Sonuç panoda: (.*)$", "Copied: %1" },
  { "^Kaydedildi, panoya kopyalanamadı · (.+)$", "Saved, but not copied · %1" },
  { "^Kaydedildi %+ panoda: (.+)$", "Saved + copied: %1" }, { "^Kaydedildi: (.+)$", "Saved: %1" }, { "^Kaydedilemedi: (.+)$", "Not saved: %1" },
  { "^Pil %%(%d+) altında: önce şarja tak$", "Battery below %1%%: plug it in first" },
  { "^Mac uyanık · (.+) saatine kadar$", "Mac awake · until %1" },
  { "^Pil %%(%d+): %%(%d+) sınırına inildi%. Şarja tak; Mac artık normal uyuyabilir%.$", "Battery at %1%%, the limit is %2%%. Plug it in; the Mac can sleep normally again." },
  { "^Pil azalıyor %(%%(%d+)%)$", "Battery Getting Low (%1%%)" },
  { "^Uyanık Tut %%(%d+)'de kendiliğinden kapanır%. Şarja takarsan açık kalır%.$", "Keep Awake turns itself off at %1%%. Plug in to keep it on." },
  { "^Süre (%d+:%d+) itibarıyla dolacak%.$", "Time runs out at %1." },
  { "^Kapak kapalı, pilde %(%%(%d+)%)%. Çantadaysa ısınır%.$", "Lid closed, on battery (%1%%). In a bag it gets hot." },
  { "^Uyanık Tut (.+)'dır açık$", function(d) return "Keep Awake On for " .. (d:gsub("sa", "h"):gsub("dk", "min")) end },
  { "^VPN işlemi başarısız · (.+)$", "VPN action failed · %1" },
  { "^(.+) açıldı · bağlantıyı oradan yönetin$", "%1 is open · manage the connection there" },
  { "^⚠︎ (.+) sunucusuna erişilemiyor$", "⚠︎ %1 cannot be reached" },
  { "^(.+) sunucusuna erişim geri geldi$", "%1 can be reached again" },
  { "^([^\194]+) erişilebilir$", "%1 reachable" }, { "^([^\194]+) erişilemiyor$", "%1 not reachable" },
  { "^(.+) bulunamadı$", "%1 not found" },
  { "^Nimbstia Güncellendi · (%d+) Değişiklik$", function(n) return "Nimbstia Updated · " .. n .. (n == "1" and " Change" or " Changes") end },
  { "^⚠︎ Hammerspoon: (%d+) modül yüklenemedi %(konsola bak%)$", "⚠︎ Hammerspoon: %1 module(s) failed to load (see the console)" },
  { "^Kapatılıyor · (.+)$", "Quitting · %1" }, { "^Panel açılamadı · (.+)$", "Could not open the panel · %1" },
  { "^Disk dolmak üzere · (.+) GB boş$", function(g) return "Disk Almost Full · " .. (g:gsub(",", ".")) .. " GB free" end },
  { "^Disk Temizliği · (.+) GB açılabilir$", function(g) return "Disk Cleanup · " .. (g:gsub(",", ".")) .. " GB can go" end },
  { "^(.+) GB güvenle temizlenebilir%. Göz atmak için tıkla; hiçbir şey sormadan silinmez%.$",
    function(g) return (g:gsub(",", ".")) .. " GB can be removed safely. Click to look; nothing is deleted without asking." end },
  { "^Bu bölüm kaydedilemedi · Ayrıntı: (.+)$", "This part was not saved · Details: %1" },
  { "^Kayıt başlatılamadı · Ayrıntı: (.+)$", "Could not start recording · Details: %1" },
  { "^Kayıt sürdürülemedi · Ayrıntı: (.+)$", "Could not resume recording · Details: %1" },
  { "^(.+) ya da alttaki Bitir düğmesiyle durdur$", "Stop with %1 or the Finish button below" },
  { "^Duraklatıldı · (.+)$", "Paused · %1" }, { "^Kayıt Sürüyor · (.+)$", "Recording · %1" },
  { "^(%d+) video$", "%1 videos" },
  { "^snippets%.lua okunamadı: (.*)$", "Could not read snippets.lua: %1" },
  { "^Seçili metin · (%d+) karakter$", "Selected text · %1 characters" }, { "^Panodaki metin · (%d+) karakter$", "Clipboard text · %1 characters" },
  { "^(%d+) karakter · (%d+) kelime · (%d+) satır$", "%1 characters · %2 words · %3 lines" },
}

local function rule(s)
  for _, r in ipairs(RULES) do
    if s:find(r[1]) then return (s:gsub(r[1], r[2])) end
  end
end

function N.t(s)
  if type(s) ~= "string" or not N.english() then return s end
  if EN[s] then return EN[s] end
  local whole = rule(s)
  if whole then return whole end
  -- "VPN bağlı · Sunucu erişilebilir": part by part, if every part is known (a file name can hold a "·" too)
  if s:find(" · ", 1, true) then
    local out = {}
    for part in (s .. " · "):gmatch("(.-) · ") do 
      local en = EN[part] or rule(part)
      if not en then return s end
      out[#out + 1] = en
    end
    return table.concat(out, " · ")
  end
  return s
end

-- Every toast and notification passes through here, whichever module shows it.
function N.start()
  if not N.english() or N.started then return end
  N.started = true
  local show, image, new = hs.alert.show, hs.alert.showWithImage, hs.notify.new
  hs.alert.show = function(text, ...) return show(N.t(text), ...) end
  if image then hs.alert.showWithImage = function(text, ...) return image(N.t(text), ...) end end
  hs.notify.new = function(fn, attrs)
    local o = attrs
    if type(fn) == "table" then o = fn end
    if type(o) == "table" then
      for _, k in ipairs({ "title", "informativeText", "actionButtonTitle", "otherButtonTitle" }) do o[k] = N.t(o[k]) end
    end
    if attrs == nil then return new(fn) end
    return new(fn, attrs)
  end
end

return N
