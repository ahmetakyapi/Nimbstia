-- No real screenshots, timers, hotkeys or file operations.
assert(not hs, "run in standalone Lua")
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
local menu = true
hs = {
  json={encode=function() return "{}" end},fs={mkdir=noop,attributes=function() return {size=123} end},
  settings={get=function() end,set=noop},hotkey={new=hotkey},keycodes={map={[47]=".",["."]=47,f=3,[3]="f"}},
  timer={secondsSinceEpoch=function() return now end,doAfter=after,doEvery=after},
  eventtap={event={types={keyDown=1},properties={keyboardEventAutorepeat=8}},
    new=function(_,cb) return handle(cb) end,keyStroke=function(_,k) assert(k=="escape");escape=escape+1 end},
  screen={mainScreen=current},mouse={getCurrentScreen=current},
  webview={usercontent={new=function() return {setCallback=noop} end},new=function() return w end},
  window={list=function() scanned=scanned+1;return menu and {{kCGWindowLayer=101}} or {} end,focusedWindow=noop},
  application={frontmostApplication=noop},drawing={windowLevels={screenSaver=1},windowBehaviors={canJoinAllSpaces=1,fullScreenAuxiliary=2}},
  alert={show=function(s) table.insert(alerts,s) end},
  canvas={new=function() return setmetatable({show=noop},{__index=w}) end},
  task={new=function(path,cb)
    assert(path=="/usr/sbin/screencapture")
    table.insert(commands,cb)
    return {start=function() return true end,isRunning=function() return true end,terminate=noop}
  end},
}
os.remove=noop
package.loaded.panel={lang=function() return "tr" end}
package.loaded.media,package.loaded.config={},{}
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
shot.close(false)
run(0)
local stops=0
Rec={active=true,stop=function() stops=stops+1 end}
now=now+1
assert(press(false,3))
binding.hk.cb()
run(0)
assert(stops==1 and #commands==3)
keys.set("clipstia",false)
assert(not binding.hk and not press(false,3))
print("Clipstia deferred hotkey, native fallback, held key, rebind, async freeze, timeout and video stop OK")
