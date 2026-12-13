-- VPN clients the hub's Connect / Disconnect button can drive (config: devCheck.vpn = { client, service, profile }).
-- The service, the route and the TCP target are distinct signals. A failed lookup is not a disconnect.
--   forticlient            FortiTray's own "Connect to <profile>" item (status.lua, it holds the saved login)
--   wireguard/openvpn/system  scutil --nc start|stop "<service>" (status.lua's existing path)
--   tailscale              the CLI inside Tailscale.app: up / down (uses the signed-in account)
--   tunnelblick            AppleScript: connect / disconnect "<profile>"
--   cisco/globalprotect/nordvpn  open the app: they take credentials or SSO themselves, nothing to automate safely
--   none                   no button
-- `python3 bin/setup.py detect` lists the clients and service names on a Mac.
local M = {}
local Keep = require("keep")

-- Called once both service status and route are from the same check. nil means
-- unknown: keep the last confirmed state without announcing a transition.
function M.link(status, iface, hasService)
  local tunnel = iface and (iface:match("^utun%d+$") or iface:match("^ppp%d+$")
    or iface:match("^ipsec%d+$") or iface:match("^tun%d+$") or iface:match("^tap%d+$"))
  if status == "Connected" then
    if not iface then return true, "Rota Belirsiz" end
    if not tunnel then return true, "Rota Farklı" end
    return true
  end
  if status == "Connecting" or status == "Disconnecting" or status == "Reasserting" then
    return nil, "Doğrulanıyor…"
  end
  if status == "Disconnected" then
    if tunnel then return nil, "Durum Belirsiz" end
    return false
  end
  if tunnel then return true end
  if not iface or hasService then return nil, "Durum Belirsiz" end
  return false
end

local APPS = {
  forticlient = { name = "FortiClient", bid = "com.fortinet.FortiClient" },
  cisco = { name = "Cisco Secure Client", bid = "com.cisco.secureclient.gui", alt = "com.cisco.anyconnect.gui" },
  globalprotect = { name = "GlobalProtect", bid = "com.paloaltonetworks.GlobalProtect.client" },
  nordvpn = { name = "NordVPN", bid = "com.nordvpn.macos" },
  wireguard = { name = "WireGuard", bid = "com.wireguard.macos" },
  openvpn = { name = "OpenVPN Connect", bid = "org.openvpn.client.app" },
  tailscale = { name = "Tailscale", bid = "io.tailscale.ipn.macos", alt = "io.tailscale.ipn.macsys" },
  tunnelblick = { name = "Tunnelblick", bid = "net.tunnelblick.tunnelblick" },
}
M.APPS = APPS

local TAILSCALE = { "/Applications/Tailscale.app/Contents/MacOS/Tailscale", "/opt/homebrew/bin/tailscale", "/usr/local/bin/tailscale" }

local function vpnCfg(dev) return type(dev) == "table" and type(dev.vpn) == "table" and dev.vpn or {} end

-- Client id for a devCheck table. Old configs have only vpnService (or nothing): "auto" keeps the
-- behaviour they always had (status.lua finds the first VPN service, FortiClient gets the tray path).
function M.client(dev)
  local c = vpnCfg(dev).client
  if type(c) == "string" and c ~= "" then return c:lower() end
  return "auto"
end

-- The scutil service name, if the config names one.
function M.service(dev)
  local v = vpnCfg(dev)
  if type(v.service) == "string" and v.service ~= "" then return v.service end
  if type(dev) == "table" and type(dev.vpnService) == "string" then return dev.vpnService end
  return nil
end

-- How the button works: "nc" (status.lua scutil path), "forti", "cli", "script", "app" or "none".
function M.kind(dev)
  local c = M.client(dev)
  if c == "none" then return "none" end
  if c == "forticlient" then return "forti" end
  if c == "tailscale" then return "cli" end
  if c == "tunnelblick" then return "script" end
  if c == "cisco" or c == "globalprotect" or c == "nordvpn" then return "app" end
  return "nc" -- wireguard, openvpn, system, auto
end

-- Display name for the button's tooltip and the card ("FortiClient", "Tailscale"…); nil for system/auto.
function M.appName(dev)
  local a = APPS[M.client(dev)]
  return a and a.name or nil
end

local function installed(bid) return bid and hs.application.pathForBundleID(bid) ~= nil end

function M.openApp(dev)
  local a = APPS[M.client(dev)]
  if not a then return false end
  local bid = installed(a.bid) and a.bid or (installed(a.alt) and a.alt) or nil
  if not bid then return false end
  hs.application.launchOrFocusByBundleID(bid)
  return true
end

local function tailscaleBin()
  for _, p in ipairs(TAILSCALE) do
    local attr = hs.fs.attributes(p)
    if attr and attr.mode == "file" then return p end
  end
  return nil
end

-- AppleScript string literal (Tunnelblick configuration names may hold spaces and quotes).
local function asString(s) return '"' .. tostring(s):gsub("\\", "\\\\"):gsub('"', '\\"') .. '"' end

-- Run the button for the non-scutil kinds. done(ok, message) is called once; ok = nil means "handed over to
-- the app" (the card keeps polling and turns green when the user finishes signing in).
function M.run(dev, connect, done)
  done = done or function() end
  local kind = M.kind(dev)
  if kind == "app" then
    if M.openApp(dev) then done(nil, (M.appName(dev) or "VPN") .. " açıldı · bağlantıyı oradan yönetin")
    else done(false, (M.appName(dev) or "VPN uygulaması") .. " bulunamadı") end
  elseif kind == "cli" then
    local bin = tailscaleBin()
    if not bin then return done(false, "Tailscale komutu bulunamadı") end
    Keep.timedTask(30, bin, function(code, _, err)
      if code == 0 then done(true) else done(false, "Tailscale: " .. ((err or ""):match("[^\n]+") or ("çıkış " .. code))) end
    end, { connect and "up" or "down" })
  elseif kind == "script" then
    local profile = vpnCfg(dev).profile
    if type(profile) ~= "string" or profile == "" then return done(false, "Tunnelblick için profile ayarı gerekli") end
    local verb = connect and "connect" or "disconnect"
    Keep.timedTask(30, "/usr/bin/osascript", function(code)
      if code == 0 then done(true) else done(false, "Tunnelblick yanıt vermedi") end
    end, { "-e", 'tell application "Tunnelblick" to ' .. verb .. " " .. asString(profile) })
  else
    done(false, "bu istemci status.lua'da yürütülür") -- nc / forti / none never reach here
  end
end

return M
