-- Clipstia: Lightshot-style screenshot tool. Freezes the screen under the mouse, the user drags a region
-- and annotates it (shot.html does all UI/drawing), then a full-resolution PNG is saved and optionally copied.
-- API: M.trigger() (⌘.), M.start() (toggle), M.close(), M.webview, M.visible, M.lastOpenMs, M.destroy()
-- Video: the overlay has a Fotoğraf / Video switch (shot.html). In video mode the selection is handed to
-- rec.lua (global Rec) which records it; the same hotkey stops a running recording (M.trigger / M.start).
--
-- Memory: encoding a full-screen hs.image (saveToFile / encodeAsURLString) leaks ~270 MB of native memory
-- per call in Hammerspoon 1.1, and loading a full-screen TIFF with hs.image.imageFromPath leaks ~58 MB.
-- So big images are never encoded or decoded in-process: the screen is captured to a file by
-- /usr/sbin/screencapture, crops are cut by /usr/bin/sips, and the instant on-screen freeze uses
-- screen:snapshot() (drawing it in a canvas does not leak). Lua only moves bytes around.
local Keep = require("keep")
local Media = require("media")
local M = {}

-- Touch lazily-loaded Hammerspoon modules now so the first real use is fast and never prints a
-- "Loading extension" line from inside an async callback.
local _preload = { hs.base64, hs.canvas, hs.image, hs.pasteboard, hs.alert, hs.fs, hs.json, hs.timer, hs.mouse, hs.screen, hs.window, hs.application }

local HOME = os.getenv("HOME")
local DIR = HOME .. "/.hammerspoon"
local HTML = DIR .. "/shot.html"
local TMP_IMG = DIR .. "/clipdata/shot-current.tiff" -- lossless and twice as fast to write as PNG
local TMP_CROP = DIR .. "/clipdata/shot-crop.png"
local OUT_DIR = require("config").screenshotDir -- the clipboard panel lists the same folder

M.visible = false
M.ready = false
M.lastOpenMs = nil
M.lastTimings = {}

local wv, uc
local prevWin, prevApp
local pendingStart = nil   -- start args queued while the page is still loading
local session = 0         -- increments on every start; guards stale timers/messages
local shownSession = 0
local openT0 = 0
local failsafe
local exporting = false   -- an export (crop + save) of the previous session is still running
local exportGuard, pendingCapture, retryOpen
function M.isExporting() return exporting end
function M.isCapturing() return pendingCapture ~= nil or retryOpen ~= nil end

local function readFile(p)
  local f = io.open(p, "rb")
  if not f then return nil end
  local d = f:read("a"); f:close()
  return d
end

local function jsonStr(s) return hs.json.encode({ s }):sub(2, -2) end

local function js(code)
  if wv then wv:evaluateJavaScript(code) end
end

local function uniquePath()
  Media.ensureDir(OUT_DIR)
  local base = OUT_DIR .. "/" .. require("native").t("Ekran Resmi") .. " " .. os.date("%Y-%m-%d %H.%M.%S")
  local path, n = base .. ".png", 2
  while hs.fs.symlinkAttributes(path) do path = base .. " (" .. n .. ").png"; n = n + 1 end
  return path
end

-- Without the permission macOS hands over a picture with the wallpaper only, or none.
local function denied()
  local ok, allowed = pcall(function() return hs.screenRecordingState() end)
  return ok and allowed == false
end

local SHAPES = { area = true, full = true, window = true, square = true, circle = true }

-- "/Users/a/Movies/Nimbstia" -> "~/Movies/Nimbstia"
local function tilde(p)
  if type(p) ~= "string" then return nil end
  if p:sub(1, #HOME) == HOME then return "~" .. p:sub(#HOME + 1) end
  return p
end

-- Visible standard windows on `screen`, front to back, in points relative to its top-left (window mode).
-- Hammerspoon's own windows (the overlay, the freeze canvas) are skipped.
-- One CGWindowList call (a few ms) instead of hs.window.orderedWindows, which asks every app over
-- Accessibility and could block the run loop (and the overlay's mouse events) for a few hundred ms.
local function overlaps(x, y, w, h, f)
  return not (x + w <= f.x or x >= f.x + f.w or y + h <= f.y or y >= f.y + f.h)
end
local function clip80(t) t = t or ""; return t:sub(1, (utf8.offset(t, 81) or 0) - 1) end
local function windowsFast(f)
  local okl, list = pcall(hs.window.list)
  if not okl or type(list) ~= "table" then return nil end
  local me = hs.processInfo and hs.processInfo.processID
  local out = {}
  for _, w in ipairs(list) do
    local b = w.kCGWindowBounds
    if type(b) ~= "table" or not b.Width then return nil end -- unexpected shape: use the slow path
    if w.kCGWindowLayer == 0 and (w.kCGWindowAlpha or 1) > 0 and w.kCGWindowOwnerPID ~= me
      and w.kCGWindowOwnerName ~= "Hammerspoon" and b.Width >= 40 and b.Height >= 40
      and overlaps(b.X, b.Y, b.Width, b.Height, f) then
      table.insert(out, { x = math.floor(b.X - f.x), y = math.floor(b.Y - f.y), w = math.floor(b.Width), h = math.floor(b.Height),
        app = w.kCGWindowOwnerName or "", title = clip80(w.kCGWindowName) })
      if #out >= 40 then break end
    end
  end
  return out
end
local function windowsOn(screen)
  local f = screen:fullFrame()
  local fast = windowsFast(f)
  if fast then return fast end
  local out = {}
  local ok, list = pcall(hs.window.orderedWindows)
  if not ok or type(list) ~= "table" then return out end
  for _, w in ipairs(list) do
    local okw, info = pcall(function()
      if not w:isVisible() or w:isMinimized() then return nil end
      local app = w:application()
      if app and app:bundleID() == "org.hammerspoon.Hammerspoon" then return nil end
      local wf = w:frame()
      if not wf or wf.w < 40 or wf.h < 40 then return nil end
      -- only windows that overlap this screen
      if not overlaps(wf.x, wf.y, wf.w, wf.h, f) then return nil end
      return { x = math.floor(wf.x - f.x), y = math.floor(wf.y - f.y), w = math.floor(wf.w), h = math.floor(wf.h),
        app = app and app:name() or "", title = clip80(w:title()) }
    end)
    if okw and info then table.insert(out, info) end
    if #out >= 40 then break end
  end
  return out
end

local function restoreFocus()
  if prevWin and prevWin:application() then prevWin:focus()
  elseif prevApp then prevApp:activate() end
end

local cur = nil       -- current session: { scale = pixels per point } (crops are cut from TMP_IMG)
local freezeCanvas   -- native copy of the frozen screen, shown instantly until the page has decoded its own copy

local function dropCanvas()
  if freezeCanvas then freezeCanvas:delete(); freezeCanvas = nil end
end

-- Hide the overlay right away; the page state is reset afterwards.
local function hideNow(restore)
  if failsafe then failsafe:stop(); failsafe = nil end
  if not M.visible then return end
  M.visible = false
  wv:hide()
  dropCanvas()
  if restore then restoreFocus() end
end

function M.close(restore)
  Keep.cancel(exportGuard); exportGuard = nil; exporting = false; pendingStart = nil
  hideNow(restore ~= false)
  js("window.Shot && Shot.reset()")
  cur = nil
  os.remove(TMP_IMG); os.remove(TMP_CROP)
  -- The canvas image is a native object the Lua GC cannot see; collect once the session is over.
  Keep.after(1.5, function() if not M.visible then collectgarbage("collect") end end)
end

-- Keep the run loop responsive during the out-of-process TIFF capture. Never
-- show the overlay or dismiss an open menu before screencapture has finished.
local function captureToFile(screen, done)
  hs.fs.mkdir(DIR .. "/clipdata")
  os.remove(TMP_IMG)
  local f = screen:fullFrame()
  local rect = string.format("-R%d,%d,%d,%d", math.floor(f.x), math.floor(f.y), math.floor(f.w), math.floor(f.h))
  Keep.timedTask(8, "/usr/sbin/screencapture", function(code)
    local attrs = hs.fs.attributes(TMP_IMG)
    done(code == 0 and attrs and attrs.size > 0)
  end, { "-x", "-t", "tiff", rect, TMP_IMG })
end

-- Fallback when WKWebView refuses the file:// image: ship the PNG as a data URL.
local function sendDataUrl()
  local data = readFile(TMP_IMG)
  if not data then return end
  js("Shot.setSrc(" .. jsonStr("data:image/tiff;base64," .. hs.base64.encode(data)) .. ")")
end

-- The PNG is on disk at `path` (its bytes in `png` when already in memory): remember it, copy, report.
local function deliver(path, png, copy)
  pcall(Media.remember, path) -- a settings failure must never invalidate an already saved PNG
  M.lastExportMs = (hs.timer.secondsSinceEpoch() - (M.actionT0 or hs.timer.secondsSinceEpoch())) * 1000
  local name = path:match("([^/]+)$")
  if copy then
    png = png or readFile(path)
    if Clip and Clip.quietImages then Clip.quietImages(3) end
    -- PNG only: TIFF encoding doubled the clipboard-ready time and every target app (Teams, Chrome, Slack, VS Code) takes PNG.
    if not png or not hs.pasteboard.writeAllData({ ["public.png"] = png }) then
      hs.alert.show("Kaydedildi, panoya kopyalanamadı · " .. name, 2)
      return
    end
    M.lastClipboardMs = (hs.timer.secondsSinceEpoch() - (M.actionT0 or hs.timer.secondsSinceEpoch())) * 1000
    hs.alert.show("Kaydedildi + panoda: " .. name, 1.5)
  else
    hs.alert.show("Kaydedildi: " .. name, 1.5)
  end
  if denied() then hs.alert.show("Ekran Kaydı izni kapalı: görüntüde pencereler eksik olabilir", 4) end
end

-- The folder is gone or full, but the picture is there: it goes to the clipboard, after ⌘S as well, rather than away.
local function copyOnly(png)
  if not png or #png == 0 then return false end
  if Clip and Clip.quietImages then Clip.quietImages(3) end
  if not hs.pasteboard.writeAllData({ ["public.png"] = png }) then return false end
  hs.alert.show("Panoda · dosya kaydedilemedi, klasörü ve boş alanı kontrol et", 2.5)
  return true
end

local function finishExport(body)
  local png = hs.base64.decode(body.data or "")
  if M.debugLog then local f = io.open(M.debugLog, "a"); if f then f:write("export data=" .. tostring(body.data and #body.data) .. " png=" .. tostring(png and #png) .. "\n"); f:close() end end
  if not png or #png == 0 then
    hs.alert.show("Ekran görüntüsü kaydedilemedi", 1.5)
    return
  end
  local path = uniquePath()
  local f = io.open(path, "wb")
  if not f then
    if not copyOnly(png) then hs.alert.show("Kaydedilemedi: " .. path, 2) end
    return
  end
  local wrote = f:write(png)
  local closed = f:close()
  if not wrote or not closed or hs.fs.attributes(path, "size") ~= #png then
    os.remove(path)
    if not copyOnly(png) then hs.alert.show("Kaydedilemedi · boş disk alanını kontrol et", 2) end
    return
  end
  deliver(path, png, body.copy)
end

-- The export of this session is over (saved or failed): drop its state and the captured file.
local function endExport()
  Keep.cancel(exportGuard); exportGuard = nil
  cur = nil
  exporting = false
  js("window.Shot && Shot.reset()")
  os.remove(TMP_IMG)
  Keep.after(1.5, function() if not M.visible then collectgarbage("collect") end end)
end

-- The selection could not be cut out (no room for the temporary file): nothing is lost yet, so the overlay comes
-- back with the drawings and the user can try again. The native freeze canvas is gone; the page shows the capture.
local function reopen()
  if not cur or not wv or not hs.fs.attributes(TMP_IMG) then return false end
  Keep.cancel(exportGuard); exportGuard = nil
  exporting = false
  M.visible = true
  if cur.loadSrc then cur.loadSrc() end
  wv:show()
  wv:bringToFront(true)
  local win = wv:hswindow()
  if win then win:focus() end
  js("Shot.resume()")
  return true
end

local function onMessage(msg)
  local body = msg.body or {}
  local a = body.action
  if body.session and body.session ~= session then return end
  if M.debugLog then local f = io.open(M.debugLog, "a"); if f then f:write(string.format("%.3f %s\n", hs.timer.secondsSinceEpoch(), tostring(a))); f:close() end end
  if a == "ready" then
    M.ready = true
    if pendingStart then local p = pendingStart; pendingStart = nil; p() end
  elseif a == "shown" then
    -- the page is up (live screen: over the native freeze canvas, which stays for the session;
    -- editing an image: once it decoded its own copy)
    shownSession = session
    -- editing an image: start with the whole image selected, ready to crop or mark up
    if cur and cur.editRect then
      js("Shot.test(" .. hs.json.encode(cur.editRect) .. ",{objs:[]})")
      cur.editRect = nil
    end
    M.fullReadyMs = (hs.timer.secondsSinceEpoch() - openT0) * 1000
  elseif a == "imgError" then
    sendDataUrl()
  elseif a == "needSrc" then
    -- the blur tool needs the pixels: only now does the page decode the full-resolution capture
    if cur and cur.loadSrc then cur.loadSrc() end
  elseif a == "needWins" then
    local s, screen = session, cur and cur.screen
    if screen and not cur.winsSent then
      cur.winsSent = true
      Keep.after(0, function()
        if s ~= session or not M.visible then return end
        js("Shot.setWins(" .. hs.json.encode(windowsOn(screen)) .. ")")
      end)
    end
  elseif a == "close" then
    M.close(true)
  elseif a == "hideNow" then
    M.actionT0 = hs.timer.secondsSinceEpoch()
    exporting = true
    -- Never block new screenshots for long if the page fails to send the export.
    Keep.cancel(exportGuard)
    exportGuard = Keep.after(12, function()
      if not exporting then return end
      M.close(false)
      hs.alert.show("Ekran görüntüsü kaydedilemedi · zaman aşımı", 2)
    end)
    hideNow(true)
  elseif a == "needCrop" then
    -- Cut the selection out of the captured file with sips (out of process); the page draws the
    -- annotations on top of this clean, untainted crop and sends back the finished PNG.
    local k = (cur and cur.scale) or 2
    local x, y = math.floor(body.x * k + 0.5), math.floor(body.y * k + 0.5)
    local w, h = math.max(1, math.floor(body.w * k + 0.5)), math.max(1, math.floor(body.h * k + 0.5))
    local s = session
    local cropArgs = { "-s", "format", "png", "-c", tostring(h), tostring(w), "--cropOffset", tostring(y), tostring(x), TMP_IMG, "--out" }
    if body.plain then
      -- Nothing drawn on it: sips writes the final PNG straight into the screenshot folder. No base64
      -- round trip through WebKit and no PNG re-encode in the page (that took ~1 s for a 5K selection).
      local path = uniquePath()
      table.insert(cropArgs, path)
      Keep.timedTask(9, "/usr/bin/sips", function(code)
        if session ~= s or not exporting then os.remove(path); return end
        hideNow(true)
        if code == 0 and (hs.fs.attributes(path, "size") or 0) > 0 then deliver(path, nil, body.copy); return endExport() end
        os.remove(path)
        -- once more next to the app itself, for the clipboard alone
        cropArgs[#cropArgs] = TMP_CROP
        Keep.timedTask(9, "/usr/bin/sips", function(again)
          if session ~= s or not exporting then os.remove(TMP_CROP); return end
          local png = again == 0 and readFile(TMP_CROP) or nil
          os.remove(TMP_CROP)
          if not copyOnly(png) then hs.alert.show("Ekran görüntüsü kaydedilemedi", 1.5) end
          endExport()
        end, cropArgs)
      end, cropArgs)
      return
    end
    os.remove(TMP_CROP)
    table.insert(cropArgs, TMP_CROP)
    Keep.timedTask(9, "/usr/bin/sips", function(code)
      if session ~= s or not exporting then return end
      local data = code == 0 and readFile(TMP_CROP) or nil
      os.remove(TMP_CROP)
      if not data then
        if reopen() then return end
        M.close(false)
        hs.alert.show("Ekran görüntüsü kaydedilemedi", 1.5)
        return
      end
      js("Shot.setCrop(" .. jsonStr("data:image/png;base64," .. hs.base64.encode(data)) .. ")")
    end, cropArgs)
  elseif a == "export" then
    if not exporting then return end
    hideNow(true)
    finishExport(body)
    endExport()
  elseif a == "recPrefs" then
    -- the overlay remembers its last mode, the capture mode, Doğrudan Al and the recording options
    hs.settings.set("rec.prefs", { mode = body.mode == "video" and "video" or "photo", mic = body.mic == true,
      cursor = body.cursor == true, countdown = body.countdown ~= false, fmt = body.fmt == "gif" and "gif" or "mp4" })
    hs.settings.set("shot.prefs", { shape = SHAPES[body.shape] and body.shape or "area", direct = body.direct == true })
  elseif a == "record" then
    local screen = cur and cur.screen
    local rect = { x = tonumber(body.x) or 0, y = tonumber(body.y) or 0, w = tonumber(body.w) or 0, h = tonumber(body.h) or 0 }
    local opts = { mic = body.mic == true, cursor = body.cursor == true, countdown = body.countdown ~= false,
      mask = body.shape == "circle" and "circle" or nil }
    M.close(true)
    -- start once the overlay window is gone, so not even its fade is in the first frame
    Keep.after(0.12, function()
      if not Rec then return end
      if body.full then Rec.startFull(screen, opts) else Rec.startRegion(rect, screen, opts) end
    end)
  elseif a == "error" then
    pcall(print, "shot: page error: " .. tostring(body.message))
    if M.debugLog then local f = io.open(M.debugLog, "a"); if f then f:write("ERR " .. tostring(body.message) .. "\n"); f:close() end end
    if body.fatal then M.close(true); hs.alert.show("Görüntü işlenemedi", 2) end
  end
end

local function create()
  local screen = hs.screen.mainScreen()
  uc = hs.webview.usercontent.new("shot")
  uc:setCallback(function(msg)
    local ok, err = pcall(onMessage, msg)
    if not ok then print("shot: " .. tostring(err)) end
  end)
  wv = hs.webview.new(screen:fullFrame(), { developerExtrasEnabled = false }, uc)
    :windowStyle({ "borderless" })
    :allowTextEntry(true)
    :transparent(true)
    :shadow(false)
    :closeOnEscape(false)
    :deleteOnClose(false)
    :level(hs.drawing.windowLevels.screenSaver)
    :behavior(hs.drawing.windowBehaviors.canJoinAllSpaces + hs.drawing.windowBehaviors.fullScreenAuxiliary)
  wv:url("file://" .. HTML .. "?lang=" .. require("panel").lang()) -- i18n.js reads ?lang=
  M.webview = wv
end

function M.destroy()
  Keep.cancel(retryOpen)
  retryOpen, pendingCapture, pendingStart = nil, nil, nil
  if failsafe then failsafe:stop(); failsafe = nil end
  dropCanvas()
  if wv then pcall(function() wv:hide(); wv:delete() end) end
  wv, uc, M.webview, M.ready, M.visible = nil, nil, nil, false, false
end

-- True while some app shows an open menu (menus live on the pop-up menu window layer, 101).
function M.menuOpen()
  for _, w in ipairs(hs.window.list() or {}) do -- on-screen windows only: an open menu is on screen
    if w.kCGWindowLayer == 101 then return true end
  end
  return false
end

-- keys.lua dispatches outside the event tap. Menu enumeration and screen I/O
-- are never performed inside a keyDown callback.
function M.trigger()
  M.start({ checkMenu = true })
end

local function freeze(opts, screen)
  local snap = screen:snapshot() -- first: the frozen moment is the key press, not after the window scan
  local menu = opts.checkMenu and M.menuOpen()
  if not snap then hs.alert.show(denied() and "Ekran Kaydı izni kapalı · Sistem Ayarları › Gizlilik ve Güvenlik" or "Ekran görüntüsü alınamadı", denied() and 4 or 1.5); return end
  pendingCapture = opts
  captureToFile(screen, function(ok)
    if pendingCapture ~= opts then return end
    if not ok then
      pendingCapture = nil
      os.remove(TMP_IMG)
      hs.alert.show(denied() and "Ekran Kaydı izni kapalı · Sistem Ayarları › Gizlilik ve Güvenlik" or "Ekran görüntüsü alınamadı", denied() and 4 or 1.5)
      return
    end
    opts.captured, opts.snap, opts.screen = true, snap, screen
    local function open()
      if pendingCapture ~= opts then return end
      pendingCapture = nil
      M.start(opts)
    end
    if menu and M.menuOpen() and hs.mouse.getCurrentScreen() == screen then
      Keep.after(0.15, open)
      hs.eventtap.keyStroke({}, "escape", 0)
    else open() end
  end)
end

function M.start(opts)
  if M.isCapturing() then return end
  if Rec and Rec.active then return Rec.stop() end
  opts = type(opts) == "table" and opts or {}
  if M.visible then return M.close(true) end
  -- Coalesce retries into one pending open so repeated presses cannot immediately close it.
  if exporting then
    retryOpen = Keep.after(0.15, function() retryOpen = nil; M.start(opts) end)
    return
  end
  if not wv then create() end
  local screen = opts.screen or hs.mouse.getCurrentScreen() or hs.screen.mainScreen()
  if not opts.captured then
    local request = { startedAt = hs.timer.secondsSinceEpoch(), checkMenu = opts.checkMenu,
      mode = opts.mode, shape = opts.shape, direct = opts.direct }
    return freeze(request, screen)
  end
  local t0 = opts.startedAt or hs.timer.secondsSinceEpoch()
  prevWin = hs.window.focusedWindow()
  prevApp = hs.application.frontmostApplication()
  local img = opts.snap
  opts.snap = nil
  local f = screen:fullFrame()
  local mode = screen:currentMode()
  cur = { scale = (mode and mode.scale) or 2, editRect = opts.editRect, screen = screen }
  local t1 = hs.timer.secondsSinceEpoch()

  session = session + 1
  local s = session
  openT0 = t0
  shownSession = 0
  M.visible = true
  M.fullReadyMs = nil

  -- Instant paint: native canvas with the frozen image (the page adds dim/selection on top, transparently).
  dropCanvas()
  if not opts.noFreeze then
    freezeCanvas = hs.canvas.new(f)
      :level(hs.drawing.windowLevels.screenSaver)
      :behavior(hs.drawing.windowBehaviors.canJoinAllSpaces + hs.drawing.windowBehaviors.fullScreenAuxiliary)
    freezeCanvas[1] = { type = "image", image = img, imageScaling = "scaleToFit", frame = { x = 0, y = 0, w = f.w, h = f.h } }
    freezeCanvas:show()
  end
  wv:frame(f)
  wv:show()
  wv:bringToFront(true)
  local win = wv:hswindow()
  if win then win:focus() end
  local t2 = hs.timer.secondsSinceEpoch()
  M.lastOpenMs = (t2 - t0) * 1000

  local function begin()
    js(require("panel").themeJS()) -- same light/dark choice as the other panels
    if s ~= session or not M.visible then return end
    -- the hint is shown on the first 3 opens only
    local n = hs.settings.get("shot.hintCount") or 0
    local showHint = n < 3
    if showHint then hs.settings.set("shot.hintCount", n + 1) end
    -- video mode: offered when the recorder is loaded and this is a live screen (not an image being edited)
    local rp = hs.settings.get("rec.prefs")
    rp = type(rp) == "table" and rp or {}
    local video = (Rec ~= nil) and not opts.noFreeze
    local rec = { mic = rp.mic == true, cursor = rp.cursor == true, countdown = rp.countdown ~= false, fmt = rp.fmt == "gif" and "gif" or "mp4" }
    -- Every open starts as a plain photo (area, confirm step), exactly like before video existed: video,
    -- shapes and Doğrudan Al only apply when chosen in this session or asked for (the rec hotkey passes mode).
    local modeName = video and opts.mode == "video" and "video" or "photo"
    local shape = opts.noFreeze and "area" or (opts.shape or "area")
    local stopKeys = "⌘."
    if Keys and Keys.keys then
      local okr, kr = pcall(Keys.keys, "rec")
      local okc, kc = pcall(Keys.keys, "clipstia")
      stopKeys = (okr and kr ~= "" and kr) or (okc and kc ~= "" and kc) or ""
    end
    local cfgOk, C = pcall(require, "config")
    local init = { session = s, w = math.floor(f.w), h = math.floor(f.h), hint = showHint, video = video, mode = modeName, rec = rec,
      shape = shape, direct = opts.direct == true, gif = Rec ~= nil and Rec.hasGif ~= nil and Rec.hasGif() or false, stopKeys = stopKeys,
      dirs = { photo = tilde(OUT_DIR), video = tilde(cfgOk and type(C) == "table" and C.recordingDir or nil) },
      live = not opts.noFreeze, dim = (cfgOk and type(C) == "table" and tonumber(C.captureDim) or 30) / 100 }
    js("Shot.begin(" .. hs.json.encode(init) .. ")")
    -- window mode: the page asks for the window frames (needWins) only when that mode is chosen
  end
  if M.ready then begin() else pendingStart = begin end

  -- The page's own full-resolution copy of the capture. A live screen keeps the native freeze canvas for
  -- the whole session, so the page decodes the ~60 MB capture only if the blur tool needs its pixels
  -- (needSrc); decoding it on every open stalled WebKit right when the first drag starts.
  local function load()
    if s ~= session or not M.visible or not cur then return end
    cur.loadSrc = nil -- once per session
    local src = string.format("file://%s?t=%d", TMP_IMG, math.floor(hs.timer.secondsSinceEpoch() * 1000))
    js(string.format("Shot.setSrc(%s)", jsonStr(src)))
  end
  cur.loadSrc = load
  Keep.after(0, function()
    if s ~= session or not M.visible then return end
    M.lastTimings = { capture = (t1 - t0) * 1000, firstPaint = M.lastOpenMs }
    if not opts.noFreeze then return end
    if M.ready then load() else
      local prev = pendingStart
      pendingStart = function() prev(); load() end
    end
  end)

  local function abort(why)
    if s ~= session or not M.visible or shownSession == s then return end
    print("shot: " .. why .. ", aborting")
    M.close(true)
    M.destroy() -- recreate a stalled WebKit page on the next press
    hs.alert.show("Ekran görüntüsü aracı açılamadı", 1.5)
  end
  if failsafe then failsafe:stop() end
  failsafe = hs.timer.doAfter(12, function() failsafe = nil; abort("page image never loaded") end)
  -- A page whose web process has ended answers with an error at once: the overlay covers the screen and only the
  -- page listens for Esc, so it must not stay up until the time limit (see Panel:_checkAlive).
  if M.ready then
    wv:evaluateJavaScript("1", function(result) if tonumber(result) ~= 1 then abort("the page is gone") end end)
  end
end

-- Open an existing image in the editor: it is scaled to fit and centred on a dark backdrop the size of
-- the screen (out of process, with sips), and the editor starts with the image selected. Saving writes
-- a new file; the original stays untouched.
function M.editFile(path)
  if M.visible or M.isCapturing() or exporting or type(path) ~= "string" or not hs.fs.attributes(path) then return end
  if Rec and Rec.active then hs.alert.show("Önce ekran kaydını bitir", 1.5); return end -- M.start would stop it
  local screen = hs.mouse.getCurrentScreen() or hs.screen.mainScreen()
  local f = screen:fullFrame()
  local mode = screen:currentMode()
  local k = (mode and mode.scale) or 2
  local W, H = math.floor(f.w * k), math.floor(f.h * k)
  local q = function(x) return "'" .. x:gsub("'", "'\\''") .. "'" end
  local info = hs.execute("/usr/bin/sips -g pixelWidth -g pixelHeight " .. q(path)) or ""
  local iw, ih = tonumber(info:match("pixelWidth:%s*(%d+)")), tonumber(info:match("pixelHeight:%s*(%d+)"))
  if not iw or not ih then hs.alert.show("Görsel açılamadı", 1.5); return end
  local s = math.min(1, W * 0.86 / iw, H * 0.8 / ih)
  local dw, dh = math.floor(iw * s), math.floor(ih * s)
  hs.fs.mkdir(DIR .. "/clipdata")
  os.remove(TMP_IMG)
  local scaled = DIR .. "/clipdata/edit-scaled.tiff"
  hs.execute(string.format("/usr/bin/sips -s format tiff -z %d %d %s --out %s >/dev/null && /usr/bin/sips --padToHeightWidth %d %d --padColor 15171C %s --out %s >/dev/null",
    dh, dw, q(path), q(scaled), H, W, q(scaled), q(TMP_IMG)))
  os.remove(scaled)
  if not hs.fs.attributes(TMP_IMG) then hs.alert.show("Görsel açılamadı", 1.5); return end
  local rect = { x = math.floor((W - dw) / 2 / k), y = math.floor((H - dh) / 2 / k), w = math.floor(dw / k), h = math.floor(dh / k) }
  M.start({ captured = true, noFreeze = true, screen = screen, editRect = rect })
end

-- Replace a previous instance (re-running dofile) so only one hidden webview exists.
if _G.Shot and type(_G.Shot) == "table" and _G.Shot ~= M and _G.Shot.destroy then pcall(_G.Shot.destroy) end

create()
return M
