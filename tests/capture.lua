-- No real screenshots, timers, hotkeys or file operations.
assert(not hs, "run in standalone Lua")
-- everything the capture writes goes below a temporary home, not into the folder of whoever runs this
local realEnv, SANDBOX = os.getenv, os.tmpname()
os.remove(SANDBOX); os.execute("mkdir -p " .. SANDBOX .. "/.hammerspoon/clipdata")
os.getenv = function(k) return k == "HOME" and SANDBOX or realEnv(k) end
local now, timers, commands, alerts = 100, {}, {}, {}
local scanned, snaps, escape, shown = 0,0,0,0
local function noop() end
local function handle(cb)
  return {cb=cb,start=function(h) h.active=true; return h end,
    stop=function(h) h.active=false end,isEnabled=function(h) return h.active end}
end
local function after(delay,cb)
  local h = handle(cb):start()
  h.delay=delay
  table.insert(timers,h)
  return h
end
local function run(delay)
  for _,t in ipairs(timers) do
    if t.active and t.delay==delay then t:stop();t.cb();return end
  end
  error("Missing timer "..delay)
end
local function hotkey(_,_,fn)
  local h=handle(fn)
  h.enable,h.disable,h.delete=h.start,h.stop,h.stop
  return h
end
local screen = {fullFrame=function() return {x=0,y=0,w=980,h=620} end,
  currentMode=function() return {scale=2} end,snapshot=function() snaps=snaps+1;return {} end}
local function current() return screen end
local w = {hswindow=noop,show=function() shown=shown+1 end}
for _,k in ipairs({"windowStyle","allowTextEntry","transparent","shadow","closeOnEscape","deleteOnClose","level",
    "behavior","url","frame","bringToFront","hide","delete","evaluateJavaScript"}) do w[k]=function(self) return self end end
local scripts = {}
local answer, deletes = 1, 0
w.evaluateJavaScript = function(self,s,cb) if cb then cb(answer) else scripts[#scripts+1]=s end; return self end
w.delete = function(self) deletes=deletes+1; return self end
local menu = true
local ucb, pasted, sipsArgs = nil, nil, nil
hs = {
  json={encode=function() return "{}" end},fs={mkdir=noop,symlinkAttributes=noop,attributes=function(_,k) if k=="size" then return 123 end return {size=123} end},
  settings={get=function() end,set=noop},hotkey={new=hotkey},keycodes={map={[47]=".",["."]=47,f=3,[3]="f"}},
  timer={secondsSinceEpoch=function() return now end,doAfter=after,doEvery=after},
  eventtap={event={types={keyDown=1},properties={keyboardEventAutorepeat=8}},
    new=function(_,cb) return handle(cb) end,keyStroke=function(_,k) assert(k=="escape");escape=escape+1 end},
  screen={mainScreen=current},mouse={getCurrentScreen=current},
  webview={usercontent={new=function() return {setCallback=function(_,cb) ucb=cb end} end},new=function() return w end},
  window={list=function() scanned=scanned+1;return menu and {{kCGWindowLayer=101}} or {} end,focusedWindow=noop},
  application={frontmostApplication=noop},drawing={windowLevels={screenSaver=1},windowBehaviors={canJoinAllSpaces=1,fullScreenAuxiliary=2}},
  alert={show=function(s) table.insert(alerts,s) end},
  pasteboard={writeAllData=function(t) pasted=t["public.png"]; return true end},
  canvas={new=function() return setmetatable({show=noop},{__index=w}) end},
  task={new=function(path,cb,a3,a4)
    local args = type(a3)=="table" and a3 or a4
    if path=="/usr/bin/sips" then sipsArgs={cb=cb,args=args}
    else assert(path=="/usr/sbin/screencapture"); table.insert(commands,cb) end
    return {start=function() return true end,isRunning=function() return true end,terminate=noop}
  end},
}
os.remove=noop
package.loaded.panel={lang=function() return "tr" end,themeJS=function() return "" end}
local SHOTS = os.tmpname(); os.remove(SHOTS); SHOTS = SHOTS .. "-Shots"
package.loaded.media,package.loaded.config={ensureDir=function(d) os.execute("mkdir -p '"..d.."'") return true end},{screenshotDir=SHOTS}
local plain = hs.task.new
hs.task.new = dofile("tests/shim.lua")(plain)
local shot,keys = require("shot"),require("keys")
local binding={id="clipstia",default="cmd+.",tap=true,fn=shot.trigger}
keys.define(binding)
local function press(repeatKey, keycode)
  return keys.tap.cb({getKeyCode=function() return keycode or 47 end,
    getFlags=function() return {cmd=true} end,getProperty=function() return repeatKey and 1 or 0 end})
end
assert(press(false))
binding.hk.cb()
assert(scanned==0 and snaps==0 and #commands==0)
run(0)
assert(#commands==1 and shot.isCapturing() and not shot.visible and escape==0)
Shot = shot
assert(not require("update").canReload())
now=now+1
assert(press(true))
shot.trigger() -- repeat during the outstanding TIFF write
assert(#commands==1 and escape==0)
commands[1](0)
assert(escape==1 and shown==0 and shot.isCapturing())
run(0.15)
assert(shot.visible and shown==1 and not shot.isCapturing())
shot.close(false)
run(0) -- stale image-load callback
menu=false
-- Under load an event tap may be disabled. The normal macOS hotkey both
-- recovers it and dispatches this very press, without waiting for the watchdog.
keys.tap:stop()
binding.hk.cb()
assert(keys.tap:isEnabled())
run(0)
assert(#commands==2 and shot.isCapturing())
run(8) -- timeout then late exit
commands[2](0)
assert(not shot.visible and not shot.isCapturing() and #alerts==1)
now=now+10
local old = binding.hk
assert(press(false))
keys.set("clipstia","cmd+f")
old.cb()
assert(not press(false) and press(false,3))
run(0)
assert(#commands==3)
commands[3](0)
assert(shot.visible and shown==2 and escape==1)
-- Plain export: sips writes the PNG straight to the screenshot folder, no page round trip.
ucb({body={action="hideNow"}})
ucb({body={action="needCrop",x=10,y=20,w=30,h=40,plain=true,copy=true}})
assert(sipsArgs and shot.isExporting())
local out = sipsArgs.args[#sipsArgs.args]
assert(out:find(SHOTS .. "/Ekran Resmi ", 1, true) == 1 and out:match("%.png$") and sipsArgs.args[#sipsArgs.args-1]=="--out")
assert(table.concat(sipsArgs.args," "):find("-c 80 60 --cropOffset 40 20", 1, true))
local f = assert(io.open(out,"wb")); f:write("PNGDATA"); f:close()
sipsArgs.cb(0)
assert(not shot.isExporting() and pasted=="PNGDATA" and alerts[#alerts]:match("panoda"))
io.open(out):close()
-- the folder cannot be written: ⌘S still hands the picture over on the clipboard, plain and with drawings
local function reopen() now=now+10; shot.start({captured=true,snap={},screen=screen}); assert(shot.visible) end
local function crop(body) sipsArgs=nil; ucb({body={action="hideNow"}}); body.action="needCrop"; body.x,body.y,body.w,body.h=0,0,30,40; ucb({body=body}) end
local attributes=hs.fs.attributes
shot.close(false); reopen(); pasted=nil
crop({plain=true,copy=false})
hs.fs.attributes=function() return nil end; sipsArgs.cb(1)
local tmp=sipsArgs.args[#sipsArgs.args]
os.execute("mkdir -p '"..tmp:match("^(.*)/").."'")
local g=assert(io.open(tmp,"wb")); g:write("AGAIN"); g:close(); sipsArgs.cb(0)
hs.fs.attributes=attributes
assert(pasted=="AGAIN" and alerts[#alerts]:match("Panoda"), "plain save falls back to the clipboard")
reopen(); pasted=nil
hs.base64={decode=function(s) return s end,encode=function(s) return s end}
ucb({body={action="hideNow"}})
local open=io.open
io.open=function(p,m) if m=="wb" then return nil end return open(p,m) end
ucb({body={action="export",copy=false,data="DRAWN"}})
io.open=open
assert(pasted=="DRAWN" and alerts[#alerts]:match("Panoda"), "an annotated picture is not lost")
-- the crop fails: the overlay comes back with everything drawn on it instead of being thrown away
reopen(); local before=shown; scripts={}
crop({plain=false,copy=true}); sipsArgs.cb(1)
assert(shot.visible and not shot.isExporting() and shown==before+1 and table.concat(scripts):find("Shot.resume",1,true), "drawings survive a failed crop")
shot.close(false)
for _,t in ipairs(timers) do if t.delay==0 then t:stop() end end
local stops=0
Rec={active=true,stop=function() stops=stops+1 end}
now=now+1
assert(press(false,3))
binding.hk.cb()
run(0)
assert(stops==1 and #commands==3)
keys.set("clipstia",false)
assert(not binding.hk and not press(false,3))
os.execute("rm -rf '"..SHOTS.."'")
-- the page's web process has ended: the overlay goes away at once, and the next press starts on a new page
Rec=nil
if shot.visible then shot.close(false) end
now=now+10; shot.start({captured=true,snap={},screen=screen}); ucb({body={action="ready"}}); shot.close(false)
answer=nil; now=now+10; shot.start({captured=true,snap={},screen=screen})
assert(not shot.visible and deletes>=1 and alerts[#alerts]:match("açılamadı"), "a dead page must not cover the screen")
answer=1; reopen(); shot.close(false)
print("Clipstia plain export, deferred hotkey, native fallback, held key, rebind, async freeze, timeout and video stop OK")
os.execute("rm -rf " .. SANDBOX)
