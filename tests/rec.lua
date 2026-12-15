-- Where the recording control pill goes: it is always shown, and only as a last resort inside the movie.
assert(not hs, "run in standalone Lua")
local function noop() end
local screens = {}
hs = setmetatable({
  screen = { allScreens = function() return screens end },
  settings = { get = noop, set = noop }, json = { encode = function() return "{}" end },
}, { __index = function() return {} end })
package.loaded.keep, package.loaded.media, package.loaded.config = {}, {}, {}
package.loaded.panel = { lang = function() return "tr" end }
local Rec = require("rec")
local function scr(id, x, y, w, h) -- frame = visible area under a 25 pt menu bar
  return { id = function() return id end, frame = function() return { x = x, y = y + 25, w = w, h = h - 25 } end,
    fullFrame = function() return { x = x, y = y, w = w, h = h } end }
end
local main = scr(1, 0, 0, 1512, 982)
screens = { main }
local function plan(g, full) return Rec._pillPlan({ g = g, screen = main, full = full }) end
local function hits(a, b) return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h end

-- a small region: the full pill, outside
local g = { x = 400, y = 200, w = 600, h = 400 }
local p = plan(g)
assert(not p.compact and not p.within and not hits(p.frame, g))
-- a wide region leaving a narrow band: the compact pill still fits outside
g = { x = 0, y = 25, w = 1512, h = 820 }
p = plan(g)
assert(p.frame and not p.within and not hits(p.frame, g), "band below")
-- nearly everything recorded: before, no pill at all; now the compact pill inside, bottom centre
g = { x = 0, y = 0, w = 1512, h = 960 }
p = plan(g)
assert(p.compact and p.within and hits(p.frame, g))
assert(p.frame.y + p.frame.h <= 982 and p.frame.x >= 0 and p.frame.x + p.frame.w <= 1512)
-- full screen on one display: inside as well
p = plan({ x = 0, y = 0, w = 1512, h = 982 }, true)
assert(p.within and p.compact)
-- full screen with a second display: the full pill goes there
screens = { main, scr(2, 1512, 0, 1920, 1080) }
p = plan({ x = 0, y = 0, w = 1512, h = 982 }, true)
assert(not p.within and not p.compact and p.frame.x >= 1512)
print("Recording pill: full outside, compact outside, another display, inside as a last resort OK")
-- appended to tests/rec.lua
-- Start a region recording end to end: countdown → screencapture → menu bar clock + control pill.
-- The canvas mock answers unset attributes with hs.canvas defaults ("50%"), as the real one does.
do
  local timers, tasks, webviews, menubars, canvases = {}, {}, {}, {}, {}
  local magic
  magic = setmetatable({}, { __index = function() return function() return magic end end, __call = function() return magic end })
  local function obj(extra) return setmetatable(extra or {}, { __index = function() return function(self) return self end end }) end
  local function canvasNew(frame)
    local els = {}
    local c = obj({ _frame = frame, deleted = false })
    function c.show(self) self.shown = true; return self end
    function c.delete(self) self.deleted = true end
    function c.frame(self, f) if f then self._frame = f; return self end return self._frame end
    setmetatable(c, { __index = function(t, k)
        if type(k) == "number" then
          local e = els[k]; if not e then return nil end
          return setmetatable({}, { __index = function(_, a)
            if e[a] ~= nil then return e[a] end
            if a == "center" then return { x = "50%", y = "50%" } end
            if a == "frame" then return { x = "0%", y = "0%", w = "100%", h = "100%" } end
          end, __newindex = function(_, a, v) e[a] = v end })
        end
        return function(self) return self end
      end, __newindex = function(t, k, v) if type(k) == "number" then els[k] = v else rawset(t, k, v) end end })
    table.insert(canvases, c)
    return c
  end
  local function timer(delay, cb, every)
    local h = obj({ delay = delay, cb = cb, every = every, active = true })
    function h.stop(self) self.active = false end
    function h.running(self) return self.active end
    table.insert(timers, h)
    return h
  end
  local mainScr = { id = function() return 1 end, frame = function() return { x = 0, y = 25, w = 1512, h = 957 } end,
    fullFrame = function() return { x = 0, y = 0, w = 1512, h = 982 } end, currentMode = function() return { scale = 2 } end,
    name = function() return "Built-in" end }
  hs = setmetatable({
    screen = { allScreens = function() return { mainScr } end, mainScreen = function() return mainScr end },
    mouse = { getCurrentScreen = function() return mainScr end },
    settings = { get = function() end, set = function() end },
    json = { encode = function() return "{}" end },
    fs = { mkdir = function() end, attributes = function() end },
    host = { operatingSystemVersionString = function() return "15" end },
    canvas = { new = canvasNew, windowLevels = { overlay = 1 }, windowBehaviors = { canJoinAllSpaces = 1, stationary = 2 } },
    drawing = { windowLevels = { overlay = 1 }, windowBehaviors = { canJoinAllSpaces = 1, stationary = 2 } },
    styledtext = { new = function(s) return setmetatable({ s = s }, { __concat = function(a) return a end }) end, validFont = function() return true end },
    hotkey = { new = function() return obj() end },
    timer = { doAfter = function(d, cb) return timer(d, cb, false) end, doEvery = function(d, cb) return timer(d, cb, true) end,
      secondsSinceEpoch = function() return os.time() end },
    task = { new = function(path, cb, stream, args) local t = obj({ path = path, args = args }); function t.start() return true end
      function t.isRunning() return true end; table.insert(tasks, t); return t end },
    menubar = { new = function() local m = obj(); table.insert(menubars, m); return m end },
    webview = { new = function(frame) local w = obj({ frame0 = frame }); table.insert(webviews, w); return w end,
      usercontent = { new = function() return obj() end } },
    eventtap = { new = function() return obj() end, event = { types = {} } },
    battery = { powerSource = function() return "AC Power" end },
    sound = { getByName = function() return nil end },
    osascript = { javascript = function() return true, 1 end },
    alert = { show = function() end },
  }, { __index = function() return magic end })
  package.loaded.rec, package.loaded.keep = nil, nil
  package.loaded.config = { recordingDir = "/tmp" }
  local R2 = require("rec")
  R2.startRegion({ x = 400, y = 200, w = 600, h = 400 }, mainScr, { countdown = true })
  assert(R2.active, "recording started")
  local cd = canvases[#canvases]
  assert(cd and cd.shown, "countdown visible")
  -- run the countdown to its end, then the 0.05 s gap before the first frame
  for _, t in ipairs(timers) do if t.every and t.delay < 0.1 and t.active then os.time = (function(o) return function() return o() + 4 end end)(os.time); t.cb() end end
  for _, t in ipairs(timers) do if not t.every and t.delay == 0.05 and t.active then t.cb() end end
  assert(#tasks >= 1 and tasks[1].path == "/usr/sbin/screencapture", "screencapture launched")
  assert(#menubars == 1, "menu bar clock")
  assert(#webviews == 1, "control pill")
  print("Recording flow: countdown, screencapture, menu bar clock and control pill OK")
end
