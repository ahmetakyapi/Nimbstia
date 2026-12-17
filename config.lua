-- Settings with safe defaults. Put your own values in config.local.lua (git-ignored):
--
--   return {
--     jiraBase = "https://your-company.atlassian.net/browse/",
--     devCheck = { name = "DEV", host = "10.0.0.10", port = 22 },
--   }
--
-- Every key is optional; features that need a missing value hide themselves.
local HOME = os.getenv("HOME")

local C = {
  -- Interface language of the panels and the hub: "tr" (default) or "en".
  language = "tr",
  -- ⌃⌥J opens "<jiraBase><KEY-123>". nil = the shortcut tells you to set it.
  jiraBase = nil,
  -- Status menu reachability check over the VPN: { name, host, port }. nil = no VPN/DEV indicator.
  devCheck = nil,
  -- Where screenshots (⌘.) are saved; the clipboard panel lists this folder too.
  screenshotDir = HOME .. "/Documents/Screenshots",
  -- Where Clipstia's screen recordings (⌘., then V) are saved.
  recordingDir = HOME .. "/Movies/Nimbstia",
  -- Where Pastia's İndir (⌘D on a copied link, ⌃⌥D for the browser tab) saves videos.
  downloadDir = HOME .. "/Downloads",
  -- A recording someone forgot stops itself after this many minutes.
  recordMaxMinutes = 30,
  -- A soft sound when a recording starts and when it is saved. false = silent.
  recordSounds = true,
  diskGauge = "free",  -- hub disk tile: "free" (space left) or "used"
  -- Keep a closed MacBook driving the external display on battery too (needs scripts/clamshell-setup.sh).
  batteryClamshell = false,
  -- While Her Zaman Uyanık is on, ask every this many hours whether it is still needed. 0 = never.
  awakeRemindHours = 2,
  -- Start the screen saver by itself after this many idle minutes. nil = only from the hub.
  saverIdleMinutes = nil,
  -- Ask Claude for the plan usage every this many minutes (with the sign-in Claude Code already has;
  -- the token is never stored). 0 = only what Claude Code itself writes after each answer.
  claudeUsageMinutes = 5,
  -- How dark the screen around a screenshot / recording selection gets, in percent (0 = not at all, max 80).
  captureDim = 30,
}

-- Hand-edited overrides do not pass through bin/setup.py. Isolate invalid keys before
-- loading modules so one malformed field cannot take down the entire menu.
local function valid(k, v)
  if C[k] ~= nil and type(v) ~= type(C[k]) then return false end
  if k == "devCheck" then
    if type(v) ~= "table" or type(v.host) ~= "string" or not v.host:match("^[%w:][%w_.:%%-]*$") then return false end
    if v.vpn ~= nil then
      if type(v.vpn) ~= "table" then return false end
      for _, key in ipairs({ "client", "service", "profile" }) do
        if v.vpn[key] ~= nil and type(v.vpn[key]) ~= "string" then return false end
      end
    end
    if (v.title and type(v.title) ~= "string") or (v.name and type(v.name) ~= "string") then return false end
    local port = v.port == nil and 22 or tonumber(v.port)
    return port and port >= 1 and port <= 65535 and port % 1 == 0
  elseif k == "hotkeys" then return type(v) == "table"
  elseif k == "awakeBatteryFloor" then return type(v) == "number" and v >= 5 and v <= 50
  elseif k == "captureDim" then return v >= 0 and v <= 80
  elseif k == "claudeUsageMinutes" then return type(v) == "number" and (v == 0 or v >= 1) and v < math.huge
  elseif k == "saverIdleMinutes" or k == "awakeRemindHours" or k == "awakeMaxHours" or k == "diskCareDays" or k == "diskLowGB" then
    return type(v) == "number" and v >= 0 and v < math.huge
  elseif k == "jiraBase" or k == "githubOrg" then return type(v) == "string"
  elseif k == "jiraProjects" then
    if type(v) ~= "table" then return false end
    for _, key in ipairs(v) do if type(key) ~= "string" then return false end end
  elseif k == "screenshotDir" or k == "recordingDir" or k == "downloadDir" then return v:match("^/.+") ~= nil
  elseif k == "recordMaxMinutes" then return v >= 1 and v < math.huge
  elseif k == "language" then return v == "tr" or v == "en"
  elseif k == "diskGauge" then return v == "free" or v == "used"
  elseif k == "updateCheck" then return type(v) == "boolean"
  elseif k == "ytDlpPath" then return type(v) == "string" and v:match("^/.+") ~= nil
  end
  return true
end

local path = HOME .. "/.hammerspoon/config.local.lua"
if hs.fs.attributes(path) then
  local ok, local_ = pcall(dofile, path)
  if ok and type(local_) == "table" then
    for k, v in pairs(local_) do
      if valid(k, v) then C[k] = v
      else print("config.local.lua: invalid value for " .. tostring(k) .. ", using default") end
    end
  else
    print("config.local.lua could not be loaded: " .. tostring(local_))
  end
end

return C
