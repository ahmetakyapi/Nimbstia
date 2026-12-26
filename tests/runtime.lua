-- Run from the checkout with Lua 5.4. Do not load in a live Hammerspoon console.
assert(not hs, "run in a standalone Lua process")
local alerts, timer, task, now = {}, nil, nil, 10
hs = {
  timer = {
    doAfter = function(_, cb)
      timer = { fire = cb, stop = function(self) self.stopped = true end }
      return timer
    end,
    secondsSinceEpoch = function() now = now + 0.025; return now end,
  },
  task = { new = function(path, cb, stream, args)
    if path == "absent" then return nil end
    task = { path = path, done = cb, stream = stream, args = args, start = function() return true end,
      isRunning = function() return true end, terminate = function(self) self.killed = true end }
    return task
  end },
  fs = { attributes = function() return nil end },
  settings = { get = function() end },
  host = {}, json = {},
  alert = { show = function(s) table.insert(alerts, s) end },
}
hs.task.new = dofile("tests/shim.lua")(hs.task.new)
local Keep = require("keep")
local calls = {}
local function collect(code, out, err) table.insert(calls, {code, out, err}) end
Keep.timedTask(1, "absent", collect, {})
assert(#calls == 1 and calls[1][1] == -1 and not next(Keep.live))
Keep.timedTask(1, "demo", collect, {})
timer.fire()
assert(task.killed and calls[2][3] == "timeout")
task.done(0, "late", "")
assert(#calls == 2 and not next(Keep.live))
Keep.timedTask(1, "demo", collect, {})
task.done(0, "hello world", "")
assert(timer.stopped and calls[3][2] == "hello world" and not next(Keep.live))

local cfg = require("config")
assert(cfg.language == "tr" and cfg.recordMaxMinutes == 30)
local update = require("update")
assert(update.canReload())
Rec = { active = true }
assert(not update.canReload())
Rec = { isEditorOpen = function() return true end }
assert(not update.canReload())
Rec, Shot = nil, { visible = true }
assert(not update.canReload())
Shot = { isExporting = function() return true end }
assert(not update.canReload())
Shot = nil
local function gitResult(cmd, out)
  assert(task.path == "/usr/bin/env" and task.stream[6] == cmd, cmd)
  task.done(0, out, "")
end
hs.fs.attributes = function(path) if path:match("/%.git$") then return "directory" end end
update.check(true)
gitResult("rev-parse", "main\n")
gitResult("fetch", "")
gitResult("rev-list", "2\n")
gitResult("log", "first\nsecond\n")
assert(update.data().behind == 2)
local lastTask = task
update.check(false)
assert(task == lastTask)
update.apply()
gitResult("rev-parse", "main")
gitResult("status", " M init.lua")
assert(not update.updating() and update.data().error:find("Yerel"))
timer.fire()
assert(not next(Keep.live))
-- A logo-only fast-forward must finish rebuilding the Dock launcher before reloading.
local reloaded = false
hs.reload = function() reloaded = true end
hs.settings.set = function(key,n) assert(key=="nimbstia.updated" and n==2) end
update.apply()
gitResult("rev-parse", "main")
gitResult("status", "")
gitResult("rev-parse", "abc123")
gitResult("pull", "")
gitResult("diff", "assets/logo.png\n")
assert(task.path == "/bin/bash" and task.args[1]:match("/scripts/build%-app%.sh$") and not reloaded)
task.done(0, "", "")
assert(reloaded and not next(Keep.live))
-- a version with a file that does not load is taken back, and the old one keeps running
reloaded = false
local dir = os.tmpname(); os.remove(dir); os.execute("mkdir " .. dir)
local bad = assert(io.open(dir .. "/x.lua", "w")); bad:write("local = 1"); bad:close()
local real = loadfile
loadfile = function(p) return real(p:match("/panel%.lua$") and dir .. "/x.lua" or p) end
hs.fs.attributes = function(path) if path:match("/%.git$") then return "directory" end return path:match("%.lua$") and "file" or nil end
package.loaded.update = nil
update = require("update")
update.apply()
gitResult("rev-parse", "main")
gitResult("status", "")
gitResult("rev-parse", "abc123")
gitResult("pull", "")
gitResult("diff", "panel.lua\n")
assert(task.stream[8] == "--keep" and task.stream[9] == "abc123" and not reloaded)
gitResult("reset", "")
assert(not reloaded and not update.updating() and update.data().error:find("Eski Sürümde"))
loadfile = real; os.execute("rm -r " .. dir)
timer.fire()
hs.reload, hs.settings.set = nil, nil
package.loaded.update = nil
print("Tasks, timeouts, reload, update guards and Dock icon rebuild OK")

local claude = require("claude")
local future = os.time() + 600
local ino, reads, percent = 1, 0, 0
hs.fs.attributes = function(path)
  if path:find("rate%-limits.json") then return {modification=42,ino=ino} end
end
hs.json.read = function()
  reads = reads + 1
  return { fetchedAt = 140, rate_limits = {five_hour = {used_percentage=percent, resets_at=future * 1000},
    seven_day = { used_percentage="35" }} }
end
local usage = claude.usage()
assert(usage.fetchedAt == 140 and usage.limits[1].percent == 0 and usage.limits[1].resetsAt == future)
assert(claude.usage().limits[2].weekly and reads == 1)
ino, percent = 2, 140
assert(claude.usage().limits[1].percent == 100 and reads == 2)
ino, percent = 3, "invalid"
assert(#claude.usage().limits == 1)
print("Claude rate-limit cache without legacy state OK")

local vpn = require("vpn")
for client, kind in pairs({none="none",system="nc",wireguard="nc",openvpn="nc",forticlient="forti",
    tailscale="cli",tunnelblick="script",cisco="app",globalprotect="app",nordvpn="app"}) do
  assert(vpn.kind({vpn={client=client}}) == kind)
end
package.loaded.diskcare, package.loaded.panel, package.loaded.saver = {}, {}, {}
cfg.devCheck = {host="test.invalid", vpn={client="none"}}
local status = require("status")
status.check(false)
assert(task.path == "/usr/bin/nc")
task.done(0, "", "")
assert(status._health() == "ok" and status.state.devMs >= 24)
status.check(false)
task.done(1, "", "")
assert(status.state.dev and status.state.unverified, "asked again before it counts as unreachable")
now = now + 4
timer.fire()
task.done(1, "", "")
assert(status._health() == "warn" and not status.state.dev)
cfg.devCheck.vpn.client = "tailscale"
local tunneled = dofile("status.lua")
tunneled.check(false)
assert(task.path == "/sbin/route")
task.done(0,"interface: utun3","")
task.done(0,"","")
assert(tunneled._health() == "ok")
tunneled.check(false)
task.done(0,"interface: en0","")
task.done(0,"","")
assert(tunneled.state.vpn and tunneled.state.linkNote=="Doğrulanıyor…")
now = now + 4
timer.fire()
assert(task.path=="/sbin/route")
task.done(0,"interface: en0","")
task.done(0,"","")
assert(tunneled._health() == "down")
print("VPN and direct host state OK")

-- Never tell the user the microphone is muted if the device rejected both controls.
local input, volume, writable = nil, 42, true
hs.audiodevice = { defaultInputDevice = function() return input end }
hs.alert.closeAll = function() end
status.toggleMic()
assert(alerts[#alerts]:find("kullanılamıyor"))
input = {
  inputMuted = function() return nil end, inputVolume = function() return volume end,
  setInputMuted = function() return false end,
  setInputVolume = function(_, n) if writable then volume = n end end,
}
status.toggleMic()
assert(volume == 0)
status.toggleMic()
assert(volume == 42)
writable = false
status.toggleMic()
assert(alerts[#alerts]:find("değiştirilemedi"))
print("Microphone missing, volume fallback and failure OK")

local sockets = "p101\ncnode\nn*:3000\nn[::1]:3000\np102\ncPython\nn*:8000\n"
status.fetchPorts()
local stale = task
status.fetchPorts()
task.done(0, sockets, "")
task.done(0, "p101\nn/tmp/first\np102\nn/tmp/second\n", "")
stale.done(1,"","")
assert(#status.state.ports == 2 and status.state.ports[1].folder == "first")
local function stop(pid)
  status._onPopMessage({}, {action="port",v="stop",port=3000,instance=pid})
  assert(task.path == "/usr/sbin/lsof")
end
stop(404)
assert(alerts[#alerts]:find("değişti"))
task.done(0, sockets, "")
task.done(0, "", "")
stop(101)
task.done(0, "p102\ncnode\nn*:3000\n", "")
assert(task.path == "/usr/sbin/lsof" and alerts[#alerts]:find("değişti"))
task.done(0, sockets, "")
task.done(0, "", "")
stop(101)
task.done(0, sockets, "")
assert(task.path == "/bin/kill" and task.args[2] == "101")
task.done(0, "", "")
timer.fire()
task.done(0, sockets, "")
assert(alerts[#alerts]:find("hâlâ"))
task.done(1,"","")
assert(#status.state.ports == 0 and not next(Keep.live))
print("Server reconciliation and stop verification OK")

-- The session list validates PIDs asynchronously and coalesces repeated hub updates.
hs.fs.dir = function() return string.gmatch("101.json 102.json", "%S+") end
hs.json.read = function(path)
  return {pid=tonumber(path:match("(%d+)%.json$")), name="demo", status="busy"}
end
local notified = 0
assert(#claude.sessions(function() notified = notified + 1 end) == 0)
local ps = task
assert(ps.path == "/bin/ps" and #claude.sessions() == 0 and task == ps)
ps.done(0, "  102\n", "")
assert(notified == 1 and #claude.sessions() == 1 and claude.sessions()[1].busy)

-- The callback records decisions only. No real filesystem methods are used by this test.
local media = require("media")
local settings, files, trashed = {}, {}, {}
hs.settings.get = function(k) return settings[k] end
hs.settings.set = function(k,v) settings[k] = v end
hs.fs.symlinkAttributes = function(path) return files[path] end
for i, name in ipairs({"old", "other", "pinned", "new", "replaced", "modified", "link"}) do
  local path = "/fake/" .. name
  files[path] = {mode="file", dev=20, ino=i, modification=name == "new" and 101 or 12, size=15}
  if name ~= "other" then media.remember(path) end
end
files["/fake/replaced"].ino = 100
files["/fake/modified"].size = 60
files["/fake/link"].mode = "link"
local function trash(path) table.insert(trashed, path); return true end
assert(media.prune("/fake", {pinned=true}, 100, trash) == 1)
assert(#trashed == 1 and trashed[1] == "/fake/old")
assert(media.prune("/fake", {pinned=true}, 100, trash) == 0)
print("Session PID checks and capture retention OK")

-- One deferred webview, a cancelled first launch, then a normal reopen.
local Panel = dofile("panel.lua")
local views, shows, loads = 0, 0, 0
local bridge, window = {}, {}
function bridge:setCallback(cb) self.receive = cb end
for _, name in ipairs({"windowStyle","allowTextEntry","transparent","shadow","closeOnEscape",
    "deleteOnClose","level","windowCallback","frame","evaluateJavaScript","show","bringToFront","hide"}) do
  window[name] = function(self) return self end
end
function window:hswindow() end
function window:html(_, url) assert(url == "file:///fake/"); loads = loads + 1 end
hs.drawing = {windowLevels={modalPanel=1}}
hs.webview = {usercontent = {new=function() return bridge end},new=function() views=views+1; return window end}
hs.window = {focusedWindow=function() end}
hs.application = {frontmostApplication=function() end}
Panel.inline = function(page) return page end
local panel = Panel.new({name="test", lazy=true, html="layouts.html", baseURL="file:///fake/", position=function() return {} end,
  onShow=function() shows=shows+1 end})
assert(views == 0)
panel:show()
panel:hide(false)
bridge.receive({body={action="ready"}})
assert(shows == 0)
panel:show()
assert(views == 1 and loads == 1 and shows == 1 and panel.visible)
print("Lazy panel lifecycle OK")

-- System appearance only controls native notifications in automatic mode.
do
  package.loaded.panel = Panel
  local style, changed = "Light"
  hs.host.interfaceStyle = function() return style end
  hs.distributednotifications = {new=function(cb, name)
    assert(name == "AppleInterfaceThemeChangedNotification")
    changed = cb
    return {start=function(self) return self end}
  end}
  local ui = dofile("ui.lua")
  ui.start()
  assert(hs.alert.defaultStyle.fillColor.hex == "#FFFFFF")
  style = "Dark"
  changed()
  assert(hs.alert.defaultStyle.fillColor.hex == "#18181B")
  Panel.onThemeChange = ui.refresh
  Panel.setTheme("light")
  changed()
  assert(hs.alert.defaultStyle.textColor.hex == "#0F172A")
  Panel.setTheme("auto")
  print("Native notifications follow system appearance and manual override OK")
end

-- OCR completion must not split a Turkish character when clipping the notification.
-- The pasteboard gets the entire result, including all lines.
do
  local message, copied, iconLoads = nil, nil, 0
  local result = string.rep("a",59) .. "şimdi güzel\nİkinci Satır"
  local oldRemove = os.remove
  os.remove = function() return true end
  hs.fs.attributes = function() return {mode="file"} end
  hs.pasteboard = {setContents=function(text) copied=text; return true end}
  hs.eventtap = {event={types={}},new=function() return {} end}
  hs.image = {imageFromPath=function(path)
    assert(path:match("assets/ui/lexstia%.png$"))
    iconLoads=iconLoads+1
    return {setSize=function(_,size) return size end}
  end}
  local pending, progress, closed, count = nil, nil, nil, 0
  hs.alert = {
    showWithImage=function(text,icon)
      assert(icon.w==36)
      message, count = text, count+1
      return "progress"
    end,
    closeSpecific=function(id) closed=id end,
  }
  package.loaded.ui, package.loaded.pb = {}, {}
  package.loaded.keep = {
    task=function(path,cb)
      assert(path=="/usr/sbin/screencapture")
      cb(0)
      return true
    end,
    timedTask=function(timeout,path,cb)
      assert(timeout==30 and path=="/usr/bin/osascript")
      pending = cb
    end,
    after=function(_,cb) progress=cb; return cb end,
    cancel=function(cb) assert(cb==progress); progress=nil end,
  }
  local tools = dofile("tools.lua")
  cfg.language="tr"
  tools.ocr()
  pending(0,result)
  assert(count==1 and not progress and copied==result and utf8.len(message) and message:match("ş…$"))
  cfg.language="en"
  tools.ocr()
  progress()
  assert(message:find("Reading Text"))
  pending(0,"One line")
  assert(iconLoads==1 and closed=="progress" and message:find("Copied 1 Line\n") and copied=="One line")
  tools.ocr()
  pending(-1,"")
  assert(message:find("Could Not Read") and copied=="One line")
  tools.ocr()
  pending(0,"")
  assert(message:find("No Text Found") and copied=="One line")
  hs.pasteboard.setContents=function() return false end
  tools.ocr()
  pending(0,"another")
  assert(message:find("Could Not Copy"))
  -- an app that answers the copy too late: the clipboard comes back, unless something of ours was written meanwhile
  local waits, restored = {}, 0
  hs.pasteboard = {changeCount=function() return 1 end,getContents=function() return "mine" end,setContents=function() end}
  hs.eventtap.keyStroke = function() end
  local cmd = false
  hs.eventtap.checkKeyboardModifiers = function() return {cmd=cmd} end
  local pb = package.loaded.pb
  pb.save, pb.restore = function() return {data={}} end, function() restored = restored + 1 end
  pb.waitChange = function(_, _, cb) waits[#waits+1] = cb end
  tools._withSelection(function(sel, clip) assert(sel == nil and clip == "mine") end)
  waits[1](false); waits[2](true)
  assert(restored == 1)
  tools._withSelection(function() end)
  waits[3](false); tools._insertText("snippet"); waits[4](true)
  tools._withSelection(function() end)
  waits[5](false); cmd = true; waits[6](true)
  assert(restored == 1, "the user's own copy stays")
  assert(restored == 1, "a snippet pasted meanwhile is left alone")
  -- a snippet pasted into an app that hangs: the old clipboard waits until the app has read it
  local hung, later, after = true, nil, Keep and Keep.after or require("keep").after
  require("keep").after = function(_, fn) later = fn end
  hs.application.frontmostApplication = function() return { isUnresponsive = function() return hung end } end
  tools._insertText("snippet"); later()
  assert(restored == 1, "still hanging")
  hung = false; later()
  assert(restored == 2, "given back once it answers")
  -- a second snippet while the first still waits: the user's own contents come back, not the first snippet
  local saves, back, waiting = 0, nil, {}
  pb.save = function() saves = saves + 1; return "original " .. saves end
  pb.restore = function(s) back = s end
  require("keep").after = function(_, fn) waiting[#waiting + 1] = fn end
  hung = true
  tools._insertText("one"); waiting[1](); tools._insertText("two")
  hung = false; waiting[3]()
  assert(saves == 1 and back == "original 1")
  require("keep").after = after
  os.remove = oldRemove
  print("Lexstia notices, UTF-8 preview, clipboard failure and icon reuse OK")
end
