-- Standalone Lua 5.4, no real displays, power settings, input or timer callbacks.
assert(not hs, "run outside Hammerspoon")
local settings, holds, timers, now = {}, {}, {}, 1740000000
local input, poll, watched, pending, canvas, displays, images, notes, displayWatcher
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
  screen={watcher={new=function(cb) displayWatcher=handle(cb); return displayWatcher end},allScreens=function() return displays end},
  image={imageFromPath=function(path)
    table.insert(images,path)
    local high = path:match("%-5k%.jpg$")
    return {size=function() return high and {w=5120,h=2880} or {w=1672,h=941} end}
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
hs.task.new = dofile("tests/shim.lua")(hs.task.new)
package.loaded.panel, package.loaded.diskcare, package.loaded.update = {}, {}, {}
package.loaded.claude, package.loaded.vpn = {}, {kind=function() return "none" end}
local cfg = {awakeRemindHours=0}
package.loaded.config = cfg
local saver, status = require("saver"), require("status")
local endKey, onKey, sinceKey = "nimbstia.awakeUntil","nimbstia.awake","nimbstia.awakeSince"
local function event(key,x,y)
  return {getType=function() return key end, getProperty=function(_,p) return (p=="mouseEventDeltaX" or p=="scrollWheelEventPointDeltaAxis2") and x or y end}
end

assert(saver.style()=="istanbul")
saver.chooseStyle("untrusted")
saver.start()
assert(#images==1 and images[1]:match("assets/saver/istanbul%-5k%.jpg$") and canvas[5].text:match("^%d%d:%d%d$"))
status.toggleAwake(30)
assert(holds.displayIdle and holds.systemIdle and settings[endKey]==now+1800)
assert(status._menuTooltip(false,true)=="Nimbstia\nMikrofon Açık  ·  Uyanık · Bitiş "..os.date("%H:%M",now+1800))
assert(status._menuTooltip(true,false)=="Nimbstia\nMikrofon Sessiz")
assert(status._menuTooltip(nil,false)=="Nimbstia\nMikrofon Kullanılamıyor")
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
assert(saver.active, "one quick movement should not close the saver")
now = now + 1
input.fire(event("mouseMoved",900,0))
assert(saver.active, "a pointer jump after a pause must not wake it")
for _=1,40 do
  now = now + 0.1
  input.fire(event("mouseMoved",9,0))
end
assert(saver.active, "slow drift must not accumulate indefinitely")
now = now + 1
input.fire(event("mouseMoved",155,0))
now = now + 0.12
input.fire(event("mouseMoved",-155,0))
assert(not saver.active and not holds.systemIdle and input.stopped)
holds.systemIdle=true
saver.chooseStyle("midnight")
saver.start()
watched.fire("screensDidLock")
assert(not saver.active and holds.systemIdle and #images==2)
holds.systemIdle=false
saver.start()
input.fire(event("mouseMoved",160,0))
input.fire(event("mouseMoved",-160,0))
assert(saver.active, "ignore the launch gesture")
now = now + 2
input.fire(event("mouseMoved",140,0))
input.fire(event("scrollWheel",0,50))
assert(saver.active, "scroll and pointer movement must not combine")
input.fire(event("scrollWheel",0,110))
assert(not saver.active)
saver.start()
now = now + 2
input.fire(event("leftMouseDown"))
assert(not saver.active)
print("Shared sleep hold, display cache, scenes, drift filtering and wake gestures OK")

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
  assert(saver.active and #images==count+1 and images[#images]:match("assets/saver/"..id.."%-5k%.jpg$"))
  assert(canvas[4].text=="" and canvas[5].text=="" and canvas[3].fillGradientColors[1].alpha==0)
  assert(#timers==ticks+1 and timers[#timers].interval==3)
  local frame = canvas[1].frame
  assert(canvas[1].imageScaling=="scaleProportionally")
  assert(frame.h==1600 and frame.x<=0 and frame.x+frame.w>=900 and frame.x%1==0)
  if id=="summit" then assert(frame.x < -1200) end
  saver.stop()
end
-- One shared decode, even when the highest-density screen is connected last.
local small = {fullFrame=function() return {x=0,y=0,w=1440,h=900} end}
local retina = {fullFrame=small.fullFrame,currentMode=function() return {scale=2} end}
saver.chooseStyle("koi")
for _,case in ipairs({{{small},"%.png$"},{{small,retina},"%-5k%.jpg$"},{{vertical},"%-5k%.jpg$"}}) do
  displays = case[1]
  local count = #images
  saver.start()
  assert(#images==count+1 and images[#images]:match("koi"..case[2]))
  saver.stop()
end
-- Changing scale without changing the frame must replace the artwork and keep it aligned.
displays = {small}
saver.start()
local count = #images
displays = {retina}
displayWatcher.fire()
local first = timers[#timers]
displayWatcher.fire()
assert(first.stopped and #images==count)
timers[#timers].fire()
assert(saver.active and #images==count+1 and images[#images]:match("koi%-5k%.jpg$"))
assert(canvas[1].frame.w==1600 and canvas[1].frame.h==900 and canvas[1].frame.x*2%1==0)
saver.stop()
assert(displayWatcher.stopped)

-- Both missing and corrupt renditions fall back once per file, even on multiple displays.
local loadImage = hs.image.imageFromPath
for _,failure in ipairs({"missing","invalid","exception"}) do
  hs.image.imageFromPath = function(file)
    local img = loadImage(file)
    if not file:match("%-5k%.jpg$") then return img end
    if failure=="exception" then error("unreadable") end
    if failure=="invalid" then return {size=function() return {w=0,h=0} end} end
  end
  displays = {retina,retina}
  count = #images
  saver.start()
  assert(#images==count+2 and images[#images]:match("koi%.png$") and canvas[1].type=="image")
  saver.stop()
end
hs.image.imageFromPath = loadImage
io.open = open
saver.setClock(true)
assert(saver.clockVisible())
print("Gallery, portrait crop, Retina mode changes, shared decode, fallback and hidden clock OK")

-- batteryClamshell holds a closed Mac awake for its display, but not below the battery limit
do
  local clam = require("clamshell")
  clam.enabled = true
  displays = { { name = function() return "LG" end } }
  source, percent = "Battery Power", 50
  assert(clam.wanted() == true)
  percent = 20
  assert(clam.wanted() == false, "the Mac runs until it is empty")
  source = "AC Power"
  assert(clam.wanted() == true)
end
print("Battery limit releases the lid setting OK")
