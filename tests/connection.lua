-- Independent macOS probe completion order, without opening any real connections.
assert(not hs, "run in standalone Lua")
local now, tasks, alerts, retry = 1000, {}, {}, nil
local function task(path) return assert(tasks[path], path) end
local function timed(_,path,cb) tasks[path]=cb end
local function after(delay,cb)
  retry={delay=delay,fire=cb}
  return retry
end
hs = {settings={get=function() end},host={},timer={secondsSinceEpoch=function() return now end},alert={show=function(s) table.insert(alerts,s) end}}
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
