-- Rec: Clipstia's screen recorder and the video editor behind it (rec.html).
-- API (global Rec; init.lua loads it before Shot):
--   Rec.active                          true from the countdown until the movie is finalised
--   Rec.startRegion(rect, screen, opts) rect in points relative to the screen's top-left (shot.html's selection)
--   Rec.startFull(screen, opts)         the whole screen, no outline
--   Rec.stop()                          finish and open the editor (during the countdown: cancel)
--   Rec.discard()                       stop and throw the movie away
--   Rec.toggle()                        stop if active, else open Clipstia in video mode
--   Rec.openEditor(movPath, events?)    open any .mov in the editor
--   Rec.copy(path) / Rec.reveal(path)   the file itself to the pasteboard / show it in Finder
--   Rec.sidecar(path)                   hidden events file next to a saved recording (".<name>.nimbstia.json")
--   Rec.HELP_LABEL
-- opts = { mic = bool, cursor = bool (bake the system cursor in), countdown = bool, mask = "circle"? }; missing
-- keys come from the prefs shot.html remembers (hs.settings "rec.prefs"). mask = "circle": the square is
-- recorded as is and the editor starts with its round mask on.
--
-- Chrome while recording (none of it is ever inside the recorded rect):
--   * a control pill (rec.hud.html?view=pill, a small non-activating webview) next to the region: red dot,
--     elapsed / max, Stop, Discard, the stop shortcut. It is placed outside the rect (below, above, right,
--     left; for a full-screen recording on another display) and a drag can never move it onto the rect.
--     With no room anywhere (full screen on a single display) only the menu bar item remains, and the
--     countdown says how to stop.
--   * the menu bar item (red dot + mm:ss).
-- After stopping, the raw movie is MOVED to recordingDir right away (nothing is lost if no editor is ever
-- opened) and a result card (rec.hud.html?view=card) shows poster, duration, size, folder and Düzenle /
-- Finder'da Göster / Kopyala / Videolar'da Aç. The editor exports next to the raw movie.
--
-- Flow
--   1. Optional 3-2-1 countdown, an hs.canvas centred on the region. It ends before screencapture starts,
--      so it is never in the movie. Esc (a temporary hotkey) cancels.
--   2. /usr/sbin/screencapture -v -x -V <max> -R x,y,w,h [-C] [-g] <tmp>.mov via hs.task. -R takes global
--      points with the origin at the main display's top-left, the same space as hs.screen:fullFrame() (shot.lua
--      captures stills with the same rect). While it runs: a thin breathing outline just OUTSIDE the rect
--      (never in the video; none for full screen), a menu bar item with a red dot and mm:ss (menu: Kaydı Bitir,
--      Vazgeç; screencapture cannot pause, so there is no pause), and an eventtap that logs clicks and ~15 Hz
--      pointer samples, normalised to the rect, into <tmp>.json for the editor's zoom, ripples and cursor.
--   3. Stop: task:interrupt() (SIGINT = ctrl-C, screencapture finalises the movie); if it is still running
--      after 1.5 s a key is written to its stdin ("type any character to stop"), after 4 s it is terminated.
--   4. The editor (rec.html) opens in its own webview on the movie (file:// URL). Exports come back from
--      the page in 1 s MediaRecorder chunks (base64) and are appended here in order.
-- Limits
--   Screen Recording permission (Clipstia already needs it); the microphone (-g) needs Microphone permission
--   for Hammerspoon. -C bakes the real cursor in, so the editor's smooth cursor is only offered without it.
--   Event times are aligned to the movie by its END (the stop moment is exact, screencapture's start-up lag
--   is not): the editor shifts them by span - duration. Export runs in real time inside WebKit.
--   GIF export needs ffmpeg (/opt/homebrew/bin or /usr/local/bin); without it the option is hidden.
local Keep = require("keep")
local M = {}

local _preload = { hs.canvas, hs.menubar, hs.eventtap, hs.task, hs.json, hs.base64, hs.settings, hs.styledtext, hs.notify, hs.sharing, hs.pasteboard }

local HOME = os.getenv("HOME")
local DIR = HOME .. "/.hammerspoon"
local HTML = DIR .. "/rec.html"
local HUD = DIR .. "/rec.hud.html"
local TMP = DIR .. "/clipdata/rec"
local PULL = 1536 * 1024 -- raw bytes per chunk when the page asks for the movie's bytes (2 MB of base64)
local MAX_STREAM = 1200 * 1024 * 1024 -- larger movies are not streamed into the page (export disabled, raw save works)

M.HELP_LABEL = "Ekran Kaydı · Başlat / Durdur"
M.active = false

local function cfg()
  local ok, C = pcall(require, "config")
  return ok and type(C) == "table" and C or {}
end
local function outDir() return cfg().recordingDir or (HOME .. "/Movies/Nimbstia") end
local function maxMinutes()
  local n = tonumber(cfg().recordMaxMinutes)
  return (n and n > 0) and n or 30
end

local function now() return hs.timer.secondsSinceEpoch() end
local function jsonStr(s) return hs.json.encode({ s }):sub(2, -2) end
local function readFile(p)
  local f = io.open(p, "rb")
  if not f then return nil end
  local d = f:read("a"); f:close()
  return d
end
local function fileSize(p)
  local a = hs.fs.attributes(p)
  return a and a.size or 0
end
local function toast(text, sec) pcall(hs.alert.show, text, sec or 1.6) end

local function ffmpegPath()
  for _, p in ipairs({ "/opt/homebrew/bin/ffmpeg", "/usr/local/bin/ffmpeg" }) do
    if hs.fs.attributes(p) then return p end
  end
  return nil
end

local function prefs()
  local p = hs.settings.get("rec.prefs")
  return type(p) == "table" and p or {}
end

-- "Ekran Kaydı 2026-12-11 15.04.22.mp4", never overwriting an existing file
-- orig: a saved recording being edited; its export takes the same name with the new extension.
local function uniqueOut(stamp, ext, orig)
  local dir = outDir()
  hs.fs.mkdir(dir)
  local base = orig and orig:gsub("%.[^./]+$", "") or (dir .. "/Ekran Kaydı " .. os.date("%Y-%m-%d %H.%M.%S", stamp))
  local path, n = base .. "." .. ext, 2
  while hs.fs.attributes(path) do path = base .. " (" .. n .. ")." .. ext; n = n + 1 end
  return path
end

local function reveal(path)
  if path then Keep.task("/usr/bin/open", nil, { "-R", path }) end
end

-- Put the file itself on the pasteboard. hs.sharing.fileURL() gives the NSURL table that
-- hs.pasteboard.writeObjects turns into a real file URL item (what Finder's Copy writes), so Finder,
-- Mail, Slack and Messages paste the movie, not its path. writeDataForUTI("public.file-url") would
-- only store bytes without the NSURL/filename flavours some apps look for.
local function copyFile(path)
  local ok = pcall(function()
    local url = hs.sharing.fileURL(path)
    if not url then error("no url") end
    hs.pasteboard.writeObjects({ url }) -- a list, so the URL table is never read as a list of objects itself
  end)
  return ok
end

M.copy = copyFile
M.reveal = reveal

-- "/Users/a/Movies/Nimbstia/x.mov" -> "~/Movies/Nimbstia"
local function shortDir(path)
  local d = (path:match("^(.*)/[^/]+$") or path)
  if d:sub(1, #HOME) == HOME then d = "~" .. d:sub(#HOME + 1) end
  return d
end

-- Hidden events file next to a saved movie, renamed and trashed together with it (clipboard.lua).
function M.sidecar(path)
  local dir, name = path:match("^(.*)/([^/]+)$")
  if not dir then return nil end
  return dir .. "/." .. (name:gsub("%.[^.]+$", "")) .. ".nimbstia.json"
end

-- The shortcut that stops a recording, as keycaps ("⌘."): the recording key if one is assigned, else Clipstia's.
local function stopKeys()
  if not (Keys and Keys.keys) then return "⌘." end
  local ok, k = pcall(Keys.keys, "rec")
  if ok and k and k ~= "" then return k end
  ok, k = pcall(Keys.keys, "clipstia")
  return (ok and k and k ~= "") and k or ""
end

local function announce(path)
  local name = path:match("([^/]+)$")
  local copied = copyFile(path)
  toast((copied and "Kaydedildi + panoda: " or "Kaydedildi: ") .. name, 1.8)
  pcall(function()
    hs.notify.new(function() reveal(path) end, {
      title = "Ekran Kaydı Kaydedildi", informativeText = name,
      hasActionButton = true, actionButtonTitle = "Finder'da Göster", withdrawAfter = 8,
    }):send()
  end)
end

-- Copy (APFS clone when possible) without blocking; cb(ok)
local function copyAsync(src, dst, cb)
  local started = Keep.task("/bin/cp", function(code)
    if code == 0 then return cb(true) end
    Keep.task("/bin/cp", function(c2) cb(c2 == 0) end, { src, dst })
  end, { "-c", src, dst })
  if not started then cb(false) end
end

---------------------------------------------------------------------------------------------------- hud webviews
-- Small floating pages (the control pill, the result card). Non-activating where Hammerspoon allows it,
-- so a click on them never takes focus from the app being recorded. Dragging is done here: the page
-- sends the pointer offset, constrain(frame) may move the frame (the pill keeps out of the recorded rect).
local function frameHits(a, b)
  return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

local function makeHud(frame, view, onMsg, onReady, constrain)
  local h = { ready = false }
  local uc = hs.webview.usercontent.new("hud")
  uc:setCallback(function(msg)
    local body = msg.body or {}
    local a = body.action
    if a == "ready" then
      h.ready = true
      if h.wv then h.wv:evaluateJavaScript(require("panel").themeJS()) end
      if onReady then pcall(onReady, h) end
    elseif a == "dragStart" then
      h.f0 = h.wv and h.wv:frame()
    elseif a == "drag" then
      if h.wv and h.f0 then
        local f = { x = h.f0.x + (tonumber(body.dx) or 0), y = h.f0.y + (tonumber(body.dy) or 0), w = h.f0.w, h = h.f0.h }
        if constrain then f = constrain(f) or f end
        h.wv:topLeft({ x = f.x, y = f.y })
      end
    else
      local ok, err = pcall(onMsg, body, h)
      if not ok then print("rec hud: " .. tostring(err)) end
    end
  end)
  local wv = hs.webview.new(frame, { developerExtrasEnabled = false }, uc)
  if not pcall(function() wv:windowStyle({ "borderless", "nonactivating" }) end) then wv:windowStyle({ "borderless" }) end
  wv:allowTextEntry(true)
    :transparent(true)
    :shadow(false)
    :closeOnEscape(false)
    :deleteOnClose(false)
    :level(hs.drawing.windowLevels.overlay)
    :behavior(hs.drawing.windowBehaviors.canJoinAllSpaces + hs.drawing.windowBehaviors.stationary)
  wv:url("file://" .. HUD .. "?view=" .. view .. "&lang=" .. require("panel").lang())
  wv:show()
  h.wv, h.uc = wv, uc
  function h.js(code) if h.wv and h.ready then h.wv:evaluateJavaScript(code) end end
  function h.close()
    if h.timer then pcall(function() h.timer:stop() end); h.timer = nil end
    if h.wv then local w = h.wv; h.wv = nil; pcall(function() w:hide(); w:delete() end) end
  end
  return h
end

---------------------------------------------------------------------------------------------------- result card
local CARD = nil -- the card of the last recording

local function closeCard() if CARD then CARD.close(); CARD = nil end end
M.closeCard = closeCard

local function cardTimer(sec)
  if not CARD then return end
  if CARD.timer then pcall(function() CARD.timer:stop() end) end
  local c = CARD
  CARD.timer = hs.timer.doAfter(sec, function() if CARD == c then closeCard() end end)
end

-- path: the saved movie, data: its events table (span, rect, scale, mask), screen: where it was recorded
local function showCard(path, data, screen)
  closeCard()
  screen = screen or hs.mouse.getCurrentScreen() or hs.screen.mainScreen()
  local f = screen:frame()
  local W, H = 580, 200
  local frame = { x = f.x + f.w - W - 8, y = f.y + f.h - H - 8, w = W, h = H }
  local sc = tonumber(data.scale) or 2
  local init = {
    name = path:match("([^/]+)$"), dir = shortDir(path), dur = data.span, size = fileSize(path),
    w = data.rect and math.floor(data.rect.w * sc) or nil, h = data.rect and math.floor(data.rect.h * sc) or nil,
    mask = data.mask, mic = data.mic == true,
  }
  local card
  card = makeHud(frame, "card", function(body)
    local a = body.action
    if a == "edit" then closeCard(); M.openEditor(path)
    elseif a == "reveal" then reveal(path); closeCard()
    elseif a == "copy" then
      if copyFile(path) then card.js("Hud.copied()") else toast("Kopyalanamadı", 1.2) end
      cardTimer(8)
    elseif a == "videos" then
      closeCard()
      if Clip and Clip.openVideos then Clip.openVideos(path) else reveal(path) end
    elseif a == "close" then closeCard()
    elseif a == "hold" then if card.timer then pcall(function() card.timer:stop() end); card.timer = nil end
    elseif a == "release" then cardTimer(6)
    end
  end, function(h)
    h.js("Hud.card(" .. hs.json.encode(init) .. ")")
    if Clip and Clip.videoInfo then
      Clip.videoInfo(path, function(info)
        if CARD == h and type(info) == "table" then h.js("Hud.update(" .. hs.json.encode(info) .. ")") end
      end)
    end
  end)
  card.path = path
  CARD = card
  cardTimer(16)
end

---------------------------------------------------------------------------------------------------- recording
local R = nil -- the running recording: see begin()

local function stopTimers()
  if not R then return end
  for _, k in ipairs({ "tick", "pulse", "cdTimer", "killer", "nudger", "cap" }) do
    if R[k] then pcall(function() R[k]:stop() end); R[k] = nil end
  end
end

local function dropChrome()
  if not R then return end
  stopTimers()
  if R.esc then pcall(function() R.esc:delete() end); R.esc = nil end
  if R.tap then pcall(function() R.tap:stop() end); R.tap = nil end
  if R.outline then pcall(function() R.outline:delete() end); R.outline = nil end
  if R.countdown then pcall(function() R.countdown:delete() end); R.countdown = nil end
  if R.menu then pcall(function() R.menu:delete() end); R.menu = nil end
  if R.pill then R.pill.close(); R.pill = nil end
end

local function reduceMotion()
  local ok, st = pcall(hs.accessibilityState)
  return ok and type(st) == "table" and st.ReduceMotion == true
end

local function fmtTime(s)
  s = math.max(0, math.floor(s))
  return string.format("%02d:%02d", math.floor(s / 60), s % 60)
end

-- Monospaced digits keep the timer from jittering; fall back to the system font if the name is unknown.
local timerFont
local function menuTitle(sec)
  if not timerFont then
    timerFont = ".AppleSystemUIFont"
    for _, n in ipairs({ ".AppleSystemUIFontMonospacedNumbers", "Menlo" }) do
      local ok, valid = pcall(hs.styledtext.validFont, n)
      if ok and valid then timerFont = n; break end
    end
  end
  local ok, st = pcall(function()
    return hs.styledtext.new("● ", { font = { name = ".AppleSystemUIFont", size = 11 }, color = { red = 1, green = 0.27, blue = 0.23 }, baselineOffset = 1 })
      .. hs.styledtext.new(fmtTime(sec), { font = { name = timerFont, size = 13 } })
  end)
  return ok and st or ("● " .. fmtTime(sec))
end

local function buildMenu()
  local sec = (R and R.t0) and (now() - R.t0) or 0
  return {
    { title = "Kaydediliyor · " .. fmtTime(sec), disabled = true },
    { title = "-" },
    { title = "Kaydı Bitir", fn = function() M.stop() end },
    { title = "Vazgeç", fn = function() M.discard() end },
  }
end

local function showMenubar()
  local ok, mb = pcall(hs.menubar.new)
  if not ok or not mb then return end
  R.menu = mb
  mb:setTitle(menuTitle(0))
  pcall(function() mb:setTooltip("Clipstia kaydediyor · bitirmek için ⌘.") end)
  mb:setMenu(buildMenu)
  R.tick = hs.timer.doEvery(0.5, function()
    if R and R.menu and R.t0 then R.menu:setTitle(menuTitle(now() - R.t0)) end
  end)
end

-- Thin outline just outside the recorded rect: a 2 px rounded stroke 3 px away from the edge.
local OUT_PAD = 8
local function showOutline()
  if R.full then return end
  local g = R.g
  local c = hs.canvas.new({ x = g.x - OUT_PAD, y = g.y - OUT_PAD, w = g.w + OUT_PAD * 2, h = g.h + OUT_PAD * 2 })
  c:level(hs.canvas.windowLevels.overlay)
  c:behavior(hs.canvas.windowBehaviors.canJoinAllSpaces + hs.canvas.windowBehaviors.stationary)
  c[1] = { type = "rectangle", action = "stroke", strokeWidth = 2,
    strokeColor = { red = 1, green = 0.27, blue = 0.23, alpha = 0.9 },
    roundedRectRadii = { xRadius = 5, yRadius = 5 },
    frame = { x = OUT_PAD - 4, y = OUT_PAD - 4, w = g.w + 8, h = g.h + 8 } }
  c:show()
  R.outline = c
  if reduceMotion() then return end
  local t0 = now()
  R.pulse = hs.timer.doEvery(1 / 15, function()
    if not (R and R.outline) then return end
    local a = 0.6 + 0.35 * (0.5 + 0.5 * math.cos((now() - t0) * math.pi)) -- one slow breath every 2 s
    R.outline[1].strokeColor = { red = 1, green = 0.27, blue = 0.23, alpha = a }
  end)
end

-- Control pill. Its whole frame (transparent margin included) stays outside the recorded rect plus the
-- outline, so it can never appear in the movie; pillFrame returns nil when there is no such place.
local PILL_W, PILL_H, PILL_GAP = 480, 72, 6
local function keepOut(fr, g)
  local pad = OUT_PAD + 2
  local box = { x = g.x - pad, y = g.y - pad, w = g.w + pad * 2, h = g.h + pad * 2 }
  if not frameHits(fr, box) then return fr end
  local opts = {
    { x = box.x - fr.w, y = fr.y }, { x = box.x + box.w, y = fr.y },
    { x = fr.x, y = box.y - fr.h }, { x = fr.x, y = box.y + box.h },
  }
  local best, bd
  for _, o in ipairs(opts) do
    local d = math.abs(o.x - fr.x) + math.abs(o.y - fr.y)
    if not bd or d < bd then best, bd = o, d end
  end
  return { x = best.x, y = best.y, w = fr.w, h = fr.h }
end

local function inside(fr, s) return fr.x >= s.x and fr.y >= s.y and fr.x + fr.w <= s.x + s.w and fr.y + fr.h <= s.y + s.h end

local function pillFrame()
  local g, sf = R.g, R.screen:frame()
  local cx, cy = g.x + (g.w - PILL_W) / 2, g.y + (g.h - PILL_H) / 2
  local clampX = function(x) return math.max(sf.x + 4, math.min(x, sf.x + sf.w - PILL_W - 4)) end
  local clampY = function(y) return math.max(sf.y + 4, math.min(y, sf.y + sf.h - PILL_H - 4)) end
  if not R.full then
    local tries = {
      { x = clampX(cx), y = g.y + g.h + OUT_PAD + PILL_GAP },
      { x = clampX(cx), y = g.y - OUT_PAD - PILL_GAP - PILL_H },
      { x = g.x + g.w + OUT_PAD + PILL_GAP, y = clampY(cy) },
      { x = g.x - OUT_PAD - PILL_GAP - PILL_W, y = clampY(cy) },
    }
    for _, t in ipairs(tries) do
      local fr = { x = t.x, y = t.y, w = PILL_W, h = PILL_H }
      if inside(fr, sf) and keepOut(fr, g) == fr then return fr end
    end
  end
  -- full screen or no room around the region: another display, bottom centre
  for _, s in ipairs(hs.screen.allScreens() or {}) do
    if s:id() ~= R.screen:id() then
      local f = s:frame()
      local fr = { x = f.x + (f.w - PILL_W) / 2, y = f.y + f.h - PILL_H - 24, w = PILL_W, h = PILL_H }
      if not frameHits(fr, R.g) then return fr end
    end
  end
  return nil
end

local function showPill()
  local fr = pillFrame()
  if not fr then return end
  local rec = R
  R.pill = makeHud(fr, "pill", function(body)
    if R ~= rec then return end
    if body.action == "stop" then M.stop()
    elseif body.action == "discard" then M.discard()
    end
  end, function(h)
    if R ~= rec then return end
    h.js("Hud.pill(" .. hs.json.encode({ elapsed = R.t0 and (now() - R.t0) or 0, max = maxMinutes() * 60,
      keys = stopKeys(), mic = R.mic, mask = R.mask }) .. ")")
  end, function(f)
    if R ~= rec then return f end
    return keepOut(f, R.g)
  end)
end

-- Clicks and pointer samples, in seconds since the task started and in rect units (0..1 inside the rect).
local function startTap()
  local T = hs.eventtap.event.types
  local g = R.g
  local lastMove = -1
  local ok, tap = pcall(hs.eventtap.new, { T.leftMouseDown, T.rightMouseDown, T.mouseMoved, T.leftMouseDragged, T.rightMouseDragged }, function(e)
    if not (R and R.t0) then return false end
    local t = now() - R.t0
    local p = e:location()
    local x = math.floor((p.x - g.x) / g.w * 10000 + 0.5) / 10000
    local y = math.floor((p.y - g.y) / g.h * 10000 + 0.5) / 10000
    local ty = e:getType()
    t = math.floor(t * 1000 + 0.5) / 1000
    if ty == T.leftMouseDown or ty == T.rightMouseDown then
      table.insert(R.clicks, { t = t, x = x, y = y, b = (ty == T.rightMouseDown) and 2 or 1 })
      table.insert(R.moves, { t = t, x = x, y = y })
    elseif t - lastMove >= 1 / 15 then
      lastMove = t
      table.insert(R.moves, { t = t, x = x, y = y })
    end
    return false -- observe only
  end)
  if ok and tap then R.tap = tap; tap:start() end
end

local function writeEvents(path)
  local p = hs.mouse.absolutePosition()
  local data = {
    version = 1, span = R.span, rect = R.rect, scale = R.scale, full = R.full,
    mic = R.mic, cursorBaked = R.cursor, started = R.stamp, mask = R.mask,
    clicks = R.clicks, moves = R.moves,
    endPos = p and { x = (p.x - R.g.x) / R.g.w, y = (p.y - R.g.y) / R.g.h } or nil,
  }
  local f = io.open(path or R.json, "w")
  if f then f:write(hs.json.encode(data)); f:close() end
  return data
end

local finished -- forward

local function launch()
  hs.fs.mkdir(DIR .. "/clipdata")
  hs.fs.mkdir(TMP)
  os.remove(R.mov)
  local g = R.g
  local args = { "-v", "-x", "-V", tostring(math.floor(maxMinutes() * 60)),
    string.format("-R%d,%d,%d,%d", g.x, g.y, g.w, g.h) }
  if R.cursor then table.insert(args, "-C") end
  if R.mic then table.insert(args, "-g") end
  table.insert(args, R.mov)
  local rec = R
  -- The stream callback drains stdout/stderr so the pipe never fills; stdin stays an open pipe, which
  -- is what keeps screencapture recording ("type any character or ctrl-c to stop").
  local task = hs.task.new("/usr/sbin/screencapture", function(code, _, err)
    if R ~= rec then return end
    rec.exitCode, rec.err = code, err
    finished()
  end, function() return true end, args)
  if not task or not task:start() then
    dropChrome(); R = nil; M.active = false
    toast("Kayıt başlatılamadı", 1.6)
    return
  end
  R.task = task
  R.t0 = now()
  R.stamp = os.time()
  showMenubar()
  showPill()
  startTap()
  -- safety cap: screencapture's own -V should end it; this also covers a hung task
  R.cap = hs.timer.doAfter(maxMinutes() * 60 + 5, function() if R == rec then M.stop() end end)
end

local function runCountdown(done)
  local g = R.g
  local S = 132
  local c = hs.canvas.new({ x = g.x + (g.w - S) / 2, y = g.y + (g.h - S) / 2, w = S, h = S + 34 })
  c:level(hs.canvas.windowLevels.overlay)
  c:behavior(hs.canvas.windowBehaviors.canJoinAllSpaces)
  local function txt(s, size, alpha)
    return hs.styledtext.new(s, { font = { name = ".AppleSystemUIFont", size = size },
      color = { white = 1, alpha = alpha }, paragraphStyle = { alignment = "center" } })
  end
  c[1] = { type = "circle", action = "fill", center = { x = S / 2, y = S / 2 }, radius = S / 2 - 2,
    fillColor = { red = 0.09, green = 0.1, blue = 0.13, alpha = 0.78 } }
  c[2] = { type = "arc", action = "stroke", center = { x = S / 2, y = S / 2 }, radius = S / 2 - 9,
    startAngle = 0, endAngle = 359.9, strokeWidth = 3, strokeColor = { white = 1, alpha = 0.14 }, arcRadii = false }
  c[3] = { type = "arc", action = "stroke", center = { x = S / 2, y = S / 2 }, radius = S / 2 - 9,
    startAngle = 0, endAngle = 0.1, strokeWidth = 3, strokeColor = { red = 0.22, green = 0.74, blue = 0.97, alpha = 1 },
    arcRadii = false } -- no lines to the centre: a plain ring
  c[4] = { type = "text", text = txt("3", 58, 1), frame = { x = 0, y = S / 2 - 38, w = S, h = 76 } }
  c[5] = { type = "text", text = txt("Esc ile vazgeç", 12, 0.8), frame = { x = 0, y = S + 12, w = S, h = 20 } }
  -- no room for the control pill (full screen on one display): say here how the recording stops
  if R.noPill then
    local k = stopKeys()
    c:frame({ x = g.x + (g.w - 300) / 2, y = g.y + (g.h - S) / 2, w = 300, h = S + 58 })
    for i = 1, 5 do
      local e = c[i]
      if e.center then e.center = { x = e.center.x + (300 - S) / 2, y = e.center.y } end
      if e.frame then e.frame = { x = 0, y = e.frame.y, w = 300, h = e.frame.h } end
    end
    c[6] = { type = "text", text = txt((k ~= "" and (k .. " ya da ") or "") .. "menü çubuğundaki ● ile durdur", 12, 0.8),
      frame = { x = 0, y = S + 32, w = 300, h = 20 } }
  end
  c:show()
  R.countdown = c
  local t0, shown = now(), 3
  local rec = R
  R.cdTimer = hs.timer.doEvery(1 / 30, function()
    if R ~= rec or not R.countdown then return end
    local e = now() - t0
    if e >= 3 then
      R.cdTimer:stop(); R.cdTimer = nil
      R.countdown:delete(); R.countdown = nil
      if R.esc then R.esc:delete(); R.esc = nil end
      -- one frame for the window server to drop the countdown before the first video frame
      Keep.after(0.05, function() if R == rec then done() end end)
      return
    end
    local n = 3 - math.floor(e)
    if n ~= shown then shown = n; R.countdown[4].text = txt(tostring(n), 58, 1) end
    R.countdown[3].endAngle = math.max(0.1, (e % 1) * 360)
  end)
end

local function begin(rect, screen, opts, full)
  if M.active then return end
  screen = screen or hs.mouse.getCurrentScreen() or hs.screen.mainScreen()
  local f = screen:fullFrame()
  local p = prefs()
  opts = type(opts) == "table" and opts or {}
  local function pick(k, dflt) if opts[k] ~= nil then return opts[k] end; if p[k] ~= nil then return p[k] end; return dflt end
  rect = rect or { x = 0, y = 0, w = f.w, h = f.h }
  -- whole points, even sizes (H.264 wants even pixel sizes on 1x screens), clamped to the screen
  local x = math.max(0, math.floor(rect.x + 0.5))
  local y = math.max(0, math.floor(rect.y + 0.5))
  local w = math.min(math.floor(rect.w + 0.5), math.floor(f.w) - x)
  local h = math.min(math.floor(rect.h + 0.5), math.floor(f.h) - y)
  w, h = w - w % 2, h - h % 2
  if w < 32 or h < 32 then toast("Kayıt alanı çok küçük", 1.4); return end
  full = full or (x == 0 and y == 0 and w >= math.floor(f.w) - 1 and h >= math.floor(f.h) - 1)
  local mode = screen:currentMode()
  local id = os.date("%Y%m%d-%H%M%S")
  R = {
    id = id, mov = TMP .. "/" .. id .. ".mov", json = TMP .. "/" .. id .. ".json",
    rect = { x = x, y = y, w = w, h = h }, g = { x = math.floor(f.x) + x, y = math.floor(f.y) + y, w = w, h = h },
    scale = (mode and mode.scale) or 2, screen = screen, full = full,
    mic = pick("mic", false) == true, cursor = pick("cursor", false) == true,
    mask = opts.mask == "circle" and "circle" or nil,
    clicks = {}, moves = {},
  }
  M.active = true
  closeCard()
  R.noPill = pillFrame() == nil
  showOutline()
  if pick("countdown", true) then
    R.esc = hs.hotkey.new({}, "escape", function() M.stop() end)
    R.esc:enable()
    runCountdown(launch)
  else
    launch()
  end
end

function M.startRegion(rect, screen, opts) begin(rect, screen, opts, false) end
function M.startFull(screen, opts) begin(nil, screen, opts, true) end

-- Called when the screencapture task exits (stopped by us, -V cap, or a failure).
finished = function()
  local rec = R
  if not rec then return end
  rec.span = rec.stopAt and (rec.stopAt - rec.t0) or (now() - rec.t0)
  dropChrome()
  R, M.active = nil, false
  local ok = fileSize(rec.mov) > 0
  if rec.discard then
    os.remove(rec.mov); os.remove(rec.json)
    toast("Kayıt silindi", 1.0)
    return
  end
  if not ok then
    os.remove(rec.mov)
    local early = rec.span < 1.5 and not rec.stopAt
    toast(early and "Kayıt başlatılamadı: Ekran Kaydı iznini kontrol et" or "Kayıt kaydedilemedi", 2.2)
    return
  end
  -- Save the raw movie right away (a rename on the same volume, else a copy), with its events beside it,
  -- then show the result card. The editor only ever opens on request (Düzenle).
  local dst = uniqueOut(rec.stamp or os.time(), "mov")
  R = rec -- writeEvents reads R
  local data = writeEvents(M.sidecar(dst))
  R = nil
  local function done(ok)
    os.remove(rec.json)
    if not ok then
      os.remove(M.sidecar(dst))
      -- keep the temporary movie and open it in the editor: its Ham Kaydı Sakla button still works
      toast("Kayıt klasöre taşınamadı: düzenleyicide açılıyor", 2)
      M.openEditor(rec.mov, data)
      return
    end
    os.remove(rec.mov)
    showCard(dst, data, rec.screen)
  end
  if os.rename(rec.mov, dst) then return done(true) end
  copyAsync(rec.mov, dst, function(ok) done(ok and fileSize(dst) > 0) end)
end

function M.stop()
  if not R then return end
  if not R.task then -- still counting down: cancel, nothing was recorded
    dropChrome(); R, M.active = nil, false
    return
  end
  if R.stopAt then return end
  R.stopAt = now()
  if R.tap then pcall(function() R.tap:stop() end); R.tap = nil end
  if R.outline then pcall(function() R.outline:delete() end); R.outline = nil end
  local task, rec = R.task, R
  pcall(function() task:interrupt() end)
  rec.nudger = hs.timer.doAfter(1.5, function()
    if R == rec and task:isRunning() then pcall(function() task:setInput("q\n") end) end
  end)
  rec.killer = hs.timer.doAfter(4, function()
    if R == rec and task:isRunning() then pcall(function() task:terminate() end) end
  end)
end

function M.discard()
  if not R then return end
  R.discard = true
  M.stop()
end

function M.toggle()
  if M.active then return M.stop() end
  if Shot and Shot.start then Shot.start({ mode = "video" }) end
end

---------------------------------------------------------------------------------------------------- editor
local E = nil -- the open editor: { wv, uc, mov, json, data, out, saved, rawSaved, ... }

local function ejs(code)
  if E and E.wv then E.wv:evaluateJavaScript(code) end
end

local function closeOut(remove)
  if E and E.out then
    if E.out.fh then pcall(function() E.out.fh:close() end) end
    if remove and E.out.tmp then os.remove(E.out.tmp) end
    E.out = nil
  end
end

local function destroyEditor(keepRaw)
  if not E then return end
  local ed = E
  closeOut(true)
  if ed.wv then pcall(function() ed.wv:hide(); ed.wv:delete() end) end
  E = nil
  local function cleanup()
    os.remove(ed.mov); if ed.json then os.remove(ed.json) end
  end
  if keepRaw and not ed.rawSaved and ed.ownsMov then
    local dst = uniqueOut(ed.stamp, "mov")
    copyAsync(ed.mov, dst, function(ok)
      if ok then announce(dst) else toast("Ham kayıt saklanamadı", 1.6) end
      cleanup()
    end)
  elseif ed.ownsMov then
    cleanup()
  end
  if ed.prevWin and ed.prevWin:application() then pcall(function() ed.prevWin:focus() end) end
  Keep.after(1.5, function() collectgarbage("collect") end)
end

local function saveRaw()
  if not E then return end
  local ed = E
  local dst = uniqueOut(ed.stamp, "mov")
  copyAsync(ed.mov, dst, function(ok)
    if not ok then toast("Ham kayıt saklanamadı", 1.6); return end
    if E == ed then ed.rawSaved = dst end
    announce(dst)
    if E == ed then ejs("Rec.rawSaved(" .. hs.json.encode({ name = dst:match("([^/]+)$"), path = dst }) .. ")") end
  end)
end

-- Export chunks arrive in order from the page, but are buffered by sequence number anyway.
local function writeChunk(body)
  local o = E and E.out
  if not o or not o.fh then return end
  local seq = tonumber(body.seq) or -1
  o.buf[seq] = body.data or ""
  while o.buf[o.next] do
    local raw = hs.base64.decode(o.buf[o.next]) or ""
    o.buf[o.next] = nil
    o.fh:write(raw)
    o.bytes = o.bytes + #raw
    o.next = o.next + 1
  end
end

local function finishExport(body)
  local o = E and E.out
  if not o then return end
  pcall(function() o.fh:close() end)
  o.fh = nil
  local ed = E
  local tmp = o.tmp
  if fileSize(tmp) == 0 or (tonumber(body.count) and o.next ~= tonumber(body.count)) then
    os.remove(tmp); E.out = nil
    ejs("Rec.exportFailed('write')")
    return
  end
  local function deliver(path)
    if E ~= ed then announce(path); return end
    ed.saved = path
    E.out = nil
    announce(path)
    ejs("Rec.saved(" .. hs.json.encode({ name = path:match("([^/]+)$"), path = path }) .. ")")
  end
  if o.gif then
    local ff = ffmpegPath()
    local dst = uniqueOut(ed.stamp, "gif", ed.orig)
    ejs("Rec.converting()")
    local vf = "fps=15,scale='min(960,iw)':-1:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=sierra2_4a:diff_mode=rectangle"
    local t = ff and Keep.task(ff, function(code)
      os.remove(tmp)
      if code == 0 and fileSize(dst) > 0 then deliver(dst)
      else os.remove(dst); if E == ed then E.out = nil; ejs("Rec.exportFailed('gif')") end end
    end, { "-y", "-loglevel", "error", "-i", tmp, "-vf", vf, "-loop", "0", dst }, true)
    if not t then os.remove(tmp); E.out = nil; ejs("Rec.exportFailed('gif')") end
    return
  end
  local dst = uniqueOut(ed.stamp, o.ext, ed.orig)
  local okMove = os.rename(tmp, dst)
  if okMove then deliver(dst) return end
  copyAsync(tmp, dst, function(ok)
    os.remove(tmp)
    if ok then deliver(dst) elseif E == ed then E.out = nil; ejs("Rec.exportFailed('write')") end
  end)
end

-- The page could not read the movie itself (file:// is a different origin in WKWebView): hand it the
-- bytes in pieces it asks for, one at a time, so neither side ever holds a giant string.
local function sendPiece(seq)
  if not E then return end
  local size = fileSize(E.mov)
  if size > MAX_STREAM then ejs("Rec.feed(-1,0,null)"); return end
  local f = io.open(E.mov, "rb")
  if not f then ejs("Rec.feed(-1,0,null)"); return end
  f:seek("set", seq * PULL)
  local data = f:read(PULL)
  f:close()
  local total = math.ceil(size / PULL)
  if not data or #data == 0 then ejs(string.format("Rec.feed(%d,%d,null)", seq, total)); return end
  ejs(string.format("Rec.feed(%d,%d,%s)", seq, total, jsonStr(hs.base64.encode(data))))
end

local function onEditorMessage(msg)
  local body = msg.body or {}
  local a = body.action
  if not E then return end
  if a == "ready" then
    E.ready = true
    ejs(require("panel").themeJS())
    local d = E.data or {}
    local init = {
      src = "file://" .. E.mov .. "?t=" .. math.floor(now() * 1000), name = E.mov:match("([^/]+)$"),
      w = d.rect and d.rect.w, h = d.rect and d.rect.h, scale = d.scale, span = d.span,
      mic = d.mic == true, cursorBaked = d.cursorBaked == true,
      clicks = d.clicks or {}, moves = d.moves or {}, gif = ffmpegPath() ~= nil, bytes = fileSize(E.mov),
      streamLimit = MAX_STREAM, style = hs.settings.get("rec.style"),
      -- a saved recording (recordingDir): nothing to keep on close, exports land next to it
      autoSaved = E.orig and { name = E.orig:match("([^/]+)$"), path = E.orig, dir = shortDir(E.orig) } or nil,
      mask = d.mask, fmt = prefs().fmt,
    }
    ejs("Rec.load(" .. hs.json.encode(init) .. ")")
  elseif a == "pull" then
    sendPiece(tonumber(body.seq) or 0)
  elseif a == "style" then
    if type(body.style) == "table" then hs.settings.set("rec.style", body.style) end
  elseif a == "exportBegin" then
    closeOut(true)
    local ext = body.ext == "webm" and "webm" or "mp4"
    local tmp = TMP .. "/" .. (E.id or "export") .. "-out." .. ext
    local fh = io.open(tmp, "wb")
    if not fh then ejs("Rec.exportFailed('write')"); return end
    E.out = { fh = fh, tmp = tmp, ext = ext, gif = body.gif == true and ffmpegPath() ~= nil, next = 0, buf = {}, bytes = 0 }
  elseif a == "chunk" then
    writeChunk(body)
  elseif a == "done" then
    finishExport(body)
  elseif a == "exportCancel" then
    closeOut(true)
  elseif a == "saveRaw" then
    saveRaw()
  elseif a == "reveal" then
    reveal(body.path or E.saved or E.rawSaved or E.orig)
  elseif a == "videos" then
    local p = E.saved or E.orig
    destroyEditor(false)
    if Clip and Clip.openVideos then Clip.openVideos(p) end
  elseif a == "close" then
    destroyEditor(body.keep == true)
  elseif a == "dragStart" then
    E.dragFrame = E.wv:frame()
  elseif a == "drag" then
    local f0 = E.dragFrame
    if f0 then E.wv:topLeft({ x = f0.x + (tonumber(body.dx) or 0), y = f0.y + (tonumber(body.dy) or 0) }) end
  elseif a == "error" then
    pcall(print, "rec: page error: " .. tostring(body.message))
  end
end

-- events: the table written next to the movie (nil: its sidecar, else <mov>.json if present).
-- A movie outside ~/.hammerspoon (a saved recording) is opened through a hard link (else an APFS clone)
-- in clipdata/rec: the page reads file:// URLs below ~/.hammerspoon, the original stays untouched.
local openNow
function M.openEditor(mov, events)
  if type(mov) ~= "string" or not hs.fs.attributes(mov) then return end
  closeCard()
  if E then destroyEditor(true) end -- one editor at a time; an older one keeps its raw movie
  if not events then
    for _, j in ipairs({ M.sidecar(mov) or "", (mov:gsub("%.mov$", ".json")) }) do
      local raw = readFile(j)
      local ok, d = pcall(hs.json.decode, raw or "")
      if ok and type(d) == "table" then events = d; break end
    end
    events = events or {}
  end
  if mov:find(DIR .. "/", 1, true) == 1 then return openNow(mov, events, nil) end
  hs.fs.mkdir(DIR .. "/clipdata"); hs.fs.mkdir(TMP)
  local ext = mov:match("%.(%w+)$") or "mov"
  local link = TMP .. "/edit-" .. os.date("%Y%m%d-%H%M%S") .. "." .. ext:lower()
  os.remove(link)
  Keep.task("/bin/ln", function(code)
    if code == 0 then return openNow(link, events, mov) end
    copyAsync(mov, link, function(ok)
      if ok then openNow(link, events, mov) else toast("Kayıt açılamadı", 1.4) end
    end)
  end, { mov, link })
end

-- orig: the saved file this editor works on (nil for a fresh temporary movie)
openNow = function(mov, events, orig)
  local json = M.sidecar(orig or mov) or (mov:gsub("%.mov$", ".json"))
  local screen = hs.mouse.getCurrentScreen() or hs.screen.mainScreen()
  local f = screen:frame()
  local W = math.min(f.w - 24, math.max(1212, math.floor(f.w * 0.8)), 1632)
  local H = math.min(f.h - 24, math.max(792, math.floor(f.h * 0.84)), 1032)
  E = { mov = mov, json = (not orig) and json or nil, data = events, id = mov:match("([^/]+)%.%w+$"),
    stamp = tonumber(events.started) or os.time(), ownsMov = mov:find(TMP, 1, true) == 1,
    orig = orig, rawSaved = orig, prevWin = hs.window.focusedWindow() }
  local uc = hs.webview.usercontent.new("rec")
  uc:setCallback(function(msg)
    local ok, err = pcall(onEditorMessage, msg)
    if not ok then print("rec: " .. tostring(err)) end
  end)
  local wv = hs.webview.new({ x = f.x + (f.w - W) / 2, y = f.y + (f.h - H) / 2, w = W, h = H }, { developerExtrasEnabled = false }, uc)
    :windowStyle({ "borderless" })
    :allowTextEntry(true)
    :transparent(true)
    :shadow(false)
    :closeOnEscape(false)
    :deleteOnClose(false)
    :level(hs.drawing.windowLevels.floating)
    :behavior(hs.drawing.windowBehaviors.moveToActiveSpace)
  E.uc, E.wv = uc, wv
  wv:url("file://" .. HTML .. "?lang=" .. require("panel").lang())
  wv:show()
  wv:bringToFront(true)
  local win = wv:hswindow()
  if win then win:focus() end
end

M.isEditorOpen = function() return E ~= nil end
M.hasGif = function() return ffmpegPath() ~= nil end

-- Unassigned shortcut in the registry (hub › Kısayollar): record the screen under the mouse at once,
-- with the remembered options (mic, cursor, countdown); pressed again it stops.
if Keys and Keys.define then
  Keep.after(0, function()
    Keys.define({ id = "recFull", group = "Araçlar", label = "Ekran Kaydı · Tüm Ekranı Hemen Kaydet", default = false,
      fn = function()
        if M.active then return M.stop() end
        if Shot and Shot.visible and Shot.close then Shot.close(true) end
        Keep.after(0.12, function() M.startFull(hs.mouse.getCurrentScreen(), {}) end)
      end })
  end)
end

-- Replace a previous instance (re-running dofile): stop its recording and close its editor.
if _G.Rec and type(_G.Rec) == "table" and _G.Rec ~= M and _G.Rec.shutdown then pcall(_G.Rec.shutdown) end
function M.shutdown()
  if R then R.discard = true; if R.task then pcall(function() R.task:terminate() end) end; dropChrome(); R = nil end
  M.active = false
  closeCard()
  if E then destroyEditor(false) end
end

return M
