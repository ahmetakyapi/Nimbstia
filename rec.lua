-- Rec: Clipstia's screen recorder and the video editor behind it (rec.html).
-- API (global Rec; init.lua loads it before Shot):
--   Rec.active                          true from the countdown until the movie is saved (or thrown away)
--   Rec.startRegion(rect, screen, opts) rect in points relative to the screen's top-left (shot.html's selection)
--   Rec.startFull(screen, opts)         the whole screen, no outline
--   Rec.stop()                          Bitir ve Kaydet: finish and save (during the countdown: cancel)
--   Rec.pause() / Rec.resume()          Duraklat / Devam Et
--   Rec.togglePause()
--   Rec.discard()                       stop and throw every segment away
--   Rec.toggle()                        stop if active, else open Clipstia in video mode
--   Rec.openEditor(movPath, events?)    open any .mov in the editor
--   Rec.copy(path) / Rec.reveal(path)   the file itself to the pasteboard / show it in Finder
--   Rec.sidecar(path)                   hidden events file next to a saved recording (".<name>.nimbstia.json")
--   Rec.LOG                             the diagnostics log of the last recording (clipdata/rec/last.log)
--   Rec.HELP_LABEL
-- opts = { mic = bool, cursor = bool (bake the system cursor in), countdown = bool, mask = "circle"? }; missing
-- keys come from the prefs shot.html remembers (hs.settings "rec.prefs"). mask = "circle": the square is
-- recorded as is and the editor starts with its round mask on. hs.settings "rec.sounds" = false (or
-- config.recordSounds = false) silences the start / stop cues.
--
-- Chrome while recording (none of it is ever inside the recorded rect):
--   * a control pill (rec.hud.html?view=pill, a small non-activating webview) next to the region:
--       recording  red breathing dot, elapsed / max (amber in the last minute), Duraklat, Bitir ve Kaydet, Sil
--       paused     amber dot, Duraklatıldı, frozen time, Devam Et, Kaydet, Sil
--       saving     spinner, Kaydediliyor…, buttons disabled
--     Sil asks once in place ("Silinsin mi?"). Shortcuts are keycaps in the tooltips: ⌘. (the rec /
--     Clipstia key) finishes and saves everywhere; Space (pause / resume) and Esc (discard) work while the
--     pill has the keyboard, never globally, so typing in the recorded app is never taken.
--     It is ALWAYS shown, in the first place that works: the full pill outside the rect (below, above,
--     right, left), the compact pill (time, pause, Bitir) outside it, the full pill on another display,
--     and last (full screen or nearly, one display) the compact pill inside the rect at the bottom centre,
--     hidden from screen capture (NSWindowSharingNone, set in-process; logged) and shown before the first
--     segment starts. Outside the rect a drag can never move it onto the rect. The stop key is on the
--     Bitir button itself, and the menu bar item may sit behind the notch, so the pill never relies on it.
--   * the menu bar item (red dot + mm:ss, amber bars while paused; menu: Duraklat / Devam Et, Bitir ve
--     Kaydet, Kaydı Sil).
--   * a thin breathing outline just OUTSIDE the rect (flashes once when a segment starts, dims while paused;
--     none for full screen).
--
-- Flow
--   1. Optional 3-2-1 countdown, an hs.canvas centred on the region. It ends before screencapture starts,
--      so it is never in the movie. Esc cancels, Enter starts at once (temporary hotkeys, countdown only).
--   2. SEGMENTS. screencapture cannot pause, so every stretch between start / resume and pause / finish is
--      its own screencapture run: /usr/sbin/screencapture -v -x -R x,y,w,h [-C] [-g] <tmp>/<id>-<n>.mov via
--      hs.task. -R takes global points with the origin at the main display's top-left, the same space as
--      hs.screen:fullFrame() (shot.lua captures stills with the same rect). There is no -V: the max length is
--      enforced by the tick timer here, so stdin is the only way the movie ever ends. Clicks and ~15 Hz
--      pointer samples are logged on the recording clock (paused time left out), normalised to the rect.
--   3. Ending a segment (pause, finish, discard): ONE character on its stdin ("type any character to stop",
--      the documented stop; the pipe is opened at launch with an empty write). SIGINT only if it is still
--      running after 2.5 s without writing, SIGTERM once the file has not grown for 15 s. SIGINT from a parent without a terminal can end screencapture
--      before the movie is finalised: that, and checking the size the instant the task exited, was the
--      "Kayıt kaydedilemedi" bug. After the exit the movie is polled (≤ 3 s, longer while it still grows)
--      until its size is > 0 and stable; if it stays empty, a .mov written next to it under another name is
--      adopted.
--      macOS 26 does not read stdin at all: 2.5 s more were recorded after every stop. There SIGINT comes first; it
--      closes the movie properly, in a few hundredths of a second.
--   4. Save: one segment is moved to recordingDir; several are joined first (bin/rec-join.js, AVFoundation
--      through JXA; ffmpeg concat as a fallback) and the event times are mapped onto the joined movie with
--      the real segment durations. A join that fails keeps every segment, moved to recordingDir as
--      "… (Bölüm n).mov". A result card (rec.hud.html?view=card) shows poster, duration, size, folder and
--      Düzenle / Kopyala / Finder'da Göster / Videolar'da Aç; it hides itself after ~8 s unless hovered. A
--      recording that could not be saved shows rec.hud.html?view=fail with the log path.
--   5. The editor (rec.html) opens on request, in its own webview on the movie (file:// URL). Exports come
--      back from the page in 1 s MediaRecorder chunks (base64) and are appended here in order. Closing it
--      without exporting leaves the saved movie in recordingDir untouched.
-- Diagnostics: every recording writes clipdata/rec/last.log (arguments, start / stop times, the stop method
-- used, exit codes, stderr, file sizes, the join's output).
-- Limits
--   Screen Recording permission (Clipstia already needs it); the microphone (-g) needs Microphone permission
--   for Hammerspoon. -C bakes the real cursor in, so the editor's smooth cursor is only offered without it.
--   Event times are aligned to each segment by its END (the stop moment is exact, screencapture's start-up
--   lag is not). Export runs in real time inside WebKit. No live mic level: macOS gives Hammerspoon no input
--   meter, so the pill shows a mic icon. GIF export needs ffmpeg (/opt/homebrew/bin or /usr/local/bin).
local Keep = require("keep")
local Media = require("media")
local T = require("native").t
local M = {}

local _preload = { hs.canvas, hs.menubar, hs.eventtap, hs.task, hs.json, hs.base64, hs.settings, hs.styledtext, hs.notify, hs.sharing, hs.pasteboard, hs.sound, hs.host }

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
  Media.ensureDir(dir)
  local base = orig and orig:gsub("%.[^./]+$", "") or (dir .. "/" .. T("Ekran Kaydı") .. " " .. os.date("%Y-%m-%d %H.%M.%S", stamp))
  local path, n = base .. "." .. ext, 2
  while hs.fs.symlinkAttributes(path) do path = base .. " (" .. n .. ")." .. ext; n = n + 1 end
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
  -- Raw movies only: an exported "X.mp4" beside "X.mov" must not use, move or trash the raw movie's events.
  if not dir or not name:lower():match("%.mov$") then return nil end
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

-- quiet: the editor's own sheet already says it
local function announce(path, quiet)
  local name = path:match("([^/]+)$")
  local copied = copyFile(path)
  if not quiet then toast((copied and "Kaydedildi + panoda: " or "Kaydedildi: ") .. name, 1.8) end
  pcall(function()
    hs.notify.new(function() reveal(path) end, {
      title = "Ekran Kaydı Kaydedildi", informativeText = name,
      hasActionButton = true, actionButtonTitle = "Finder'da Göster", withdrawAfter = 8,
    }):send()
  end)
end

-- Copy (APFS clone when possible) without blocking; cb(ok). limit: seconds after which a copy to a folder that no
-- longer answers (a share behind a VPN that dropped) counts as failed.
local function copyAsync(src, dst, cb, limit)
  local over, task = false, nil
  if limit then
    local whole = cb
    local timer
    cb = function(ok) if over then return end; over = true; Keep.cancel(timer); whole(ok) end
    timer = Keep.after(limit, function() if task and task:isRunning() then task:terminate() end; cb(false) end)
  end
  task = Keep.task("/bin/cp", function(code)
    if code == 0 then return cb(true) end
    if over then return end
    task = Keep.task("/bin/cp", function(c2) cb(c2 == 0) end, { src, dst })
    if not task then cb(false) end
  end, { "-c", src, dst })
  if not task then cb(false) end
end

---------------------------------------------------------------------------------------------------- hud webviews
-- Small floating pages (the control pill, the result card). Non-activating where Hammerspoon allows it,
-- so a click on them never takes focus from the app being recorded. Dragging is done here: the page
-- sends the pointer offset, constrain(frame) may move the frame (the pill keeps out of the recorded rect).
local function frameHits(a, b)
  return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

local function makeHud(frame, view, onMsg, onReady, constrain, query)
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
  wv:url("file://" .. HUD .. "?view=" .. view .. (query or "") .. "&lang=" .. require("panel").lang())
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
-- The screen as it is connected now, or nil when it was unplugged since.
local function present(screen)
  local id = screen and screen:id()
  for _, s in ipairs(id and hs.screen.allScreens() or {}) do if s:id() == id then return s end end
end

local CARD = nil -- the card of the last recording (or the failure note)
local CARD_LIFE = 8 -- seconds a card stays without the pointer on it

local function closeCard() if CARD then CARD.close(); CARD = nil end end
M.closeCard = closeCard

local function cardTimer(sec)
  if not CARD then return end
  if CARD.timer then pcall(function() CARD.timer:stop() end) end
  local c = CARD
  CARD.timer = hs.timer.doAfter(sec, function() if CARD == c then closeCard() end end)
end

-- path: the saved movie, data: its events table (span, rect, scale, mask), screen: where it was recorded,
-- warn: { title, text } when the movie was saved with problems (segments kept apart)
local function showCard(path, data, screen, warn)
  closeCard()
  screen = present(screen) or hs.mouse.getCurrentScreen() or hs.screen.mainScreen()
  local f = screen:frame()
  local W, H = 580, 200
  local frame = { x = f.x + f.w - W - 8, y = f.y + f.h - H - 8, w = W, h = H }
  local sc = tonumber(data.scale) or 2
  local life = warn and 20 or CARD_LIFE
  local init = {
    name = path:match("([^/]+)$"), dir = shortDir(path), dur = data.span, size = fileSize(path),
    w = data.rect and math.floor(data.rect.w * sc) or nil, h = data.rect and math.floor(data.rect.h * sc) or nil,
    mask = data.mask, mic = data.mic == true, life = life, warn = warn,
  }
  local card
  card = makeHud(frame, "card", function(body)
    local a = body.action
    if a == "edit" then closeCard(); M.openEditor(path)
    elseif a == "reveal" then reveal(path); closeCard()
    elseif a == "copy" then
      if copyFile(path) then card.js("Hud.copied()") else toast("Kopyalanamadı", 1.2) end
      cardTimer(CARD_LIFE)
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
  cardTimer(life)
end

-- A recording that could not be saved: what happened, where the log is, Günlüğü Kopyala / Finder'da Göster.
local function showFail(o, screen)
  closeCard()
  screen = present(screen) or hs.mouse.getCurrentScreen() or hs.screen.mainScreen()
  local f = screen:frame()
  local W, H = 500, 176
  local frame = { x = f.x + f.w - W - 8, y = f.y + f.h - H - 8, w = W, h = H }
  local logPath = o.log
  local init = { title = o.title, text = o.text, log = logPath and (shortDir(logPath) .. "/" .. logPath:match("([^/]+)$")) or nil, life = 30 }
  local card
  card = makeHud(frame, "fail", function(body)
    local a = body.action
    if a == "copyLog" then
      local txt = logPath and readFile(logPath)
      if txt and txt ~= "" then hs.pasteboard.setContents(txt); card.js("Hud.copied()") else toast("Günlük bulunamadı", 1.2) end
      cardTimer(30)
    elseif a == "revealLog" then reveal(o.reveal or logPath); closeCard()
    elseif a == "close" then closeCard()
    elseif a == "hold" then if card.timer then pcall(function() card.timer:stop() end); card.timer = nil end
    elseif a == "release" then cardTimer(12)
    end
  end, function(h) h.js("Hud.fail(" .. hs.json.encode(init) .. ")") end)
  CARD = card
  cardTimer(30)
end
---------------------------------------------------------------------------------------------------- recording
local R = nil -- the running recording: see begin()
local SC = "/usr/sbin/screencapture"
local JOIN = DIR .. "/bin/rec-join.js"
local LOG = TMP .. "/last.log"
local MIN_SEG = 0.8 -- a stop / pause this soon after a (re)start is a double press: ignored
local RED = { red = 1, green = 0.27, blue = 0.23 }
local AMBER = { red = 1, green = 0.72, blue = 0.18 }
M.LOG = LOG

local function rgba(c, a) return { red = c.red, green = c.green, blue = c.blue, alpha = a } end

-- Diagnostics: clipdata/rec/last.log, rewritten for every recording.
local function logw(line, fresh)
  hs.fs.mkdir(DIR .. "/clipdata"); hs.fs.mkdir(TMP)
  local t = now()
  local f = io.open(LOG, fresh and "w" or "a")
  if f then
    f:write(os.date("%H:%M:%S", math.floor(t)), string.format(".%03d  ", math.floor((t % 1) * 1000)), tostring(line), "\n")
    f:close()
  end
end
local function oneLine(s)
  s = tostring(s or ""):gsub("%s+$", "")
  if s == "" then return "-" end
  return (s:gsub("\n", "\n      "))
end

-- Start / stop cues, quiet, unless rec.sounds = false (hs.settings) or config.recordSounds = false.
local cueSound -- keeps the playing sound referenced so it is not collected mid-play
local function cue(name)
  if hs.settings.get("rec.sounds") == false or cfg().recordSounds == false then return end
  pcall(function()
    local s = hs.sound.getByName(name)
    if s then s:volume(0.22); s:play(); cueSound = s end
  end)
end

-- Recording clock: finished segments plus the running one; paused time is never counted.
local function elapsed(rec)
  rec = rec or R
  if not rec then return 0 end
  local s = rec.acc or 0
  local c = rec.cur
  if c and c.t0 and not c.t1 then s = s + (now() - c.t0) end
  return s
end

local function stopTimer(o, k)
  if o and o[k] then pcall(function() o[k]:stop() end); o[k] = nil end
end

local function stopTimers()
  if not R then return end
  for _, k in ipairs({ "tick", "pulse", "cdTimer" }) do stopTimer(R, k) end
end

local function dropHotkeys()
  if not R then return end
  for _, k in ipairs({ "esc", "enter" }) do
    if R[k] then pcall(function() R[k]:delete() end); R[k] = nil end
  end
end

-- Everything that is only there while recording; the pill stays when keepPill (it shows Kaydediliyor…).
local function dropChrome(keepPill)
  if not R then return end
  stopTimers()
  dropHotkeys()
  if R.tap then pcall(function() R.tap:stop() end); R.tap = nil end
  if R.outline then pcall(function() R.outline:delete() end); R.outline = nil end
  if R.countdown then pcall(function() R.countdown:delete() end); R.countdown = nil end
  if R.menu then pcall(function() R.menu:delete() end); R.menu = nil end
  if R.pill and not keepPill then R.pill.close(); R.pill = nil end
end

local function reduceMotion()
  local ok, st = pcall(hs.accessibilityState)
  return ok and type(st) == "table" and st.ReduceMotion == true
end

local function fmtTime(s)
  s = math.max(0, math.floor(s))
  return string.format("%02d:%02d", math.floor(s / 60), s % 60)
end

local function maxSec() return math.floor(maxMinutes() * 60) end

-- Monospaced digits keep the timer from jittering; fall back to the system font if the name is unknown.
local timerFont
local function menuTitle(sec, paused, late)
  if not timerFont then
    timerFont = ".AppleSystemUIFont"
    for _, n in ipairs({ ".AppleSystemUIFontMonospacedNumbers", "Menlo" }) do
      local ok, valid = pcall(hs.styledtext.validFont, n)
      if ok and valid then timerFont = n; break end
    end
  end
  local mark = paused and "❚❚ " or "● "
  local ok, st = pcall(function()
    local t = { font = { name = timerFont, size = 13 } }
    if late then t.color = rgba(AMBER, 1) end
    return hs.styledtext.new(mark, { font = { name = ".AppleSystemUIFont", size = paused and 9 or 11 },
        color = rgba(paused and AMBER or RED, 1), baselineOffset = paused and 2 or 1 })
      .. hs.styledtext.new(fmtTime(sec), t)
  end)
  return ok and st or (mark .. fmtTime(sec))
end

local function isPaused(rec) return rec.state == "paused" or rec.state == "pausing" end

local function buildMenu()
  local rec = R
  if not rec then return {} end
  local saving = rec.state == "saving"
  local paused = isPaused(rec)
  local head = saving and "Kaydediliyor…" or ((paused and "Duraklatıldı · " or "Kayıt Sürüyor · ") .. fmtTime(elapsed(rec)))
  return {
    { title = T(head), disabled = true },
    { title = "-" },
    paused and { title = T("Devam Et"), disabled = saving, fn = function() M.resume() end }
      or { title = T("Duraklat"), disabled = saving, fn = function() M.pause() end },
    { title = T("Bitir ve Kaydet"), disabled = saving, fn = function() M.stop() end },
    -- the pill asks before it deletes; the menu asks with a second item
    { title = T("Kaydı Sil"), disabled = saving, menu = { { title = T("Silmeyi Onayla"), fn = function() M.discard() end } } },
  }
end

local function paintMenu()
  if not (R and R.menu) then return end
  local sec = elapsed(R)
  R.menu:setTitle(menuTitle(sec, isPaused(R), maxSec() - sec < 60))
end

local function pushPill()
  if not (R and R.pill) then return end
  local st = R.state == "pausing" and "paused" or R.state
  R.pill.js("Hud.pill(" .. hs.json.encode({ state = st, elapsed = elapsed(R), max = maxSec(),
    keys = stopKeys(), mic = R.mic == true, mask = R.mask }) .. ")")
end

local function showMenubar()
  local ok, mb = pcall(hs.menubar.new)
  if not ok or not mb then return end
  R.menu = mb
  pcall(function()
    local k = stopKeys()
    mb:setTooltip("Clipstia kaydediyor" .. (k ~= "" and (" · bitirip kaydetmek için " .. k) or ""))
  end)
  mb:setMenu(buildMenu)
  paintMenu()
end

-- Thin outline just outside the recorded rect: a 2 px rounded stroke 3 px away from the edge.
local OUT_PAD = 8
local function showOutline()
  if R.full then return end
  local g = R.g
  local c = hs.canvas.new({ x = g.x - OUT_PAD, y = g.y - OUT_PAD, w = g.w + OUT_PAD * 2, h = g.h + OUT_PAD * 2 })
  c:level(hs.canvas.windowLevels.overlay)
  c:behavior(hs.canvas.windowBehaviors.canJoinAllSpaces + hs.canvas.windowBehaviors.stationary)
  c[1] = { type = "rectangle", action = "stroke", strokeWidth = 2, strokeColor = rgba(RED, 0.9),
    roundedRectRadii = { xRadius = 5, yRadius = 5 },
    frame = { x = OUT_PAD - 4, y = OUT_PAD - 4, w = g.w + 8, h = g.h + 8 } }
  c:show()
  R.outline = c
end

-- A segment starts: a short bright flash, then two slow breaths (steady on battery or with Reduce Motion).
local function outlineLive()
  stopTimer(R, "pulse")
  if not R.outline then return end
  local rec, t0, still = R, now(), reduceMotion() or hs.battery.powerSource() == "Battery Power"
  local FLASH = 0.45
  if still then rec.outline[1].strokeWidth = 2; rec.outline[1].strokeColor = rgba(RED, 0.85); return end
  rec.outline[1].strokeWidth = 3
  rec.outline[1].strokeColor = rgba(RED, 1)
  rec.pulse = hs.timer.doEvery(1 / 15, function()
    if R ~= rec or not rec.outline or rec.state ~= "recording" then return end
    local e = now() - t0
    if e < FLASH then return end
    rec.outline[1].strokeWidth = 2
    if e > FLASH + 4 then rec.outline[1].strokeColor = rgba(RED, 0.85); stopTimer(rec, "pulse"); return end
    rec.outline[1].strokeColor = rgba(RED, 0.6 + 0.35 * (0.5 + 0.5 * math.cos((e - FLASH) * math.pi)))
  end)
end

local function outlinePaused()
  stopTimer(R, "pulse")
  if not R.outline then return end
  R.outline[1].strokeWidth = 2
  R.outline[1].strokeColor = rgba(AMBER, 0.42)
end

-- Control pill. Its whole frame (transparent margin and tooltip band included) stays outside the recorded
-- rect plus the outline whenever there is room for it (see pillPlan for the order).
local PILL_W, PILL_H, PILL_GAP = 520, 100, 2
local MINI_W = 360 -- compact pill: time, pause, Bitir (the band above it holds the tooltips)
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

-- Where the pill goes: { frame, compact = bool, within = bool (inside the recorded rect) }. Never nil.
local function pillPlan(rec)
  rec = rec or R
  local g, sf = rec.g, rec.screen:frame()
  local function around(W)
    if rec.full then return nil end
    local cx, cy = g.x + (g.w - W) / 2, g.y + (g.h - PILL_H) / 2
    local clampX = function(x) return math.max(sf.x + 4, math.min(x, sf.x + sf.w - W - 4)) end
    local clampY = function(y) return math.max(sf.y + 4, math.min(y, sf.y + sf.h - PILL_H - 4)) end
    local tries = {
      { x = clampX(cx), y = g.y + g.h + OUT_PAD + PILL_GAP },
      { x = clampX(cx), y = g.y - OUT_PAD - PILL_GAP - PILL_H },
      { x = g.x + g.w + OUT_PAD + PILL_GAP, y = clampY(cy) },
      { x = g.x - OUT_PAD - PILL_GAP - W, y = clampY(cy) },
    }
    for _, t in ipairs(tries) do
      local fr = { x = t.x, y = t.y, w = W, h = PILL_H }
      if inside(fr, sf) and keepOut(fr, g) == fr then return fr end
    end
  end
  local fr = around(PILL_W)
  if fr then return { frame = fr } end
  fr = around(MINI_W)
  if fr then return { frame = fr, compact = true } end
  -- full screen or no room around the region: another display, bottom centre
  for _, sc in ipairs(hs.screen.allScreens() or {}) do
    if sc:id() ~= rec.screen:id() then
      local f = sc:frame()
      fr = { x = f.x + (f.w - PILL_W) / 2, y = f.y + f.h - PILL_H - 16, w = PILL_W, h = PILL_H }
      if not frameHits(fr, rec.g) then return { frame = fr } end
    end
  end
  -- one display, (nearly) all of it recorded: the compact pill inside, near the bottom of the rect
  local bx = math.max(g.x, math.min(g.x + (g.w - MINI_W) / 2, g.x + g.w - MINI_W))
  local by = math.max(g.y, math.min(g.y + g.h, sf.y + sf.h) - PILL_H - 14)
  return { frame = { x = bx, y = by, w = MINI_W, h = PILL_H }, compact = true, within = true }
end

M._pillPlan = pillPlan -- tests

-- Keep a Hammerspoon window out of screenshots and screen recordings. hs.webview has no API for it, so
-- the window is tagged with a unique title and NSWindow.sharingType is set to None through the JXA
-- Objective-C bridge, which hs.osascript runs inside Hammerspoon's own process. Returns true when set.
local function hideFromCapture(wv)
  local tag = string.format("nimbstia-hud-%d-%d", os.time(), math.random(1, 1e9))
  if not pcall(function() wv:windowTitle(tag) end) then return false end
  local okc, success, result = pcall(hs.osascript.javascript, string.format([[
ObjC.import('AppKit');
var ws = $.NSApplication.sharedApplication.windows, n = 0;
for (var i = 0; i < ws.count; i++) {
  var w = ws.objectAtIndex(i);
  if (w.title.js === '%s') { w.sharingType = 0; n++; }
}
n;]], tag))
  -- hs.osascript.javascript returns success, result, raw descriptor
  return okc and success == true and (tonumber(result) or 0) > 0
end

local function showPill()
  if R.pill then return end
  local plan = R.pillPlan or pillPlan()
  local rec = R
  R.pill = makeHud(plan.frame, "pill", function(body)
    if R ~= rec then return end
    local a = body.action
    if a == "stop" then M.stop()
    elseif a == "pause" then M.pause()
    elseif a == "resume" then M.resume()
    elseif a == "togglePause" then M.togglePause()
    elseif a == "discard" then M.discard()
    end
  end, function()
    if R ~= rec then return end
    pushPill()
  end, function(f)
    if R ~= rec then return f end
    if plan.within then -- inside the rect: anywhere on that display
      local sf = rec.screen:fullFrame()
      return { x = math.max(sf.x, math.min(f.x, sf.x + sf.w - f.w)), y = math.max(sf.y, math.min(f.y, sf.y + sf.h - f.h)), w = f.w, h = f.h }
    end
    return keepOut(f, R.g)
  end, plan.compact and "&compact=1" or nil)
  if plan.within and R.pill.wv then
    local hidden = hideFromCapture(R.pill.wv)
    logw("pill inside the recorded area · hidden from capture: " .. tostring(hidden))
  else
    logw(string.format("pill %s at %d,%d", plan.compact and "compact" or "full", math.floor(plan.frame.x), math.floor(plan.frame.y)))
  end
end

-- Clicks and pointer samples on the recording clock (paused time left out), in rect units (0..1 inside).
local function startTap()
  local T = hs.eventtap.event.types
  local g = R.g
  local lastMove = -1
  local ok, tap = pcall(hs.eventtap.new, { T.leftMouseDown, T.rightMouseDown, T.mouseMoved, T.leftMouseDragged, T.rightMouseDragged }, function(e)
    if not (R and R.state == "recording" and R.cur and not R.cur.t1) then return false end
    local t = math.floor(elapsed(R) * 1000 + 0.5) / 1000
    local p = e:location()
    local x = math.floor((p.x - g.x) / g.w * 10000 + 0.5) / 10000
    local y = math.floor((p.y - g.y) / g.h * 10000 + 0.5) / 10000
    local ty = e:getType()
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

-- Recording clock -> movie time. Each kept segment k covers [w0, w0 + span) of the clock and d seconds of
-- the movie (its real duration from the join, else its span); screencapture's start-up lag is cut from the
-- segment's start, so it lines up by its end, the exact moment. Events of lost segments are dropped.
-- Returns the mapper and the movie's length on that scale.
local function timeMap(rec, durs)
  local pieces, wall, movie, j = {}, 0, 0, 0
  for _, s in ipairs(rec.segs) do
    local span = math.max(0, (s.t1 or s.t0) - s.t0)
    if s.ok then
      j = j + 1
      local d = durs and tonumber(durs[j]) or span
      table.insert(pieces, { w0 = wall, w1 = wall + span, m0 = movie, lag = math.max(0, span - d), d = d })
      movie = movie + d
    end
    wall = wall + span
  end
  local function map(t)
    for _, p in ipairs(pieces) do
      if t >= p.w0 and t <= p.w1 then
        local m = t - p.w0 - p.lag
        if m < 0 then return nil end
        return math.floor((p.m0 + math.min(m, p.d)) * 1000 + 0.5) / 1000
      end
    end
    return nil
  end
  return map, movie
end

local function writeEvents(rec, path, durs)
  local map, span = timeMap(rec, durs)
  local function remap(list)
    local out = {}
    for _, e in ipairs(list) do
      local t = map(e.t)
      if t then
        local c = {}
        for k, v in pairs(e) do c[k] = v end
        c.t = t
        table.insert(out, c)
      end
    end
    return out
  end
  local p = hs.mouse.absolutePosition()
  local data = {
    version = 1, span = span, rect = rec.rect, scale = rec.scale, full = rec.full,
    mic = rec.mic, cursorBaked = rec.cursor, started = rec.stamp, mask = rec.mask,
    segments = #rec.segs > 1 and #rec.segs or nil,
    clicks = remap(rec.clicks), moves = remap(rec.moves),
    endPos = p and { x = (p.x - rec.g.x) / rec.g.w, y = (p.y - rec.g.y) / rec.g.h } or nil,
  }
  if path then
    local f = io.open(path, "w")
    if f then f:write(hs.json.encode(data)); f:close() end
  end
  return data
end

local finalize, finishDiscard -- forward

-- Sleep would end up inside the recording: close the running part before it and wait, paused, until the user goes on.
local sleepWatch, slept
local function watchSleep()
  local W = hs.caffeinate.watcher
  sleepWatch = sleepWatch or W.new(function(ev)
    if ev == W.systemWillSleep and R and R.state == "recording" and R.cur then
      slept = R
      M.pause()
    elseif ev == W.systemDidWake then
      if slept and slept == R then toast("Kayıt uykuda duraklatıldı · Sürdür ya da bitir", 4) end
      slept = nil
    end
  end)
  sleepWatch:start()
end

-- The recording is over (saved, failed or thrown away): no chrome, nothing active.
local function endRec(rec)
  if sleepWatch then sleepWatch:stop() end
  if R == rec then dropChrome(false); R = nil end
  M.active = false
end

-- A .mov screencapture may have written next to the target under another name.
local function findStray(rec, seg)
  local known = {}
  for _, s in ipairs(rec.segs) do known[s.path] = true end
  local best, bt
  local ok, iter, dirObj = pcall(hs.fs.dir, TMP)
  if not ok or not iter then return nil end
  for f in iter, dirObj do
    local p = TMP .. "/" .. f
    local mine = f:find(rec.id .. "-" .. seg.n, 1, true) ~= nil
    if not known[p] and (f:match("%.mov$") or mine) and not f:match("^edit%-") and not f:match("%-joined%.mov$") then
      local a = hs.fs.attributes(p)
      if a and a.mode == "file" and (a.size or 0) > 0 and (a.modification or 0) >= seg.t0 - 2 then
        if not bt or a.modification > bt then best, bt = p, a.modification end
      end
    end
  end
  return best
end

-- After the task exits: wait until the movie has a size and it held still across two reads (every 0.25 s,
-- ≤ 3 s; up to 10 s while it is still growing), else adopt a stray .mov. cb(ok, size)
local function settle(rec, seg, cb)
  local tries, last = 0, -1
  seg.settle = hs.timer.doEvery(0.25, function()
    tries = tries + 1
    local s = fileSize(seg.path)
    local stable = s > 0 and s == last
    last = s
    if stable or (s > 0 and tries >= 40) then stopTimer(seg, "settle"); return cb(true, s) end
    if s == 0 and tries >= 12 then
      stopTimer(seg, "settle")
      local stray = findStray(rec, seg)
      if stray then
        logw(string.format("segment %d: empty, adopting %s (%d bytes)", seg.n, stray, fileSize(stray)))
        if os.rename(stray, seg.path) then return cb(true, fileSize(seg.path)) end
        logw("segment " .. seg.n .. ": could not move it into place")
      end
      return cb(false, 0)
    end
  end)
end

local function segSettled(rec, seg, ok, size)
  seg.ok, seg.size = ok, size
  logw(string.format("segment %d: %s, %d bytes, %.2f s on the clock", seg.n, ok and "kept" or "EMPTY", size or 0, (seg.t1 or seg.t0) - seg.t0))
  if not ok then os.remove(seg.path) end
  if R ~= rec then return end
  if rec.discard then return finishDiscard(rec) end
  if seg.selfEnded then rec.selfStop = true end
  if seg.selfEnded and rec.state == "recording" then
    -- screencapture ended on its own (display gone, permission revoked, a crash): save what there is
    logw("segment " .. seg.n .. " ended by itself: saving")
    rec.wantSave = true
  end
  if rec.wantSave then return finalize(rec) end
  if rec.state == "pausing" then
    rec.state = "paused"
    pushPill(); paintMenu()
    if not ok then toast("Bu bölüm kaydedilemedi · Ayrıntı: " .. shortDir(LOG) .. "/last.log", 3) end
    if rec.wantResume then rec.wantResume = nil; M.resume() end
  end
end

local function segExited(rec, seg, code, err)
  seg.code, seg.err, seg.exitAt = code, err, now()
  stopTimer(seg, "nudge"); stopTimer(seg, "kill")
  if not seg.t1 then -- nobody asked it to stop
    seg.t1, seg.selfEnded = seg.exitAt, true
    rec.acc = rec.acc + (seg.t1 - seg.t0)
  end
  if rec.cur == seg then rec.cur = nil end
  logw(string.format("segment %d: exit %s after %.2f s%s, stop: %s, %d bytes at exit\n      stderr: %s",
    seg.n, tostring(code), seg.exitAt - seg.t0, seg.stopReq and string.format(" (%.2f s after the stop request)", seg.exitAt - seg.stopReq) or "",
    seg.method or "none (ended by itself)", fileSize(seg.path), oneLine(err)))
  if rec.discard then return finishDiscard(rec) end
  if R ~= rec then return end
  settle(rec, seg, function(ok, size) segSettled(rec, seg, ok, size) end)
end

-- macOS 26: screencapture ignores its stdin and finalises the movie on SIGINT.
local function signalFirst()
  local ok, v = pcall(function() return hs.host.operatingSystemVersion().major end)
  return ok and type(v) == "number" and v >= 26
end

-- End a segment the documented way: one character on stdin. SIGINT after 2.5 s without writing, SIGTERM once it is stuck.
local function stopSeg(rec, seg, hard)
  if not seg or seg.stopReq then return end
  seg.stopReq = now()
  if not seg.t1 then seg.t1 = seg.stopReq; rec.acc = rec.acc + (seg.t1 - seg.t0) end
  local task = seg.task
  if hard then
    seg.method = "SIGTERM (discard)"
    pcall(function() task:terminate() end)
    return
  end
  local signal = signalFirst()
  seg.method = signal and "SIGINT" or "stdin"
  local wrote = pcall(function() if signal then task:interrupt() else task:setInput("\n") end end)
  if not wrote then seg.method = seg.method .. " (failed)" end
  logw(string.format("segment %d: stop requested (%s)", seg.n, seg.method))
  local before = fileSize(seg.path)
  seg.nudge = hs.timer.doEvery(2.5, function()
    local size = fileSize(seg.path)
    if task:isRunning() and wrote and size ~= before and now() - seg.stopReq < 30 then before = size; return end -- it is writing the movie: leave it alone
    stopTimer(seg, "nudge")
    if task:isRunning() then
      seg.method = seg.method .. " > SIGINT"
      logw("segment " .. seg.n .. ": still running, SIGINT")
      pcall(function() task:interrupt() end)
    end
  end)
  -- SIGTERM throws the movie away, so it is the last resort: a long recording may need a while to be closed. Only a
  -- file that has not grown for 15 s counts as stuck.
  local last, still = -1, 0
  seg.kill = hs.timer.doEvery(3, function()
    if not task:isRunning() then return stopTimer(seg, "kill") end
    local size = fileSize(seg.path)
    if size ~= last then last, still = size, 0 else still = still + 3 end
    if still < 15 then return end
    stopTimer(seg, "kill")
    seg.method = seg.method .. " > SIGTERM"
    logw(string.format("segment %d: stuck %.0f s after the stop, SIGTERM", seg.n, now() - seg.stopReq))
    pcall(function() task:terminate() end)
  end)
end

-- Start the next segment with the same rect and options. Returns false if screencapture did not start.
local function launchSeg(rec)
  hs.fs.mkdir(DIR .. "/clipdata"); hs.fs.mkdir(TMP)
  local n = #rec.segs + 1
  local seg = { n = n, path = TMP .. "/" .. rec.id .. "-" .. n .. ".mov" }
  os.remove(seg.path)
  local g = rec.g
  local args = { "-v", "-x", "-R", string.format("%d,%d,%d,%d", g.x, g.y, g.w, g.h) }
  if rec.cursor then table.insert(args, "-C") end
  if rec.mic then table.insert(args, "-g") end
  table.insert(args, seg.path)
  local errs = {}
  -- The stream callback drains stdout / stderr so the pipes never fill; with it, hs.task keeps stdin an
  -- open pipe after setInput, and that open pipe is what keeps screencapture recording.
  local task = hs.task.new(SC, function(code, _, e)
    if e and e ~= "" then table.insert(errs, e) end
    segExited(rec, seg, code, table.concat(errs))
  end, function(_, o, e)
    if e and e ~= "" then table.insert(errs, e) end
    if o and o ~= "" then table.insert(errs, o) end
    return true
  end, args)
  logw(string.format("segment %d: %s %s", n, SC, table.concat(args, " ")))
  if not task or not task:start() then
    logw("segment " .. n .. ": screencapture did not start")
    return false
  end
  pcall(function() task:setInput("") end) -- open the stdin pipe now; the stop writes one character into it
  seg.task, seg.t0 = task, now()
  table.insert(rec.segs, seg)
  rec.cur = seg
  rec.state = "recording"
  return true
end

local function tick()
  local rec = R
  if not rec then return end
  paintMenu()
  if rec.state == "recording" and elapsed(rec) >= maxSec() then
    logw("max length reached (" .. maxSec() .. " s)")
    toast("En uzun kayıt süresine ulaşıldı: kaydediliyor", 1.8)
    rec.atMax = true
    M.stop()
  end
end

-- First segment: the chrome comes up with it.
local function launch()
  local rec = R
  if not rec then return end
  if rec.pillPlan and rec.pillPlan.within then -- before the first frame, so it is hidden from it
    local ok, err = pcall(showPill)
    if not ok then logw("pill failed: " .. tostring(err)) end
  end
  if not launchSeg(rec) then
    endRec(rec)
    toast("Kayıt başlatılamadı · Ayrıntı: " .. shortDir(LOG) .. "/last.log", 2.4)
    return
  end
  rec.stamp = os.time()
  rec.tick = hs.timer.doEvery(0.5, tick) -- first: the max length and the menu clock never depend on the rest
  -- One failing piece of chrome must not take the others (or the stop controls) with it.
  for _, step in ipairs({ { "cue", function() cue("Tink") end }, { "menubar", showMenubar }, { "pill", showPill },
      { "pushPill", pushPill }, { "tap", startTap }, { "outline", outlineLive } }) do
    local ok, err = pcall(step[2])
    if not ok then logw(step[1] .. " failed: " .. tostring(err)); print("rec: " .. step[1] .. ": " .. tostring(err)) end
  end
end

local function runCountdown(done)
  local g = R.g
  local S = 132
  -- The hint lines are wider than the ring. Every position is computed here: reading an element's
  -- attribute back (c[i].center, c[i].frame) returns hs.canvas defaults such as "50%" for keys that were
  -- never set, and arithmetic on those threw before the countdown appeared, so the recording never began.
  local within = R.pillPlan and R.pillPlan.within
  local W = within and 300 or 220
  local H = S + (within and 58 or 34)
  local cx, cy = W / 2, S / 2
  local c = hs.canvas.new({ x = g.x + (g.w - W) / 2, y = g.y + (g.h - S) / 2, w = W, h = H })
  c:level(hs.canvas.windowLevels.overlay)
  c:behavior(hs.canvas.windowBehaviors.canJoinAllSpaces)
  local function txt(s, size, alpha)
    return hs.styledtext.new(s, { font = { name = ".AppleSystemUIFont", size = size },
      color = { white = 1, alpha = alpha }, paragraphStyle = { alignment = "center" } })
  end
  c[1] = { type = "circle", action = "fill", center = { x = cx, y = cy }, radius = S / 2 - 2,
    fillColor = { red = 0.09, green = 0.1, blue = 0.13, alpha = 0.78 } }
  c[2] = { type = "arc", action = "stroke", center = { x = cx, y = cy }, radius = S / 2 - 9,
    startAngle = 0, endAngle = 359.9, strokeWidth = 3, strokeColor = { white = 1, alpha = 0.14 }, arcRadii = false }
  c[3] = { type = "arc", action = "stroke", center = { x = cx, y = cy }, radius = S / 2 - 9,
    startAngle = 0, endAngle = 0.1, strokeWidth = 3, strokeColor = { red = 0.22, green = 0.74, blue = 0.97, alpha = 1 },
    arcRadii = false } -- no lines to the centre: a plain ring
  c[4] = { type = "text", text = txt("3", 58, 1), frame = { x = 0, y = S / 2 - 38, w = W, h = 76 } }
  c[5] = { type = "text", text = txt(T("Esc vazgeç · ↩ hemen başla"), 12, 0.8), frame = { x = 0, y = S + 12, w = W, h = 20 } }
  -- the pill sits inside the recorded area (full screen on one display): say here how the recording stops
  if within then
    local k = stopKeys()
    c[6] = { type = "text", text = txt(T((k ~= "" and (k .. " ya da ") or "") .. "alttaki Bitir düğmesiyle durdur"), 12, 0.8),
      frame = { x = 0, y = S + 32, w = W, h = 20 } }
  end
  c:show()
  R.countdown = c
  local t0, shown = now(), 3
  local rec = R
  local function go()
    if R ~= rec or not rec.countdown then return end
    stopTimer(rec, "cdTimer")
    rec.countdown:delete(); rec.countdown = nil
    dropHotkeys()
    -- one frame for the window server to drop the countdown before the first video frame
    Keep.after(0.05, function() if R == rec then done() end end)
  end
  R.enter = hs.hotkey.new({}, "return", go)
  R.enter:enable()
  R.cdTimer = hs.timer.doEvery(1 / 30, function()
    if R ~= rec or not rec.countdown then return end
    local e = now() - t0
    if e >= 3 then return go() end
    local n = 3 - math.floor(e)
    if n ~= shown then shown = n; rec.countdown[4].text = txt(tostring(n), 58, 1) end
    rec.countdown[3].endAngle = math.max(0.1, (e % 1) * 360)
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
    id = id,
    rect = { x = x, y = y, w = w, h = h }, g = { x = math.floor(f.x) + x, y = math.floor(f.y) + y, w = w, h = h },
    scale = (mode and mode.scale) or 2, screen = screen, full = full,
    at = { x = f.x, y = f.y, w = f.w, h = f.h },
    mic = pick("mic", false) == true, cursor = pick("cursor", false) == true,
    mask = opts.mask == "circle" and "circle" or nil,
    clicks = {}, moves = {}, segs = {}, acc = 0, state = "countdown",
  }
  M.active = true
  local okMic, mic = pcall(function() return hs.microphoneState() end)
  if R.mic and okMic and mic == false then
    R.micDenied = true
    toast("Mikrofon izni kapalı · Ses kaydedilmeyebilir", 3)
  end
  watchSleep()
  closeCard()
  local okv, osv = pcall(hs.host.operatingSystemVersionString)
  logw("Nimbstia screen recording " .. id, true)
  logw(string.format("macOS %s · screen %s (%s) · scale %s · full %s · mic %s · cursor %s · max %d s",
    okv and tostring(osv) or "?", tostring(screen:name()), tostring(screen:id()), tostring(R.scale),
    tostring(full), tostring(R.mic), tostring(R.cursor), maxSec()))
  logw(string.format("rect %d,%d %dx%d on screen; global points %d,%d %dx%d (fullFrame %d,%d %dx%d)",
    x, y, w, h, R.g.x, R.g.y, w, h, math.floor(f.x), math.floor(f.y), math.floor(f.w), math.floor(f.h)))
  R.pillPlan = pillPlan()
  showOutline()
  if pick("countdown", true) then
    R.esc = hs.hotkey.new({}, "escape", function() M.stop() end)
    R.esc:enable()
    local okc, err = pcall(runCountdown, launch)
    if not okc then -- never leave only the outline behind: record without the countdown
      logw("countdown failed: " .. tostring(err))
      if R and R.countdown then pcall(function() R.countdown:delete() end); R.countdown = nil end
      dropHotkeys()
      launch()
    end
  else
    launch()
  end
end

function M.startRegion(rect, screen, opts) begin(rect, screen, opts, false) end
function M.startFull(screen, opts) begin(nil, screen, opts, true) end

-- Nothing could be saved: say so, with the log.
local function failed(rec)
  local early = #rec.segs == 1 and rec.segs[1].selfEnded and ((rec.segs[1].t1 or 0) - rec.segs[1].t0) < 1.5
  logw("FAILED: no segment has a movie" .. (early and " (screencapture ended at once: Screen Recording permission?)" or ""))
  endRec(rec)
  print("rec: recording could not be saved, see " .. LOG)
  showFail({
    title = "Kayıt Kaydedilemedi",
    text = early and "Kayıt başlamadı. Hammerspoon'un Ekran Kaydı iznini kontrol et." or "Film dosyası boş kaldı. Ayrıntılar günlükte.",
    log = LOG,
  }, rec.screen)
end

-- Whether a movie has its index (moov): without one it was cut off while being written and will not open.
-- nil: could not be read.
local function complete(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local size, at, found = f:seek("end"), 0, false
  while at + 8 <= size do
    f:seek("set", at)
    local head = f:read(16)
    if not head or #head < 8 then break end
    local n, kind = string.unpack(">I4c4", head)
    if n == 1 and #head == 16 then n = string.unpack(">I8", head, 9) elseif n == 0 then n = size - at end
    if n < 8 or at + n > size then break end
    if kind == "moov" then found = true; break end
    at = at + n
  end
  f:close()
  return found
end

-- Move the finished movie into recordingDir with its events beside it, then show the card.
-- durs: real segment durations from the join (nil: the clock spans), segs: files to delete once saved.
local function deliver(rec, src, dst, durs, segs)
  local data = writeEvents(rec, M.sidecar(dst), durs)
  local cut = complete(src) == false
  if cut then logw("the movie has no index: it was cut off while being written") end
  local function done(ok)
    if not ok then
      Keep.task("/bin/rm", nil, { "-f", M.sidecar(dst), dst }) -- half a copy; on its own, the folder may not answer
      logw("could not move " .. src .. " to " .. dst .. ": opening it in the editor from clipdata/rec")
      endRec(rec)
      -- keep the temporary movie and open it in the editor: its Ham Kaydı Sakla button still works
      if M.openEditor(src, data) == false then -- another edit is open: show where the only copy is
        reveal(src)
        return toast("Kayıt klasöre taşınamadı · dosya Finder'da gösteriliyor", 3)
      end
      toast("Kayıt klasöre taşınamadı: düzenleyicide açılıyor", 2)
      return
    end
    if segs then for _, s in ipairs(segs) do os.remove(s.path) end end
    logw(string.format("saved %s (%d bytes, %.2f s)", dst, fileSize(dst), data.span or 0))
    endRec(rec)
    cue("Pop")
    showCard(dst, data, rec.screen, cut and {
      title = "Kayıt Yarım Kalmış Olabilir",
      text = "Film düzgün kapanmadı ve açılmayabilir. Dosya klasörde duruyor.",
    } or rec.selfStop and {
      title = "Kayıt Kendiliğinden Bitti",
      text = "O ana kadarki kısım kaydedildi. Ekran çıkarılmış ya da izin değişmiş olabilir.",
    } or rec.micDenied and {
      title = "Ses Kaydedilmemiş Olabilir",
      text = "Mikrofon izni kapalı. Sistem Ayarları › Gizlilik ve Güvenlik › Mikrofon’da Hammerspoon’u aç.",
    } or nil)
  end
  if os.rename(src, dst) then return done(true) end
  copyAsync(src, dst, function(ok)
    if ok and fileSize(dst) > 0 and fileSize(dst) == fileSize(src) then os.remove(src); return done(true) end
    done(false) -- the disk is full or the folder went away: the whole one is still in clipdata/rec
  end, 120 + fileSize(src) / 1e6)
end

-- The join failed: every segment is kept, moved to recordingDir as "… (Bölüm n).mov".
local function keepParts(rec, good)
  local base = uniqueOut(rec.stamp or os.time(), "mov"):gsub("%.mov$", "")
  local moved, left = {}, 0
  for i, s in ipairs(good) do
    local dst = base .. " (" .. T("Bölüm") .. " " .. i .. ").mov"
    if os.rename(s.path, dst) then table.insert(moved, dst) else left = left + 1 end
    logw(string.format("kept segment %d as %s", s.n, moved[#moved] == dst and dst or (s.path .. " (could not move)")))
  end
  endRec(rec)
  if #moved == 0 then
    showFail({ title = "Kayıt Birleştirilemedi", text = "Bölümler duruyor: " .. shortDir(TMP .. "/x") .. ". Ayrıntılar günlükte.",
      log = LOG, reveal = good[1].path }, rec.screen)
    return
  end
  -- the first part with its own events: the clock up to the end of the first kept segment
  local first = good[1]
  local one = { segs = { first }, rect = rec.rect, scale = rec.scale, full = rec.full, mic = rec.mic, cursor = rec.cursor,
    stamp = rec.stamp, mask = rec.mask, g = rec.g, clicks = {}, moves = {} }
  local w0 = 0
  for _, s in ipairs(rec.segs) do if s == first then break end; w0 = w0 + ((s.t1 or s.t0) - s.t0) end
  local w1 = w0 + ((first.t1 or first.t0) - first.t0)
  for _, k in ipairs({ "clicks", "moves" }) do
    for _, e in ipairs(rec[k]) do
      if e.t >= w0 and e.t <= w1 then local c = {}; for a, v in pairs(e) do c[a] = v end; c.t = e.t - w0; table.insert(one[k], c) end
    end
  end
  local data = writeEvents(one, M.sidecar(moved[1]), nil)
  cue("Pop")
  showCard(moved[1], data, rec.screen, {
    title = "Bölümler Ayrı Kaydedildi",
    text = "Birleştirilemedi, " .. #moved .. " bölüm" .. (left > 0 and (" (" .. left .. " bölüm clipdata/rec içinde)") or "") .. " · ayrıntı: last.log",
  })
end

-- Several segments -> one movie: JXA + AVFoundation, ffmpeg concat if that fails. cb(ok, path, durations?)
local function joinSegments(rec, good, cb)
  local out = TMP .. "/" .. rec.id .. "-joined.mov"
  os.remove(out)
  local function viaFfmpeg()
    local ff = ffmpegPath()
    if not ff then logw("join: no ffmpeg to fall back on"); return cb(false) end
    local list = TMP .. "/" .. rec.id .. "-list.txt"
    local f = io.open(list, "w")
    if not f then return cb(false) end
    for _, s in ipairs(good) do f:write("file '", (s.path:gsub("'", "'\\''")), "'\n") end
    f:close()
    os.remove(out)
    local args = { "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", list, "-c", "copy", out }
    logw("join (ffmpeg): " .. ff .. " " .. table.concat(args, " "))
    local t = Keep.task(ff, function(code, _, e)
      os.remove(list)
      logw(string.format("join (ffmpeg): exit %s, %d bytes\n      stderr: %s", tostring(code), fileSize(out), oneLine(e)))
      if code == 0 and fileSize(out) > 0 then return cb(true, out, nil) end
      os.remove(out)
      cb(false)
    end, args, true)
    if not t then os.remove(list); cb(false) end
  end
  local args = { "-l", "JavaScript", JOIN, out }
  for _, s in ipairs(good) do table.insert(args, s.path) end
  logw("join: /usr/bin/osascript " .. table.concat(args, " "))
  local t = Keep.task("/usr/bin/osascript", function(code, o, e)
    logw(string.format("join: exit %s, %d bytes\n      stdout: %s\n      stderr: %s", tostring(code), fileSize(out), oneLine(o), oneLine(e)))
    local info
    local js = (o or ""):match("%b{}")
    if js then
      local ok, d = pcall(hs.json.decode, js)
      if ok and type(d) == "table" then info = d end
    end
    if code == 0 and info and info.ok and fileSize(out) > 0 then
      local durs = type(info.durations) == "table" and #info.durations == #good and info.durations or nil
      return cb(true, out, durs)
    end
    os.remove(out)
    viaFfmpeg()
  end, args, true)
  if not t then logw("join: osascript did not start"); viaFfmpeg() end
end

finalize = function(rec)
  if rec.finalizing then return end
  rec.finalizing = true
  rec.state = "saving"
  -- recording chrome goes, the pill stays and says Kaydediliyor…
  stopTimers(); dropHotkeys()
  if rec.tap then pcall(function() rec.tap:stop() end); rec.tap = nil end
  if rec.outline then pcall(function() rec.outline:delete() end); rec.outline = nil end
  if rec.menu then pcall(function() rec.menu:delete() end); rec.menu = nil end
  pushPill()
  local good = {}
  for _, s in ipairs(rec.segs) do if s.ok then table.insert(good, s) end end
  logw(string.format("finish: %d of %d segment(s) kept, %.2f s recorded", #good, #rec.segs, rec.acc))
  if #good == 0 then return failed(rec) end
  local dst = uniqueOut(rec.stamp or os.time(), "mov")
  if #good == 1 then return deliver(rec, good[1].path, dst, nil, nil) end
  joinSegments(rec, good, function(ok, out, durs)
    if R ~= rec then return end
    if ok then return deliver(rec, out, dst, durs, good) end
    keepParts(rec, good)
  end)
end

finishDiscard = function(rec)
  if rec.discarded then return end
  if rec.cur and rec.cur.task and rec.cur.task:isRunning() then return end -- its exit comes back here
  rec.discarded = true
  local paths = { TMP .. "/" .. rec.id .. "-joined.mov" }
  for _, s in ipairs(rec.segs) do stopTimer(s, "settle"); table.insert(paths, s.path) end
  for _, p in ipairs(paths) do os.remove(p) end
  -- screencapture may still be renaming its file into place: look once more a moment later
  Keep.after(3, function() for _, p in ipairs(paths) do os.remove(p) end end)
  logw("discarded")
  endRec(rec)
  toast("Kayıt silindi", 1.0)
end

-- Bitir ve Kaydet (also ⌘. and the rec key). During the countdown: cancel, nothing was recorded.
function M.stop()
  local rec = R
  if not rec then return end
  if rec.state == "countdown" then
    logw("cancelled during the countdown")
    endRec(rec)
    return
  end
  if rec.state == "saving" then return end
  if rec.state == "recording" then
    if rec.cur and not rec.atMax and now() - rec.cur.t0 < MIN_SEG then return end -- a double press
    rec.wantSave, rec.state = true, "saving"
    pushPill(); paintMenu()
    if rec.cur then return stopSeg(rec, rec.cur) end
    -- screencapture ended by itself a moment ago and its movie is still being looked at: segSettled saves then
    for _, s in ipairs(rec.segs) do if s.ok == nil then return end end
    finalize(rec)
  elseif rec.state == "pausing" then -- the last segment is still being finalised: save right after it
    rec.wantSave, rec.state = true, "saving"
    pushPill(); paintMenu()
  elseif rec.state == "paused" then
    finalize(rec)
  end
end

function M.pause()
  local rec = R
  if not (rec and rec.state == "recording" and rec.cur) then return end
  if now() - rec.cur.t0 < MIN_SEG then return end
  rec.state = "pausing"
  outlinePaused()
  pushPill(); paintMenu()
  stopSeg(rec, rec.cur)
end

function M.resume()
  local rec = R
  if not rec then return end
  if rec.state == "pausing" then rec.wantResume = true; return end
  if rec.state ~= "paused" then return end
  if elapsed(rec) >= maxSec() - 1 then toast("En uzun kayıt süresine ulaşıldı", 1.6); return end
  local s = present(rec.screen)
  local f = s and s:fullFrame()
  if not f or f.x ~= rec.at.x or f.y ~= rec.at.y or f.w ~= rec.at.w or f.h ~= rec.at.h then
    -- the same coordinates would now show something else
    toast("Kaydedilen ekran değişti · Kaydı bitir, yeni kayıt başlat", 4)
    return
  end
  if not launchSeg(rec) then
    toast("Kayıt sürdürülemedi · Ayrıntı: " .. shortDir(LOG) .. "/last.log", 2.4)
    return
  end
  outlineLive()
  pushPill(); paintMenu()
end

function M.togglePause()
  if not R then return end
  if isPaused(R) then M.resume() else M.pause() end
end

-- Sil: the pill already asked once ("Silinsin mi?").
function M.discard()
  local rec = R
  if not rec then return end
  if rec.state == "countdown" then return M.stop() end
  if rec.discard or rec.state == "saving" then return end
  rec.discard = true
  logw("discard requested")
  if rec.cur then
    if not rec.cur.stopReq then stopSeg(rec, rec.cur, true)
    else local t = rec.cur.task; pcall(function() t:terminate() end) end
  end
  finishDiscard(rec)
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
    if E.out.task then local t = E.out.task; E.out.task = nil; pcall(function() t:terminate() end) end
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
      if ok then announce(dst); return cleanup() end
      -- this is the only copy: keep it where it is and show it
      os.remove(dst)
      toast("Ham kayıt klasöre yazılamadı · dosya Finder'da gösteriliyor", 3)
      reveal(ed.mov)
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
    if not ok then os.remove(dst); toast("Ham kayıt saklanamadı · Boş alanı kontrol et", 2); return end
    if E == ed then ed.rawSaved = dst end
    announce(dst)
    if E == ed then ejs("Rec.rawSaved(" .. hs.json.encode({ name = dst:match("([^/]+)$"), path = dst }) .. ")") end
  end)
end

-- Export chunks arrive in order from the page, but are buffered by sequence number anyway.
local function writeChunk(body)
  local o = E and E.out
  if not o or not o.fh then return end
  local seq = tonumber(body.seq)
  if not seq or seq % 1 ~= 0 or seq < o.next or type(body.data) ~= "string" then
    o.failed = true
    return
  end
  o.buf[seq] = body.data
  while o.buf[o.next] do
    local raw = hs.base64.decode(o.buf[o.next]) or ""
    o.buf[o.next] = nil
    if #raw == 0 then o.failed = true; return end
    if not o.fh:write(raw) then -- the disk is full: say so now, not after the last frame
      closeOut(true)
      ejs("Rec.exportFailed('space')")
      return
    end
    o.bytes = o.bytes + #raw
    o.next = o.next + 1
  end
end

local function finishExport(body)
  local o = E and E.out
  if not o or not o.fh then return end
  local ok, flushed = pcall(function() return o.fh:close() end)
  o.fh = nil
  local ed = E
  local tmp = o.tmp
  if o.failed or not ok or not flushed or o.bytes == 0 or fileSize(tmp) ~= o.bytes or next(o.buf) or o.next ~= tonumber(body.count) then
    os.remove(tmp); E.out = nil
    ejs("Rec.exportFailed('write')")
    return
  end
  local function deliver(path)
    if E ~= ed then announce(path); return end
    if E.out ~= o then os.remove(path); return end -- cancelled at the last moment
    ed.saved = path
    E.out = nil
    announce(path, true)
    ejs("Rec.saved(" .. hs.json.encode({ name = path:match("([^/]+)$"), path = path }) .. ")")
  end
  if o.gif then
    local ff = ffmpegPath()
    local dst = uniqueOut(ed.stamp, "gif", ed.orig)
    ejs("Rec.converting()")
    local vf = "fps=15,scale='min(960,iw)':-1:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=sierra2_4a:diff_mode=rectangle"
    local t = ff and Keep.task(ff, function(code)
      os.remove(tmp)
      if E ~= ed or E.out ~= o then os.remove(dst); return end -- cancelled or closed meanwhile
      if code == 0 and fileSize(dst) > 0 then deliver(dst)
      else os.remove(dst); E.out = nil; ejs("Rec.exportFailed('gif')") end
    end, { "-y", "-loglevel", "error", "-i", tmp, "-vf", vf, "-loop", "0", dst }, true)
    if not t then os.remove(tmp); E.out = nil; ejs("Rec.exportFailed('gif')") else o.task = t end
    return
  end
  local dst = uniqueOut(ed.stamp, o.ext, ed.orig)
  local okMove = os.rename(tmp, dst)
  if okMove then deliver(dst) return end
  copyAsync(tmp, dst, function(ok)
    os.remove(tmp)
    if ok then return deliver(dst) end
    os.remove(dst)
    if E == ed and E.out == o then E.out = nil; ejs("Rec.exportFailed('write')") end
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
  elseif a == "dirty" then
    E.dirty = body.on == true
  elseif a == "style" then
    if type(body.style) == "table" then hs.settings.set("rec.style", body.style) end
  elseif a == "exportBegin" then
    closeOut(true)
    local ext = body.ext == "webm" and "webm" or "mp4"
    E.outN = (E.outN or 0) + 1 -- a cancelled export may still be letting go of its own file
    local tmp = TMP .. "/" .. (E.id or "export") .. "-" .. E.outN .. "-out." .. ext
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
local opening = 0 -- links and copies being made: M.recover must not clear them away
local openSeq = 0 -- a movie on another disk takes a while to copy: only the last one asked for opens
function M.openEditor(mov, events)
  if type(mov) ~= "string" or not hs.fs.attributes(mov) then return end
  if E and (E.out or E.dirty) then -- one editor at a time, and never at the price of the work in it
    if E.wv then E.wv:show(); E.wv:bringToFront(true) end
    toast(E.out and "Önce açık dışa aktarma bitsin" or "Önce açık düzenlemeyi bitir ya da kapat", 2)
    return false
  end
  closeCard()
  if E then destroyEditor(true) end -- one editor at a time; an older one keeps its raw movie
  openSeq = openSeq + 1
  local mine = openSeq
  if not events then
    for _, j in ipairs(mov:lower():match("%.mov$") and { M.sidecar(mov), (mov:gsub("%.%w+$", ".json")) } or {}) do
      local raw = readFile(j)
      local ok, d = pcall(hs.json.decode, raw or "")
      if ok and type(d) == "table" then events = d; break end
    end
    events = events or {}
  end
  if mov:find(DIR .. "/", 1, true) == 1 then return openNow(mov, events, nil) end
  hs.fs.mkdir(DIR .. "/clipdata"); hs.fs.mkdir(TMP)
  local ext = mov:match("%.(%w+)$") or "mov"
  local link = TMP .. "/edit-" .. os.date("%Y%m%d-%H%M%S") .. "-" .. mine .. "." .. ext:lower()
  os.remove(link)
  opening = opening + 1
  local started = Keep.task("/bin/ln", function(code)
    opening = opening - 1
    if mine ~= openSeq then os.remove(link); return end
    if code == 0 then return openNow(link, events, mov) end
    opening = opening + 1
    copyAsync(mov, link, function(ok)
      opening = opening - 1
      if mine ~= openSeq then os.remove(link); return end
      if ok then openNow(link, events, mov) else toast("Kayıt açılamadı", 1.4) end
    end)
  end, { mov, link })
  if not started then opening = opening - 1 end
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

-- After a quit, a crash or a reload in the middle of a recording its pieces are still in clipdata/rec, a
-- hidden folder nobody looks in. Move every complete movie to recordingDir and drop the editor's leftovers.
-- A movie without its index (moov) was cut off while being written; it stays, a repair tool may still read it.
M._complete = complete -- tests

function M.recover()
  if M.active or R or E or opening > 0 then Keep.after(120, M.recover); return end
  local ok, iter, d = pcall(hs.fs.dir, TMP)
  if not ok or not iter then return end
  local movies, cut = {}, nil
  for f in iter, d do
    local p = TMP .. "/" .. f
    if f:match("^edit%-") or f:match("%-out%.%w+$") or f:match("%-list%.txt$") then os.remove(p)
    elseif f:match("%.mov$") then
      if complete(p) then movies[#movies + 1] = p
      else
        print("rec: " .. p .. " was cut off while recording and cannot be played")
        cut = cut or p
      end
    end
  end
  if cut and hs.settings.get("rec.cutTold") ~= cut then -- once per file, not at every start
    hs.settings.set("rec.cutTold", cut)
    showFail({ title = "Yarım Kalan Kayıt Açılamadı", text = "Kayıt sürerken Mac ya da Hammerspoon kapandı. Dosya duruyor; onarım araçları deneyebilir.", reveal = cut })
  end
  table.sort(movies)
  local saved = 0
  local function one(i)
    local p = movies[i]
    if not p then
      if saved > 0 then toast("Yarım kalan ekran kaydı kurtarıldı · Pastia › Videolar", 3) end
      return
    end
    local dst = uniqueOut(hs.fs.attributes(p, "modification"), "mov")
    local function finish(ok)
      if ok then
        saved = saved + 1
        print("rec: recovered " .. dst)
        local json = p:gsub("%.mov$", ".json")
        local d = readFile(json)
        local f = d and io.open(M.sidecar(dst), "wb")
        if f then f:write(d); f:close(); os.remove(json) end
      else print("rec: could not move " .. p .. " to " .. dst) end
      one(i + 1)
    end
    if os.rename(p, dst) then return finish(true) end
    local size = fileSize(p) -- the folder is on another disk
    copyAsync(p, dst, function(ok)
      ok = ok and fileSize(dst) == size
      os.remove(ok and p or dst)
      finish(ok)
    end)
  end
  one(1)
end
-- Quitting or reloading ends screencapture with SIGTERM, which throws its movie away. Ask it to finish first,
-- and wait (at most 3 s) until the movie is whole; M.recover picks it up at the next start.
function M.finishOnExit()
  local seg = R and not R.discard and R.cur
  local task = seg and seg.task
  if not task or not task:isRunning() then return end
  pcall(function() task:setInput("\n") end)
  for i = 1, 20 do
    if complete(seg.path) then return end
    if i == 12 then pcall(function() task:interrupt() end) end
    hs.timer.usleep(150000)
  end
end
-- A recording that outlived its Hammerspoon has no pill to stop it with: end it the way it saves its file.
function M.recoverSoon()
  Keep.after(8, function()
  if M.active then return Keep.after(120, M.recover) end
  Keep.task("/usr/bin/pkill", function(code) Keep.after(code == 0 and 6 or 0, M.recover) end,
    { "-INT", "-f", "/usr/sbin/screencapture .*clipdata/rec/" })
end) end

-- Replace a previous instance (re-running dofile): stop its recording and close its editor.
if _G.Rec and type(_G.Rec) == "table" and _G.Rec ~= M and _G.Rec.shutdown then pcall(_G.Rec.shutdown) end
function M.shutdown()
  if R then
    local rec = R
    rec.discard, rec.discarded = true, true
    for _, s in ipairs(rec.segs or {}) do
      stopTimer(s, "settle"); stopTimer(s, "nudge"); stopTimer(s, "kill")
      if s.task and s.task:isRunning() then pcall(function() s.task:terminate() end) end
    end
    dropChrome(false); R = nil
  end
  M.active = false
  closeCard()
  if E then destroyEditor(false) end
end

return M
