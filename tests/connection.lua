-- Independent macOS probe completion order, without opening any real connections.
assert(not hs, "run in standalone Lua")
local now, tasks, alerts, retry = 1000, {}, {}, nil
local function task(path) return assert(tasks[path], path) end
local function timed(_,path,cb) tasks[path]=cb end
local function after(delay,cb)
  retry={delay=delay,fire=cb}
  return retry
end
hs = {settings={get=function() end},execute=function() return '* (Connected) 1 VPN (com.fortinet.x) "Office" [VPN:com.fortinet.x]\n' end,host={},timer={secondsSinceEpoch=function() return now end},alert={show=function(s) table.insert(alerts,s) end}}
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
probe("Connected","utun5",1)
assert(status._health()=="warn" and not alerts[1]:find("VPN"))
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
local function items(...) local t = {} for _, s in ipairs({...}) do t[#t+1] = {title=s, el=s} end return t end
local function picked(p, s, ...) local o, why = Vpn.fortiPick(items(...), p, s); return o and o.el or why end
assert(picked(nil,"VPN","Open FortiClient","Connect to Nar","Quit")=="Connect to Nar")      -- another service name, one profile
assert(picked(nil,"nar",'Connect to "Nar"',"Connect to Home")=='Connect to "Nar"')
assert(picked(nil,"VPN","Connect to Nar","Connect to Home")=="several")                      -- never a guess
assert(picked("Lab",nil,"Connect to Nar")=="missing")
assert(picked(nil,"Nar","Disconnect Nar")=="connected")
assert(picked(nil,nil,"Quit")=="none")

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
  return { attributeValue=function(_,k) return k=="AXTitle" and title or k=="AXChildren" and kids or nil end,
    performAction=function(self,a) if a=="AXPress" and onPress then onPress() end return false end } -- false: "cannot complete"
end
local menu = el(nil,{el("Open FortiClient"),el("Connect to Nar",nil,function() pressed=pressed+1 end)})
local extras = el(nil,{el(nil,{menu})})
hs.accessibilityState = function() return trusted end
hs.application = { runningApplications=function() return {{bundleID=function() return "com.fortinet.FortiTray" end,name=function() return "FortiTray" end,pid=function() return 1 end}} end,
  launchOrFocusByBundleID=function(b) opened=b end, pathForBundleID=function() end }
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
-- FortiTray goes away half way: the button comes back and FortiClient opens
hs.axuielement.applicationElementForPID = function() error("gone") end
connect(); pump(2)
assert(not state.vpnBusy and opened=="com.fortinet.FortiClient")
trusted = false; connect(); pump(1)
assert(not state.vpnBusy and alerts[1]:find("Erişilebilirlik"))
print("FortiClient: profile choice, late answers, slow login, disconnect and fallbacks OK")
