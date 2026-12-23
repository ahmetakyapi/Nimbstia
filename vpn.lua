-- VPN clients the hub's Connect / Disconnect button can drive (config: devCheck.vpn = { client, service, profile }).
-- The service, the route and the TCP target are distinct signals. A failed lookup is not a disconnect.
--   forticlient            FortiTray's own "Connect to <profile>" item (fortiConnect below; it holds the saved login)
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

local function plain(s) return (s:gsub('^[%s"“”]+', ""):gsub('[%s"“”…]+$', "")):lower() end

-- The connection picked in the hub when FortiClient has several, and the names seen in its menu last time.
local K_CHOSEN, K_NAMES = "nimbstia.vpnProfile", "nimbstia.vpnProfiles"
function M.choose(name) hs.settings.set(K_CHOSEN, name) end
function M.profiles()
  local t = hs.settings.get(K_NAMES)
  return type(t) == "table" and t or {}
end

-- Which of several connections is meant: the one picked in the hub, else the config's profile or service, else the only
-- one whose name is a word of the card's title ("Nar VPN" → Nar), else the macOS service's namesake, else the only
-- one there is. nil when that does not settle it: a wrong one is never picked. names → name.
function M.fortiName(names, dev, service)
  local function same(want)
    if type(want) ~= "string" or want == "" then return nil end
    for _, n in ipairs(names) do if plain(n) == plain(want) then return n end end
  end
  local hit = same(hs.settings.get(K_CHOSEN)) or same(vpnCfg(dev).profile)
  if hit then return hit end
  if vpnCfg(dev).profile then return nil end
  hit = same(M.service(dev))
  if hit then return hit end
  local title = " " .. plain(type(dev) == "table" and type(dev.title) == "string" and dev.title or ""):gsub("[%s%-_·]+", " ") .. " "
  local found = 0
  for _, n in ipairs(names) do
    if title:find(" " .. plain(n):gsub("[%s%-_·]+", " ") .. " ", 1, true) then hit, found = n, found + 1 end
  end
  if found == 1 then return hit end
  return same(service) or #names == 1 and names[1] or nil
end

-- What FortiTray's menu offers. items: { title, el } per entry → { names, byName, active }
function M.fortiMenu(items)
  local r = { names = {}, el = {} }
  for _, it in ipairs(items) do
    local name = it.title:match("^Connect to%s+(.+)$")
    if name then
      name = name:gsub('^["“]', ""):gsub('["”]$', "")
      if not r.el[name] then table.insert(r.names, name); r.el[name] = it.el end
    else
      local on = it.title:match("^Disconnect%s*(.*)$")
      if on then r.active = on:gsub("^from%s+", "") end
    end
  end
  return r
end

-- FortiClient's own window. With several connections, or without a saved password, a click in the menu only opens
-- it: a list with one Connect per connection, or a login form with one. nodes: { role, text, el, off } in reading
-- order. Returns the button to press, or nil and why: "password" (yours to type), "choose" (another connection is
-- selected), "none" (no button there yet).
local CONNECT = { connect = true, ["bağlan"] = true, ["baĞlan"] = true }
function M.fortiButton(nodes, profile, names)
  local others, buttons, here, seen, other, match, empty = {}, {}, false, false, false, nil, false
  for _, n in ipairs(names or {}) do if not profile or plain(n) ~= plain(profile) then others[plain(n)] = true end end
  for _, n in ipairs(nodes) do
    local text = plain(n.text or "")
    if n.role == "AXButton" and CONNECT[text] then
      if not n.off then
        table.insert(buttons, n)
        if here and not match then match = n end
      end
    elseif n.secure then empty = empty or n.empty
    elseif profile and text == plain(profile) then here, seen = true, true
    elseif others[text] then here, other = false, true end
  end
  if #buttons == 0 then return nil, empty and "password" or "none" end
  if #buttons == 1 and empty then return nil, "password" end
  if match then return match end
  if #buttons == 1 and (seen or not other) then return buttons[1] end
  return nil, "choose"
end

local lastPress = 0
-- One look at that window; presses Connect when it is clear which. Returns "pressed", "password", "choose" or "none".
function M.fortiWindow(dev, service)
  local app = hs.application.get("com.fortinet.FortiClient")
  if not app then return "none" end
  local now = hs.timer.secondsSinceEpoch()
  if now - lastPress < 3 then return "none" end
  local ok, result = pcall(function()
    local root = hs.axuielement.applicationElementForPID(app:pid())
    root:setAttributeValue("AXManualAccessibility", true) -- the window is a web page: without this it reads as empty
    local nodes, left = {}, 1500
    local function walk(e, depth)
      if left <= 0 or depth > 40 or hs.timer.secondsSinceEpoch() - now > 1.5 then return end
      left = left - 1
      local role = e:attributeValue("AXRole")
      if role == "AXTextField" and e:attributeValue("AXSubrole") == "AXSecureTextField" then
        table.insert(nodes, { role = role, secure = true, empty = e:attributeValue("AXNumberOfCharacters") == 0 }) -- never its text
      elseif role == "AXButton" or role == "AXStaticText" or role == "AXPopUpButton" or role == "AXComboBox" then
        local text
        for _, k in ipairs(role == "AXButton" and { "AXTitle", "AXDescription" } or { "AXValue", "AXTitle" }) do
          local v = e:attributeValue(k)
          if type(v) == "string" and v ~= "" then text = v; break end
        end
        table.insert(nodes, { role = role, text = text, el = e, off = e:attributeValue("AXEnabled") == false })
      end
      if role ~= "AXStaticText" then
        for _, c in ipairs(e:attributeValue("AXChildren") or {}) do walk(c, depth + 1) end
      end
    end
    for _, w in ipairs(root:attributeValue("AXWindows") or {}) do walk(w, 1) end
    local names = M.profiles()
    local button, why = M.fortiButton(nodes, M.fortiName(names, dev, service), names)
    if not button then return why end
    lastPress = now
    button.el:performAction("AXPress")
    return "pressed"
  end)
  if not ok then print("vpn: FortiClient window: " .. tostring(result)); return "none" end
  return result
end

-- FortiClient's tunnel only starts when FortiTray opens the session (it holds the saved login);
-- "scutil --nc start" alone brings the extension up and it exits at once. So press "Connect to <profile>" in
-- FortiTray's menu bar menu through Accessibility. A press can report a timeout although the click arrived (the
-- app answers only when its menu or login window is done), so its result says nothing: the service does.
-- done(pressed, message, names) runs once; names: several connections and no way to tell which one is meant.
function M.fortiConnect(dev, service, done)
  local finished = false
  local function finish(ok, msg, names) if not finished then finished = true; done(ok, msg, names) end end
  if hs.accessibilityState() == false then return finish(false, "Hammerspoon için Erişilebilirlik izni kapalı") end
  local tray
  for _, a in ipairs(hs.application.runningApplications()) do
    if (a:bundleID() or ""):match("^com%.fortinet%..*[Tt]ray") or a:name() == "FortiTray" then tray = a; break end
  end
  if not tray then return finish(false) end
  local item
  local function collect(menu, out, depth, under)
    for _, m in ipairs(menu:attributeValue("AXChildren") or {}) do
      local title = m:attributeValue("AXTitle")
      if type(title) == "string" and title ~= "" then
        -- "Connect to ▸ Nar / Home": the names can also be a submenu
        table.insert(out, { title = under and "Connect to " .. title or title, el = m })
      end
      local sub = depth < 2 and (m:attributeValue("AXChildren") or {})[1]
      if sub then collect(sub, out, depth + 1, type(title) == "string" and title:match("^Connect[%a%s]*…?$") ~= nil) end
    end
    return out
  end
  local tries = 0
  local step
  local function guarded() -- an app that quits half way must not leave the button on "Bağlanıyor…"
    local ok, err = pcall(step)
    if not ok then print("vpn: FortiTray: " .. tostring(err)); finish(false) end
  end
  function step()
    tries = tries + 1
    if not item then
      local extras = hs.axuielement.applicationElementForPID(tray:pid()):attributeValue("AXExtrasMenuBar")
      item = extras and (extras:attributeValue("AXChildren") or {})[1]
      if item then item:performAction("AXPress") end
    end
    local menu = item and (item:attributeValue("AXChildren") or {})[1]
    local items = menu and collect(menu, {}, 1) or {}
    if #items == 0 then
      if tries < 20 then return Keep.after(0.1, guarded) end
      if menu then menu:performAction("AXCancel") end
      return finish(false)
    end
    local offer = M.fortiMenu(items)
    if #offer.names > 0 and not offer.active then hs.settings.set(K_NAMES, offer.names) end
    if offer.active then menu:performAction("AXCancel"); return finish(true) end
    local name = M.fortiName(offer.names, dev, service)
    if name then offer.el[name]:performAction("AXPress"); return finish(true) end
    menu:performAction("AXCancel")
    finish(false, nil, #offer.names > 0 and offer.names or nil)
  end
  guarded()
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
