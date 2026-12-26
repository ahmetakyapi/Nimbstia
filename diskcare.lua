-- Disk Temizliği: cleanup suggestions for the hub's disk card (bin/disk-scan.py does the scanning and cleaning).
--   · A scan runs by itself every Config.diskCareDays days (default 7) and right away when free space drops
--     under Config.diskLowGB (default 20 GB). When there is something worth freeing, a notification says how
--     much; clicking it opens the hub on the Disk Temizliği view.
--   · Nothing is ever deleted without a click in the hub. The page only sends ids; the helper re-checks
--     every path against its own rules (see bin/disk-scan.py).
local Keep = require("keep")
local Config = require("config")
local M = {}

local HOME = os.getenv("HOME")
local HELPER = HOME .. "/.hammerspoon/bin/disk-scan.py"
local KEY = "nimbstia.diskCare.v1"          -- last scan result
local NOTE_KEY = "nimbstia.diskCare.notedAt" -- last notification (once a day at most)
local DAY = 86400
local NOTIFY_MIN = 1e9                       -- say something only when at least 1 GB can go
local function everyDays() local d = tonumber(Config.diskCareDays); if d == nil then d = 7 end; return d end
local function lowGB() return tonumber(Config.diskLowGB) or 20 end

M.last = hs.settings.get(KEY)
if type(M.last) ~= "table" then M.last = nil end
M.busy = nil      -- "scan" / "clean" while the helper runs
M.result = nil    -- outcome of the last clean, shown once in the view
M.onChange = nil  -- status.lua re-renders the hub

local function changed() if M.onChange then M.onChange() end end

-- Free and total bytes of the startup disk, read outside Hammerspoon: hs.fs.volume.allVolumes() asks every mounted
-- volume, and one network share that went away with the VPN would block every shortcut. The JavaScript asks for "/"
-- alone and counts purgeable space as Finder does; df is the fallback. cb(changed) once there is a reading.
local SPACE_JS = [[ObjC.import('Foundation');
var a='NSURLVolumeAvailableCapacityForImportantUsageKey',b='NSURLVolumeAvailableCapacityKey',c='NSURLVolumeTotalCapacityKey';
var v=ObjC.deepUnwrap($.NSURL.fileURLWithPath('/').resourceValuesForKeysError($([a,b,c]),null));
Math.round(v[a]||v[b])+' '+Math.round(v[c])]]
local space, spaceBusy
function M.space() return space end
function M.readSpace(cb)
  if spaceBusy or (space and os.time() - space.at < 60) then if cb and not spaceBusy then cb(false) end return end
  spaceBusy = true
  local function got(free, total)
    spaceBusy = false
    local old = space
    if free and total and total > 0 then space = { free = free, total = total, at = os.time() } end
    if cb then cb(space ~= old) end
  end
  Keep.timedTask(6, "/usr/bin/osascript", function(code, out)
    local free, total = out:match("^(%d+) (%d+)")
    if code == 0 and free then return got(tonumber(free), tonumber(total)) end
    Keep.timedTask(6, "/bin/df", function(_, text)
      local blocks, _, avail = text:match("\n%S+%s+(%d+)%s+(%d+)%s+(%d+)")
      got(avail and avail * 1024, blocks and blocks * 1024)
    end, { "-k", "/" })
  end, { "-l", "JavaScript", "-e", SPACE_JS })
end

local function gb(b) local g = (b or 0) / 1e9; return g >= 10 and string.format("%.0f", g) or (string.format("%.1f", g):gsub("%.", ",")) end

local function notify(res, low, free)
  local now = os.time()
  if now - (tonumber(hs.settings.get(NOTE_KEY)) or 0) < DAY then return end
  local can = res.reclaim or 0
  if can < NOTIFY_MIN and not low then return end
  hs.settings.set(NOTE_KEY, now)
  local title = low and ("Disk dolmak üzere · " .. gb(free and free * 1e9 or res.free) .. " GB boş") or ("Disk Temizliği · " .. gb(can) .. " GB açılabilir")
  local body = can >= NOTIFY_MIN and (gb(can) .. " GB güvenle temizlenebilir. Göz atmak için tıkla; hiçbir şey sormadan silinmez.")
    or "Güvenle silinebilecek büyük bir şey bulunamadı. Depolama Ayarları'na göz atmak için tıkla."
  hs.notify.new(function() if M.openView then M.openView() end end,
    { title = title, informativeText = body, withdrawAfter = 0 }):send()
end

-- A helper that hangs (e.g. on a macOS folder-access prompt nobody answers) must not leave the view on
-- "Taranıyor…" for ever: stop it after `limit` seconds; its callback then clears the busy flag.
local SCAN_LIMIT, CLEAN_LIMIT = 600, 1800
local function guard(task, limit)
  if not task then M.busy = nil; changed(); return end
  Keep.after(limit, function()
    if task:isRunning() then print("diskcare: helper did not finish in " .. limit .. " s; stopped"); task:terminate() end
  end)
end

-- Scan in the background (low CPU priority). auto = started by the timer: may notify.
function M.scan(auto, low)
  if M.busy then return end
  M.busy = "scan"; M.result = nil; changed()
  local task = Keep.capture("/usr/bin/nice", function(code, out)
    M.busy = nil
    local ok, data = pcall(hs.json.decode, out or "")
    if code == 0 and ok and type(data) == "table" and type(data.items) == "table" then
      M.last = data
      pcall(hs.settings.set, KEY, data)
      if auto then notify(data, low) end
    else
      print("diskcare: scan failed (" .. tostring(code) .. ")")
    end
    changed()
  end, { "-n", "10", "/usr/bin/python3", HELPER })
  guard(task, SCAN_LIMIT)
end

-- Clean the chosen suggestions. Ids only: the helper looks them up in its own last scan.
function M.clean(ids)
  if M.busy or type(ids) ~= "table" or #ids == 0 then return end
  local args = { "-n", "10", "/usr/bin/python3", HELPER, "--clean" }
  for _, id in ipairs(ids) do if type(id) == "string" and #id < 2048 then table.insert(args, id) end end
  M.busy = "clean"; M.result = nil; changed()
  local task = Keep.capture("/usr/bin/nice", function(code, out)
    M.busy = nil
    local ok, data = pcall(hs.json.decode, out or "")
    if code == 0 and ok and type(data) == "table" then
      if type(data.scan) == "table" then M.last = data.scan; pcall(hs.settings.set, KEY, data.scan) end
      M.result = { freed = data.freed or 0, failed = type(data.failed) == "table" and #data.failed or 0, error = data.error }
    else
      M.result = { freed = 0, failed = #ids, error = "Temizlik tamamlanamadı" }
    end
    changed()
  end, args)
  guard(task, CLEAN_LIMIT)
end

-- What the hub's Disk Temizliği view shows.
function M.data()
  local l = M.last
  local d = { busy = M.busy, result = M.result, everyDays = everyDays(), lowGB = lowGB() }
  if l then
    d.at = l.at; d.free = l.free; d.total = l.total; d.reclaim = l.reclaim; d.possible = l.possible
    d.items = {}
    for _, i in ipairs(l.items or {}) do
      table.insert(d.items, { id = i.id, group = i.group, kind = i.kind, title = i.title, note = i.note, bytes = i.bytes, on = i.on })
    end
  end
  return d
end

local function check()
  local days = everyDays()
  local free = space and os.time() - space.at < 3600 and space.free / 1e9 or nil
  local low = free and free < lowGB()
  local age = M.last and os.time() - (tonumber(M.last.at) or 0) or math.huge
  if low and age > DAY / 4 then M.scan(true, true)
  elseif days > 0 and age > days * DAY then M.scan(true, false)
  elseif low and M.last then notify(M.last, true, free) end
end

local function tick() M.readSpace(check) end

function M.start(openView)
  M.openView = openView
  -- first check a few minutes after start-up, then hourly; the helper itself only runs when due
  Keep.after(300, tick)
  M.timer = hs.timer.doEvery(3600, tick)
end

return M
