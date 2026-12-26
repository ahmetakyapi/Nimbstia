-- Live Claude usage: the token comes from Claude Code's keychain item, is sent only to Claude's usage
-- endpoint, and the answer feeds M.usage(). No real keychain, network or files.
assert(not hs, "run in standalone Lua")
local HOME = os.tmpname(); os.remove(HOME); os.execute("mkdir -p '" .. HOME .. "'")
local realGetenv = os.getenv
os.getenv = function(k) if k == "HOME" then return HOME end return realGetenv(k) end
local secret, sent, httpCb, ran = nil, nil, nil, 0
local function decode(s)
  -- tiny JSON subset decoder for the fixtures below
  local f = load("return " .. s:gsub("%[", "{"):gsub("%]", "}"):gsub("null", "nil"):gsub('"([%w_]+)"%s*:', '["%1"]='))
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
-- two limits: the session window is called daily and comes first, the week second; numbers and reset times stay with their own row
assert(u and #u.limits == 2)
assert(u.limits[1].session and u.limits[1].label == "Günlük" and u.limits[1].percent == 12 and os.date("!%d %H", u.limits[1].resetsAt) == "01 10")
assert(u.limits[2].weekly and u.limits[2].label == "Haftalık" and u.limits[2].percent == 39 and os.date("!%d %H", u.limits[2].resetsAt) == "03 10")
assert(u.fetchedAt and math.abs(u.fetchedAt - os.time()) <= 1)
-- a failed request keeps the last reading
Claude.poll(); httpCb(429, "")
assert(Claude.pollStatus == 429 and #Claude.usage().limits == 2)
-- the endpoint also lists every limit in `limits`, the session window among them: it must not come back as a second weekly row
local function answer(body) Claude.poll(); httpCb(200, body); return Claude.usage().limits end
local FIVE = '"five_hour":{"utilization":40,"resets_at":"2099-01-01T10:00:00Z"}'
local SESSION = '{"kind":"session","group":"session","is_active":false,"percent":40,"resets_at":"2099-01-01T10:00:00Z","scope":null}'
local WEEK = '{"kind":"weekly_all","group":"weekly","is_active":true,"percent":48,"resets_at":"2099-01-03T10:00:00Z","scope":null}'
local function model(p) return '{"kind":"weekly_scoped","group":"weekly","is_active":false,"percent":' .. p .. ',"scope":{"model":{"display_name":"Fable"}}}' end
local l = answer('{' .. FIVE .. ',"limits":[' .. SESSION .. ',' .. WEEK .. ',' .. model(0) .. ']}')
assert(#l == 2 and l[1].label == "Günlük" and l[1].percent == 40 and l[2].label == "Haftalık" and l[2].percent == 48, "session listed twice")
l = answer('{"limits":[' .. model(5) .. ',' .. WEEK .. ',' .. SESSION .. ']}') -- only the list, in another order
assert(#l == 3 and l[1].session and l[1].percent == 40 and l[2].weekly and l[3].label == "Haftalık · Fable")
-- one limit keeps the full name it always had
l = answer('{"seven_day":{"utilization":39,"resets_at":"2099-01-03T10:00:00Z"}}')
assert(#l == 1 and l[1].weekly and l[1].label == "Haftalık Limit")
l = answer('{' .. FIVE .. ',"limits":[' .. SESSION .. ']}')
assert(#l == 1 and l[1].session and l[1].label == "Oturum Limiti")
-- The reading log: thousands of rows from a busy fortnight must not be read back at every look at the hub.
local NOW, store, gets = os.time(), {}, 0
local day = os.date("*t", NOW); local M0 = os.time({ year = day.year, month = day.month, day = day.day, hour = 0 })
local rows = {}
for i = 1, 1200 do rows[i] = { t = M0 - 86400 * 3 + i * 200, p = i % 90 } end -- up to 12 hours before this midnight
rows[#rows + 1] = { t = M0 - 60, p = 41 }
store["nimbstia.claudeLog"] = rows
hs.settings = { get = function(k) gets = gets + 1; return store[k] end, set = function(k, v) store[k] = v end }
package.loaded.claude = nil; Claude = require("claude")
assert(Claude.today(48) == 7, "since the last reading before midnight")
for i = 1, 50 do Claude.record(48, NOW - 50 + i); assert(Claude.today(48) == 7) end
assert(gets <= 2, "read once, not at every look: " .. gets)
assert(#store["nimbstia.claudeLog"] <= 15, "one row a day is enough: " .. #store["nimbstia.claudeLog"])
package.loaded.claude = nil; Claude = require("claude")
assert(Claude.today(50) == 9, "the same answer after a reload")
os.execute("rm -rf '" .. HOME .. "'")
print("Claude live usage: keychain token, expiry, single flight, endpoint answer, daily and weekly rows and failure OK")
