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
-- the log of the last real recording is in the home folder of whoever runs this
local REAL, SANDBOX = os.getenv, os.tmpname()
os.remove(SANDBOX); os.execute("mkdir -p " .. SANDBOX .. "/.hammerspoon/clipdata/rec")
os.getenv = function(k) return k == "HOME" and SANDBOX or REAL(k) end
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
    alert = { show = function() end }, caffeinate = { watcher = { new = function() return obj() end } },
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

-- What must never be lost: a stop that comes while the movie is being closed, a long movie that takes its time, a Mac
-- going to sleep, an export on a full disk and an open editor with work in it.
do
  local clock, timers, tasks, size, told, pages, caff, uccb, sleepCb = 5000, {}, {}, {}, {}, {}, nil, nil, nil
  local function chain(extra) return setmetatable(extra or {}, { __index = function() return function(self) return self end end }) end
  local function timer(delay, cb, every)
    local t = { at = clock + delay, delay = delay, cb = cb, every = every }
    function t:stop() self.off = true end
    function t:running() return not self.off end
    timers[#timers + 1] = t
    return t
  end
  local function pass(sec) -- let time go by, a tenth at a time
    for _ = 1, math.floor(sec * 10 + 0.5) do
      clock = clock + 0.1
      for _, t in ipairs({ table.unpack(timers) }) do
        if not t.off and t.at <= clock + 1e-9 then if t.every then t.at = t.at + t.delay else t.off = true end; t.cb() end
      end
    end
  end
  local LV = { overlay = 1, floating = 1, canJoinAllSpaces = 1, stationary = 2, moveToActiveSpace = 4 }
  local scr = { id = function() return 1 end, frame = function() return { x = 0, y = 25, w = 1512, h = 957 } end, name = function() return "x" end,
    fullFrame = function() return { x = 0, y = 0, w = 1512, h = 982 } end, currentMode = function() return { scale = 2 } end }
  local scr2, micOK, macOS = nil, true, 15
  local magic; magic = setmetatable({}, { __index = function() return function() return magic end end, __call = function() return magic end })
  hs = setmetatable({
    screen = { allScreens = function() return { scr2 or scr } end, mainScreen = function() return scr end },
    microphoneState = function() return micOK end,
    mouse = { getCurrentScreen = function() return scr end, absolutePosition = function() return { x = 1, y = 1 } end },
    settings = { get = function() end, set = function() end }, json = { encode = function(v) return type(v) == "table" and v.warn and "WARN" or type(v) == "table" and v.title or "{}" end },
    fs = { mkdir = function() end, symlinkAttributes = function() end, dir = function() return function() end end,
      attributes = function(p, k) local s = size[p]; if not s then return nil end local a = { mode = "file", size = s, modification = clock }; return k and a[k] or a end },
    host = { operatingSystemVersionString = function() return "15" end, operatingSystemVersion = function() return { major = macOS } end },
    canvas = { new = function() return chain() end, windowLevels = LV, windowBehaviors = LV }, drawing = { windowLevels = LV, windowBehaviors = LV },
    hotkey = { new = function() return chain() end }, eventtap = { new = function() return chain() end, event = { types = {} } },
    timer = { doAfter = function(d, cb) return timer(d, cb) end, doEvery = function(d, cb) return timer(d, cb, true) end, secondsSinceEpoch = function() return clock end },
    task = { new = function(path, cb, stream, args)
      local t = { path = path, args = type(stream) == "table" and stream or args, alive = true, got = {} }
      t.cb = function(...) t.alive = false; cb(...) end
      function t:start() return self end
      function t:isRunning() return self.alive end
      function t:setInput(s) if s ~= "" then self.got[#self.got + 1] = "stop" end return self end
      function t:interrupt() self.got[#self.got + 1] = "INT" end
      function t:terminate() self.got[#self.got + 1] = "TERM" end
      tasks[#tasks + 1] = t; return t end },
    menubar = { new = function() return chain() end }, battery = { powerSource = function() return "AC Power" end },
    webview = { new = function() local w = chain(); w.evaluateJavaScript = function(_, s) pages[#pages + 1] = s end; return w end,
      usercontent = { new = function() return chain({ setCallback = function(_, cb) uccb = cb end }) end } },
    base64 = { decode = function(s) return s end, encode = function(s) return s end },
    alert = { show = function(s) told[#told + 1] = s end }, sound = { getByName = function() end },
    caffeinate = { watcher = setmetatable({ systemWillSleep = 1, systemDidWake = 2, new = function(cb) sleepCb = cb; return chain() end }, {}) },
  }, { __index = function() return magic end })
  package.loaded.rec, package.loaded.keep = nil, nil
  local HOMEDIR = os.tmpname(); os.remove(HOMEDIR); os.execute("mkdir -p " .. HOMEDIR .. "/.hammerspoon/clipdata/rec")
  local getenv, rename, remove = os.getenv, os.rename, os.remove
  os.getenv = function(k) return k == "HOME" and HOMEDIR or getenv(k) end
  os.rename = function(a, b) if not size[a] then return nil end size[b], size[a] = size[a], nil; return true end
  os.remove = function(p) size[p] = nil; return remove(p) end
  package.loaded.config = { recordingDir = HOMEDIR }
  package.loaded.media = { ensureDir = function() return true end, remember = function() end }
  package.loaded.panel.themeJS = function() return "" end
  Rec = nil
  local R3 = require("rec")
  local function begin()
    tasks, pages, told = {}, {}, {}
    R3.startRegion({ x = 400, y = 200, w = 600, h = 400 }, scr, { countdown = false })
    assert(R3.active and tasks[1].path == "/usr/sbin/screencapture")
    return tasks[1], tasks[1].args[#tasks[1].args]
  end
  local function saved() for p in pairs(size) do if p:find("Ekran Kaydı", 1, true) then return p end end end

  -- the display went away: screencapture ended, its file is still being looked at, and now the user presses stop
  local sc, file = begin()
  pass(8); size[file] = 4000; sc.cb(0, "", "")
  R3.stop(); pass(1)
  assert(saved(), "a stop during the last look must not lose the movie")
  uccb({ body = { action = "ready" } })
  assert(table.concat(pages):find("WARN"), "a recording that ended by itself says so")
  size = {}

  -- a long movie is written for longer than six seconds
  sc, file = begin()
  pass(60); R3.stop()
  for i = 1, 20 do size[file] = i * 1000; pass(1) end
  assert(table.concat(sc.got, " ") == "stop", "still growing: left alone, got " .. table.concat(sc.got, " "))
  sc.cb(0, "", ""); pass(1)
  assert(saved()); size = {}
  -- the stop never arrived: the file keeps growing because it is still recording, and it must end all the same
  sc, file = begin(); pass(5); R3.stop()
  for i = 1, 40 do size[file] = i * 1000; pass(1) end
  assert(sc.got[2] == "INT", "a recording that cannot be stopped")
  sc.cb(0, "", ""); pass(1); assert(not R3.active and saved()); size = {}
  -- macOS 26 does not read stdin: the signal comes at once, or the movie runs on after the stop
  macOS = 26
  sc, file = begin(); pass(5); size[file] = 4000; R3.stop()
  assert(sc.got[1] == "INT" and #sc.got == 1, "stopped at once on macOS 26")
  sc.cb(0, "", ""); pass(1); assert(not R3.active and saved()); size = {}
  macOS = 15
  -- one that really hangs is ended
  sc = begin(); pass(5); R3.stop(); pass(40)
  assert(sc.got[#sc.got] == "TERM"); sc.cb(15, "", ""); pass(5); assert(not R3.active)

  -- sleep pauses: the clock does not run on, and the part before it is whole
  sc, file = begin()
  pass(10); sleepCb(1); size[file] = 9000
  assert(sc.got[1] == "stop", "the movie is closed before the Mac sleeps")
  sc.cb(0, "", ""); pass(1); clock = clock + 3600; sleepCb(2); pass(1)
  assert(R3.active and told[#told]:find("[Uu]yku"))
  -- the display was swapped while paused: the same coordinates would record something else
  local n = #tasks
  scr2 = setmetatable({ id = function() return 2 end }, { __index = scr })
  R3.resume()
  assert(#tasks == n and told[#told]:find("ekran değişti"), "resume on another display")
  scr2 = nil
  R3.stop(); pass(1); assert(saved())
  -- a movie without its index is not called whole; a microphone without permission is said
  sc, file = begin()
  pass(5); size[file] = 24
  local raw = io.open(file, "wb"); raw:write(string.pack(">I4c4", 24, "mdat"), ("x"):rep(16)); raw:close()
  R3.stop(); sc.cb(1, "", ""); pass(1); pages = {}
  uccb({ body = { action = "ready" } })
  assert(table.concat(pages):find("WARN"), "a cut-off movie must say so")
  micOK = false; tasks, told = {}, {}
  R3.startRegion({ x = 400, y = 200, w = 600, h = 400 }, scr, { countdown = false, mic = true })
  assert(table.concat(told):find("Mikrofon izni"))
  R3.discard(); tasks[1].cb(0, "", ""); pass(4); assert(not R3.active)

  -- the editor: another recording never throws away unsaved work, a full disk is said at once
  local movie = saved()
  tasks = {}; size[HOMEDIR .. "/.hammerspoon/clipdata/rec/a.mov"] = 5000
  R3.openEditor(HOMEDIR .. "/.hammerspoon/clipdata/rec/a.mov", {})
  assert(R3.isEditorOpen())
  uccb({ body = { action = "dirty", on = true } })
  pages, told = {}, {}
  assert(R3.openEditor(HOMEDIR .. "/.hammerspoon/clipdata/rec/a.mov", {}) == false and told[1]:find("düzenleme"), "unsaved edits stay")
  local open = io.open
  io.open = function(p, m) if p:find("-out.mp4", 1, true) then return { write = function() return nil end, close = function() return true end } end return open(p, m) end
  uccb({ body = { action = "exportBegin", ext = "mp4" } })
  uccb({ body = { action = "chunk", seq = 0, data = "x" } })
  io.open = open
  assert(table.concat(pages):find("exportFailed%('space'%)"), "said at the first failed write, not at the end")
  os.getenv, os.rename, os.remove = getenv, rename, remove
  os.execute("rm -rf " .. HOMEDIR)
  print("Recording: late stop, long movie, hang, sleep, unsaved edits and full disk OK")
end
os.execute("rm -rf " .. SANDBOX)
