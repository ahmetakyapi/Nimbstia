-- English toasts and notifications (native.lua): every fixed Turkish text a module shows has an English
-- form, sentences around a number or a name are translated, unknown text is left alone.
assert(not hs, "run in standalone Lua")
local config = { language = "en" }
package.loaded.config = config
local N = require("native")
local cases = {
  ["Pil %20 altında: önce şarja tak"] = "Battery below 20%: plug it in first",
  ["Mac uyanık · 15:30 saatine kadar"] = "Mac awake · until 15:30",
  ["Pil %9: %10 sınırına inildi. Şarja tak; Mac artık normal uyuyabilir."] = "Battery at 9%, the limit is 10%. Plug it in; the Mac can sleep normally again.",
  ["Uyanık Tut 2 sa 5 dk'dır açık"] = "Keep Awake On for 2 h 5 min",
  ["Disk dolmak üzere · 9,5 GB boş"] = "Disk Almost Full · 9.5 GB free",
  ["Kaydedildi + panoda: ~/x (100%).png"] = "Saved + copied: ~/x (100%).png",
  ["Sonuç panoda: şu metin"] = "Copied: şu metin",
  ["VPN bağlı · db erişilebilir"] = "VPN connected · db reachable",
  ["Kayıt Sürüyor · 01:12"] = "Recording · 01:12",
  ["12 karakter · 2 kelime · 1 satır"] = "12 characters · 2 words · 1 lines",
  ["Çağrı"] = "Çağrı",
  ["Sonuç panoda: Kayıt bulunamadı"] = "Copied: Kayıt bulunamadı",
  ["Kapat · Nasıl yapılır.mp4"] = "Kapat · Nasıl yapılır.mp4",
}
for tr, en in pairs(cases) do assert(N.t(tr) == en, tr .. " → " .. N.t(tr)) end

local CARD = { ["Kayıt Yarım Kalmış Olabilir"] = true, ["Ses Kaydedilmemiş Olabilir"] = true, ["Kayıt Kaydedilemedi"] = true, ["Kayıt Birleştirilemedi"] = true, ["Bölümler Ayrı Kaydedildi"] = true,
  ["Kayıt Kendiliğinden Bitti"] = true, ["Yarım Kalan Kayıt Açılamadı"] = true } -- rec.hud.html, i18n.js
local missing = {}
for _, f in ipairs({ "init", "status", "update", "clamshell", "diskcare", "saver", "layouts", "shot", "rec", "clipboard", "tools", "panel" }) do
  for line in io.lines(f .. ".lua") do
    if not line:match("^%s*%-%-") then
      for _, pat in ipairs({ 'alert%.show%("([^"]+)"[,)]', 'toast%("([^"]+)"[,)]', 'title = "([^"]+)",', 'informativeText = "([^"]+)",' }) do
        for s in line:gmatch(pat) do
          if not CARD[s] and N.t(s) == s and (s:find("[\196\197]") or s:find("ü") or s:find("ö") or s:find("ç")) then missing[#missing + 1] = f .. ": " .. s end
        end
      end
    end
  end
end
assert(#missing == 0, "no English for:\n" .. table.concat(missing, "\n"))

local shown
hs = { alert = { show = function(t) shown = t end }, notify = { new = function(fn, o) return o or fn end } }
N.start(); N.start()
hs.alert.show("Tek ekran var"); assert(shown == "Only one display")
local n = hs.notify.new(function() end, { title = "İndirildi", informativeText = "Çay demleme" })
assert(n.title == "Downloaded" and n.informativeText == "Çay demleme")
config.language = "tr"
assert(N.t("Tek ekran var") == "Tek ekran var")
print("English toasts and notifications OK")
