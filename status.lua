-- One menu bar item for the day: VPN + DEV reachability, keep-awake, microphone mute,
-- and the list of every shortcut.
local Keep = require("keep")
local M = {}

local HOME = os.getenv("HOME")
local Config = require("config")
local Vpn = require("vpn")
local T = require("native").t
local DEV = Config.devCheck
local hostOnly = Vpn.kind(DEV) == "none"
local samples = {} -- current run only: up to 24 real consecutive TCP timings
local DEV_HOST, DEV_PORT = DEV and DEV.host, DEV and tostring(DEV.port or 22)
local DEV_NAME = DEV and (DEV.name or "DEV") or nil
local CHECK_EVERY = 30
local Claude = require("claude")
local DiskCare = require("diskcare")

local state = { vpn = nil, dev = nil, devMs = nil, iface = nil, checkedAt = 0 }
local bar

-- ---------------------------------------------------------------- title

local GREEN, RED, AMBER, GREY = { hex = "#30d158" }, { hex = "#ff453a" }, { hex = "#ff9f0a" }, { white = .55 }
local FONT = ".AppleSystemUIFont"

local function micMuted(device)
  local d = device or hs.audiodevice.defaultInputDevice()
  if not d then return nil end
  local muted, volume = d:inputMuted(), d:inputVolume()
  if muted == nil and volume == nil then return nil end
  return muted == true or volume == 0
end

-- The menu bar uses only the ribbon's alpha channel. macOS supplies the foreground
-- colour, independent of the panel theme. Keep the built-in fallback for partial updates.
local function glyph()
  local assets = HOME .. "/.hammerspoon/assets/"
  -- Keep the vector at its intrinsic 16 pt. AppKit resolves its alpha at the display scale.
  local ok, icon = pcall(hs.image.imageFromPath, assets .. "ui/menubar.svg")
  if ok and icon then return icon end
  local mark = hs.image.imageFromPath(assets .. "logo-mark.png")
  if mark then return mark:setSize({ w = 16, h = 16 }):template(true) end
  local c = hs.canvas.new({ x = 0, y = 0, w = 36, h = 36 })
  c[1] = { type = "segments", action = "fill", closed = true, fillColor = { white = 0 },
    coordinates = { {x=6,y=32}, {x=6,y=8}, {x=12,y=4}, {x=24,y=20}, {x=24,y=8},
                    {x=30,y=4}, {x=30,y=28}, {x=24,y=32}, {x=12,y=16}, {x=12,y=28} } }
  local img = c:imageFromCanvas()
  c:delete()
  return img:setSize({ w = 18, h = 18 }):template(true)
end

local function text(str, attrs)
  attrs = attrs or {}
  attrs.font = attrs.font or { name = FONT, size = 12.5 }
  return hs.styledtext.new(str, attrs)
end

-- Health of the configured host: "ok", "warn" (VPN up, host down), "down" (no VPN) or nil (not checked yet).
local function health()
  if state.linkNote then return "warn" end
  if state.dev == nil then return nil end
  if state.vpn == nil then return nil end
  if hostOnly then return state.dev and "ok" or "warn" end
  if state.vpn and state.dev then return "ok" end
  return state.vpn and "warn" or "down"
end

local AWAKE_KEY, AWAKE_SINCE_KEY = "nimbstia.awake", "nimbstia.awakeSince"
local Saver = require("saver")
local AWAKE_END_KEY = "nimbstia.awakeUntil"
local AWAKE_REMIND_KEY = "nimbstia.awakeRemindedAt"
local wasLow -- the battery was at the limit at the last look
local awakeWarned = {} -- "battery" / "time": warned during this awake session
local function awakeFloor()
  local f = tonumber(Config.awakeBatteryFloor) or 20
  return math.max(5, math.min(50, math.floor(f)))
end
local function awakeOn() return hs.caffeinate.get("displayIdle") == true end
local function awakeDeadline(since)
  local endAt = tonumber(hs.settings.get(AWAKE_END_KEY))
  local limit = tonumber(Config.awakeMaxHours) or 0
  if limit > 0 and since then endAt = math.min(endAt or math.huge, since + limit * 3600) end
  return endAt
end
local EN = Config.language == "en"
local LINK_EN = {
  ["Doğrulanıyor…"] = "Verifying…", ["Durum Belirsiz"] = "Unverified",
  ["Rota Farklı"] = "Other Route", ["Rota Belirsiz"] = "Route Unknown",
}

-- Use already collected state. A fixed end time stays accurate without a menu bar timer.
local function menuTooltip(muted, awake)
  local title = "Nimbstia"
  local h = DEV and health()
  if state.linkNote then
    title = title .. " · " .. (EN and LINK_EN[state.linkNote] or state.linkNote)
  elseif h == "down" then
    title = title .. (EN and " · VPN Off" or " · VPN Kapalı")
  elseif h == "warn" then
    title = title .. " · " .. DEV_NAME .. (EN and " Not Responding" or " Yanıt Vermiyor")
  elseif h == "ok" then
    title = title .. " · " .. (hostOnly and DEV_NAME or "VPN") .. (EN and " Connected" or " Bağlı")
  end
  local mic = muted == nil and (EN and "Microphone Unavailable" or "Mikrofon Kullanılamıyor")
    or muted and (EN and "Microphone Muted" or "Mikrofon Sessiz")
    or (EN and "Microphone On" or "Mikrofon Açık")
  if not awake then return title .. "\n" .. mic end
  local untilAt = awakeDeadline(tonumber(hs.settings.get(AWAKE_SINCE_KEY)))
  local label = EN and "Keep Awake" or "Uyanık Tut"
  if untilAt then
    local time = os.date("%H:%M", math.floor(untilAt))
    label = EN and ("Awake Until " .. time) or ("Uyanık · Bitiş " .. time)
  end
  return title .. "\n" .. mic .. "  ·  " .. label
end

local function render()
  if not bar then return end
  local out = text("")
  local muted, awake = micMuted(), awakeOn()
  if DEV then
    local h = health()
    -- Only a coloured dot next to the N (green · amber · red); the words live in the tooltip and the hub.
    out = out .. text("●", { font = { name = FONT, size = 8 }, baselineOffset = 1.5,
      color = h == "ok" and GREEN or h == "warn" and AMBER or h == "down" and RED or GREY })
  end
  if muted then out = out .. text(EN and "  ● Mic Muted" or "  ● Mikrofon Sessiz", { color = RED }) end
  if awake then out = out .. text("  ☕︎", { font = { name = FONT, size = 12 } }) end
  bar:setTitle(#out:getString() > 0 and out or nil)
  bar:setTooltip(menuTooltip(muted, awake))
  if M.pushPopover then M.pushPopover() end
end

-- ---------------------------------------------------------------- VPN / DEV checks (async)

local checking, checkStarted, checkSeq = false, 0, 0
local verifyTimer, missingSince, devMissing
local function invalidateCheck()
  checkSeq = checkSeq + 1
  checking, missingSince, devMissing = false, nil, nil
  Keep.cancel(verifyTimer)
  verifyTimer = nil
end
-- The VPN service as macOS knows it (FortiClient and most VPN apps register a NetworkExtension
-- service). config devCheck.vpnService names it explicitly; otherwise use only a single unambiguous match.
local ncRetryAt = 0 -- a list that failed is not asked for again at every check: the call holds the run loop
-- `scutil --nc list`, ended after two seconds: the call holds the run loop. nil when it failed.
local function ncList()
  local out, ok = hs.execute([[/usr/sbin/scutil --nc list & p=$!
(sleep 2; kill $p) >/dev/null 2>&1 & k=$!
wait $p; r=$?; kill $k 2>/dev/null; exit $r]])
  return ok == true and out or nil
end
local vpnName, vpnGuess -- vpnGuess: the name only serves to read the state, it does not say which connection is meant
local function vpnService()
  if Vpn.kind(DEV) ~= "nc" and Vpn.kind(DEV) ~= "forti" then return nil end
  if vpnName ~= nil then return vpnName or nil end
  local named, client = Vpn.service(DEV), Vpn.client(DEV)
  if os.time() < ncRetryAt then return named end
  local out = ncList()
  if not out then ncRetryAt = os.time() + 60; return named end
  vpnName, vpnGuess = false, false
  local provider = ({ forticlient = "fortinet", wireguard = "com.wireguard", openvpn = "org.openvpn" })[client]
  local names, live, known, forti = {}, nil, false, true
  for line in out:gmatch("[^\n]+") do
    if named and line:match('"([^"]+)"') == named then known = true end
    local name = line:match('VPN %([^)]*%)%s+"([^"]+)"')
    if name and (not provider or line:lower():find(provider, 1, true)) then
      table.insert(names, name)
      if not line:find("fortinet", 1, true) then forti = false end
      if line:match("%(Connected%)") or line:match("%(Connecting%)") then live = live or name end
    end
  end
  if forti and #names > 1 and (client == "forticlient" or client == "auto") then
    -- FortiClient can list a service for each of its connections: the live one, else the one meant.
    vpnName = live or Vpn.fortiName(names, DEV)
    vpnGuess = not vpnName or live ~= nil
    vpnName = vpnName or names[1]
  elseif known then vpnName = named
  elseif #names == 1 and (provider or not named) then vpnName = names[1]
  elseif named then vpnName = named end
  -- (a configured name that macOS does not list falls back to the known client's only service)
  return vpnName or nil
end

-- "scutil --nc status" → status word ("Connected", "Disconnected", "Connecting", …) and, while
-- connected, the epoch second the tunnel came up (LastStatusChangeTime, local "MM/DD/YYYY HH:MM:SS").
local function parseNcStatus(out)
  out = out or ""
  local status = out:match("^%s*(%a+)")
  local since
  local mo, dd, yy, hh, mi, ss = out:match("LastStatusChangeTime%s*:%s*(%d+)/(%d+)/(%d+)%s+(%d+):(%d+):(%d+)")
  if status == "Connected" and mo then
    since = os.time({ year = tonumber(yy), month = tonumber(mo), day = tonumber(dd),
      hour = tonumber(hh), min = tonumber(mi), sec = tonumber(ss) })
  end
  return status, since
end

local function ncStatus(svc, cb)
  return Keep.timedTask(5, "/usr/sbin/scutil", function(code, out) cb(parseNcStatus(code == 0 and out or "")) end, { "--nc", "status", svc })
end

local function applyNc(status, since)
  if status == "Connected" then state.vpnSince = since or state.vpnSince or os.time()
  elseif status == "Disconnected" or status == "Invalid" then state.vpnSince = nil end
  state.ncStatus = status
end

local function isForti(svc)
  local out = ncList()
  if not out then return nil end
  for line in out:gmatch("[^\n]+") do
    if line:find('"' .. svc .. '"', 1, true) then return line:find("fortinet", 1, true) ~= nil end
  end
  return false
end

-- "Connected" / "Disconnected" / … from the service, or from the route and the host when macOS lists none.
local function linkStatus(svc, cb)
  if svc then return ncStatus(svc, cb) end
  Keep.timedTask(5, "/sbin/route", function(code, out)
    local up = Vpn.link(nil, code == 0 and out:match("interface:%s*(%S+)") or nil, false)
    if up ~= nil then return cb(up and "Connected" or "Disconnected") end
    Keep.timedTask(6, "/usr/bin/nc", function(exit) cb(exit == 0 and "Connected" or "Disconnected") end,
      { "-z", "-G", "2", DEV_HOST, DEV_PORT })
  end, { "-n", "get", DEV_HOST })
end

-- Poll the service until it reaches the wanted state (or gives up), then refresh the card at once
-- instead of waiting for the next periodic check. While macOS says "Connecting" a login or a second factor may
-- still be open, so that gets longer.
local function settle(svc, connect, forti)
  local started, looked, waits, presses = os.time(), 0, 0, 0
  local function finish(reached, why)
    state.vpnBusy = nil
    if why then hs.alert.show(why, 4)
    elseif not reached then hs.alert.show(connect and "VPN bağlanamadı" or "VPN bağlantısı kesilemedi", 2)
    elseif connect and not (M.popover and M.popover.visible) then hs.alert.show("VPN bağlandı", 1) end
    if reached then
      state.vpn, state.dev, state.devMs, state.linkNote, state.unverified = connect, nil, nil, nil, false
      samples = {}
    end
    render()
    invalidateCheck() -- the next check must run now, not be skipped by an older one
    -- a new tunnel needs a moment before the host answers through it
    if reached and connect then
      Keep.after(1, function() M.check(false) end)
      Keep.after(5, function() if not state.dev then M.check(false) end end)
    else M.check(false) end
  end
  local function poll()
    linkStatus(svc, function(status, since)
      applyNc(status, since)
      if (connect and status == "Connected") or (not connect and status == "Disconnected") then return finish(true) end
      local limit = not connect and 8 or (status == "Connecting" or status == "Reasserting") and 90 or 45
      if os.time() - started >= limit then return finish(false) end
      -- FortiClient opened its window instead of connecting: press Connect there too, or say what it waits for.
      if forti and presses < 2 and status ~= "Connecting" and status ~= "Reasserting" and os.time() - started >= 3 and os.time() - looked >= 3 then
        looked = os.time()
        vpnName = nil
        svc = vpnService() or svc -- the service can appear or change its name with the connection
        local w = Vpn.fortiWindow(DEV, not vpnGuess and svc or nil)
        if w == "pressed" then presses = presses + 1 end -- at most twice: a wrong saved password must not lock the account
        waits = (w == "password" or w == "choose") and waits + 1 or 0
        if waits >= 2 then -- two looks, three seconds apart: the page is not just loading
          hs.application.launchOrFocusByBundleID("com.fortinet.FortiClient")
          return finish(false, w == "password" and "FortiClient şifreni bekliyor · yazıp Connect’e bas" or "FortiClient’te bağlantıyı seçip Connect’e bas")
        end
      end
      Keep.after(0.5, poll)
    end)
  end
  poll()
end

-- Connect or disconnect, then follow the service until it settles.
-- Clients without a scutil service (Tailscale CLI, Tunnelblick, apps that sign in themselves): vpn.lua runs
-- the button, then the regular route + TCP check tells whether the tunnel is really up.
local function vpnViaClient(connect)
  local kind = Vpn.kind(DEV)
  if kind == "app" then
    Vpn.run(DEV, connect, function(_, msg) if msg then hs.alert.show(msg, 2) end end)
    return
  end
  state.vpnBusy = connect and "Bağlanıyor…" or "Bağlantı Kesiliyor…"
  if M.pushPopover then M.pushPopover() end
  Vpn.run(DEV, connect, function(ok, msg)
    if not ok and msg then hs.alert.show(msg, 2.5) end
    -- the tunnel takes a moment to carry traffic; check twice before giving up on the new state
    Keep.after(ok and 2.5 or 0, function()
      state.vpnBusy = nil
      M.check(true)
      Keep.after(4, function() M.check(false) end)
      if M.pushPopover then M.pushPopover() end
    end)
  end)
end

-- Several FortiClient connections and nothing says which: ask once. The hub remembers it and can change it.
local profileChooser
local function askProfile(names)
  profileChooser = hs.chooser.new(function(c)
    if c and c.name then Vpn.choose(c.name); M.vpn(true) end
  end)
  local rows = {}
  for _, n in ipairs(names) do table.insert(rows, { text = n, subText = T("Bu bağlantıyla bağlan ve hatırla"), name = n }) end
  profileChooser:choices(rows)
  profileChooser:rows(math.min(#rows, 8)):width(30):placeholderText(T("Hangi VPN bağlantısı?"))
  if UIStyle then UIStyle.styleChooser(profileChooser) end
  profileChooser:show()
end

function M.vpn(connect)
  if not DEV or state.vpnBusy then return end
  local kind = Vpn.kind(DEV)
  if kind == "none" then return end
  invalidateCheck()
  if kind == "app" or kind == "cli" or kind == "script" then return vpnViaClient(connect) end
  vpnName, ncRetryAt = nil, 0 -- look again: the profile may have been added or renamed since
  local svc = vpnService()
  if not svc and kind == "forti" and not connect then
    hs.application.launchOrFocusByBundleID("com.fortinet.FortiClient")
    return
  end
  if not svc and kind ~= "forti" then hs.alert.show("VPN hizmeti bulunamadı", 1.5); return end
  state.vpnBusy = connect and "Bağlanıyor…" or "Bağlantı Kesiliyor…"
  if M.pushPopover then M.pushPopover() end
  local function viaScutil()
    Keep.timedTask(8, "/usr/sbin/scutil", function(code)
      if code == 0 then return settle(svc, connect) end
      state.vpnBusy = nil
      hs.alert.show("VPN işlemi başarısız · " .. svc, 2)
      render()
      M.check(false)
    end, { "--nc", connect and "start" or "stop", svc })
  end
  if connect and (kind == "forti" or (svc and Vpn.client(DEV) == "auto" and isForti(svc))) then
    -- FortiTray's menu takes focus and the hub closes on focus loss; bring it back to show progress.
    local wasOpen = M.popover and M.popover.visible
    Vpn.fortiConnect(DEV, not vpnGuess and svc or nil, function(pressed, why, names)
      if names then
        state.vpnBusy = nil
        render()
        return askProfile(names)
      end
      if wasOpen then Keep.after(0.3, function() if not M.popover.visible then M.popover:show() end end) end
      if pressed then return settle(svc, true, true) end
      hs.application.launchOrFocusByBundleID("com.fortinet.FortiClient")
      if not why then return settle(svc, true, true) end -- FortiTray not reachable: use the window's own button
      state.vpnBusy = nil
      render()
      hs.alert.show(why, 4)
    end)
  else
    viaScutil()
  end
end

-- One extra check after a possible drop. Periodic or manual checks in the
-- same burst cannot count as a second independent observation.
local VERIFY_IN = 3
local function verifyLater(delay)
  if verifyTimer then return end
  verifyTimer = Keep.after(delay, function()
    verifyTimer = nil
    M.check(false)
  end)
end

local function publishCheck(result, manual)
  local vpn, note
  if hostOnly then vpn = false
  else vpn, note = Vpn.link(result.status, result.iface, result.service ~= nil) end
  -- No route answer, but the host itself answered over TCP while the service says Connected: the tunnel
  -- works (split-tunnel clients such as FortiClient often leave `route get` without an interface).
  if note == "Rota Belirsiz" and result.dev then note = nil end
  local prevVpn, prevDev = state.vpn, state.dev
  local now = hs.timer.secondsSinceEpoch()
  if prevVpn == true and vpn == false then
    if not missingSince or now - missingSince > 45 then missingSince = now end
    local remaining = VERIFY_IN - (now - missingSince)
    if remaining > 0 then
      verifyLater(remaining)
      state.linkNote, state.unverified = "Doğrulanıyor…", true
      render()
      return
    end
  end
  missingSince = nil
  -- One slow answer over a busy VPN is not an unreachable server: ask again before saying so.
  if prevDev == true and result.dev == false and not note and not manual and (vpn or hostOnly) then
    if not devMissing or now - devMissing > 45 then devMissing = now end
    local remaining = VERIFY_IN - (now - devMissing)
    if remaining > 0 then
      verifyLater(remaining)
      state.linkNote, state.unverified = "Doğrulanıyor…", true
      render()
      return
    end
  end
  devMissing = nil
  state.service = result.status
  if vpn == nil then
    state.unsureSince = state.unsureSince or now
    if state.linkNote ~= note then verifyLater(VERIFY_IN) end
    state.linkNote, state.unverified = note, true
    if manual then hs.alert.show(note, 1.5) end
    render()
    return
  end
  Keep.cancel(verifyTimer)
  verifyTimer, state.unsureSince = nil, nil
  applyNc(result.status, result.since)
  if not vpn then state.vpnSince = nil end
  local dev = result.dev
  state.vpn, state.dev, state.iface, state.unverified = vpn, dev, result.iface, false
  state.devMs, state.checkedAt, state.linkNote = result.ms, os.time(), note
  if dev and (vpn or hostOnly) and not note then
    table.insert(samples, result.ms)
    if #samples > 24 then table.remove(samples, 1) end
  elseif not note then samples = {} end

  if hostOnly then
    if manual or (prevDev ~= nil and prevDev ~= dev) then
      hs.alert.show(DEV_NAME .. (dev and " erişilebilir" or " erişilemiyor"), 1.5)
    end
  elseif prevVpn ~= nil and prevVpn ~= vpn then
    local lost = result.status == "Disconnected" and "⚠︎ VPN bağlantısı koptu" or "⚠︎ VPN rotası kayboldu"
    hs.alert.show(vpn and "VPN bağlandı" or lost, vpn and 1 or 3)
  elseif prevDev ~= nil and prevDev ~= dev and vpn and not note then
    hs.alert.show(dev and (DEV_NAME .. " sunucusuna erişim geri geldi") or ("⚠︎ " .. DEV_NAME .. " sunucusuna erişilemiyor"), 2)
  elseif manual then
    hs.alert.show((vpn and "VPN bağlı" or "VPN kapalı") .. " · " .. DEV_NAME .. (dev and " erişilebilir" or " erişilemiyor"), 1.2)
  end
  render()
end

function M.check(manual)
  if not DEV or state.vpnBusy then return end
  if checking and os.time() - checkStarted < 15 then return end
  checking, checkStarted = true, os.time()
  checkSeq = checkSeq + 1
  local seq, t0 = checkSeq, hs.timer.secondsSinceEpoch()
  local result = { service = vpnService() }
  local serviceDone = not result.service
  local function complete()
    if seq ~= checkSeq or not serviceDone or result.dev == nil then return end
    checking = false
    publishCheck(result, manual)
  end
  if result.service then
    ncStatus(result.service, function(status, since)
      if seq ~= checkSeq then return end
      result.status, result.since, serviceDone = status, since, true
      complete()
    end)
  end
  local function probe(code, out)
    if seq ~= checkSeq then return end
    if code == 0 then result.iface = out:match("interface:%s*(%S+)") end
    local t1 = hs.timer.secondsSinceEpoch()
    Keep.timedTask(6, "/usr/bin/nc", function(exit)
      if seq ~= checkSeq then return end
      result.dev = exit == 0
      if result.dev then result.ms = math.floor((hs.timer.secondsSinceEpoch() - t1) * 1000) end
      complete()
    end, { "-z", "-G", "2", DEV_HOST, DEV_PORT })
  end
  if hostOnly then probe(0, "") else Keep.timedTask(5, "/sbin/route", probe, { "-n", "get", DEV_HOST }) end
  return t0
end

-- ---------------------------------------------------------------- keep awake / mic

-- Uyanık Tut: the display and the system stay awake, on AC and on battery, and with the lid
-- closed too (clamshell.lua sets `pmset disablesleep` while it is on), so Remote Control, the VPN and
-- long jobs keep running. Restore the original start and end on reload. A preset can shorten a
-- session, but never extend it past awakeMaxHours. Battery protection takes priority.
local awakeTimer, remindNote
local checkAwakeLimits, remindAwake, scheduleAwake
local function setAwake(on)
  hs.caffeinate.set("displayIdle", on, true)
  Saver.setAwake(on)
  hs.settings.set(AWAKE_KEY, on)
  if on then
    if not hs.settings.get(AWAKE_SINCE_KEY) then hs.settings.set(AWAKE_SINCE_KEY, os.time()) end
  else
    hs.settings.clear(AWAKE_SINCE_KEY)
    hs.settings.clear(AWAKE_REMIND_KEY)
    hs.settings.clear(AWAKE_END_KEY)
    if remindNote then remindNote:withdraw(); remindNote = nil end
  end
  awakeWarned = {}
  scheduleAwake()
  if Clamshell then Clamshell.sync() end
end
local function onBattery() return hs.battery.powerSource() == "Battery Power" end

function M.toggleAwake(minutes)
  if minutes ~= nil and minutes ~= 0 and minutes ~= 30 and minutes ~= 60 and minutes ~= 120 then return end
  local on = minutes ~= nil or not awakeOn()
  if on and onBattery() and (hs.battery.percentage() or 100) <= awakeFloor() then
    hs.alert.show("Pil %" .. awakeFloor() .. " altında: önce şarja tak", 1.6)
    return
  end
  if on then
    if minutes and minutes > 0 then hs.settings.set(AWAKE_END_KEY, os.time() + minutes * 60)
    else hs.settings.clear(AWAKE_END_KEY) end
  end
  setAwake(on)
  local untilAt = on and awakeDeadline(hs.settings.get(AWAKE_SINCE_KEY))
  local label = untilAt and ("Mac uyanık · " .. os.date("%H:%M", math.floor(untilAt)) .. " saatine kadar") or "Mac uyanık tutuluyor"
  -- batteryClamshell can still hold a closed Mac awake for its display
  local held = not on and Clamshell and Clamshell.wanted()
  hs.alert.show(on and label or held and "Uyanık Tut kapandı · Harici ekranla kapak kapalı çalışır" or "Uyku normale döndü", held and 2.5 or 1.2)
  render()
end

-- Ends Uyanık Tut when its limits are reached and warns shortly before: on battery at the floor
-- (warning 5 points above it, once), and after awakeMaxHours when set (warning 10 minutes before, once).
-- Runs on every battery event and every minute, so a quiet battery never skips the floor.
local function notifyAwake(title, text, sound)
  hs.notify.new({ title = title, informativeText = text, soundName = sound, withdrawAfter = 0 }):send()
end
checkAwakeLimits = function()
  local floor, now = awakeFloor(), os.time()
  local pct, battery = hs.battery.percentage(), onBattery()
  local low = battery and pct ~= nil and pct <= floor
  Saver.setLowBattery(low)
  if Clamshell and low ~= wasLow and not awakeOn() then Clamshell.sync() end -- batteryClamshell stops there too
  wasLow = low
  if not awakeOn() then return end
  if battery and pct then
    if pct <= floor then
      setAwake(false)
      notifyAwake("Uyanık Tut kapatıldı", "Pil %" .. math.floor(pct) .. ": %" .. floor .. " sınırına inildi. Şarja tak; Mac artık normal uyuyabilir.", "Basso")
      render()
      return
    elseif pct <= floor + 5 and not awakeWarned.battery then
      awakeWarned.battery = true
      notifyAwake("Pil azalıyor (%" .. math.floor(pct) .. ")", "Uyanık Tut %" .. floor .. "'de kendiliğinden kapanır. Şarja takarsan açık kalır.", "Glass")
    end
  end
  local endAt = awakeDeadline(hs.settings.get(AWAKE_SINCE_KEY))
  if endAt then
    local left = endAt - now
    if left <= 0 then
      setAwake(false)
      notifyAwake("Uyanık Tut Kapatıldı", "Süre doldu. Mac artık normal uyuyabilir.", "Basso")
      render()
    elseif left <= 600 and not awakeWarned.time then
      awakeWarned.time = true
      notifyAwake("Uyanık Tut", "Süre " .. os.date("%H:%M", math.floor(endAt)) .. " itibarıyla dolacak.", "Glass")
    end
  end
end

-- Reminder while Uyanık Tut is on: every awakeRemindHours (default 2), and every 30 minutes when the
-- Mac runs on battery with the lid closed and no display (most likely in a bag, where it heats up).
remindAwake = function()
  if not awakeOn() then return end
  local now = os.time()
  local since = hs.settings.get(AWAKE_SINCE_KEY) or now
  local last = hs.settings.get(AWAKE_REMIND_KEY) or since
  local closedOnBattery = onBattery() and Clamshell and Clamshell.lidClosed() and not Clamshell.hasExternal()
  local every = closedOnBattery and 30 * 60 or (tonumber(Config.awakeRemindHours) or 2) * 3600
  if every <= 0 or now - last < every then return end
  hs.settings.set(AWAKE_REMIND_KEY, now)
  local mins = math.floor((now - since) / 60)
  local dur = mins < 60 and (mins .. " dk") or (math.floor(mins / 60) .. " sa " .. (mins % 60) .. " dk")
  local detail = closedOnBattery
    and ("Kapak kapalı, pilde (%" .. math.floor(hs.battery.percentage() or 0) .. "). Çantadaysa ısınır.")
    or "Hâlâ gerekiyor mu? Gerekmiyorsa kapatalım."
  if remindNote then remindNote:withdraw() end
  remindNote = hs.notify.new(function(n)
    if n:activationType() == hs.notify.activationTypes.actionButtonClicked and awakeOn() then M.toggleAwake() end
  end, {
    title = "Uyanık Tut " .. dur .. "'dır açık", informativeText = detail,
    hasActionButton = true, actionButtonTitle = "Kapat", otherButtonTitle = "Açık Kalsın",
    withdrawAfter = 0, soundName = "Glass",
  })
  remindNote:send()
end

-- Only schedule while active. A final short tick lands on the deadline even
-- when the chosen duration ends between the normal one-minute checks.
scheduleAwake = function()
  Keep.cancel(awakeTimer)
  awakeTimer = nil
  if not awakeOn() then return end
  local deadline = awakeDeadline(hs.settings.get(AWAKE_SINCE_KEY))
  local delay = deadline and math.max(1, math.min(60, deadline - os.time())) or 60
  awakeTimer = Keep.after(delay, function()
    awakeTimer = nil
    checkAwakeLimits()
    remindAwake()
    scheduleAwake()
  end)
end

local function restoreAwake()
  if hs.settings.get(AWAKE_KEY) ~= true then return end
  local endAt = awakeDeadline(hs.settings.get(AWAKE_SINCE_KEY))
  local expired = endAt and endAt <= os.time()
  local low = onBattery() and (hs.battery.percentage() or 100) <= awakeFloor()
  setAwake(not (expired or low))
  render()
end

local savedVolume
function M.toggleMic()
  local d = hs.audiodevice.defaultInputDevice()
  local current = d and micMuted(d)
  if current == nil then hs.alert.show("Mikrofon kullanılamıyor", 1); return end
  local mute = not current
  if not d:setInputMuted(mute) then
    -- Some devices have no mute switch: fall back to input volume.
    if mute then local v = d:inputVolume(); savedVolume = v and v > 0 and v or nil; d:setInputVolume(0) else d:setInputVolume(savedVolume or 75) end
  end
  -- a device with a mute switch can also sit at volume 0
  if not mute and d:inputVolume() == 0 then d:setInputVolume(savedVolume or 75) end
  if micMuted(d) ~= mute then
    hs.alert.show("Mikrofon durumu değiştirilemedi", 2)
    return
  end
  hs.alert.closeAll()
  hs.alert.show(mute and "🎙̸  Mikrofon KAPALI" or "🎙  Mikrofon açık", { textSize = 22, radius = 14 }, mute and 1.5 or 0.9)
  render()
end

-- ---------------------------------------------------------------- popover (pulstia.html)

local Panel = require("panel")
local Update = require("update")
local POP_W = 532 -- 512 px card + 10 px transparent inset on each side for the shadow
local pop
local onKeyMessage -- the Kısayollar view's messages, defined with the battery helpers below

local function ago(t)
  local s = os.time() - t
  if s < 10 then return "az önce" end
  if s < 60 then return s .. " sn önce" end
  if s < 3600 then return math.floor(s / 60) .. " dk önce" end
  if s < 86400 then return math.floor(s / 3600) .. " sa önce" end
  return math.floor(s / 86400) .. " gün önce"
end

-- The single most important thing to say about the day, for the popover header.
local function overall(claudePeak)
  local errs = LOAD_ERRORS or {}
  if #errs > 0 then return { text = #errs .. " Modül Yüklenemedi", tone = "bad" } end
  -- without it shortcuts, pasting and window layouts do nothing, and nothing else says why
  local okAx, trusted = pcall(function() return hs.accessibilityState() end)
  if okAx and trusted == false then return { text = "Erişilebilirlik İzni Kapalı", tone = "bad" } end
  local h = DEV and health()
  if DEV and state.linkNote then return { text = state.linkNote, tone = "warn" } end
  if DEV and not h then return { text = "Kontrol Ediliyor…", tone = "warn" } end
  if h == "down" then return { text = "VPN Kapalı", tone = "bad" } end
  if h == "warn" then return { text = DEV_NAME .. " Yanıt Vermiyor", tone = "warn" } end
  if claudePeak and claudePeak >= 80 then
    return { text = "Claude %" .. math.floor(claudePeak + 0.5), tone = claudePeak >= 90 and "bad" or "warn" }
  end
  if micMuted() then return { text = "Mikrofon Kapalı", tone = "warn" } end
  return { text = "Her Şey Yolunda", tone = "ok" }
end

-- key: the registry id (keys.lua) whose current shortcut the tile shows.
local TOOLS = {
  { id = "clip",   name = "Pastia",   what = "Pano",      key = "pastia",   ok = function() return Clip end,    run = function() Clip.toggle() end },
  { id = "shot",   name = "Clipstia", what = "Ekran Görüntüsü", key = "clipstia", ok = function() return Shot end,    run = function() Shot.start() end, delay = 0.3 },
  { id = "layout", name = "Panestia", what = "Düzen", key = "panestia", ok = function() return Layouts end, run = function() Layouts.toggle() end },
  { id = "repo",   name = "Repostia", what = "Projeler",          key = "repostia", ok = function() return Projects end, run = function() Projects.toggle() end },
  { id = "dl",     name = "İndir",    what = "Video",        key = "download", ok = function() return Clip and Clip.openDownloads and Clip.downloadState and Clip.downloadState() end, run = function() Clip.openDownloads() end },
}

-- What the İndir tile wears while downloads run: how many, and their mean percent once it is known.
local function downloadProgress(jobs)
  local busy, sum, known = 0, 0, 0
  for _, j in ipairs(type(jobs) == "table" and jobs or {}) do
    if j.state == "running" or j.state == "queued" or j.state == "updating" then
      busy = busy + 1
      if type(j.percent) == "number" then sum, known = sum + j.percent, known + 1 end
    end
  end
  if busy == 0 then return nil end
  return busy, known > 0 and sum / known or nil
end

-- ---------------------------------------------------------------- system strip (CPU, memory, battery, disk)

-- ps reports %cpu per core (a busy app can show 190 %); everything shown is divided by the core count
-- so it reads as a share of the whole processor (0-100).
local CORES = (function() local ok, t = pcall(hs.host.cpuUsageTicks); return ok and t and tonumber(t.n) or 1 end)()

-- Memory in use the way Activity Monitor counts it (app + wired + compressed), in MB, and as a share.
-- The gauge and the detail view both read this, so they always show the same number.
local function memUsage()
  local ok, v = pcall(hs.host.vmStat)
  if not ok or not v or not v.memSize or v.memSize <= 0 or not v.pageSize then return nil end
  local used = ((v.pagesActive or 0) + (v.pagesWiredDown or 0) + (v.pagesUsedByVMCompressor or 0)) * v.pageSize
  return { usedMB = math.floor(used / 1048576 + 0.5), totalMB = math.floor(v.memSize / 1048576 + 0.5),
    pct = math.floor(used / v.memSize * 100 + 0.5) }
end

-- Overall CPU load since the previous sample (at least 0.5 s apart). The very first call only records
-- a sample and returns nil.
local cpuPrev
local function cpuLoad()
  local ok, t = pcall(hs.host.cpuUsageTicks)
  if not ok or not t or not t.overall then return cpuPrev and cpuPrev.pct end
  local o, now = t.overall, hs.timer.secondsSinceEpoch()
  local prev = cpuPrev
  if prev and now - prev.at < 0.5 then return prev.pct end
  local pct = prev and prev.pct
  if prev then
    local da, di = o.active - prev.active, o.idle - prev.idle
    if da + di > 0 then pct = math.floor(da / (da + di) * 100 + 0.5) end
  end
  cpuPrev = { at = now, active = o.active, idle = o.idle, pct = pct }
  return pct
end

-- Top memory users, grouped by app (Chrome/Electron helpers count towards their app). Async.
local function appName(cmd)
  local n = cmd:gsub("%s+Helper.*$", ""):gsub("%s+%(.*%)$", ""):gsub("%s+WebView$", "")
  return n
end
local procsBusy = false
function M.fetchProcs()
  if procsBusy then return end
  procsBusy = true
  Keep.timedTask(8, "/bin/ps", function(code, out)
    procsBusy = false
    if not pop or not pop.visible then return end
    if code ~= 0 then pop:js("Pulse.setProcs({list:[]})"); return end
    local groups = {}
    for line in (out or ""):gmatch("[^\n]+") do
      -- %cpu uses the locale's decimal mark ("23,6" on Turkish systems)
      local rss, cpu, cmd = line:match("^%s*(%d+)%s+([%d%.,]+)%s+(.+)$")
      if cpu then cpu = cpu:gsub(",", ".") end
      if rss then
        local name = appName(cmd)
        local g = groups[name] or { name = name, mb = 0, cpu = 0 }
        g.mb = g.mb + tonumber(rss) / 1024
        g.cpu = g.cpu + (tonumber(cpu) or 0)
        groups[name] = g
      end
    end
    local list = {}
    for _, g in pairs(groups) do table.insert(list, g) end
    local function topBy(key)
      table.sort(list, function(a, b) return a[key] > b[key] end)
      local out = {}
      for i = 1, math.min(10, #list) do
        local g = list[i]
        -- cpu as a share of the whole processor, one decimal place
        local c = g.cpu / CORES
        table.insert(out, { name = g.name, mb = math.floor(g.mb + 0.5), cpu = math.floor(c * 10 + 0.5) / 10 })
      end
      return out
    end
    local top, byCpu = topBy("mb"), topBy("cpu")
    local mem = memUsage()
    -- usedMB / memPct / cpuLoad are the same measurements the gauges show (the page syncs them back)
    -- The gauge shows the last CPU sample; reuse it while it is recent so both read the same number.
    local load = cpuPrev and cpuPrev.pct and hs.timer.secondsSinceEpoch() - cpuPrev.at < 10 and cpuPrev.pct or cpuLoad()
    pop:js("Pulse.setProcs(" .. hs.json.encode({ list = top, byCpu = byCpu, cores = CORES, cpuLoad = load,
      usedMB = mem and mem.usedMB, memPct = mem and mem.pct, memMB = mem and mem.totalMB }) .. ")")
  end, { "-axco", "rss=,%cpu=,comm=" })
end

local function systemData()
  local sys = { cpu = cpuLoad(), cores = CORES }
  pcall(function()
    local pct = hs.battery.percentage()
    if pct then sys.battery = { pct = math.floor(pct + 0.5), charging = hs.battery.isCharging() == true or hs.battery.powerSource() == "AC Power" } end
  end)
  local mem = memUsage()
  if mem then sys.mem = mem.pct end
  -- desktops have no battery tile: an uptime tile opens the same Pil / Enerji view instead
  if not sys.battery and M.bootAt then sys.bootAt = M.bootAt end
  pcall(function()
    local s = DiskCare.space() or {} -- read in the background (see onShow), so an unreachable share cannot block here
    local free, total = s.free, s.total
    if free then sys.disk = math.floor(free / 1e9 + 0.5) end
    if free and total then sys.diskUsedGB = math.floor((total - free) / 1e9 + 0.5) end
    if free and total and total > 0 then sys.diskUsed = math.floor((1 - free / total) * 100 + 0.5) end
  end)
  -- the disk tile shows free space unless config says diskGauge = "used"
  sys.diskMode = (Config.diskGauge == "used") and "used" or "free"
  return sys
end

local githubData -- defined with the GitHub numbers below; popoverData only runs after start-up
-- Every reading is logged, whether the hub is open or not: "Bugün +%7" and the forecast compare with the last ones.
local function noteClaude()
  local u = Claude.usage()
  for _, l in ipairs(u and u.limits or {}) do
    if (l.weekly or l.session) and not l.reset then
      Claude.track(l.weekly and "weekly" or "session", l.percent, l.resetsAt, u.fetchedAt)
      if l.weekly then Claude.record(l.percent, u.fetchedAt) end
    end
  end
  return u
end

local function popoverData()
  local muted = micMuted()
  local d = { errors = LOAD_ERRORS or {}, theme = Panel.theme(),
    shortcuts = (Keys and Keys.help and Keys.help()) or M.help or {},
    keys = Keys and Keys.list and Keys.list() or nil,
    toggles = { awake = awakeOn(), mic = muted, micUnavailable = muted == nil,
      saver = Saver.active },
    awakeSince = awakeOn() and hs.settings.get(AWAKE_SINCE_KEY) or nil, now = os.time() }
  d.power = { awakeUntil = d.toggles.awake and awakeDeadline(d.awakeSince) or nil,
    floor = awakeFloor(), maxHours = tonumber(Config.awakeMaxHours) or 0,
    style = Saver.style(), clock = Saver.clockVisible(), matchHub = Saver.matchHub(),
    idle = Saver.idleMinutes(Config.saverIdleMinutes),
    defaultIdle = tonumber(Config.saverIdleMinutes) or 0 }
  d.portsFolded = hs.settings.get("nimbstia.portsFolded") == true
  d.diskCare = DiskCare.data()
  if state.ports and #state.ports > 0 then
    d.ports = {}
    for _, x in ipairs(state.ports) do table.insert(d.ports, { port = x.port, instance = x.pid, cmd = x.cmd, folder = x.folder }) end
  end
  if DEV then
    local h = health()
    d.health = h
    d.dev = { name = DEV_NAME, title = DEV.title or (hostOnly and DEV_NAME or "VPN Bağlantısı"), host = DEV_HOST, samples = samples,
      note = state.linkNote, status = state.vpnBusy or state.linkNote or h == nil and "Kontrol Ediliyor…" or h == "ok" and ("Bağlı · " .. state.devMs .. " ms")
        or h == "warn" and "Yanıt Vermiyor" or "VPN Kapalı",
      checkedAgo = state.checkedAt > 0 and ago(state.checkedAt) or "", ms = state.devMs,
      state = state.vpnBusy and "busy" or h }
    d.forti = hs.application.pathForBundleID("com.fortinet.FortiClient") ~= nil
    local vk = Vpn.kind(DEV)
    if vpnService() or vk == "forti" or vk == "app" or vk == "cli" or vk == "script" then
      -- An unclear state offers "check again" only for a tunnel that was up. If macOS keeps saying Disconnected
      -- (another VPN can hold the route), the way out is Connect.
      local gone = state.service == "Disconnected" and state.unsureSince
        and hs.timer.secondsSinceEpoch() - state.unsureSince > 10
      d.vpn = { app = Vpn.appName(DEV), openOnly = vk == "app", connected = state.vpn == true and not gone,
        uncertain = state.unverified, busy = state.vpnBusy, since = state.vpn and state.vpnSince or nil }
      local names = (vk == "forti" or Vpn.client(DEV) == "auto") and Vpn.profiles() or {}
      if #names > 1 then
        local svc = vpnService()
        d.vpn.several, d.vpn.profile = true, Vpn.fortiName(names, DEV, not vpnGuess and svc or nil)
      end
    end
  end
  local u = noteClaude()
  local peak
  if u then
    local limits = {}
    for _, l in ipairs(u.limits) do
      local pct = math.floor(l.percent + 0.5)
      if not peak or pct > peak then peak = pct end
      local item = { label = l.label, percent = pct, resets = l.resetsAt and Claude.when(l.resetsAt) or "", reset = l.reset or nil }
      if (l.weekly or l.session) and not l.reset then
        local key = l.weekly and "weekly" or "session"
        local pace = Claude.pace(key, l.percent, l.resetsAt)
        -- a 45-minute slope says nothing about a week: only the session window gets a forecast
        if pace and l.session then
          item.perHour = math.floor(pace.perHour + 0.5)
          if pace.fullAt then item.fullAt = os.date("%H:%M", pace.fullAt) end
        end
      end
      if l.weekly and not l.reset then
        local t = Claude.today(l.percent)
        if t then item.today = math.floor(t + 0.5) end
      end
      table.insert(limits, item)
    end
    local sessions = {}
    for _, ss in ipairs(Claude.sessions(M.pushPopover)) do
      table.insert(sessions, { name = ss.name, busy = ss.busy, url = ss.url,
        folder = ss.cwd and ss.cwd:match("[^/]+$") or nil, ago = ss.updated and ago(ss.updated) or nil })
    end
    d.claude = { plan = u.plan, updatedAgo = u.fetchedAt and ago(u.fetchedAt) or nil, limits = limits, sessions = sessions,
      -- older than 20 minutes: the numbers may be behind (no live reading and no recent Claude Code answer)
      stale = u.fetchedAt and (os.time() - u.fetchedAt) > 1200 or nil }
  end
  d.tools = {}
  for _, t in ipairs(TOOLS) do
    local state = t.ok()
    if state then
      local tile = { id = t.id, name = t.name, what = t.what, keys = Keys and Keys.keys and Keys.keys(t.key) or "" }
      if t.id == "dl" then tile.busy, tile.percent = downloadProgress(state.jobs) end
      table.insert(d.tools, tile)
    end
  end
  d.system = systemData()
  d.update = Update.data()
  d.status = overall(peak)
  return d
end

-- ---------------------------------------------------------------- dev servers (listening TCP ports)

-- Local dev servers (npm run dev, Vite, Django, Rails, Ollama…) that are listening right now, with the
-- project folder they run in. AI coding agents start these and leave them behind; the hub shows them
-- with open / stop. Only the user's own processes are visible to lsof, so nothing here needs sudo.
local DEV_CMDS = { "node", "bun", "deno", "python", "Python", "ruby", "rails", "puma", "php", "java", "go", "air",
  "uvicorn", "gunicorn", "hugo", "jekyll", "nginx", "httpd", "caddy", "postgres", "mysqld", "redis", "mongod",
  "ollama", "dotnet", "beam.smp", "elixir", "next-server", "vite", "esbuild", "wrangler", "docker", "com.docker" }
local NOT_DEV = { ControlCenter = true, rapportd = true, sharingd = true, Spotify = true, Dropbox = true,
  ["Code Helper"] = true, ["Code Helper (Plugin)"] = true, Figma = true, ["figma_agent"] = true, Raycast = true,
  ["Google Chrome"] = true, ["Google Chrome Helper"] = true, Hammerspoon = true, ["Adobe Desktop Service"] = true }
local function isDev(cmd, port)
  if NOT_DEV[cmd] then return false end
  for _, c in ipairs(DEV_CMDS) do
    if cmd == c or cmd:sub(1, #c) == c then return true end
  end
  -- unknown binary on a classic dev port (go/rust servers, custom tools)
  return (port >= 3000 and port < 3100) or (port >= 4000 and port < 4400) or (port >= 5170 and port < 5180)
    or (port >= 8000 and port < 8100) or port == 8888 or port == 9000
end

local portSeq = 0
function M.fetchPorts()
  portSeq = portSeq + 1
  local seq = portSeq
  Keep.timedTask(6, "/usr/sbin/lsof", function(code, out)
    if seq ~= portSeq then return end
    if code < 0 then M.pushPopover(); return end
    local found, seen, pid, cmd = {}, {}, nil, nil
    for line in (out or ""):gmatch("[^\n]+") do
      local k, v = line:sub(1, 1), line:sub(2)
      if k == "p" then pid = tonumber(v)
      elseif k == "c" then cmd = v
      elseif k == "n" and pid and cmd then
        local port = tonumber(v:match(":(%d+)$"))
        if port and port >= 1024 and not seen[port] and isDev(cmd, port) then
          seen[port] = true
          table.insert(found, { port = port, pid = pid, cmd = cmd })
        end
      end
    end
    table.sort(found, function(a, b) return a.port < b.port end)
    if #found == 0 then state.ports = {}; M.pushPopover(); return end
    -- second pass: the working directory of each server = the project it belongs to
    local pids = {}
    for _, x in ipairs(found) do table.insert(pids, tostring(x.pid)) end
    Keep.timedTask(6, "/usr/sbin/lsof", function(_, cwdOut)
      if seq ~= portSeq then return end
      local cwd, cur = {}, nil
      for line in (cwdOut or ""):gmatch("[^\n]+") do
        local k, v = line:sub(1, 1), line:sub(2)
        if k == "p" then cur = tonumber(v) elseif k == "n" and cur then cwd[cur] = v end
      end
      for _, x in ipairs(found) do
        local dir = cwd[x.pid]
        x.folder = dir and dir ~= "/" and dir ~= HOME and dir:match("[^/]+$") or nil
      end
      state.ports = found
      if M.pushPopover then M.pushPopover() end
    end, { "-a", "-d", "cwd", "-p", table.concat(pids, ","), "-Fpn" })
  end, { "+c", "0", "-nP", "-iTCP", "-sTCP:LISTEN", "-Fpcn" })
end

-- A port may have changed owners while the hub was open. The page only supplies a port and
-- a matching generation token. Re-check PID, command and listening socket before sending TERM.
local stopping = {}
local function stopServer(hit)
  if stopping[hit.pid] then return end
  stopping[hit.pid] = true
  local function report(text)
    stopping[hit.pid] = nil
    hs.alert.show(text .. " · :" .. hit.port, 2)
    M.fetchPorts()
  end
  local function verify(cb)
    Keep.timedTask(5, "/usr/sbin/lsof", function(code, out, err)
      if code == 1 and out == "" and err == "" then return cb(false) end
      if code ~= 0 then return report("Sunucu durumu doğrulanamadı") end
      local pid, cmd
      for line in out:gmatch("[^\n]+") do
        local k, v = line:sub(1, 1), line:sub(2)
        if k == "p" then pid, cmd = tonumber(v), nil
        elseif k == "c" then cmd = v
        elseif k == "n" and pid == hit.pid and cmd == hit.cmd and tonumber(v:match(":(%d+)$")) == hit.port then
          return cb(true)
        end
      end
      cb(false)
    end, { "+c", "0", "-a", "-p", tostring(hit.pid), "-nP", "-iTCP:" .. hit.port, "-sTCP:LISTEN", "-Fpcn" })
  end
  verify(function(same)
    if not same then return report("Sunucu değişti · liste yenilendi") end
    Keep.timedTask(3, "/bin/kill", function(code)
      if code ~= 0 then return report("Sunucu durdurulamadı") end
      Keep.after(0.8, function()
        verify(function(live) report(live and "Sunucu hâlâ çalışıyor" or "Sunucu durdu") end)
      end)
    end, { "-TERM", tostring(hit.pid) })
  end)
end

-- ---------------------------------------------------------------- GitHub / git numbers (bin/dev-stats.py)

-- The last good result is kept in hs.settings: the numbers show at once after a reload or restart and
-- stay on screen while a fresh run is under way, instead of the strip vanishing until the helper finishes.
local DEV_KEY = "nimbstia.devStats.v1"
local devStats, devStatsBusy = hs.settings.get(DEV_KEY), false
-- a result from an earlier day would show yesterday's work as "Bugün": drop it, after midnight too
local function dropOldStats()
  if type(devStats) ~= "table" or os.date("%Y%m%d", tonumber(devStats.at) or 0) ~= os.date("%Y%m%d") then devStats = nil end
end
dropOldStats()
local devTask
local devStatsErr -- short reason of the last failed run, shown in Repostia's strip instead of nothing
function M.fetchDevStats(force)
  if devStatsBusy then return end
  if not force and devStats and os.time() - (devStats.at or 0) < 90 then return end
  devStatsBusy = true
  -- Watchdog: if the helper (or a git/gh child of it) hangs, release the flag so the next refresh can run.
  local gen = (M._devGen or 0) + 1
  M._devGen = gen
  local watchdog = Keep.after(300, function()
    if devStatsBusy and M._devGen == gen then
      devStatsBusy = false; M._devGen = gen + 1
      if devTask and devTask:isRunning() then
        local pid = devTask:pid()
        devTask:terminate()
        if pid then Keep.task("/usr/bin/pkill", nil, { "-TERM", "-P", tostring(pid) }) end
      end
      print("status: dev-stats did not finish in 300 s; stopped")
    end
  end)
  -- low CPU priority (nice): never compete with what the user is doing
  devTask = Keep.task("/usr/bin/nice", function(code, out, err)
    if M._devGen ~= gen then return end -- abandoned by the watchdog
    Keep.cancel(watchdog)
    devStatsBusy = false
    local ok, data = pcall(hs.json.decode, out or "")
    if code == 0 and ok and type(data) == "table" and type(data.git) == "table" then
      devStats = data
      devStatsErr = nil
      pcall(hs.settings.set, DEV_KEY, data)
      if type(data.errors) == "table" and #data.errors > 0 then print("status: dev-stats: " .. table.concat(data.errors, " | ")) end
      if M.pushPopover then M.pushPopover() end
      -- Repostia shows these numbers; refresh it if it is open.
      if Projects and Projects.panel and Projects.panel.visible and githubData then
        Projects.panel:js("Projects.setGitHub(" .. hs.json.encode(githubData() or {}) .. ")")
      end
    else
      -- keep the last good numbers; say why instead of silently showing nothing
      local last
      for line in (err or ""):gmatch("[^\n]+") do if line:match("%S") then last = line end end
      devStatsErr = (last or ("çıkış kodu " .. tostring(code))):sub(1, 160)
      print("status: dev-stats failed: " .. tostring(err or code))
      if Projects and Projects.panel and Projects.panel.visible then
        Projects.panel:js("Projects.setGitHub(" .. hs.json.encode(githubData() or M.githubStatus()) .. ")")
      end
    end
  end, (function()
    local args = { "-n", "10", "/usr/bin/python3", HOME .. "/.hammerspoon/bin/dev-stats.py" }
    -- config.githubOrg limits every number and PR list to one GitHub organisation
    if type(Config.githubOrg) == "string" and Config.githubOrg ~= "" then table.insert(args, "--org"); table.insert(args, Config.githubOrg) end
    return args
  end)(), true) -- streamed: the JSON passes 64 KB on busy days
  if not devTask then
    Keep.cancel(watchdog)
    devStatsBusy, devStatsErr = false, "İstatistikler başlatılamadı"
    if Projects and Projects.panel and Projects.panel.visible then
      Projects.panel:js("Projects.setGitHub(" .. hs.json.encode(M.githubStatus()) .. ")")
    end
  end
end

function githubData()
  dropOldStats()
  if not devStats then return nil end
  local g, h = devStats.git or {}, devStats.gh
  local function top(list)
    local out = {}
    for i, p in ipairs(list or {}) do
      if i > 8 then break end
      table.insert(out, { title = p.title, url = p.url, repo = p.repo, owner = p.owner, number = p.number, draft = p.draft, author = p.author, created = p.created })
    end
    return out
  end
  return {
    commits = g.commits or 0, added = g.added or 0, deleted = g.deleted or 0,
    prsToday = h and h.openedToday or nil, opened = h and top(h.opened) or nil,
    commitList = (function()
      local out = {}
      for i, c in ipairs(g.list or {}) do
        if i > 12 then break end
        table.insert(out, { sha = c.sha, subject = c.subject, t = c.t, added = c.added, deleted = c.deleted, repo = c.repo, owner = c.owner, url = c.url })
      end
      return out
    end)(),
    open = h and top(h.open) or nil, openCount = h and #(h.open or {}) or nil,
    review = h and top(h.review) or nil, reviewCount = h and #(h.review or {}) or nil,
    -- Repostia's Bugün / Bu Hafta / Bu Ay switch
    periods = (function()
      local out = {}
      for key, pd in pairs(type(g.periods) == "table" and g.periods or {}) do
        local list = {}
        for i, c in ipairs(pd.list or {}) do
          if i > 12 then break end
          table.insert(list, { sha = c.sha, subject = c.subject, t = c.t, added = c.added, deleted = c.deleted, repo = c.repo, owner = c.owner, url = c.url })
        end
        local prs = h and h.openedPeriods and h.openedPeriods[key]
        out[key] = { commits = pd.commits or 0, added = pd.added or 0, deleted = pd.deleted or 0, repos = pd.repos or 0,
          commitList = list, prs = prs and #prs or nil, opened = prs and top(prs) or nil }
      end
      return next(out) and out or nil
    end)(),
    days = type(g.days) == "table" and g.days or nil,
    org = devStats.org,
    updatedAgo = devStats.at and ago(devStats.at) or nil,
    -- shown when the numbers are not fresh: the last run failed, or it was long ago
    old = (devStatsErr or os.time() - (tonumber(devStats.at) or 0) > 1800) and true or nil, error = devStatsErr,
    ghMissing = h == nil,
  }
end

local function pushPopover()
  if pop and pop.visible then pop:js("Pulse.set(" .. hs.json.encode(popoverData()) .. ")") end
end
M.pushPopover = pushPopover

-- ---------------------------------------------------------------- battery detail (the hub's Pil view)

-- When the Mac came off the charger, kept across reloads; only a real AC -> battery switch sets it, so
-- after a start on battery it stays unknown rather than wrong.
local UNPLUG_KEY = "nimbstia.unpluggedAt"
local lastSource
local function trackPower()
  local ok, src = pcall(hs.battery.powerSource)
  if not ok or not src then return end
  if src == "Battery Power" then
    if lastSource and lastSource ~= src then hs.settings.set(UNPLUG_KEY, os.time()) end
  else
    hs.settings.clear(UNPLUG_KEY)
  end
  lastSource = src
end

local batt = {} -- the last reading, merged as the helpers report back; the view keeps it between refreshes
local function pushBattery()
  if pop and pop.visible then pop:js("Pulse.setBattery(" .. hs.json.encode(batt) .. ")") end
end

-- What hs.battery answers right away (IOPowerSources). nil fields stay out of the JSON.
local function batteryNow()
  local b = {}
  pcall(function()
    local pct = hs.battery.percentage()
    if not pct then return end
    local src = hs.battery.powerSource()
    b.pct = math.floor(pct + 0.5)
    b.source = src == "Battery Power" and "battery" or "ac"
    b.charging = hs.battery.isCharging() == true
    b.charged = hs.battery.isCharged() == true or (src == "AC Power" and not b.charging and b.pct >= 99)
    local left = hs.battery.timeRemaining() -- minutes; -1 while macOS is still estimating, -2 on AC
    if type(left) == "number" and left > 0 and b.source == "battery" then b.remaining = math.floor(left) end
    local full = hs.battery.timeToFullCharge()
    if type(full) == "number" and full > 0 and b.charging then b.toFull = math.floor(full) end
    local cyc = hs.battery.cycles()
    if type(cyc) == "number" and cyc >= 0 then b.cycles = cyc end
    -- IOPowerSources reports MaxCapacity in mAh on Intel but as a percentage (100) on Apple silicon;
    -- ioreg's AppleRawMaxCapacity below replaces it where it exists.
    local maxC, design = hs.battery.maxCapacity(), hs.battery.designCapacity()
    if type(maxC) == "number" and type(design) == "number" and design > 0 and maxC > 100 then
      b.health = math.min(100, math.floor(maxC / design * 100 + 0.5))
    end
    local w = hs.battery.watts and hs.battery.watts() or nil
    if type(w) ~= "number" or w == 0 then
      local amp, volt = hs.battery.amperage(), hs.battery.voltage()
      if type(amp) == "number" and type(volt) == "number" then w = amp * volt / 1e6 end
    end
    if type(w) == "number" then b.watts = math.floor(w * 10 + 0.5) / 10 end
    local cond = hs.battery.healthCondition()
    if type(cond) == "string" and cond ~= "" then b.condition = cond end
  end)
  return b.pct and b or nil
end

-- ioreg's AppleSmartBattery entry: the real capacity in mAh, temperature (hundredths of a °C) and the
-- adapter's wattage. Absent on desktops, which is fine: those rows hide.
local function parseIoreg(out)
  local num = function(k) return tonumber((out or ""):match('"' .. k .. '" = (%d+)')) end
  local r = {}
  local raw, design = num("AppleRawMaxCapacity"), num("DesignCapacity")
  if raw and design and design > 0 then r.health = math.min(100, math.floor(raw / design * 100 + 0.5)) end
  local t = num("Temperature")
  if t and t > 0 then r.temp = math.floor(t / 10 + 0.5) / 10 end
  r.cycles = num("CycleCount")
  r.adapterW = tonumber((out or ""):match('"AdapterDetails" = {[^}]-"Watts"=(%d+)'))
  return r
end

-- "{ sec = 1702200000, usec = 1 } Mon Dec 11 …" per line: boot time, then wake time (0 = never slept).
local function parseSysctl(out)
  local secs = {}
  for line in (out or ""):gmatch("[^\n]+") do local v = tonumber(line:match("sec = (%d+)")); if v then table.insert(secs, v) end end
  return secs[1], (secs[2] and secs[2] > 0) and secs[2] or nil
end

-- Energy impact per app from top's second sample (the first one has no deltas). Helpers count towards
-- their app: by pid when macOS knows the process as an app, else by name ("Google Chrome He…" -> Chrome).
local function parseTop(out)
  local lines, start = {}, nil
  for line in (out or ""):gmatch("[^\n]+") do
    table.insert(lines, line)
    if line:match("^%s*PID%s+COMMAND") then start = #lines end
  end
  local rows = {}
  if not start then return rows end
  for i = start + 1, #lines do
    local pid, cmd, power = lines[i]:match("^%s*(%d+)%s+(.-)%s+([%d%.,]+)%s*$")
    if pid then table.insert(rows, { pid = tonumber(pid), cmd = cmd, power = tonumber((power:gsub(",", "."))) or 0 }) end
  end
  return rows
end

local function energyApps(rows)
  local apps = {}
  pcall(function()
    for _, a in ipairs(hs.application.runningApplications()) do
      local n = a:name()
      if n and n ~= "" and a:bundleID() then table.insert(apps, { name = n, bid = a:bundleID() }) end
    end
  end)
  local function resolve(r)
    local ok, app = pcall(hs.application.applicationForPID, r.pid)
    if ok and app and app:bundleID() and app:name() then return app:name(), app:bundleID() end
    -- top cuts names at 16 characters: drop a helper suffix, even a cut one ("Code Helper (Re", "Chrome He")
    local n = r.cmd:gsub("%s+Helper.*$", ""):gsub("%s+H[elpr]*$", ""):gsub("%s+%(.*$", ""):gsub("%s+WebView$", "")
    for _, a in ipairs(apps) do if a.name == n then return a.name, a.bid end end
    if #n >= 4 then
      for _, a in ipairs(apps) do
        if a.name:sub(1, #n) == n or n:sub(1, #a.name) == a.name then return a.name, a.bid end
      end
    end
    return n, nil
  end
  local groups, list = {}, {}
  for _, r in ipairs(rows) do
    if r.power > 0 then
      local name, bid = resolve(r)
      local g = groups[name]
      if not g then g = { name = name, bid = bid, power = 0 }; groups[name] = g; table.insert(list, g) end
      g.power = g.power + r.power
    end
  end
  table.sort(list, function(a, b) return a.power > b.power end)
  local out = {}
  for i = 1, math.min(8, #list) do
    local g = list[i]
    table.insert(out, { name = g.name, power = math.floor(g.power * 10 + 0.5) / 10, icon = g.bid and Panel.appIcon(g.bid) or nil })
  end
  return out
end

-- One refresh of the Pil view. The hub asks every 10 s while the view is open; a run still going (top
-- takes about two seconds) makes the next ask a no-op, so runs never overlap.
local battBusy, battStarted = false, 0
function M.fetchBattery()
  if battBusy and os.time() - battStarted < 20 then return end
  battBusy, battStarted = true, os.time()
  local now = batteryNow()
  local prev = batt
  batt = now or { none = true }
  -- the slower readings stay on screen until their helper answers again
  for _, k in ipairs({ "health", "temp", "adapterW", "bootAt", "wokeAt", "apps" }) do if batt[k] == nil then batt[k] = prev[k] end end
  if now and prev.health and not now.health then batt.health = prev.health end
  batt.unpluggedAt = now and now.source == "battery" and hs.settings.get(UNPLUG_KEY) or nil
  batt.now = os.time()
  batt.appsBusy = true
  pushBattery()
  if now then
    Keep.task("/usr/sbin/ioreg", function(_, out)
      local r = parseIoreg(out)
      for k, v in pairs(r) do batt[k] = v end
      pushBattery()
    end, { "-rn", "AppleSmartBattery" })
  end
  Keep.task("/usr/sbin/sysctl", function(_, out)
    local boot, wake = parseSysctl(out)
    batt.bootAt = boot
    batt.wokeAt = wake or state.wokeAt
    pushBattery()
  end, { "-n", "kern.boottime", "kern.waketime" })
  local started = Keep.task("/usr/bin/top", function(code, out)
    battBusy = false
    batt.appsBusy = nil
    if code == 0 then batt.apps = energyApps(parseTop(out)) elseif not batt.apps then batt.apps = {} end
    batt.now = os.time()
    pushBattery()
  end, { "-l", "2", "-s", "1", "-o", "power", "-stats", "pid,command,power", "-n", "12" })
  if not started then battBusy = false; batt.appsBusy = nil; batt.apps = batt.apps or {}; pushBattery() end
end
M._parseTop, M._parseIoreg, M._parseSysctl, M._energyApps = parseTop, parseIoreg, parseSysctl, energyApps -- exposed for tests

-- ---------------------------------------------------------------- shortcut manager (the hub's Kısayollar view)

local function keyResult(res)
  if pop and pop.visible then pop:js("Pulse.keyResult(" .. hs.json.encode(res) .. ")") end
end
local function keyLabel(id) local d = Keys and Keys.defs and Keys.defs[id]; return d and d.label or id end

-- keyCapture: the next combo is read in Lua (keys.lua), never in the page, so a shortcut that is bound
-- right now (⌃V, ⌘.) can be captured too. A combo another shortcut uses comes back as a conflict; the
-- page then offers "Yine de Ata" (keySet with force: the other one is unassigned) or "Vazgeç".
onKeyMessage = function(msg)
  if not Keys or not Keys.set then return end
  local a, id = msg.action, type(msg.id) == "string" and msg.id or nil
  if a == "keyCapture" and id and Keys.defs[id] then
    Keys.capture(function(r)
      if r.cancel then return keyResult({ id = id, cancel = true, timeout = r.timeout }) end
      if r.clear then Keys.set(id, false); return keyResult({ id = id, done = true }) end
      if r.spec == Keys.spec(id) then return keyResult({ id = id, done = true }) end
      local other = Keys.conflict(id, r.spec)
      if other then
        return keyResult({ id = id, spec = r.spec, keys = r.keys, conflict = { id = other, label = keyLabel(other) } })
      end
      Keys.set(id, r.spec)
      keyResult({ id = id, done = true, keys = r.keys })
    end)
  elseif a == "keyCancel" then
    Keys.cancelCapture()
  elseif a == "keySet" and id then
    local spec = type(msg.spec) == "string" and msg.spec or false
    local ok, other = Keys.set(id, spec, msg.force == true)
    if ok then keyResult({ id = id, done = true })
    elseif other then keyResult({ id = id, spec = spec, keys = Keys.display(spec), conflict = { id = other, label = keyLabel(other) } }) end
  elseif a == "keyReset" and id then
    Keys.reset(id); keyResult({ id = id, done = true })
  elseif a == "keyResetAll" then
    Keys.resetAll(); keyResult({ done = true })
  end
end

-- Right under the menu bar icon, kept inside the screen.
local function popPosition(_, w, h)
  local f = bar and bar:frame()
  local screen = hs.screen.mainScreen()
  if f then
    for _, sc in ipairs(hs.screen.allScreens()) do
      local sf = sc:fullFrame()
      if f.x >= sf.x and f.x < sf.x + sf.w and f.y >= sf.y and f.y < sf.y + sf.h then screen = sc; break end
    end
  end
  local sf = screen:frame()
  local x = f and (f.x + f.w / 2 - w / 2) or (sf.x + sf.w - w - 8)
  x = math.max(sf.x + 4, math.min(x, sf.x + sf.w - w - 4))
  -- a little below the menu bar, like Control Center, not glued to it
  return { x = x, y = sf.y + 8, w = w, h = math.min(h, sf.h - 12) }
end

local function onPopMessage(p, msg)
  local a = msg.action
  local function after(fn, sec) p:hide(false); Keep.after(sec or 0.12, fn) end
  if a == "size" and tonumber(msg.h) then
    p:resize(math.floor(tonumber(msg.h)))
  elseif a == "tool" then
    for _, t in ipairs(TOOLS) do
      if t.id == msg.id and t.ok() then after(t.run, t.delay) end
    end
  elseif a == "check" then
    M.check(true)
  elseif a == "procs" then
    M.fetchProcs()
  elseif a == "battery" then
    M.fetchBattery()
  elseif type(a) == "string" and a:match("^key") then
    onKeyMessage(msg)
  elseif a == "sys" then
    local targets = {
      battery = function() hs.urlevent.openURL("x-apple.systempreferences:com.apple.Battery-Settings.extension") end,
      disk = function() hs.urlevent.openURL("x-apple.systempreferences:com.apple.settings.Storage") end,
      activity = function() hs.application.launchOrFocusByBundleID("com.apple.ActivityMonitor") end,
    }
    if targets[msg.id] then after(targets[msg.id]) end
  elseif a == "diskScan" then
    DiskCare.scan(false)
  elseif a == "diskClean" and type(msg.ids) == "table" then
    DiskCare.clean(msg.ids)
  elseif a == "vpn" then
    if msg.v == "profile" then
      local names = Vpn.profiles()
      if #names > 0 and not state.vpnBusy then after(function() askProfile(names) end) end
    else M.vpn(msg.v == "connect") end
  elseif a == "forti" then
    after(function() hs.application.launchOrFocusByBundleID("com.fortinet.FortiClient") end)
  elseif a == "fold" then
    hs.settings.set("nimbstia.portsFolded", msg.v == true)
  elseif a == "port" and tonumber(msg.port) then
    local port = tonumber(msg.port)
    local hit
    for _, x in ipairs(state.ports or {}) do if x.port == port then hit = x end end
    if hit and msg.v == "open" then
      after(function() hs.urlevent.openURL("http://localhost:" .. port) end)
    elseif hit and msg.v == "stop" then
      if tonumber(msg.instance) ~= hit.pid then
        hs.alert.show("Sunucu değişti · liste yenilendi", 2)
        M.fetchPorts()
      else stopServer(hit) end
    end
  elseif a == "awakeFor" and type(msg.minutes) == "number" then
    M.toggleAwake(msg.minutes)
  elseif a == "saverStyle" then
    Saver.chooseStyle(msg.style)
  elseif a == "saverClock" then
    Saver.setClock(msg.enabled)
  elseif a == "saverHub" then
    Saver.setMatchHub(msg.enabled)
  elseif a == "saverGallery" then
    p:js("Pulse.setGallery(" .. hs.json.encode(Saver.previews(msg.ids)) .. ")")
  elseif a == "saverIdle" then
    Saver.configureIdle(msg.minutes, Config.saverIdleMinutes)
    pushPopover()
  elseif a == "toggle" then
    if msg.id == "awake" then return M.toggleAwake()
    elseif msg.id == "mic" then return M.toggleMic()
    elseif msg.id == "lock" then
      after(hs.caffeinate.lockScreen, 0.2)
      return
    elseif msg.id == "saver" then
      after(Saver.start, 0.3)
      return
    end
    pushPopover()
  elseif a == "theme" and (msg.v == "auto" or msg.v == "light" or msg.v == "dark") then
    Panel.setTheme(msg.v)
    p:js(Panel.themeJS())
    pushPopover()
  elseif a == "url" and type(msg.url) == "string" and msg.url:match("^https://") then
    after(function() hs.urlevent.openURL(msg.url) end)
  elseif a == "console" then
    after(function() hs.openConsole() end)
  elseif a == "update" then
    Update.apply() -- the hub stays open: it shows the progress, then the reload closes it
  elseif a == "reload" then
    if Update.updating() then hs.alert.show("Güncelleme sürüyor", 1.5); return end
    if not Update.canReload() then hs.alert.show(Update.blockedBy(), 2); return end
    after(function() if Update.canReload() then hs.reload() end end, 0.14)
  end
end

function M._periodicCheck()
  if M.away then return end
  local open = pop and pop.visible
  if not open and not state.unverified and hs.battery.powerSource() == "Battery Power"
    and os.time() - (state.checkedAt or 0) < CHECK_EVERY * 4 - 5 then return end
  M.check(false)
end

function M.togglePopover() if pop then pop:toggle() end end

-- ---------------------------------------------------------------- start

function M.start(help)
  M.help = help
  bar = hs.menubar.new(true, "nimbstia.status")
  bar:setIcon(glyph(), true)
  pop = Panel.new({
    name = "pulse", html = HOME .. "/.hammerspoon/pulstia.html", w = POP_W, h = 560,
    position = popPosition, onMessage = onPopMessage,
    onShow = function(p)
      cpuLoad() -- start a CPU sample; the push a second later shows the load over that second
      Keep.after(1.2, function() if pop and pop.visible then pushPopover() end end)
      p:js("Pulse.open(" .. hs.json.encode(popoverData()) .. ")")
      M.fetchPorts()
      DiskCare.readSpace(function(new) if new then pushPopover() end end)
      if M.pollClaudeSoon then M.pollClaudeSoon() end
      Update.check(false)
    end,
  })
  M.popover = pop
  Update.start(function() if pop and pop.visible then pushPopover() end end)
  Panel.onThemeChange = function()
    if UIStyle then UIStyle.refresh() end
    pushPopover()
  end
  -- Disk Temizliği: a weekly scan (and one when space runs low); its notification opens the hub on that view.
  DiskCare.onChange = function() pushPopover() end
  DiskCare.start(function()
    if not pop.visible then pop:show() end
    Keep.after(0.25, function() if pop.visible then pop:js("Pulse.go('disk')") end end)
  end)
  bar:setClickCallback(function() pop:toggle() end)
  render()
  M.check(false)
  -- Nobody looks at the dot while the screen sleeps or is locked: no checks then, one right after. On battery with
  -- the hub closed every fourth round is enough; a network change still asks at once.
  if DEV then M.timer = hs.timer.doEvery(CHECK_EVERY, M._periodicCheck) end
  -- Git history and PRs are consumed exclusively by Repostia, which refreshes on open.
  M.statsTimer = hs.timer.doEvery(900, function()
    if Projects and Projects.panel and Projects.panel.visible then M.fetchDevStats(false) end
  end)
  -- Follow Claude usage right away instead of waiting for the next tick: older Claude Code rewrites
  -- ~/.claude.json, newer ones go through statusline.sh → ~/.claude/cache/rate-limits.json.
  local function claudeChanged()
    if not pop.visible then return end
    if M.claudeTimer then M.claudeTimer:stop() end
    M.claudeTimer = hs.timer.doAfter(0.3, pushPopover)
  end
  -- Optional files may not exist on first launch. Opening the hub always reads them again.
  local function watch(path, cb)
    if not hs.fs.attributes(path) then return end
    local ok, watcher = pcall(function() return hs.pathwatcher.new(path, cb):start() end)
    if ok then return watcher end
  end
  M.claudeWatch = watch(HOME .. "/.claude.json", claudeChanged)
  -- statusline.sh replaces the file with mv, so watch the directory and filter by name.
  M.rateLimitWatch = watch(HOME .. "/.claude/cache", function(paths)
    for _, p in ipairs(paths) do
      if p:match("/rate%-limits%.json$") then return claudeChanged() end
    end
  end)
  -- While the hub is open its numbers follow the clock too (a limit window that resets, "2 dk önce").
  M.hubTick = hs.timer.doEvery(30, function()
    if pop.visible then M.fetchPorts() end
  end)
  -- Live Claude limits: every few minutes, and at once when the hub opens on a reading older than a minute.
  local pollMin = tonumber(Config.claudeUsageMinutes) or 5
  if pollMin > 0 then
    local function claudePolled() if pop.visible then pushPopover() else noteClaude(); render() end end
    M.claudePoll = hs.timer.doEvery(pollMin * 60, function() Claude.poll(claudePolled) end)
    Keep.after(3, function() Claude.poll(claudePolled) end)
    M.pollClaudeSoon = function()
      if not Claude.lastPoll or os.time() - Claude.lastPoll > 60 then Claude.poll(claudePolled) end
    end
  end
  -- Uyanık Tut survives a reload; on battery it lets go at the floor.
  restoreAwake()
  trackPower()
  Keep.task("/usr/sbin/sysctl", function(_, out) M.bootAt = parseSysctl(out) end, { "-n", "kern.boottime" })
  M.batteryWatch = hs.battery.watcher.new(function() trackPower(); checkAwakeLimits() end):start()
  -- a rebinding in the hub (or anywhere) shows at once: tool tiles and the shortcut list
  if Keys then Keys.onChange = function() pushPopover() end end
  checkAwakeLimits()
  Saver.watchIdle(Config.saverIdleMinutes)
  -- Re-check right away after wake or a network change instead of waiting for the next tick.
  M.wake = hs.caffeinate.watcher.new(function(ev)
    if ev == hs.caffeinate.watcher.systemWillSleep then
      invalidateCheck()
    elseif ev == hs.caffeinate.watcher.systemDidWake then
      M.away = false
      invalidateCheck()
      checkAwakeLimits()
      scheduleAwake()
      state.wokeAt = os.time() -- the Pil view's "Son uyanma" when sysctl has no kern.waketime
      Keep.after(4, function() M.check(false) end)
    elseif ev == hs.caffeinate.watcher.screensDidSleep or ev == hs.caffeinate.watcher.screensDidLock then
      M.away = true
    elseif ev == hs.caffeinate.watcher.screensDidWake or ev == hs.caffeinate.watcher.screensDidUnlock then
      if M.away then M.away = false; M.check(false) end
    end
  end):start()
  if DEV then
    M.net = hs.network.configuration.open()
    M.net:setCallback(function()
      invalidateCheck()
      Keep.cancel(M.netDelay)
      M.netDelay = Keep.after(2, function() vpnName = nil; M.check(false) end)
    end)
    M.net:monitorKeys({ "State:/Network/Global/IPv4", "State:/Network/Global/IPv6" })
    M.net:start()
  end
  M.audio = hs.audiodevice.watcher
  M.audio.setCallback(function() render() end)
  M.audio.start()
  M.started = true
end

M.render = render
M._menuTooltip = menuTooltip
M._popoverData = popoverData -- exposed for tests
function M.githubData() return githubData and githubData() or nil end
-- What Repostia's strip shows before the first result: still counting, or why it failed.
function M.githubStatus()
  return { status = devStatsErr and "error" or "pending", error = devStatsErr }
end
function M.iconFrame() return bar and bar:frame() end
M.state = state
M._restoreAwake, M._checkAwakeLimits = restoreAwake, checkAwakeLimits
M._health, M._onPopMessage = health, onPopMessage
return M
