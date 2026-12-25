-- Independent macOS probe completion order, without opening any real connections.
assert(not hs, "run in standalone Lua")
local now, tasks, alerts, retry = 1000, {}, {}, nil
local function task(path) return assert(tasks[path], path) end
local function timed(_,path,cb) tasks[path]=cb end
local function after(delay,cb)
  retry={delay=delay,fire=cb}
  return retry
end
hs = {settings={get=function() end},execute=function() return '* (Connected) 1 VPN (com.fortinet.x) "Office" [VPN:com.fortinet.x]\n', true end,host={},timer={secondsSinceEpoch=function() return now end},alert={show=function(s) table.insert(alerts,s) end}}
os.time = function() return now end
package.loaded.keep = {timedTask=timed,after=after,cancel=function(t) if t then t.cancelled=true end end}
for _,name in ipairs({"diskcare","claude","panel","saver","update"}) do package.loaded[name]={} end
package.loaded.config = {language="en",devCheck={host="internal.invalid",vpn={client="forticlient",service="Office"}}}
local status = require("status")
local state = status.state
local function probe(service,iface,tcp,late)
  tasks = {}
  status.check(false)
  local nc = task("/usr/sbin/scutil")
  local function finishService() nc(service and 0 or -1,service or "") end
  if not late then finishService() end
  task("/sbin/route")(iface and 0 or -1,iface and "interface: "..iface or "")
  task("/usr/bin/nc")(tcp)
  if late then finishService() end
end
probe("Connected","utun2",0)
assert(status._health()=="ok" and #alerts==0)
assert(status._menuTooltip(false,false)=="Nimbstia · VPN Connected\nMicrophone On")
local since = state.vpnSince
now = now+20
-- A slow Connected result must beat the earlier missing route. A split route
-- remains visible as its own warning, without pretending the tunnel dropped.
probe("Connected",nil,0,true)
assert(state.vpn and state.linkNote==nil and status._health()=="ok" and #alerts==0)
-- No route answer and no TCP answer: that one is worth a warning.
probe("Connected",nil,1,true)
assert(state.vpn and state.linkNote=="Rota Belirsiz" and #alerts==0)
assert(status._menuTooltip(true,false)=="Nimbstia · Route Unknown\nMicrophone Muted")
probe("Connected","en0",0,true)
assert(state.vpn and state.linkNote=="Rota Farklı" and state.vpnSince==since and #alerts==0)
probe(nil,nil,1)
assert(state.vpn and state.unverified and #alerts==0)
probe("Connecting","en0",1)
probe("Reasserting",nil,1)
probe("Disconnected","utun1",0)
assert(state.vpn and #alerts==0)
probe("Connected","utun2",0)
assert(status._health()=="ok" and #alerts==0 and retry.cancelled)

-- Even a real service drop can be temporary at wake. A fast manual probe
-- cannot satisfy the three second verification period.
probe("Disconnected","en0",1)
assert(retry.delay==3 and state.unverified and state.vpn)
local first = retry
now=now+1
probe("Disconnected","en0",1)
assert(#alerts==0 and state.vpn)
probe("Connected","utun5",0,true)
assert(first.cancelled and state.vpn and state.vpnSince==since and #alerts==0)
-- One slow answer is not an unreachable server: it is asked again before anything is said.
probe("Connected","utun5",1)
assert(#alerts==0 and state.dev and state.unverified and retry.delay==3)
probe("Connected","utun5",0)
assert(#alerts==0 and status._health()=="ok" and not state.linkNote)
probe("Connected","utun5",1)
now=now+3
probe("Connected","utun5",1)
assert(status._health()=="warn" and #alerts==1 and not alerts[1]:find("VPN"))
probe("Connected","utun5",0)
assert(#alerts==2 and status._health()=="ok")
alerts={}
probe("Disconnected","en0",1)
now=now+3
retry.fire()
task("/sbin/route")(0,"interface: en0")
task("/usr/bin/nc")(1)
assert(#alerts==0 and state.vpn)
task("/usr/sbin/scutil")(0,"Disconnected")
assert(not state.vpn and not state.vpnSince and status._health()=="down")
assert(#alerts==1 and alerts[1]:find("koptu"))
probe("Disconnected","en0",1)
assert(#alerts==1)
probe("Connected","utun7",0)
assert(state.vpnSince==now and #alerts==2 and alerts[2]=="VPN bağlandı")

-- A stale completion cannot overwrite a newer probe after a long pause.
status.check(false)
local staleRoute, staleStatus = task("/sbin/route"),task("/usr/sbin/scutil")
now=now+20
probe("Connected","utun7",0,true)
staleStatus(0,"Disconnected")
staleRoute(0,"interface: en0")
assert(#alerts==2 and state.vpn and state.iface=="utun7" and not state.linkNote)
print("VPN service race, route timeout, split tunnel, wake, confirmed drop and recovery OK")

-- ---- Connect with FortiClient: which profile, a press that reports a timeout, slow logins, no dead ends
local Vpn = require("vpn")
local saved = {}
hs.settings.get = function(k) return saved[k] end
hs.settings.set = function(k,v) saved[k]=v end
local two = {"Nar","Home"}
assert(Vpn.fortiName({"Nar"},{},"VPN")=="Nar")                              -- one connection needs no match
assert(Vpn.fortiName(two,{},"VPN")==nil)                                    -- never a guess
assert(Vpn.fortiName(two,{title="Nar VPN"},"Home")=="Nar")                  -- the card says which
assert(Vpn.fortiName(two,{title="Nar Home"})==nil)
assert(Vpn.fortiName(two,{vpn={service="home"}})=="Home" and Vpn.fortiName(two,{vpn={profile="Lab"}},"Nar")==nil)
Vpn.choose("Home")
assert(Vpn.fortiName(two,{title="Nar VPN",vpn={profile="Nar"}})=="Home")    -- picked in the hub
saved = {}
local offer = Vpn.fortiMenu({{title='Connect to "Nar"',el=1},{title="Connect to Home",el=2},{title="Quit"}})
assert(table.concat(offer.names,",")=="Nar,Home" and offer.el.Home==2 and not offer.active)
assert(Vpn.fortiMenu({{title="Disconnect from Nar"}}).active=="Nar")
-- FortiClient's own window: a list, a login form, a missing password, another connection selected
local function press(profile, ...)
  local nodes = {}
  for _, t in ipairs({...}) do
    nodes[#nodes+1] = t=="*" and {role="AXTextField",secure=true,empty=true} or t=="**" and {role="AXTextField",secure=true}
      or {role=(t=="Connect" or t=="Disconnect") and "AXButton" or "AXStaticText",text=t,el=#nodes+1}
  end
  local b, why = Vpn.fortiButton(nodes, profile, two); return b and b.el or why
end
assert(press("Nar","VPN","Home","Connect","Nar","Connect")==5 and press("Home","VPN","Home","Connect","Nar","Connect")==3)
assert(press(nil,"Home","Connect","Nar","Connect")=="choose" and press("Nar","Home","**","Connect")=="choose")
assert(press("Nar","Nar","**","Connect")==3 and press("Nar","Nar","*","Connect")=="password" and press("Nar","Nar","Disconnect")=="none")

local queue = {}
local function pump(seconds) -- run timers due in the next seconds, answering every probe with what macOS "says"
  for _ = 1, seconds * 2 do
    now = now + 0.5
    local due = queue; queue = {}
    for _, t in ipairs(due) do
      if not t.cancelled then t.left = t.left - 0.5; if t.left <= 0 then t.fire() else queue[#queue+1] = t end end
    end
  end
end
local says, pressed, trusted, opened
package.loaded.keep.after = function(d,cb) local t={left=d,fire=cb}; queue[#queue+1]=t; return t end
package.loaded.keep.timedTask = function(_,path,cb)
  if path=="/usr/sbin/scutil" then cb(0,says) elseif path=="/sbin/route" then cb(0,says=="Connected" and "interface: utun4" or "interface: en0")
  else cb(says=="Connected" and 0 or 1) end
end
local function el(title, kids, onPress)
  return { attributeValue=function(_,k) return k=="AXTitle" and title or k=="AXChildren" and kids or nil end, setAttributeValue=function() end,
    performAction=function(self,a) if a=="AXPress" and onPress then onPress() end return false end } -- false: "cannot complete"
end
local menu = el(nil,{el("Open FortiClient"),el("Connect to Nar",nil,function() pressed=pressed+1 end)})
local extras = el(nil,{el(nil,{menu})})
hs.accessibilityState = function() return trusted end
hs.application = { runningApplications=function() return {{bundleID=function() return "com.fortinet.FortiTray" end,name=function() return "FortiTray" end,pid=function() return 1 end}} end,
  launchOrFocusByBundleID=function(b) opened=b end, get=function() end, pathForBundleID=function() end }
hs.axuielement = { applicationElementForPID=function() return {attributeValue=function() return extras end} end }
local function connect(want)
  pressed, opened, alerts = 0, nil, {}
  status.vpn(want ~= false)
end
says, trusted, state.vpn, state.vpnBusy = "Disconnected", true, false, nil
connect()
pump(2)
assert(pressed==1 and state.vpnBusy and not opened, "the press counts although it reported a timeout")
says = "Connecting"; pump(60)
assert(state.vpnBusy, "a login that takes a minute is not a failure")
says = "Connected"; pump(8)
assert(not state.vpnBusy and state.vpn and status._health()=="ok" and alerts[1]=="VPN bağlandı")
says = "Disconnected"; connect(false); pump(8)
assert(not state.vpnBusy and state.vpn==false and status._health()=="down")
-- Two connections: asks once, remembers, presses that one; then FortiClient only opens its window and waits there
local homePressed, windowPressed, rows, choice = 0, 0, nil, nil
menu = el(nil,{el("Connect to Nar",nil,function() pressed=pressed+1 end),el("Connect to Home",nil,function() homePressed=homePressed+1 end)})
extras = el(nil,{el(nil,{menu})})
local chooser = setmetatable({},{__index=function() return function(self) return self end end})
chooser.choices = function(self,r) rows=r; return self end
hs.chooser = {new=function(cb) choice=cb; return chooser end}
local function ax(role, text, kids, onPress)
  return { attributeValue=function(_,k) return ({AXRole=role,AXTitle=text,AXValue=text,AXChildren=kids})[k] end,
    performAction=function() onPress() end, setAttributeValue=function() end }
end
local window = ax("AXWindow",nil,{ax("AXStaticText","Nar"),ax("AXButton","Connect",nil,function() error("wrong one") end),
  ax("AXStaticText","Home"),ax("AXButton","Connect",nil,function() windowPressed=windowPressed+1; says="Connecting" end)})
hs.application.get = function() return {pid=function() return 2 end} end
hs.axuielement.applicationElementForPID = function(pid)
  return {setAttributeValue=function() end, attributeValue=function(_,k) if k=="AXWindows" then return {window} end return extras end}
end
connect(); pump(2)
assert(#rows==2 and pressed+homePressed==0 and not state.vpnBusy, "two connections: ask, do not guess")
choice(rows[2]); pump(2)
assert(homePressed==1 and pressed==0 and state.vpnBusy and windowPressed==0)
pump(4)
assert(windowPressed==1 and state.vpnBusy, "Connect is pressed in FortiClient's window too")
says = "Connected"; pump(8)
assert(state.vpn and not state.vpnBusy)
says = "Disconnected"; connect(false); pump(8)
rows = nil; connect(); pump(1)
assert(homePressed==2 and not rows, "remembered")
says = "Connected"; pump(8); says = "Disconnected"; connect(false); pump(8)
-- The window's Connect leads nowhere (a wrong saved password): two tries, not one every few seconds
windowPressed = 0
window = ax("AXWindow",nil,{ax("AXStaticText","Home"),ax("AXButton","Connect",nil,function() windowPressed=windowPressed+1 end)})
connect(); pump(50)
assert(windowPressed==2 and not state.vpnBusy, "pressed "..windowPressed)
-- FortiTray goes away half way: FortiClient opens, and the button comes back in the end
hs.axuielement.applicationElementForPID = function() error("gone") end
connect(); pump(2)
assert(state.vpnBusy and opened=="com.fortinet.FortiClient", "tries FortiClient's window")
pump(50)
assert(not state.vpnBusy and alerts[#alerts]=="VPN bağlanamadı")
trusted = false; connect(); pump(1)
assert(not state.vpnBusy and alerts[1]:find("Erişilebilirlik"))
print("FortiClient: two connections, its own window, late answers, slow login, disconnect and fallbacks OK")

-- the list of VPN services holds the run loop, so the command itself gives up after two seconds
do
  local src = io.open("status.lua"):read("a"):match("hs%.execute%(%[%[(.-)%]%]%)"):gsub("/usr/sbin/scutil %-%-nc list", "%%s")
  local function run(cmd)
    local p = io.popen(src:format(cmd)); local out = p:read("a"); return out, p:close()
  end
  local out, ok = run("echo hi"); assert(out == "hi\n" and ok)
  assert(select(2, run("false")) == nil)
  local t0 = io.popen("date +%s"):read("n")
  assert(select(2, run("sleep 9")) == nil and io.popen("date +%s"):read("n") - t0 <= 4)
end
print("VPN list ends by itself OK")
