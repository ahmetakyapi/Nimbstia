-- Start-up: init.lua and every module load and start with nothing on the "module failed" list. Hammerspoon is a
-- stand-in that accepts any call, so this finds broken Lua (a name used twice, a nil function), not wrong API use.
assert(not hs, "run in standalone Lua")
local pipe = io.popen("mktemp -d && pwd")
local home, checkout = pipe:read("l"), pipe:read("l")
pipe:close()
assert(os.execute(("ln -s '%s' '%s/.hammerspoon'"):format(checkout, home)))
local getenv, open = os.getenv, io.open
os.getenv = function(k) if k == "HOME" then return home end return getenv(k) end
io.open = function(path, mode) -- never writes into the checkout
  if mode and mode:find("[wa+]") then return nil, "read only" end
  return open(path, mode)
end
os.execute, os.remove, os.rename = function() end, function() end, function() end

local function any(name)
  local one = function() return 1 end
  return setmetatable({}, {
    __index = function(t, k) local v = any(name .. "." .. tostring(k)); rawset(t, k, v); return v end,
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

local say = print
print = none
local ok, err = xpcall(dofile, debug.traceback, "init.lua")
print = say
io.popen("rm '" .. home .. "/.hammerspoon' && rmdir '" .. home .. "'"):close()
assert(ok, err)
assert(#LOAD_ERRORS == 0, table.concat(LOAD_ERRORS, "\n"))
assert(Tools and Status and Clip and Layouts and Projects and Shot and Rec and Clamshell)
print("Start-up: every module loads and starts OK")
