-- Claude usage for the status menu: plan limits and open Claude Code sessions, read from the files
-- Claude Code itself keeps up to date (~/.claude.json → cachedUsageUtilization, ~/.claude/sessions/*.json).
-- Those files change only when Claude Code answers, so M.poll() also asks Claude's usage endpoint
-- every few minutes (the same numbers Claude Code's /usage shows). Parsing is cached by file modification time.
local M = {}
local Keep = require("keep")

local HOME = os.getenv("HOME")
local STATE = HOME .. "/.claude.json"
local SESSIONS = HOME .. "/.claude/sessions"
-- Newer Claude Code no longer caches usage in ~/.claude.json; the status line receives it as
-- `rate_limits` and ~/.claude/hooks/statusline.sh saves it here as { fetchedAt, rate_limits }.
local RATE_LIMITS = HOME .. "/.claude/cache/rate-limits.json"

local cache = { mtime = nil, data = nil }
local live = nil -- last answer of the usage endpoint: { fetchedAt = epoch s, util = { five_hour, seven_day, … } }
local rateCache = {}

local function parseTime(iso)
  if type(iso) ~= "string" then return nil end
  local y, mo, d, h, mi, s = iso:match("^(%d+)-(%d+)-(%d+)T(%d+):(%d+):(%d+)")
  if not y then return nil end
  -- The timestamps are UTC. Counted by hand: os.time() reads local time, and correcting it by an offset
  -- is an hour off wherever summer time is in force.
  y, mo, d = tonumber(y), tonumber(mo), tonumber(d)
  if mo <= 2 then y, mo = y - 1, mo + 12 end
  local days = 365 * y + y // 4 - y // 100 + y // 400 + (153 * (mo - 3) + 2) // 5 + d - 719469
  return days * 86400 + tonumber(h) * 3600 + tonumber(mi) * 60 + tonumber(s)
end

local DAYS = { "Pazar", "Pazartesi", "Salı", "Çarşamba", "Perşembe", "Cuma", "Cumartesi" }

-- "Bugün 14:00", "Yarın 09:00", "Cumartesi 12:00"
function M.when(t)
  if not t then return "" end
  local d, today = os.date("*t", t), os.date("*t")
  local hm = string.format("%02d:%02d", d.hour, d.min)
  local days = math.floor((os.time({ year = d.year, month = d.month, day = d.day, hour = 12 }) -
    os.time({ year = today.year, month = today.month, day = today.day, hour = 12 })) / 86400 + 0.5)
  if days == 0 then return "Bugün " .. hm end
  if days == 1 then return "Yarın " .. hm end
  return DAYS[d.wday] .. " " .. hm
end

local function readState()
  local a = hs.fs.attributes(STATE)
  if not a then return nil end
  if cache.mtime == a.modification and cache.data then return cache.data end
  local ok, d = pcall(hs.json.read, STATE)
  if not ok or type(d) ~= "table" then return cache.data end
  cache.mtime, cache.data = a.modification, d
  return d
end

-- A percentage from any of the shapes Claude Code has written so far ("utilization", "percent",
-- "used_percent"; 0-100). nil when the entry carries none.
local function pct(t)
  if type(t) ~= "table" then return nil end
  for _, k in ipairs({ "utilization", "percent", "used_percentage", "used_percent", "usedPercent", "percentUsed" }) do
    local v = tonumber(t[k])
    if v and v >= 0 and v < math.huge then return math.min(100, v) end
  end
  return nil
end
local function resets(t)
  if type(t) ~= "table" then return nil end
  local r = t.resets_at or t.resetsAt
  if type(r) == "number" then return r > 1e11 and math.floor(r / 1000) or math.floor(r) end -- epoch s or ms
  return parseTime(r)
end

local function readRateLimits()
  local a = hs.fs.attributes(RATE_LIMITS)
  if not a then return nil end
  -- The bridge uses an atomic rename, so two writes in the same second have different inodes.
  if rateCache.mtime == a.modification and rateCache.ino == a.ino then return rateCache.data end
  local ok, d = pcall(hs.json.read, RATE_LIMITS)
  if ok and type(d) == "table" and type(d.rate_limits) == "table" and next(d.rate_limits) then
    rateCache = { mtime = a.modification, ino = a.ino, data = d }
    return d
  end
  return nil
end

-- { plan, fetchedAt, limits = { { label, percent, resetsAt, severity, session, weekly } } } or nil
function M.usage()
  local d, rl = readState(), readRateLimits()
  if not d and not rl and not live then return nil end
  d = d or {}
  -- Both sources can exist at once: ~/.claude.json is refreshed only now and then, while the status
  -- line rewrites rate-limits.json after every response. Take whichever was fetched last.
  local u = d.cachedUsageUtilization or d.cachedUsage or d.usageUtilization
  if type(u) ~= "table" then u = nil end
  if rl then
    local rlMs = (tonumber(rl.fetchedAt) or 0) * 1000
    local uMs = u and tonumber(u.fetchedAtMs or u.fetched_at_ms) or 0
    if not u or rlMs >= uMs then u = { utilization = rl.rate_limits, fetchedAtMs = rlMs > 0 and rlMs or nil } end
  end
  if live and (not u or live.fetchedAt * 1000 >= (tonumber(u.fetchedAtMs or u.fetched_at_ms) or 0)) then
    u = { utilization = live.util, fetchedAtMs = live.fetchedAt * 1000 }
  end
  local acc = type(d.oauthAccount) == "table" and d.oauthAccount or {}
  local out = { plan = acc.planDisplayName, limits = {},
    fetchedAt = type(u) == "table" and tonumber(u.fetchedAtMs or u.fetched_at_ms) and math.floor(tonumber(u.fetchedAtMs or u.fetched_at_ms) / 1000) or nil }
  local util = type(u) == "table" and (u.utilization or u) or {}
  if type(util) ~= "table" then util = {} end
  -- the rolling session window first, then the weekly limits
  local fh = util.five_hour or util.fiveHour
  local list = type(util.limits) == "table" and util.limits or {}
  -- `limits` repeats the session window next to the weekly ones: it only stands in when five_hour is missing
  local function isSession(l) return type(l) == "table" and (l.kind == "session" or l.kind == "five_hour" or l.group == "session") end
  if not pct(fh) then
    for _, l in ipairs(list) do if isSession(l) then fh = l; break end end
  end
  if pct(fh) then table.insert(out.limits, { label = "Oturum Limiti", percent = pct(fh), resetsAt = resets(fh), session = true }) end
  local weeklySeen = false
  for _, l in ipairs(list) do
    local p = pct(l)
    if p and not isSession(l) and (l.is_active ~= false or p > 0) then
      local all = l.kind == nil or l.kind == "weekly_all" or l.kind == "seven_day"
      local model = type(l.scope) == "table" and type(l.scope.model) == "table" and l.scope.model.display_name
      local label = all and "Haftalık Limit" or (type(model) == "string" and ("Haftalık · " .. model) or "Haftalık")
      table.insert(out.limits, { label = label, percent = p, resetsAt = resets(l), severity = l.severity, weekly = all })
      weeklySeen = weeklySeen or all
    end
  end
  if not weeklySeen and pct(util.seven_day or util.sevenDay) then
    local sd = util.seven_day or util.sevenDay
    table.insert(out.limits, { label = "Haftalık Limit", percent = pct(sd), resetsAt = resets(sd), weekly = true })
  end
  for _, name in ipairs({ "Opus", "Sonnet" }) do
    local m = util["seven_day_" .. name:lower()]
    if pct(m) then table.insert(out.limits, { label = "Haftalık · " .. name, percent = pct(m), resetsAt = resets(m) }) end
  end
  -- A reading whose window has already reset is history, not usage: Claude Code only rewrites the
  -- number after the next response, so until then the truth is "0, a new window".
  local now = os.time()
  for _, l in ipairs(out.limits) do
    if l.resetsAt and l.resetsAt <= now then l.percent, l.resetsAt, l.reset, l.severity = 0, nil, true, nil end
  end
  -- The daily (session) window first, the week second, single models after them.
  local function rank(l) return l.session and 0 or l.weekly and 1 or 2 end
  local at = {}
  for i, l in ipairs(out.limits) do at[l] = i end
  table.sort(out.limits, function(x, y)
    if rank(x) ~= rank(y) then return rank(x) < rank(y) end
    return at[x] < at[y]
  end)
  -- Side by side they are the day and the week; a limit on its own keeps its full name.
  if #out.limits > 1 then
    for _, l in ipairs(out.limits) do
      if l.session then l.label = "Günlük" elseif l.weekly then l.label = "Haftalık" end
    end
  end
  return out
end

-- ---------------------------------------------------------------- live reading
-- Claude Code keeps its sign-in in the login keychain ("Claude Code-credentials"; older versions and
-- Linux: ~/.claude/.credentials.json). The access token is read for each request, sent only to
-- api.anthropic.com and never stored, logged or refreshed here: an expired token is left to Claude
-- Code, which renews it on its next use, and until then the poll is skipped quietly.
local USAGE_URL = "https://api.anthropic.com/api/oauth/usage"
local polling = false
M.pollStatus = nil -- "ok", "noLogin", "expired" or the HTTP status of the last failure (for M.debug)

local function accessToken(raw)
  local ok, d = pcall(hs.json.decode, raw or "")
  local o = ok and type(d) == "table" and d.claudeAiOauth or nil
  if type(o) ~= "table" or type(o.accessToken) ~= "string" or o.accessToken == "" then return nil, "noLogin" end
  local exp = tonumber(o.expiresAt)
  if exp and (exp > 1e11 and exp / 1000 or exp) < os.time() + 60 then return nil, "expired" end
  return o.accessToken
end

local function withToken(cb)
  Keep.timedTask(5, "/usr/bin/security", function(code, out)
    local tok, why = nil, "noLogin"
    if code == 0 then tok, why = accessToken((out or ""):gsub("%s+$", "")) end
    if not tok and why == "noLogin" then
      local f = io.open(HOME .. "/.claude/.credentials.json", "r")
      if f then tok, why = accessToken(f:read("a")); f:close() end
    end
    cb(tok, why)
  end, { "find-generic-password", "-s", "Claude Code-credentials", "-w" }, true) -- through a pipe: the sign-in never touches a file
end

-- Ask Claude for the current limits; onChange() runs when a new reading arrived.
function M.poll(onChange)
  if polling then return end
  polling = true
  withToken(function(tok, why)
    if not tok then polling = false; M.pollStatus = why; return end
    hs.http.asyncGet(USAGE_URL, { Authorization = "Bearer " .. tok, ["anthropic-beta"] = "oauth-2025-04-20",
      Accept = "application/json", ["User-Agent"] = "nimbstia" }, function(status, body)
      polling = false
      if status ~= 200 then M.pollStatus = status; return end
      local ok, d = pcall(hs.json.decode, body or "")
      if not ok or type(d) ~= "table" then M.pollStatus = "badBody"; return end
      live, M.pollStatus = { fetchedAt = os.time(), util = d }, "ok"
      M.lastPoll = live.fetchedAt
      if onChange then onChange() end
    end)
  end)
end

-- Shape of the usage block, for bug reports: key names and value types only, never values.
--   hs -c 'return require("claude").debug()'
function M.debug()
  local d = readState() or {}
  local function shape(t, depth)
    if type(t) ~= "table" then return type(t) end
    if depth > 3 then return "{…}" end
    local parts = {}
    for k, v in pairs(t) do table.insert(parts, tostring(k) .. "=" .. shape(v, depth + 1)) end
    table.sort(parts)
    return "{" .. table.concat(parts, ", ") .. "}"
  end
  local keys = {}
  for k in pairs(d) do if tostring(k):lower():match("usage") or tostring(k):lower():match("limit") then table.insert(keys, k) end end
  table.sort(keys)
  local out = { "plan: " .. type(type(d.oauthAccount) == "table" and d.oauthAccount.planDisplayName or nil) }
  for _, k in ipairs(keys) do table.insert(out, k .. ": " .. shape(d[k], 0)) end
  local rl = readRateLimits()
  table.insert(out, "rate-limits.json: " .. (rl and shape(rl, 0) or "yok"))
  table.insert(out, "canlı sorgu: " .. tostring(M.pollStatus or "henüz yok") .. (live and (" · " .. shape(live.util, 0)) or ""))
  if #keys == 0 and not rl and not live then table.insert(out, "kullanım alanı yok (Claude Code henüz yazmamış)") end
  return table.concat(out, "\n")
end

-- ---------------------------------------------------------------- today's share of the weekly limit
-- Claude Code only stores the current percentage, so every new reading is logged locally
-- (hs.settings, 14 days). Today's use = latest reading minus the last reading before midnight.
-- One row a day is enough for that. Older versions logged every reading; over a busy fortnight that made more than a
-- thousand rows, and converting them from hs.settings at each look held the main thread for 350 ms.
local LOG_KEY = "nimbstia.claudeLog"
local stored = {} -- hs.settings values this module owns, read once
local function recall(key)
  if not stored[key] then
    local v = hs.settings.get(key)
    stored[key] = type(v) == "table" and v or {}
  end
  return stored[key]
end
local function remember(key, v) stored[key] = v; hs.settings.set(key, v) end

local function midnight()
  local t = os.date("*t")
  return os.time({ year = t.year, month = t.month, day = t.day, hour = 0 })
end

function M.record(percent, fetchedAt)
  if not percent or not fetchedAt or fetchedAt < os.time() - 14 * 86400 then return end
  local log = recall(LOG_KEY)
  local last = log[#log]
  if last and last.t >= fetchedAt then return end
  local keep, cutoff = {}, os.time() - 14 * 86400
  local function day(t) return os.date("%Y%m%d", t) end
  local function add(e)
    if e.t < cutoff then return end
    if keep[1] and day(keep[#keep].t) == day(e.t) then keep[#keep] = e else keep[#keep + 1] = e end
  end
  for _, e in ipairs(log) do add(e) end
  add({ t = fetchedAt, p = percent })
  remember(LOG_KEY, keep)
end

-- Percentage points of the weekly limit used today, or nil while there is no baseline yet.
function M.today(current)
  local log = recall(LOG_KEY)
  if not current or #log == 0 then return nil end
  -- Only a reading from before midnight is a true baseline; without one "today" is unknown
  -- (using today's first reading would undercount), so the badge stays hidden until then.
  local m0, base = midnight(), nil
  for _, e in ipairs(log) do
    if e.t < m0 and e.t >= m0 - 86400 then base = e.p end -- older than a day: that use was not today's
  end
  if not base then return nil end
  local d = current - base
  if d < 0 then d = current end -- the weekly window reset today
  return d
end

-- ---------------------------------------------------------------- pace: when would the limit fill?
-- Every new reading of a limit is kept for a few hours (per limit, per window). The slope over the
-- last 45 minutes says how fast it is filling; if that reaches 100 before the window resets, the hub
-- shows the time. No forecast without at least two readings five minutes apart that actually rose.
local PACE_KEY = "nimbstia.claudePace"
local PACE_SPAN, PACE_MIN = 45 * 60, 5 * 60

function M.track(key, percent, resetsAt, fetchedAt)
  if not key or not percent or not fetchedAt or fetchedAt < os.time() - 6 * 3600 then return end
  local all = recall(PACE_KEY)
  local log = all[key] or {}
  local last = log[#log]
  if last and last.t >= fetchedAt then return end
  -- a new window (the reset time moved, or the number fell): start over
  if last and ((resetsAt and last.r and math.abs(resetsAt - last.r) > 120) or percent < last.p) then log = {} end
  table.insert(log, { t = fetchedAt, p = percent, r = resetsAt })
  local keep, cutoff = {}, os.time() - 6 * 3600
  for _, e in ipairs(log) do if e.t >= cutoff then table.insert(keep, e) end end
  all[key] = keep
  remember(PACE_KEY, all)
end

-- { perHour = points per hour, fullAt = epoch or nil (nil: resets before it fills) } or nil
function M.pace(key, percent, resetsAt)
  local log = recall(PACE_KEY)[key]
  if not log or #log < 2 or not percent then return nil end
  local now, last = os.time(), log[#log]
  if now - last.t > PACE_SPAN then return nil end -- nothing recent: not being used right now
  local first
  for _, e in ipairs(log) do
    if last.t - e.t <= PACE_SPAN then first = e; break end
  end
  if not first or last.t - first.t < PACE_MIN or last.p - first.p < 1 then return nil end
  local perSec = (last.p - first.p) / (last.t - first.t)
  local out = { perHour = perSec * 3600 }
  if percent < 100 then
    local at = math.floor(last.t + (100 - last.p) / perSec)
    if at > now and (not resetsAt or at < resetsAt) then out.fullAt = at end
  end
  return out
end

-- Highest current percent across limits (for the menu bar warning), or nil.
function M.peak()
  local u = M.usage()
  if not u then return nil end
  local best
  for _, l in ipairs(u.limits) do if not best or l.percent > best then best = l.percent end end
  return best
end

-- The hub can receive several updates per second. Avoid running ps on every repaint.
local sessionsAt, recentSessions, reading = 0, {}, false
function M.sessions(onChange)
  local now = os.time()
  if reading or (now >= sessionsAt and now - sessionsAt < 5) then return recentSessions end
  local list, pids = {}, {}
  sessionsAt = now
  local ok, iter, dirObj = pcall(hs.fs.dir, SESSIONS)
  if not ok or not iter then recentSessions = {}; return recentSessions end
  for f in iter, dirObj do
    if f:match("^%d+%.json$") then
      local okj, s = pcall(hs.json.read, SESSIONS .. "/" .. f)
      if okj and type(s) == "table" and type(s.pid) == "number" and s.pid > 0 and s.pid % 1 == 0 then
        table.insert(list, s)
        table.insert(pids, tostring(math.floor(s.pid)))
      end
    end
  end
  if #list == 0 then recentSessions = {}; return recentSessions end
  -- One ps call tells which of them are still running (session files of crashed processes linger).
  reading = true
  Keep.timedTask(3, "/bin/ps", function(code, out)
    reading = false
    if code ~= 0 and code ~= 1 then return end
    local alive = {}
    for pid in out:gmatch("%d+") do alive[pid] = true end
    local res = {}
    for _, s in ipairs(list) do
      if alive[tostring(math.floor(s.pid))] then
        table.insert(res, {
          name = type(s.name) == "string" and s.name or ("oturum " .. s.pid),
          busy = s.status == "busy",
          cwd = type(s.cwd) == "string" and s.cwd or nil,
          url = type(s.bridgeSessionId) == "string" and ("https://claude.ai/code/" .. s.bridgeSessionId) or nil,
          updated = tonumber(s.statusUpdatedAt) and math.floor(tonumber(s.statusUpdatedAt) / 1000) or nil,
        })
      end
    end
    table.sort(res, function(a, b)
      if a.busy ~= b.busy then return a.busy end
      return (a.updated or 0) > (b.updated or 0)
    end)
    recentSessions = res
    if onChange then onChange() end
  end, { "-o", "pid=", "-p", table.concat(pids, ",") })
  return recentSessions
end

return M
