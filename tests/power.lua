-- Standalone Lua 5.4, no real displays, power settings, input or timer callbacks.
assert(not hs, "run outside Hammerspoon")
local settings, holds, timers, now = {}, {}, {}, 1740000000
local input, poll, watched, pending, canvas, displays, images, notes
local percent, idle, source = 71, 601, "Battery Power"
os.time = function() return now end
local function handle(cb)
  return {fire=cb, start=function(self) self.stopped=false;return self end,
    stop=function(self) self.stopped=true end, isEnabled=function(self) return not self.stopped end}
end
local function timer(sec,cb)
  local t = handle(cb)
  t.interval = sec
  table.insert(timers,t)
  assert(sec >= 0.35, "unexpected fast timer")
  if sec == 20 then poll = t end
  return t
end
local symbols = setmetatable({}, {__index=function(_,k) return k end})
local screen = {fullFrame=function() return {x=0,y=0,w=1920,h=1080} end,
  desktopImageURL=function() return "file:///demo/Sea%20View.jpg" end}
displays, images, notes = {screen,screen}, {}, {}
local function noOp() end
hs = {
  alert={show=noOp}, host={idleTime=function() return idle end}, json={}, fs={},
  settings={get=function(k) return settings[k] end,set=function(k,v) settings[k]=v end,
    clear=function(k) settings[k]=nil end},
  caffeinate={get=function(k) return holds[k] or false end,set=function(k,v) holds[k]=v end,
    watcher=setmetatable({new=function(cb) watched=handle(cb); return watched end},getmetatable(symbols))},
  battery={powerSource=function() return source end,percentage=function() return percent end},
  timer={secondsSinceEpoch=function() return now end,doEvery=timer,doAfter=timer},
  notify={new=function(n) return {send=function() table.insert(notes,n) end} end},
  eventtap={event={types=symbols,properties=symbols},new=function(_,cb) input=handle(cb);return input end},
  screen={watcher={new=handle},allScreens=function() return displays end},
  image={imageFromPath=function(path)
    table.insert(images,path)
    return {size=function() return {w=3200,h=1800} end}
  end},
  canvas={windowLevels={screenSaver=1},new=function()
    canvas={canvasMouseEvents=noOp,mouseCallback=noOp,level=noOp,behavior=noOp,hide=noOp,show=noOp,delete=noOp,
      appendElements=function(self,...) for i,item in ipairs({...}) do self[i]=item end end}
    return canvas
  end},
  task={new=function(path,cb)
    assert(path=="/usr/bin/pmset")
    pending=cb
    return {start=function() return true end}
  end},
}
package.loaded.panel, package.loaded.diskcare, package.loaded.update = {}, {}, {}
package.loaded.claude, package.loaded.vpn = {}, {kind=function() return "none" end}
local cfg = {awakeRemindHours=0}
package.loaded.config = cfg
local saver, status = require("saver"), require("status")
local endKey, onKey, sinceKey = "nimbstia.awakeUntil","nimbstia.awake","nimbstia.awakeSince"
local function event(key,x,y)
  return {getType=function() return key end, getProperty=function(_,p) return p=="mouseEventDeltaX" and x or y end}
end

assert(saver.style()=="istanbul")
saver.chooseStyle("untrusted")
saver.start()
assert(#images==1 and images[1]:match("assets/saver/istanbul%.png$") and canvas[5].text:match("^%d%d:%d%d$"))
status.toggleAwake(30)
assert(holds.displayIdle and holds.systemIdle and settings[endKey]==now+1800)
input.fire(event("keyDown"))
assert(not saver.active and holds.systemIdle)
saver.chooseStyle("desktop")
saver.start()
assert(images[2]=="/demo/Sea View.jpg")
status.toggleAwake()
assert(not holds.displayIdle and holds.systemIdle and not settings[endKey])
now=now+2
input.fire(event("mouseMoved",2,1))
assert(saver.active)
input.fire(event("mouseMoved",180,1))
assert(not saver.active and not holds.systemIdle and input.stopped)
holds.systemIdle=true
saver.chooseStyle("midnight")
saver.start()
watched.fire("screensDidLock")
assert(not saver.active and holds.systemIdle and #images==2)
holds.systemIdle=false
print("Shared sleep hold, display cache, scenes and wake gestures OK")

status._onPopMessage({}, {action="awakeFor",minutes=-5})
assert(not holds.displayIdle)
status.toggleAwake(60)
local deadline=settings[endKey]
now=now+1200
status._restoreAwake()
assert(settings[endKey]==deadline and holds.displayIdle)
now=deadline
status._restoreAwake()
assert(not holds.displayIdle and not settings[onKey] and not settings[sinceKey])
cfg.awakeMaxHours=1
status.toggleAwake(120)
now=now+3100
status._checkAwakeLimits()
status._checkAwakeLimits()
assert(#notes==1)
now=now+501
status._checkAwakeLimits()
assert(not holds.systemIdle and #notes==2)
cfg.awakeMaxHours=nil
status.toggleAwake(0)
percent=19
status._checkAwakeLimits()
assert(not holds.displayIdle)
status.toggleAwake(30)
assert(not holds.displayIdle)
source="AC Power"
status.toggleAwake(30)
assert(holds.displayIdle)
local tick=timers[#timers]
now=now+1800
tick.fire()
assert(not holds.displayIdle and not holds.systemIdle)
print("Preset validation, restore, hard cap, timer expiry and battery protection OK")

saver.configureIdle(10,15)
local idleWatch=watched
idleWatch.fire("screensDidLock")
idleWatch.fire("screensDidWake")
poll.fire()
assert(not pending)
idleWatch.fire("screensDidUnlock")
poll.fire()
pending(0,"PreventUserIdleDisplaySleep 1","")
assert(not saver.active)
poll.fire()
idle=1
pending(0,"PreventUserIdleDisplaySleep 0","")
assert(not saver.active)
idle=601
poll.fire()
saver.configureIdle(0,15)
pending(0,"PreventUserIdleDisplaySleep 0","")
assert(not saver.active and poll.stopped and saver.idleMinutes(15)==0)
saver.configureIdle(-1,15)
assert(saver.idleMinutes(15)==15)
idle=910
poll.fire()
pending(0,"PreventUserIdleDisplaySleep 0","")
assert(saver.active)
source="Battery Power"
status._checkAwakeLimits()
assert(saver.active and not holds.systemIdle)
source="AC Power"
status._checkAwakeLimits()
assert(holds.systemIdle)
saver.stop()
assert(not holds.systemIdle)
print("Idle rules, locked display and stale task cancellation OK")

assert(saver.clockVisible() and not saver.matchHub())
saver.setClock(false)
saver.setMatchHub(true)
saver.setClock("true")
saver.setMatchHub(0)
assert(not saver.clockVisible() and saver.matchHub())
local vertical = {fullFrame=function() return {x=0,y=0,w=900,h=1600} end}
displays = {screen,vertical}
local open = io.open
io.open = function(file, mode)
  return open((file:gsub("^.*/%.hammerspoon/", "")),mode)
end
hs.base64 = {encode=function(bytes) assert(bytes:sub(1,2)=="\255\216"); return "jpeg" end}
assert(not next(saver.previews({["../config.local.lua"]=true, desktop=true})))
for _,id in ipairs({"istanbul","summit","moonsea","dunes","silk","nebula","aurora","forest","bloom","koi"}) do
  saver.chooseStyle(id)
  saver.chooseStyle("../secrets")
  assert(saver.style()==id)
  local previews = saver.previews({[id]=true})
  assert(previews[id]=="data:image/jpeg;base64,jpeg")
  local count, ticks = #images, #timers
  saver.start()
  assert(saver.active and #images==count+1 and images[#images]:match("assets/saver/"..id.."%.png$"))
  assert(canvas[4].text=="" and canvas[5].text=="" and canvas[3].fillGradientColors[1].alpha==0)
  assert(#timers==ticks+1 and timers[#timers].interval==3)
  local frame = canvas[1].frame
  assert(frame.h==1600 and frame.x<=0 and frame.x+frame.w>=900)
  if id=="summit" then assert(frame.x < -1200) end
  saver.stop()
end
io.open = open
saver.setClock(true)
assert(saver.clockVisible())
print("Gallery settings, safe local previews, portrait crop, per-display cache and hidden clock OK")
