-- Rec: Clipstia's screen recorder and the video editor behind it (rec.html).
-- API (global Rec; init.lua loads it before Shot):
--   Rec.active                          true from the countdown until the movie is finalised
--   Rec.startRegion(rect, screen, opts) rect in points relative to the screen's top-left (shot.html's selection)
--   Rec.startFull(screen, opts)         the whole screen, no outline
--   Rec.stop()                          finish and open the editor (during the countdown: cancel)
--   Rec.discard()                       stop and throw the movie away
--   Rec.toggle()                        stop if active, else open Clipstia in video mode
--   Rec.openEditor(movPath, events?)    open any .mov in the editor
--   Rec.HELP_LABEL
-- opts = { mic = bool, cursor = bool (bake the system cursor in), countdown = bool }; missing keys come from
-- the prefs shot.html remembers (hs.settings "rec.prefs").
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
local function uniqueOut(stamp, ext)
  local dir = outDir()
  hs.fs.mkdir(dir)
  local base = dir .. "/Ekran Kaydı " .. os.date("%Y-%m-%d %H.%M.%S", stamp)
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

local function writeEvents()
  local p = hs.mouse.absolutePosition()
  local data = {
    version = 1, span = R.span, rect = R.rect, scale = R.scale, full = R.full,
    mic = R.mic, cursorBaked = R.cursor, started = R.stamp,
    clicks = R.clicks, moves = R.moves,
    endPos = p and { x = (p.x - R.g.x) / R.g.w, y = (p.y - R.g.y) / R.g.h } or nil,
  }
  local f = io.open(R.json, "w")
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
    clicks = {}, moves = {},
  }
  M.active = true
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
  R = rec -- writeEvents reads R
  local data = writeEvents()
  R = nil
  M.openEditor(rec.mov, data)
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
    local dst = uniqueOut(ed.stamp, "gif")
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
  local dst = uniqueOut(ed.stamp, o.ext)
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
    reveal(body.path or E.saved or E.rawSaved)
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

-- events: the table written next to the movie (nil: read <mov>.json if present)
function M.openEditor(mov, events)
  if type(mov) ~= "string" or not hs.fs.attributes(mov) then return end
  if E then destroyEditor(true) end -- one editor at a time; an older one keeps its raw movie
  local json = mov:gsub("%.mov$", ".json")
  if not events then
    local raw = readFile(json)
    local ok, d = pcall(hs.json.decode, raw or "")
    events = ok and type(d) == "table" and d or {}
  end
  local screen = hs.mouse.getCurrentScreen() or hs.screen.mainScreen()
  local f = screen:frame()
  local W = math.min(f.w - 24, math.max(1212, math.floor(f.w * 0.8)), 1632)
  local H = math.min(f.h - 24, math.max(792, math.floor(f.h * 0.84)), 1032)
  E = { mov = mov, json = json, data = events, id = mov:match("([^/]+)%.mov$"),
    stamp = tonumber(events.started) or os.time(), ownsMov = mov:find(TMP, 1, true) == 1,
    prevWin = hs.window.focusedWindow() }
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

-- Replace a previous instance (re-running dofile): stop its recording and close its editor.
if _G.Rec and type(_G.Rec) == "table" and _G.Rec ~= M and _G.Rec.shutdown then pcall(_G.Rec.shutdown) end
function M.shutdown()
  if R then R.discard = true; if R.task then pcall(function() R.task:terminate() end) end; dropChrome(); R = nil end
  M.active = false
  if E then destroyEditor(false) end
end

return M
