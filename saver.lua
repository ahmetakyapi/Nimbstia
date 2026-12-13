-- Work-safe screen saver in the style of the macOS lock screen: a local illustration or the desktop,
-- the date and a large clock on top. The Mac keeps working behind it (Claude Code sessions, browser tabs,
-- downloads). Any key or click wakes it; the mouse has to move a little more than a nudge. It fades out
-- instead of vanishing. Nothing but the date and the clock is drawn on top of the picture.
-- The system is kept from idle-sleeping while it runs; displays may still sleep. Not a lock.
-- Closing the lid still sleeps the Mac.
--
-- It must never trap the user or go stale, so:
--   * a click on the overlay itself wakes it even if the event tap is not delivering (Secure Input,
--     a tap macOS switched off), and a watchdog switches a disabled tap back on;
--   * it rebuilds when displays are connected, removed or change resolution;
--   * it ends by itself after the Mac wakes from sleep, the screen is unlocked or the user is switched;
--   * the clock follows the minute to the second.
-- Optional: `saverIdleMinutes = N` in config.local.lua starts it after N idle minutes, unless an app
-- (a video, a call, Her Zaman Uyanık) is keeping the display awake.
local Keep = require("keep")
local M = { active = false }

local FONT_CLOCK = ".AppleSystemUIFontRounded-Bold"
local FONT_DATE = ".AppleSystemUIFontDemi"
local EN = (function() local ok, P = pcall(require, "panel"); return ok and P.lang and P.lang() == "en" end)()

local DAYS = EN and { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
  or { "Pazar", "Pazartesi", "Salı", "Çarşamba", "Perşembe", "Cuma", "Cumartesi" }
local MONTHS = EN and { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }
  or { "Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran", "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık" }

local canvases, tap, clockTimer, watchdog = {}, nil, nil, nil
local screenWatch, powerWatch, rebuildTimer, shownClock
local drift = { x = 0, y = 0 }
local info = {}
local STYLE_KEY = "nimbstia.saver.style"
local IDLE_KEY = "nimbstia.saver.idle"
local CLOCK_KEY, HUB_KEY = "nimbstia.saver.clock", "nimbstia.saver.hub"
local ASSETS = os.getenv("HOME") .. "/.hammerspoon/assets/"
-- Horizontal and vertical crop anchors keep the subject on portrait and ultrawide displays.
local ART = {
  istanbul = {0.20,0.63}, moonsea = {0.28,0.55}, summit = {0.75,0.44}, forest = {0.52,0.6},
  dunes = {0.70,0.6}, bloom = {0.72,0.57}, silk = {0.5,0.64}, aurora = {0.5,0.51},
  koi = {0.78,0.70}, nebula = {0.66,0.61},
}
local function known(style) return ART[style] or style == "desktop" or style == "midnight" end

function M.clockVisible() return hs.settings.get(CLOCK_KEY) ~= false end
function M.matchHub() return hs.settings.get(HUB_KEY) == true end
function M.setClock(v) if type(v) == "boolean" then hs.settings.set(CLOCK_KEY, v) end end
function M.setMatchHub(v) if type(v) == "boolean" then hs.settings.set(HUB_KEY, v) end end

-- The WebKit gallery asks only for missing thumbnails. Never read a path from a web message.
function M.previews(ids)
  local result = {}
  if type(ids) ~= "table" then return result end
  for id in pairs(ART) do
    if ids[id] == true then
      local file = io.open(ASSETS .. "saver/" .. id .. "-preview.jpg", "rb")
      if file then
        local bytes = file:read("*a")
        file:close()
        if bytes then result[id] = "data:image/jpeg;base64," .. hs.base64.encode(bytes) end
      end
    end
  end
  return result
end

function M.style()
  local s = hs.settings.get(STYLE_KEY)
  return known(s) and s or "istanbul"
end

function M.chooseStyle(s)
  if known(s) then hs.settings.set(STYLE_KEY, s) end
end

-- The screen saver and Keep Awake share one systemIdle assertion. Never release
-- a hold that predated both, or release our own until the last owner is done.
local awake, ownsHold = false, false
local function syncHold()
  if awake or (M.active and not M.lowBattery) then
    if not hs.caffeinate.get("systemIdle") then
      hs.caffeinate.set("systemIdle", true, true)
      ownsHold = true
    end
  elseif ownsHold then
    hs.caffeinate.set("systemIdle", false, true)
    ownsHold = false
  end
end
-- Leave the scene visible at low battery, but let macOS sleep on its normal schedule.
function M.setLowBattery(low)
  if M.lowBattery ~= low then
    M.lowBattery = low
    syncHold()
  end
end
function M.setAwake(on)
  awake = on
  syncHold()
end

-- Element indexes
local BG, DIM, SHADE, DATE, CLOCK = 1, 2, 3, 4, 5

local function dateText()
  local d = os.date("*t")
  return EN and string.format("%s, %s %d", DAYS[d.wday], MONTHS[d.month], d.day)
    or string.format("%s, %d %s", DAYS[d.wday], d.day, MONTHS[d.month])
end

-- Aspect fill once. A static scene avoids redrawing every display ten times per second.
local function placePicture(c)
  local i = info[c]
  if not i.iw then return end
  local f = i.f
  local scale = math.max(f.w / i.iw, f.h / i.ih)
  local function align(value) return math.floor(value * i.backing + 0.5) / i.backing end
  local w, h = align(i.iw * scale), align(i.ih * scale)
  c[BG].frame = { x = align((f.w - w) * i.focus[1]), y = align((f.h - h) * i.focus[2]), w = w, h = h }
end

-- Text frames, shifted by `drift` once a minute so nothing sits still for hours (burn-in).
local function layout(c)
  local f = info[c].f
  local clockSize = math.floor(math.min(f.h * 0.19, f.w * 0.16))
  local top = f.h * 0.12 + drift.y
  local dateSize = math.max(17, math.floor(clockSize * 0.15))
  c[DATE].frame = { x = drift.x, y = top, w = f.w, h = dateSize * 1.6 }
  c[DATE].textSize = dateSize
  c[CLOCK].frame = { x = drift.x, y = top + dateSize * 1.4, w = f.w, h = clockSize * 1.25 }
  c[CLOCK].textSize = clockSize
end

-- fullFrame uses points. Check both axes in pixels before cropping for portrait or ultrawide.
-- Select once for all displays so the largest screen gets full detail without a second decode.
local function displayPlan()
  local targets, large = {}, false
  for _, screen in ipairs(hs.screen.allScreens()) do
    local f = screen:fullFrame()
    local ok, mode = pcall(function() return screen:currentMode() end)
    local backing = math.max(1, ok and mode and tonumber(mode.scale) or 1)
    if f.w * backing > 1672 or f.h * backing > 941 then large = true end
    table.insert(targets, { screen = screen, f = f, backing = backing })
  end
  return targets, large
end

-- A partially copied file can yield an image object with no usable representation.
local function loadPicture(file)
  local img = hs.image.imageFromPath(file)
  local size = img and img:size()
  if size and size.w > 0 and size.h > 0 then return { image = img, size = size } end
end

local function picture(screen, cache, large)
  local style, path = M.style(), nil
  if style == "midnight" then return end
  if style == "desktop" then
    local ok, url = pcall(function() return screen:desktopImageURL() end)
    if ok and type(url) == "string" and url:match("^file://") then
      path = url:sub(8):gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)
    end
  end
  local files = {}
  if ART[style] then
    local base = ASSETS .. "saver/" .. style
    if large then table.insert(files, base .. "-5k.jpg") end
    table.insert(files, base .. ".png")
  elseif path then
    table.insert(files, path)
  end
  local art = ASSETS .. "istanbul.jpg"
  table.insert(files, art)
  for _, file in ipairs(files) do
    if cache[file] == nil then
      local ok, img = pcall(loadPicture, file)
      cache[file] = ok and img or false
    end
    if cache[file] then return cache[file], file == art and ART.istanbul or ART[style] end
  end
end

local function build(target, cache, large)
  local f = target.f
  local pic, focus = picture(target.screen, cache, large)
  local clock = M.clockVisible()
  local sz = pic and pic.size
  local c = hs.canvas.new(f)
  info[c] = { f = f, backing = target.backing, focus = focus or ART.istanbul, iw = sz and sz.w, ih = sz and sz.h }
  local shadow = { blurRadius = 24, color = { white = 0, alpha = 0.35 }, offset = { h = -2, w = 0 } }
  c:appendElements(
    pic and { type = "image", image = pic.image, imageScaling = "scaleProportionally", imageAlignment = "center" }
      -- no picture (dynamic/aerial wallpaper): a deep macOS-like gradient instead
      or { type = "rectangle", action = "fill", fillGradient = "linear", fillGradientAngle = 60,
        fillGradientColors = { { red = 0.018, green = 0.023, blue = 0.054 }, { red = 0.08, green = 0.11, blue = 0.21 } } },
    { type = "rectangle", action = "fill", fillColor = { white = 0, alpha = clock and M.style() == "desktop" and 0.22 or 0 } },
    { type = "rectangle", action = "fill", frame = { x = 0, y = 0, w = f.w, h = f.h * 0.55 }, fillGradient = "linear", fillGradientAngle = 90,
      fillGradientColors = { { white = 0, alpha = clock and 0.38 or 0 }, { white = 0, alpha = 0 } } },
    { type = "text", text = "", textFont = FONT_DATE, textSize = 26, textColor = { white = 1, alpha = 0.88 }, textAlignment = "center", withShadow = true, shadow = shadow },
    { type = "text", text = "", textFont = FONT_CLOCK, textSize = 180, textColor = { white = 1, alpha = 0.96 }, textAlignment = "center", withShadow = true, shadow = shadow }
  )
  if c[BG].type == "rectangle" then c[BG].frame = { x = 0, y = 0, w = f.w, h = f.h } end
  placePicture(c)
  layout(c)
  -- Fallback wake: a click that reaches the overlay (the event tap normally swallows it first).
  c:canvasMouseEvents(true, false, false, false)
  c:mouseCallback(function() M.stop() end)
  c:level(hs.canvas.windowLevels.screenSaver)
  c:behavior({ "canJoinAllSpaces", "stationary", "ignoresCycle", "fullScreenAuxiliary" })
  return c
end

local function each(fn) for _, c in ipairs(canvases) do fn(c) end end

local function tickClock(force)
  local t = os.date("%H:%M")
  if t == shownClock and not force then return false end
  shownClock = t
  local d = dateText()
  each(function(c) c[CLOCK].text = t; c[DATE].text = d end)
  return true
end

-- Displays changed (connected, removed, new resolution): draw the overlay again for what is there now.
local function rebuild()
  if not M.active then return end
  local old, cache = canvases, {}
  canvases, info = {}, {}
  local ok, err = pcall(function()
    local targets, large = displayPlan()
    for _, target in ipairs(targets) do table.insert(canvases, build(target, cache, large)) end
    assert(#canvases > 0, "no screens")
    if M.clockVisible() then tickClock(true) end
    each(function(c) c:show(#old == 0 and 0.5 or 0) end)
  end)
  for _, c in ipairs(old) do pcall(function() c:delete() end) end
  if not ok then M.stop(); error(err) end
end

-- Sum the path in both directions so a short shake works even at a screen edge.
-- Cap a single pointer jump and drain slow drift on input, without a polling timer.
local WAKE_DISTANCE, MOVE_GAP, DRIFT_PER_SEC = 280, 0.45, 120
local travel, lastMove, scrolling = 0, 0, false
local function onMove(dx, dy, scroll)
  local now = hs.timer.secondsSinceEpoch()
  local elapsed = now - lastMove
  if elapsed > MOVE_GAP or elapsed < 0 or scrolling ~= scroll then travel = 0 end
  lastMove, scrolling = now, scroll
  dx, dy = dx or 0, dy or 0
  local distance = math.sqrt(dx * dx + dy * dy)
  if scroll then
    travel = travel + distance
    if travel >= 160 then M.stop() end
  else
    travel = math.max(0, travel - math.max(0, elapsed) * DRIFT_PER_SEC) + math.min(distance, 170)
    if travel >= WAKE_DISTANCE then M.stop() end
  end
end

local ET = hs.eventtap.event.types
local P = hs.eventtap.event.properties
-- The hand that clicked the hub button is still on the mouse: ignore input for a moment after start.
local GRACE_SEC, startedAt = 1.0, 0
local function onEvent(e)
  local t = e:getType()
  if t ~= ET.keyDown and hs.timer.secondsSinceEpoch() - startedAt < GRACE_SEC then return t ~= ET.mouseMoved end
  if t == ET.mouseMoved or t == ET.leftMouseDragged or t == ET.rightMouseDragged then
    onMove(e:getProperty(P.mouseEventDeltaX), e:getProperty(P.mouseEventDeltaY), false)
    return false
  elseif t == ET.scrollWheel then
    onMove(e:getProperty(P.scrollWheelEventPointDeltaAxis2), e:getProperty(P.scrollWheelEventPointDeltaAxis1), true)
    return true
  end
  -- keys, modifiers and clicks: wake, and keep the event itself from reaching the app underneath
  M.stop()
  return true
end

local begin
function M.start()
  if M.active then return end
  M.active = true
  -- Never leave a half-built overlay on screen: on any error, tear down what exists.
  local ok, err = pcall(begin)
  if not ok then M.stop(); hs.alert.show("Ekran koruyucu açılamadı", 1.5); print("saver: " .. tostring(err)) end
end

local function scheduleClock()
  if not M.clockVisible() then return end
  clockTimer = hs.timer.doAfter(60 - tonumber(os.date("%S")), function()
    if not M.active then return end
    if tickClock() then
      drift = { x = math.random(-18, 18), y = math.random(-10, 10) }
      each(layout)
    end
    scheduleClock()
  end)
end

begin = function()
  syncHold()
  drift, startedAt, travel = { x = 0, y = 0 }, hs.timer.secondsSinceEpoch(), 0
  rebuild()
  tap = hs.eventtap.new({ ET.keyDown, ET.keyUp, ET.flagsChanged, ET.mouseMoved, ET.leftMouseDown, ET.leftMouseUp,
    ET.rightMouseDown, ET.rightMouseUp, ET.otherMouseDown, ET.otherMouseUp, ET.leftMouseDragged,
    ET.rightMouseDragged, ET.scrollWheel }, onEvent):start()
  scheduleClock()
  -- macOS turns off an event tap whose callback stalls; turn it back on so waking keeps working.
  watchdog = hs.timer.doEvery(3, function() if tap and not tap:isEnabled() then tap:start() end end)
  -- Displays reconfigure in bursts; rebuild once they settle.
  screenWatch = hs.screen.watcher.new(function()
    if rebuildTimer then rebuildTimer:stop() end
    rebuildTimer = hs.timer.doAfter(1, function() rebuildTimer = nil; pcall(rebuild) end)
  end):start()
  -- After sleep, an unlock or a user switch the person is already back: do not make them wake it again.
  local W = hs.caffeinate.watcher
  powerWatch = W.new(function(ev)
    if ev == W.systemDidWake or ev == W.screensDidLock or ev == W.screensDidUnlock or ev == W.sessionDidResignActive then M.stop() end
  end):start()
end

function M.stop()
  if not M.active then return end
  M.active = false
  for _, t in pairs({ clockTimer, watchdog, rebuildTimer, screenWatch, powerWatch }) do pcall(function() t:stop() end) end
  clockTimer, watchdog, rebuildTimer, screenWatch, powerWatch, travel, shownClock = nil, nil, nil, nil, nil, 0, nil
  if tap then pcall(function() tap:stop() end); tap = nil end
  local old = canvases
  canvases, info = {}, {}
  -- a slow fade back to the desktop, like waking from the macOS saver
  syncHold()
  for _, c in ipairs(old) do pcall(function() c:hide(0.35) end) end
  Keep.after(0.4, function() for _, c in ipairs(old) do pcall(function() c:delete() end) end end)
  if M.onStop then pcall(M.onStop) end
end

-- ---------------------------------------------------------------- optional: start after N idle minutes
-- Off unless config sets saverIdleMinutes. Like the macOS saver it stays away while something holds the
-- display awake (a video, a call, Her Zaman Uyanık) and while the screen is locked or asleep.
local idleTimer, idleWatch, idleVersion = nil, nil, 0
local locked, asleep, inactive = false, false, false

function M.idleMinutes(default)
  local value = hs.settings.get(IDLE_KEY)
  return ({[0]=true,[5]=true,[10]=true,[30]=true})[value] and value or tonumber(default) or 0
end

function M.configureIdle(minutes, default)
  if minutes == -1 then hs.settings.clear(IDLE_KEY)
  elseif minutes == 0 or minutes == 5 or minutes == 10 or minutes == 30 then hs.settings.set(IDLE_KEY, minutes)
  else return end
  M.watchIdle(default)
end

function M.watchIdle(default)
  idleVersion = idleVersion + 1
  if idleTimer then idleTimer:stop(); idleTimer = nil end
  if idleWatch then idleWatch:stop(); idleWatch = nil end
  local minutes = M.idleMinutes(default)
  if minutes <= 0 then return end
  local limit, version, pending = math.max(60, minutes * 60), idleVersion, false
  local W = hs.caffeinate.watcher
  idleWatch = W.new(function(ev)
    if ev == W.screensDidLock then locked = true
    elseif ev == W.screensDidUnlock then locked = false
    elseif ev == W.screensDidSleep or ev == W.systemWillSleep then asleep = true
    elseif ev == W.screensDidWake or ev == W.systemDidWake then asleep = false
    elseif ev == W.sessionDidResignActive then inactive = true
    elseif ev == W.sessionDidBecomeActive then inactive = false end
  end):start()
  local function eligible()
    return version == idleVersion and not (M.active or locked or asleep or inactive)
      and hs.host.idleTime() >= limit and not hs.caffeinate.get("displayIdle")
  end
  idleTimer = hs.timer.doEvery(20, function()
    if pending or not eligible() then return end
    pending = true
    Keep.timedTask(4, "/usr/bin/pmset", function(code, out)
      pending = false
      if code == 0 and out:match("PreventUserIdleDisplaySleep%s+0") and eligible() then M.start() end
    end, { "-g", "assertions" })
  end)
end

return M
