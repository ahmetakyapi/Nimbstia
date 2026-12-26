-- Start-up: init.lua and every module load and start with nothing on the "module failed" list; then every shortcut
-- is pressed and every message a panel can send is sent, timers and commands included. Hammerspoon is a
-- stand-in that accepts any call, so this finds broken Lua (a name used twice, a nil function), not wrong API use.
assert(not hs, "run in standalone Lua")
local pipe = io.popen("mktemp -d && pwd")
local home, checkout = pipe:read("l"), pipe:read("l")
pipe:close()
assert(os.execute(("ln -s '%s' '%s/.hammerspoon'"):format(checkout, home)))
local getenv, open = os.getenv, io.open
os.getenv = function(k) if k == "HOME" then return home end return getenv(k) end
io.open = function(path, mode) -- never writes into the checkout
  if mode and mode:find("[wa+]") and path:sub(1, #home + 2) ~= home .. "/t" then return nil, "read only" end
  return open(path, mode)
end
os.execute, os.remove, os.rename = function() end, function() end, function() end
local files = 0
os.tmpname = function() files = files + 1; return home .. "/t" .. files end

local function any(name)
  local one = function() return 1 end
  return setmetatable({}, {
    __index = function(t, k) if type(k) == "number" then return nil end local v = any(name .. "." .. tostring(k)); rawset(t, k, v); return v end,
    __call = function() return any(name .. "()") end, __tostring = function() return name end, __len = function() return 0 end,
    __add = one, __sub = one, __mul = one, __div = one, __unm = one,
    __lt = function() return false end, __le = function() return true end,
    __concat = function(a, b) return tostring(a) .. tostring(b) end,
  })
end
local function none() return nil end
hs = any("hs")
hs.settings.get, hs.application.get, hs.application.frontmostApplication, hs.audiodevice.defaultInputDevice = none, none, none, none
hs.fs.attributes, hs.fs.dir = none, function() return none end
hs.fs.pathToAbsolute = function(p) return p end
hs.json.encode, hs.json.decode, hs.json.read = function() return "{}" end, none, none
hs.timer.secondsSinceEpoch, hs.timer.absoluteTime, hs.pasteboard.changeCount = os.time, os.time, os.time
hs.pasteboard.getContents, hs.pasteboard.contentTypes = none, function() return {} end
hs.battery.percentage, hs.battery.powerSource = function() return 80 end, function() return "AC Power" end
hs.screen.allScreens, hs.host.uuid = function() return {} end, function() return "x" end
hs.host.operatingSystemVersion = function() return { major = 14, minor = 0 } end
hs.base64.encode = function() return "" end
hs.execute = function() return "", true end
hs.keycodes.map = {}
-- plain tables of numbers, as in Hammerspoon: calling one is an error
hs.eventtap.event.types = setmetatable({}, { __index = function(_, k) return #k * 100 + k:byte(1) end })
hs.eventtap.event.properties = hs.eventtap.event.types
package.preload["hs.ipc"] = function() return true end

hs.pasteboard.pasteboardTypes = function() return {} end
local frame = function() return { x = 0, y = 0, w = 1440, h = 900 } end
local screen = any("screen")
screen.frame, screen.fullFrame = frame, frame
hs.screen.mainScreen, hs.mouse.getCurrentScreen = function() return screen end, function() return screen end
hs.window.focusedWindow = none
-- timers and commands wait here until run() below
local timers, tasks = {}, {}
hs.timer.doAfter = function(_, cb)
  local t = { cb = cb, stop = function(t) t.off = true end, start = function(t) return t end, running = function() return false end, setNextTrigger = none }
  timers[#timers + 1] = t
  return t
end
hs.timer.doEvery, hs.timer.new = hs.timer.doAfter, hs.timer.doAfter
hs.task.new = dofile("tests/shim.lua")(function(path, cb)
  local t = any("task")
  rawset(t, "cb", cb); rawset(t, "path", path); rawset(t, "off", false)
  t.start = function(t) tasks[#tasks + 1] = t; return t end
  t.isRunning = function() return false end
  return t
end)

local Panel, Registry = require("panel"), require("keys")
local panels, shortcuts, newPanel, define = {}, {}, Panel.new, Registry.define
Panel.new = function(o) panels[#panels + 1] = o; return newPanel(o) end
Registry.define = function(d) shortcuts[#shortcuts + 1] = d; return define(d) end

local say = print
print = none
local ok, err = xpcall(dofile, debug.traceback, "init.lua")
print = say
assert(ok, err)
assert(#LOAD_ERRORS == 0, table.concat(LOAD_ERRORS, "\n"))
assert(Tools and Status and Clip and Layouts and Projects and Shot and Rec and Clamshell)

local failures, calls = {}, 0
local function try(what, fn, ...)
  calls = calls + 1
  local fine, e = xpcall(fn, debug.traceback, ...)
  if not fine then failures[#failures + 1] = what .. ": " .. e end
end
local function run(what)
  for _ = 1, 3 do
    local due, ended = timers, tasks
    timers, tasks = {}, {}
    for _, t in ipairs(due) do if not t.off then try(what .. " (timer)", t.cb) end end
    for _, t in ipairs(ended) do if t.cb then try(what .. " (" .. t.path .. ")", t.cb, 0, "", "") end end
  end
end
print = none
run("start")
for _, d in ipairs(shortcuts) do
  try(d.id, d.fn)
  if d.release then try(d.id .. " released", d.release) end
  run(d.id)
end
local sources = { pulse = "status", clip = "clipboard", layouts = "layouts", projects = "projects" }
for _, o in ipairs(panels) do
  local f = assert(open(assert(sources[o.name], "which file is panel " .. o.name) .. ".lua"))
  local src = f:read("a")
  f:close()
  local page = setmetatable({ visible = true }, { __index = function(_, k) if k ~= "prevWin" then return none end end })
  local n = 0
  for action in src:gmatch('a[ction]* == "(%w+)"') do
    n = n + 1
    for _, m in ipairs({ {}, { id = "awake", v = "connect", port = 3000, url = "https://example.com", path = "/x", key = "x", text = "t", ids = {} },
      { id = "lock", v = true }, { id = "half", v = "disconnect", value = 60 } }) do
      m.action = action
      try(o.name .. "." .. action, o.onMessage, page, m)
      run(o.name .. "." .. action)
    end
  end
  assert(n > 2, "no actions found for " .. o.name)
end
try("hub data", Status._popoverData)
print = say
io.popen("rm -rf '" .. home .. "'"):close() -- the link goes, not what it points to
assert(#failures == 0, table.concat(failures, "\n\n"))
assert(calls > 300 and #shortcuts > 30)
print("Start-up: every module, shortcut and panel message runs OK")
