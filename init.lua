-- Nimbstia: keyboard-first macOS workbench on Hammerspoon. Entry point; every feature lives in its own module.
local Keep = require("keep")

hs.autoLaunch(true)      -- Mac açılınca başlasın
hs.dockIcon(false)       -- Dock'ta görünmesin, menü çubuğunda dursun
require("hs.ipc")         -- terminalden `hs` komutuyla erişim

-- Load a module without letting one broken file take down everything else; failures are listed in the status popover.
LOAD_ERRORS = {}
local function load(name)
  local ok, mod = pcall(require, name)
  if ok then return mod end
  table.insert(LOAD_ERRORS, name .. ": " .. tostring(mod))
  print("module failed: " .. name .. ": " .. tostring(mod))
  return nil
end

-- Every shortcut goes through the hotkey registry (keys.lua): ids, labels and defaults live in the
-- Keys.define calls below and in tools.lua, and the hub's Kısayollar view rebinds them live.
Keys = load("keys")
if not Keys then
  -- keys.lua failed: bind the defaults directly so the shortcuts still work (no rebinding, no tap ones).
  Keys = { help = function() return {} end, list = function() return {} end, keys = function() return "" end }
  function Keys.define(d)
    if type(d.default) ~= "string" or d.tap then return end
    local mods, key = {}, d.default:match("([^+]+)$")
    for m in d.default:gmatch("([^+]+)%+") do table.insert(mods, m) end
    pcall(hs.hotkey.bind, mods, key, d.fn, d.release)
  end
end

-- ⌘Q: kısa basış "@" yazar (Windows'taki AltGr+Q gibi), ~1 sn basılı tutunca uygulamayı kapatır.
-- (Windows'taki Alt alışkanlığı: Mac'te ⌘ aynı yerde duruyor.)
local HOLD = 0.9
local quitTimer = nil
local quitDone = false

local function onPress()
  quitDone = false
  local origin = hs.application.frontmostApplication()
  local pid = origin and origin:pid()
  quitTimer = hs.timer.doAfter(HOLD, function()
    quitDone = true
    local app = hs.application.frontmostApplication()
    if app and app:pid() == pid then
      hs.alert.closeAll()
      hs.alert.show("Kapatılıyor · " .. app:name(), 0.8)
      app:kill()
    end
  end)
end

local function onRelease()
  if quitTimer then quitTimer:stop(); quitTimer = nil end
  if not quitDone then
    hs.eventtap.keyStrokes("@")
  end
end

Keys.define({ id = "quitHold", group = "Sistem", label = "@ Yazar (Basılı Tut: Uygulamayı Kapatır)",
  default = "cmd+q", fn = onPress, release = onRelease })

-- ⌘L / ⌃⌘L: ekranı kilitle, şifre ekranı gelsin (Windows'taki Win+L gibi).
-- ⌘L is taken globally, so apps no longer receive it (e.g. the browser address bar shortcut).
local function lock() hs.caffeinate.lockScreen() end
Keys.define({ id = "lock", group = "Sistem", label = "Ekranı Kilitle", default = "cmd+l", fn = lock })
Keys.define({ id = "lockAlt", group = "Sistem", label = "Ekranı Kilitle · İkinci Kısayol", default = "ctrl+cmd+l", fn = lock })



-- ⌃V: pano geçmişi paneli (Windows'taki Win+V gibi): metin, kopyalanan görseller ve Screenshots klasörü.
-- Ayrıntı: clipboard.lua / clipboard.html. ⌘V normal yapıştırır, dokunulmadı.
-- Toasts and pickers share one style with the panels (ui.lua).
UIStyle = load("ui")
if UIStyle then pcall(UIStyle.start) end

Clip = load("clipboard")
if Clip then
  Keys.define({ id = "pastia", group = "Araçlar", label = "Pastia · Pano Geçmişi", default = "ctrl+v", fn = function() Clip.toggle() end })
end

-- ⌃Space: pencere düzeni paneli. Düzenler ve oranlar: layouts.lua (⌥←/⌥→ ya da kartın −/+ butonları; ⌘Z geri al).
Layouts = load("layouts")
if Layouts then
  Keys.define({ id = "panestia", group = "Araçlar", label = "Panestia · Pencere Düzenleri", default = "ctrl+space", fn = function() Layouts.toggle() end })
end

-- Window snapping (like Win+arrow): ⌃⌥← / ⌃⌥→ cycle the width ½ → ⅓ → ⅔ on repeated presses,
-- ⌃⌥↑ top half, ⌃⌥↓ bottom half, ⌃⌥↩ full, ⌃⌥C center, ⌃⌥⌘←/→ other screen, ⌃⌥Z undo.
hs.window.animationDuration = 0
-- A hung app must not freeze ⌘. or ⌃Space while we ask it for its windows (Accessibility timeout, seconds).
hs.window.timeout(0.5)
local WIDTHS = { 1 / 2, 1 / 3, 2 / 3 }
local lastSnap = { key = nil, i = 0, at = 0, win = nil }

local function remember(win) if Layouts then Layouts.remember({ win }) end end

local function place(win, x, y, w, h)
  remember(win)
  if win:isFullScreen() then win:setFullScreen(false) end
  win:moveToUnit(hs.geometry.rect(x, y, w, h))
end

local function cycle(side)
  return function()
    local win = hs.window.focusedWindow()
    if not win then return end
    local now = hs.timer.secondsSinceEpoch()
    local again = lastSnap.key == side and lastSnap.win == win:id() and now - lastSnap.at < 2.5
    local i = again and (lastSnap.i % #WIDTHS) + 1 or 1
    lastSnap = { key = side, i = i, at = now, win = win:id() }
    local w = WIDTHS[i]
    place(win, side == "left" and 0 or 1 - w, 0, w, 1)
  end
end

local function snap(x, y, w, h)
  return function()
    local win = hs.window.focusedWindow()
    if win then lastSnap.key = nil; place(win, x, y, w, h) end
  end
end

local function winKey(id, label, default, fn) Keys.define({ id = id, group = "Pencereler", label = label, default = default, fn = fn }) end
winKey("snapLeft", "Sola Yasla (Tekrar Bas: ⅓ · ⅔)", "ctrl+alt+left", cycle("left"))
winKey("snapRight", "Sağa Yasla (Tekrar Bas: ⅓ · ⅔)", "ctrl+alt+right", cycle("right"))
winKey("snapTop", "Üst Yarı", "ctrl+alt+up", snap(0, 0, 1, 0.5))
winKey("snapBottom", "Alt Yarı", "ctrl+alt+down", snap(0, 0.5, 1, 0.5))
winKey("snapFull", "Tam Ekran", "ctrl+alt+return", snap(0, 0, 1, 1))
winKey("snapCenter", "Ortala", "ctrl+alt+c", snap(0.15, 0.08, 0.7, 0.84))
winKey("snapUndo", "Son Yerleşimi Geri Al", "ctrl+alt+z", function() if Layouts then Layouts.undo() end end)
local function toScreen(dir)
  return function()
    local win = hs.window.focusedWindow()
    if not win then return end
    local target = dir == "next" and win:screen():next() or win:screen():previous()
    if target == win:screen() then hs.alert.show("Tek ekran var", 0.8); return end
    remember(win)
    win:moveToScreen(target, false, true)
  end
end
winKey("screenNext", "Sonraki Ekrana Taşı", "ctrl+alt+cmd+right", toScreen("next"))
winKey("screenPrev", "Önceki Ekrana Taşı", "ctrl+alt+cmd+left", toScreen("prev"))



-- ⌘.: ekran görüntüsü (Lightshot yerine, Apple Silicon'a yerel). Alan seç, çiz, ⌘S kaydet, ⌘C/⌃C/↩ kaydet + kopyala.
-- Ayrıntı: shot.lua / shot.html. Görüntüler ~/Documents/Screenshots'a kaydedilir; ⌃V panelinde de görünür.
Rec = load("rec") -- screen recording (rec.lua); Clipstia's hotkey also stops a running recording
Shot = load("shot")
-- ⌘. (Cmd+period) opens Clipstia; ⌃. still works as the old shortcut. tap = true: the registry's shared
-- event tap sees the key before any app or open menu, so it also works while a menu is open (and the
-- menu ends up in the shot). This takes ⌘. away from apps (macOS cancel key, VS Code Quick Fix), on purpose.
if Shot then
  local function trigger() Shot.trigger() end
  Keys.define({ id = "clipstia", group = "Araçlar", label = "Clipstia · Ekran Görüntüsü (⌘S Kaydet, ⌃C Kopyala)",
    default = "cmd+.", tap = true, fn = trigger })
  Keys.define({ id = "clipstiaAlt", group = "Araçlar", label = "Clipstia · İkinci Kısayol", default = "ctrl+.", tap = true, fn = trigger })
end
-- Recording has no shortcut of its own by default (the Clipstia one starts and stops it); users can assign one.
Keys.define({ id = "rec", group = "Araçlar", label = (Rec and Rec.HELP_LABEL) or "Ekran Kaydı · Başlat / Durdur",
  default = false, hidden = Rec == nil, fn = function() if Rec and Rec.toggle then Rec.toggle() end end })
-- Lightshot (Intel) açılışta kendiliğinden başlarsa kapatılır; ekran görüntüsü artık Clipstia'da.
local LIGHTSHOT = "com.skillbrains.lightshot"
local function stopLightshot(app)
  app:kill()
end
if Shot and hs.application.get(LIGHTSHOT) then stopLightshot(hs.application.get(LIGHTSHOT)) end
lightshotWatcher = hs.application.watcher.new(function(_, ev, app)
  if Shot and ev == hs.application.watcher.launched and app and app:bundleID() == LIGHTSHOT then stopLightshot(app) end
end):start()

-- ⌃⇧P: proje açıcı (~/Projects altındaki repolar; ↩ VS Code, ⌘↩ Terminal). Ayrıntı: projects.lua / projects.html.
Projects = load("projects")
if Projects then
  Keys.define({ id = "repostia", group = "Araçlar", label = "Repostia · Projeler", default = "ctrl+shift+p", fn = function() Projects.toggle() end })
end

-- ⌃⌥D: Vidstia, tarayıcıdaki (ya da panodaki) videoyu indirir; ⌃⌥⇧D yalnızca sesi. yt-dlp ile, ayrıntı: download.lua.
Vidstia = load("download")
if Vidstia then
  Keys.define({ id = "vidstia", group = "Araçlar", label = "Vidstia · Video İndir (Tarayıcı / Pano)", default = "ctrl+alt+d",
    fn = function() Vidstia.start() end })
  Keys.define({ id = "vidstiaAudio", group = "Araçlar", label = "Vidstia · Yalnızca Sesi İndir", default = "ctrl+alt+shift+d",
    fn = function() Vidstia.start(nil, { audio = true }) end })
end

-- Terminal'de ⇧↩ = alt satır (Claude Code). Stays a plain event tap, not a registry shortcut: it only
-- acts inside Terminal and lets the key through everywhere else. Terminal.app ⇧↩'yu düz ↩ gibi gönderir; ⌃J'yi Claude Code yeni satır sayar.
newlineTap = hs.eventtap.new({ hs.eventtap.event.types.keyDown }, function(e)
  if hs.keycodes.map[e:getKeyCode()] ~= "return" or not e:getFlags():containExactly({ "shift" }) then return false end
  local app = hs.application.frontmostApplication()
  if not app or app:bundleID() ~= "com.apple.Terminal" then return false end
  Keep.after(0, function() hs.eventtap.keyStroke({ "ctrl" }, "j", 0) end)
  return true
end)
newlineTap:start()

-- Araçlar: uygulama kısayolları (⌃⌥⌘ + harf), ⌃⇧O metin oku, ⌃⌥T dönüştür, ⌃⌥S / ;şablon, ⌃⌥J Jira. Ayrıntı: tools.lua.
Tools = load("tools")
if Tools then
  local ok, err = pcall(Tools.start)
  if not ok then table.insert(LOAD_ERRORS, "tools.start: " .. tostring(err)) end
end

-- Pulstia (menü çubuğu simgesi): DEV bağlantısı, Claude kullanımı, araçlar, ⌃⌥K uyanık tut, ⌃⌥M mikrofon. Ayrıntı: status.lua + pulstia.html.
Status = load("status")
if Status then
  Keys.define({ id = "awake", group = "Sistem", label = "Pulstia · Mac'i Uyanık Tut", default = "ctrl+alt+k", fn = function() Status.toggleAwake() end })
  Keys.define({ id = "mic", group = "Sistem", label = "Pulstia · Mikrofonu Kapat / Aç", default = "ctrl+alt+m", fn = function() Status.toggleMic() end })
  -- The hub reads Keys.list() / Keys.help() live; this list only seeds it.
  local ok, err = pcall(Status.start, Keys.help())
  if not ok then table.insert(LOAD_ERRORS, "status.start: " .. tostring(err)) end
end

-- Keep access to Reload and Console if the custom menu failed during startup.
hs.menuIcon(not (Status and Status.popover and Status.started))

-- Battery clamshell: keeps a closed Mac awake on battery while an external display is connected
-- (opt-in: batteryClamshell = true + scripts/clamshell-setup.sh). Ayrıntı: clamshell.lua.
Clamshell = load("clamshell")
if Clamshell then
  local ok, err = pcall(Clamshell.start)
  if not ok then table.insert(LOAD_ERRORS, "clamshell.start: " .. tostring(err)) end
end
-- Reload or quit: undo the clamshell guard and write a pending clipboard history change.
hs.shutdownCallback = function()
  if Clamshell then pcall(Clamshell.stop) end
  if Clip and Clip.flush then pcall(Clip.flush) end
end

-- Nimbstia.app (Applications / Dock) opens the hub through this URL: hammerspoon://nimbstia
hs.urlevent.bind("nimbstia", function()
  if Status and Status.togglePopover then
    if Status.popover and Status.popover.visible then return end -- a second click must not close it
    Status.togglePopover()
  end
end)

if #LOAD_ERRORS > 0 then
  hs.alert.show("⚠︎ Hammerspoon: " .. #LOAD_ERRORS .. " modül yüklenemedi (konsola bak)", 3)
else
  hs.alert.show("Nimbstia hazır · menü çubuğundaki simgeye tıkla", 1.8)
end
