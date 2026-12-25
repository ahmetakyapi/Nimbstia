-- Live Claude usage: the token comes from Claude Code's keychain item, is sent only to Claude's usage
-- endpoint, and the answer feeds M.usage(). No real keychain, network or files.
assert(not hs, "run in standalone Lua")
local HOME = os.tmpname(); os.remove(HOME); os.execute("mkdir -p '" .. HOME .. "'")
local realGetenv = os.getenv
os.getenv = function(k) if k == "HOME" then return HOME end return realGetenv(k) end
local secret, sent, httpCb, ran = nil, nil, nil, 0
local function decode(s)
  -- tiny JSON subset decoder for the fixtures below
  local f = load("return " .. s:gsub('"([%w_]+)"%s*:', '["%1"]='):gsub("%[", "{", 0))
  return f and f()
end
hs = {
  fs = { attributes = function() return nil end },
  json = { decode = function(s) local t = decode(s); if not t then error("bad json") end; return t end, read = function() end },
  http = { asyncGet = function(url, headers, cb) sent = { url = url, headers = headers }; httpCb = cb end },
  timer = { doAfter = function() return { stop = function() end } end, secondsSinceEpoch = os.time },
  task = { new = function(path, cb, a3, a4)
    local args = type(a3) == "table" and a3 or a4
    assert(path == "/usr/bin/security" and args[1] == "find-generic-password")
    ran = ran + 1
    return { start = function() cb(secret and 0 or 44, secret or "", "") return true end, isRunning = function() return false end }
  end },
  settings = { get = function() end, set = function() end },
}
-- the sign-in must never be written to a file, not even for a moment
os.tmpname = function() error("the keychain answer goes to a temporary file") end
hs.task.new = dofile("tests/shim.lua")(hs.task.new)
local Claude = require("claude")
local changed = 0
-- not signed in: nothing is requested
Claude.poll(function() changed = changed + 1 end)
assert(ran == 1 and not sent and Claude.pollStatus == "noLogin" and Claude.usage() == nil)
-- expired token: skipped, never refreshed
secret = '{"claudeAiOauth":{"accessToken":"old","expiresAt":' .. (os.time() - 10) * 1000 .. '}}'
Claude.poll()
assert(not sent and Claude.pollStatus == "expired")
-- signed in: one request to the usage endpoint with the bearer token
secret = '{"claudeAiOauth":{"accessToken":"tok-1","expiresAt":' .. (os.time() + 3600) * 1000 .. '}}'
Claude.poll(function() changed = changed + 1 end)
assert(sent.url == "https://api.anthropic.com/api/oauth/usage" and sent.headers.Authorization == "Bearer tok-1")
Claude.poll() -- a second poll while one is in flight is ignored
assert(ran == 3)
httpCb(200, '{"five_hour":{"utilization":12.0,"resets_at":"2099-01-01T10:00:00+00:00"},"seven_day":{"utilization":39.0,"resets_at":"2099-01-03T10:00:00+00:00"}}')
assert(changed == 1 and Claude.pollStatus == "ok")
local u = Claude.usage()
assert(u and #u.limits == 2 and u.limits[1].weekly and u.limits[1].percent == 39 and u.limits[2].session and u.limits[2].percent == 12)
assert(u.fetchedAt and math.abs(u.fetchedAt - os.time()) <= 1)
-- a failed request keeps the last reading
Claude.poll(); httpCb(429, "")
assert(Claude.pollStatus == 429 and #Claude.usage().limits == 2)
os.execute("rm -rf '" .. HOME .. "'")
print("Claude live usage: keychain token, expiry, single flight, endpoint answer and failure OK")
