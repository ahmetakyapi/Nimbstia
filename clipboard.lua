-- Clipboard history panel (⌃V): copied text and images plus the screenshots folder,
-- shown in a searchable webview with live previews.
-- Videolar: every screen recording in config.recordingDir (newest first) as a poster grid with a detail
-- rail and a lightbox player. Posters come from ffmpeg when installed (a frame at 10 %, plus a 10-frame
-- strip for hover scrubbing), else from Quick Look (qlmanage -t); duration and size from ffprobe, else
-- Spotlight (mdls), else from the player once the page has loaded the movie. All of it is cached in
-- clipdata/vthumbs by inode + mtime + size, so a rename keeps its poster.
-- API for rec.lua: M.openVideos(path?), M.videoInfo(path, cb({ poster, dur, w, h, size })).
local Keep = require("keep")
local Media = require("media")
local okDL, DL = pcall(require, "download") -- video downloads (download.lua): İndir on a copied link
if not okDL then print("download.lua: " .. tostring(DL)); DL = nil end
local M = {}

local HOME = os.getenv("HOME")
local BASE = HOME .. "/.hammerspoon"
local DATA_DIR = BASE .. "/clipdata"
local IMG_DIR = DATA_DIR .. "/images"
local THUMB_DIR = DATA_DIR .. "/thumbs"
local DIMS_FILE = DATA_DIR .. "/dims.json"
local HTML_FILE = BASE .. "/clipboard.html"
local SETTINGS_KEY = "clip.v2"

local TEXT_MAX, IMAGE_MAX, SHOT_MAX = 300, 40, 150
-- Screenshots nobody pinned go to the Trash after this many days (recoverable from there).
local SHOT_KEEP_DAYS = 30
local K_STAY = "clip.stay.v2" -- Açık Tut: Pastia stays open until Esc, unless this was switched off
local K_SHOT_PINS = "clip.shotPins.v1" -- file name -> true
-- Texts larger than this are not recorded: the whole history is re-serialised on every copy,
-- so one 30 MB log would make every later copy and panel open stall.
local TEXT_BYTES_MAX = 512 * 1024
local PREVIEW_CHARS = 6000
local THUMB_PX = 560
local W, H = 1060, 660

M.shotDir = require("config").screenshotDir
M.recDir = require("config").recordingDir or (HOME .. "/Movies/Nimbstia")
local VTHUMB_DIR = DATA_DIR .. "/vthumbs"
local VLINK_DIR = DATA_DIR .. "/vlinks"
local VMETA_FILE = VTHUMB_DIR .. "/meta.json"
local VIDEO_EXT = { mov = true, mp4 = true, m4v = true, gif = true, webm = true }
local VIDEO_MAX = 400

local PB = require("pb") -- secret pasteboard types and password-manager apps live there
local IMAGE_TYPES = { ["public.png"] = true, ["public.tiff"] = true, ["public.jpeg"] = true }
local SHOT_EXT = { png = true, jpg = true, jpeg = true, heic = true }

for _, d in ipairs({ DATA_DIR, IMG_DIR, THUMB_DIR, VTHUMB_DIR, VLINK_DIR }) do hs.fs.mkdir(d) end

-- ---------------------------------------------------------------- helpers

local function fileExists(p) return p and hs.fs.attributes(p) ~= nil end

local function readFile(p)
  local f = io.open(p, "rb")
  if not f then return nil end
  local d = f:read("a"); f:close()
  return d
end

-- All or nothing: on a full disk no half-written file is left under the real name.
local function writeFile(p, d)
  local part = p .. ".part"
  local f = io.open(part, "wb")
  if not f then return false end
  local wrote = f:write(d)
  local closed = f:close()
  if wrote and closed and hs.fs.attributes(part, "size") == #d and os.rename(part, p) then return true end
  os.remove(part)
  return false
end

local function open(...) Keep.task("/usr/bin/open", nil, { ... }) end -- never waits for the app

-- Cut a UTF-8 string to at most n bytes without splitting a character.
local function utf8Cut(s, n)
  if #s <= n then return s end
  local i = n
  while i > 0 do
    local b = s:byte(i + 1)
    if not b or b < 0x80 or b >= 0xC0 then break end
    i = i - 1
  end
  return s:sub(1, i)
end

local function safeText(s)
  if utf8.len(s) then return s end
  return (s:gsub("[\128-\255]", "?"))
end

local seq = 0
local function newId()
  seq = seq + 1
  return string.format("%x%x%02x", os.time(), seq, math.random(0, 255))
end

-- ---------------------------------------------------------------- storage

local history = hs.settings.get(SETTINGS_KEY)
if type(history) ~= "table" then
  history = {}
  local legacy = hs.settings.get("clipHistory")
  if type(legacy) == "table" then
    for i, text in ipairs(legacy) do
      if type(text) == "string" then
        -- Legacy entries have no timestamp; small fake values keep their order and mark them as "older".
        table.insert(history, { id = "legacy" .. i, kind = "text", text = text, t = 100000 - i })
      end
    end
  end
end

-- The history can hold hundreds of entries (texts up to 512 KB): converting it for hs.settings on every
-- copy blocked the run loop, and a burst of copies did it again for each one. Writes are coalesced;
-- M.flush() (reload / quit) writes a pending change at once.
local saveTimer
local function flush()
  if saveTimer then saveTimer:stop(); saveTimer = nil end
  hs.settings.set(SETTINGS_KEY, history)
end
-- A big history takes long enough to convert to be felt: past 1 MB of text it is written after a longer pause.
-- At worst a crash inside that pause costs the copies made in it.
local function save()
  local size = 0
  for _, e in ipairs(history) do size = size + #(e.text or "") end
  if saveTimer then saveTimer:stop() end
  saveTimer = hs.timer.doAfter(size > 1024 * 1024 and 12 or 1.5, flush)
end
M.flush = function() if saveTimer then flush() end end

local function trim()
  local nText, nImg, keep = 0, 0, {}
  for _, e in ipairs(history) do -- newest first
    local n, limit
    if e.kind == "image" then nImg = nImg + 1; n, limit = nImg, IMAGE_MAX
    else nText = nText + 1; n, limit = nText, TEXT_MAX end
    if e.pinned or n <= limit then
      table.insert(keep, e)
    elseif e.kind == "image" and e.path then
      os.remove(e.path)
    end
  end
  history = keep
end

local function findEntry(id)
  for i, e in ipairs(history) do if e.id == id then return e, i end end
end

local shots = {}
local shotPins = (function() local v = hs.settings.get(K_SHOT_PINS); return type(v) == "table" and v or {} end)()
local function saveShotPins() hs.settings.set(K_SHOT_PINS, shotPins) end
local function findShot(id)
  for _, s in ipairs(shots) do if s.id == id then return s end end
end

-- ---------------------------------------------------------------- thumbnails

local dims = {}
do
  local ok, d = pcall(hs.json.read, DIMS_FILE)
  if ok and type(d) == "table" then dims = d end
end
local dimsTimer
local function saveDimsSoon()
  if dimsTimer then dimsTimer:stop() end
  dimsTimer = hs.timer.doAfter(2, function() hs.json.write(dims, DIMS_FILE, false, true) end)
end

local function thumbPathFor(path)
  local a = hs.fs.attributes(path)
  if not a then return nil end
  return THUMB_DIR .. "/" .. hs.hash.MD5(path .. ":" .. tostring(a.modification) .. ":" .. tostring(a.size)) .. ".jpg"
end

local thumbCache = {}
local function thumbURI(tp)
  local c = thumbCache[tp]
  if c then return c end
  local d = readFile(tp)
  if not d then return nil end
  c = "data:image/jpeg;base64," .. hs.base64.encode(d)
  thumbCache[tp] = c
  return c
end

local thumbQueue, queued, thumbBusy = {}, {}, false
local onThumbReady -- set below, once the panel exists

local function pumpThumbs()
  if thumbBusy then return end
  local job = table.remove(thumbQueue, 1)
  while job and fileExists(job.thumb) do job = table.remove(thumbQueue, 1) end
  if not job then return end
  thumbBusy = true
  local script = 'sips -g pixelWidth -g pixelHeight "$1" && sips -Z ' .. THUMB_PX ..
    ' -s format jpeg -s formatOptions 74 "$1" --out "$2" >/dev/null'
  M.thumbTask = hs.task.new("/bin/sh", function(code, out)
    thumbBusy = false
    queued[job.thumb] = nil
    local w, h = (out or ""):match("pixelWidth:%s*(%d+)"), (out or ""):match("pixelHeight:%s*(%d+)")
    if w and h then dims[job.thumb] = { tonumber(w), tonumber(h) }; saveDimsSoon() end
    if code == 0 and onThumbReady then onThumbReady(job) end
    pumpThumbs()
  end, { "-c", script, "sh", job.src, job.thumb })
  if not M.thumbTask or not M.thumbTask:start() then
    thumbBusy, queued[job.thumb] = false, nil
    if #thumbQueue > 0 then Keep.after(0.1, pumpThumbs) end
  end
end

local function queueThumb(src, tp)
  if not tp or queued[tp] or fileExists(tp) then return end
  queued[tp] = true
  table.insert(thumbQueue, { src = src, thumb = tp })
  pumpThumbs()
end

-- ---------------------------------------------------------------- screenshots folder

local answers = Media.answers
local shotsAnswered, videosAnswered -- set below: scan again and refresh the page
local function scanShots()
  if not answers(M.shotDir, shotsAnswered) then return false end
  local list = {}
  local ok, iter, dirObj = pcall(hs.fs.dir, M.shotDir)
  if ok and iter then
    for f in iter, dirObj do
      local ext = f:match("%.(%w+)$")
      if f:sub(1, 1) ~= "." and ext and SHOT_EXT[ext:lower()] then
        local p = M.shotDir .. "/" .. f
        local a = hs.fs.attributes(p)
        if a and a.mode == "file" then
          table.insert(list, { id = "shot:" .. f, kind = "shot", path = p, name = f, t = a.modification, size = a.size })
        end
      end
    end
  end
  table.sort(list, function(a, b) return a.t > b.t end)
  -- keep the newest SHOT_MAX, plus every pinned one however old
  local keep = {}
  for i, s in ipairs(list) do if i <= SHOT_MAX or shotPins[s.name] then table.insert(keep, s) end end
  shots = keep
  return true
end

-- Move a file to the Trash under a free name. Returns its new path (for undo) or nil.
local function toTrash(path)
  local name = path:match("[^/]+$")
  local base, ext = name:match("^(.*)(%.[^.]+)$")
  local dest, n = HOME .. "/.Trash/" .. name, 2
  while hs.fs.symlinkAttributes(dest) do dest = HOME .. "/.Trash/" .. (base or name) .. " " .. n .. (ext or ""); n = n + 1 end
  return os.rename(path, dest) and dest or nil
end

-- Unpinned screenshots older than SHOT_KEEP_DAYS go to the Trash. Pins of files that no longer exist
-- are dropped. Returns how many files were moved.
local function pruneShots()
  if not answers(M.shotDir) then return 0 end
  local cutoff, seen = os.time() - SHOT_KEEP_DAYS * 86400, {}
  local ok, iter, dirObj = pcall(hs.fs.dir, M.shotDir)
  if not ok or not iter then return 0 end
  for f in iter, dirObj do seen[f] = true end
  local moved = Media.prune(M.shotDir, shotPins, cutoff, toTrash)
  local changed = false
  for f in pairs(shotPins) do if not seen[f] then shotPins[f] = nil; changed = true end end
  if changed then saveShotPins() end
  return moved
end
M.pruneShots = pruneShots

-- ---------------------------------------------------------------- recordings folder (Videolar)

local videos = {}
local function findVideo(id) for _, v in ipairs(videos) do if v.id == id then return v end end end

local vmeta = {}
do
  local ok, d = pcall(hs.json.read, VMETA_FILE)
  if ok and type(d) == "table" then vmeta = d end
end
local vmetaTimer
local function saveVmetaSoon()
  if vmetaTimer then vmetaTimer:stop() end
  vmetaTimer = hs.timer.doAfter(2, function() hs.json.write(vmeta, VMETA_FILE, false, true) end)
end

local function tool(name)
  for _, d in ipairs({ "/opt/homebrew/bin/", "/usr/local/bin/" }) do
    if hs.fs.attributes(d .. name) then return d .. name end
  end
  return nil
end

-- cache key: survives a rename (same inode), changes when the file is rewritten
local function videoKey(path)
  local a = hs.fs.attributes(path)
  if not a then return nil end
  return hs.hash.MD5(tostring(a.ino or path) .. ":" .. tostring(a.modification) .. ":" .. tostring(a.size))
end

local function sidecarOf(path)
  if Rec and Rec.sidecar then return Rec.sidecar(path) end
  local dir, name = path:match("^(.*)/([^/]+)$")
  return dir and (dir .. "/." .. (name:gsub("%.[^.]+$", "")) .. ".nimbstia.json") or nil
end

-- Videos Pastia downloaded live wherever downloadDir points (~/Downloads by default); their paths are kept
-- so Videolar lists them next to the recordings without scanning the whole Downloads folder.
local K_DOWNLOADS = "clip.downloads.v1"
local downloaded = hs.settings.get(K_DOWNLOADS)
if type(downloaded) ~= "table" then downloaded = {} end
local function trackDownload(path, old)
  for i = #downloaded, 1, -1 do if downloaded[i] == path or downloaded[i] == old then table.remove(downloaded, i) end end
  if path then table.insert(downloaded, 1, path) end
  while #downloaded > 300 do table.remove(downloaded) end
  hs.settings.set(K_DOWNLOADS, downloaded)
end

-- By name in the recordings folder, by whole path elsewhere: a download may share a recording's name.
local function videoId(path)
  local dir, name = path:match("^(.*)/([^/]+)$")
  return "vid:" .. (dir == M.recDir and name or path)
end

local function scanVideos()
  if not answers(M.recDir, videosAnswered) then return false end
  local list, before = {}, {}
  for _, v in ipairs(videos) do before[v.path] = v end
  local ok, iter, dirObj = pcall(hs.fs.dir, M.recDir)
  if ok and iter then
    for f in iter, dirObj do
      local ext = f:match("%.(%w+)$")
      if f:sub(1, 1) ~= "." and ext and VIDEO_EXT[ext:lower()] then
        local p = M.recDir .. "/" .. f
        local a = hs.fs.attributes(p)
        if a and a.mode == "file" and a.size > 0 then
          table.insert(list, { id = videoId(p), path = p, name = f, ext = ext:lower(), t = a.modification, size = a.size, key = videoKey(p) })
        end
      end
    end
  end
  local seen, whole = {}, true
  for _, v in ipairs(list) do seen[v.path] = true end
  for _, p in ipairs(downloaded) do
    local name = p:match("[^/]+$")
    local ext = name and name:match("%.(%w+)$")
    local up = answers(p, videosAnswered)
    whole = whole and up
    local a = up and not seen[p] and ext and VIDEO_EXT[ext:lower()] and hs.fs.attributes(p)
    if not up and before[p] and not seen[p] then
      seen[p] = true
      table.insert(list, before[p])
    elseif a and a.mode == "file" and a.size > 0 then
      seen[p] = true
      table.insert(list, { id = videoId(p), path = p, name = name, ext = ext:lower(), t = a.modification, size = a.size, key = videoKey(p), dl = true })
    end
  end
  table.sort(list, function(a, b) if a.t ~= b.t then return a.t > b.t end return a.name < b.name end)
  while #list > VIDEO_MAX do table.remove(list) end
  videos = list
  return whole -- false: some were not looked at
end

-- One background job per movie: duration and size, a poster and (with ffmpeg) a 10-frame strip.
local VJOB = [[
f="$1"; poster="$2"; strip="$3"; ff="$4"; fp="$5"; tmp="$6"
if [ -n "$fp" ]; then "$fp" -v error -select_streams v:0 -show_entries stream=width,height:format=duration -of default=nw=1 "$f" 2>/dev/null
else /usr/bin/mdls -name kMDItemDurationSeconds -name kMDItemPixelWidth -name kMDItemPixelHeight "$f" 2>/dev/null; fi
if [ -n "$ff" ]; then
  d=$("$ff" -i "$f" 2>&1 | sed -n 's/.*Duration: \([0-9]*\):\([0-9]*\):\([0-9.]*\).*/\1 \2 \3/p' | head -1 | awk '{printf "%.3f", $1*3600+$2*60+$3}')
  echo "D=$d"
  ss=$(awk -v d="$d" 'BEGIN{ if (d+0 > 1) printf "%.2f", d*0.1; else print 0 }')
  "$ff" -y -loglevel error -ss "$ss" -i "$f" -frames:v 1 -vf "scale='min(640,iw)':-2" -q:v 4 "$poster" </dev/null
  if [ -n "$d" ] && awk -v d="$d" 'BEGIN{exit !(d+0 > 0.5)}'; then
    r=$(awk -v d="$d" 'BEGIN{printf "%.5f", 10/d}')
    "$ff" -y -loglevel error -i "$f" -vf "fps=$r,scale=240:-2,tile=10x1" -frames:v 1 -q:v 5 "$strip" </dev/null && echo "S=10"
  fi
else
  /usr/bin/qlmanage -t -s 640 -o "$tmp" "$f" >/dev/null 2>&1
  png="$tmp/$(basename "$f").png"
  [ -f "$png" ] && /usr/bin/sips -s format jpeg -s formatOptions 74 "$png" --out "$poster" >/dev/null 2>&1
  rm -f "$png"
fi
]]

local vQueue, vWaiting, vBusy = {}, {}, false -- vWaiting[key] = { callbacks }
local onVideoReady -- set below, once the panel exists

local function posterPath(key) return VTHUMB_DIR .. "/" .. key .. ".jpg" end
local function stripPath(key) return VTHUMB_DIR .. "/" .. key .. ".strip.jpg" end

local function parseMeta(out)
  local m = {}
  out = out or ""
  m.w = tonumber(out:match("width=(%d+)")) or tonumber(out:match("kMDItemPixelWidth%s*=%s*(%d+)"))
  m.h = tonumber(out:match("height=(%d+)")) or tonumber(out:match("kMDItemPixelHeight%s*=%s*(%d+)"))
  m.dur = tonumber(out:match("duration=([%d.]+)")) or tonumber(out:match("D=([%d.]+)")) or tonumber(out:match("kMDItemDurationSeconds%s*=%s*([%d.]+)"))
  m.frames = tonumber(out:match("S=(%d+)"))
  return m
end

local function pumpVideos()
  if vBusy then return end
  local job = table.remove(vQueue, 1)
  if not job then return end
  vBusy = true
  local tmp = VTHUMB_DIR .. "/ql"
  hs.fs.mkdir(tmp)
  local ff, fp = tool("ffmpeg"), tool("ffprobe")
  M.videoTask = hs.task.new("/bin/sh", function(_, out)
    vBusy = false
    local m = parseMeta(out)
    local old = vmeta[job.key] or {}
    vmeta[job.key] = { dur = m.dur or old.dur, w = m.w or old.w, h = m.h or old.h, frames = m.frames, mask = old.mask, done = true }
    saveVmetaSoon()
    local cbs = vWaiting[job.key] or {}
    vWaiting[job.key] = nil
    for _, cb in ipairs(cbs) do pcall(cb) end
    if onVideoReady then onVideoReady(job) end
    pumpVideos()
  end, { "-c", VJOB, "sh", job.path, posterPath(job.key), stripPath(job.key), ff or "", fp or "", tmp })
  if not M.videoTask or not M.videoTask:start() then
    vBusy = false
    local callbacks = vWaiting[job.key] or {}
    vWaiting[job.key] = nil
    for _, cb in ipairs(callbacks) do pcall(cb) end
    if #vQueue > 0 then Keep.after(0.1, pumpVideos) end
  end
end

-- cb (optional) runs once the poster and the metadata exist
local function queueVideo(path, key, cb)
  if not key then return end
  local m = vmeta[key]
  if m and m.done and fileExists(posterPath(key)) then if cb then pcall(cb) end return end
  if vWaiting[key] then if cb then table.insert(vWaiting[key], cb) end return end
  vWaiting[key] = { cb }
  table.insert(vQueue, { path = path, key = key })
  pumpVideos()
end

local vUriCache = {}
local function fileURI(p, mime)
  local c = vUriCache[p]
  if c then return c end
  local d = readFile(p)
  if not d then return nil end
  c = "data:" .. mime .. ";base64," .. hs.base64.encode(d)
  vUriCache[p] = c
  return c
end

local function maskOf(path)
  local raw = readFile(sidecarOf(path) or "")
  if not raw then return nil end
  local ok, d = pcall(hs.json.decode, raw)
  return ok and type(d) == "table" and d.mask or nil
end

local function shortDir(path)
  local d = path:match("^(.*)/[^/]+$") or path
  if d:sub(1, #HOME) == HOME then d = "~" .. d:sub(#HOME + 1) end
  return d
end

local function buildVideos()
  local out = {}
  for _, v in ipairs(videos) do
    local m = v.key and vmeta[v.key] or {}
    -- the events file holds every pointer sample of the recording: read once per movie, not on every open
    if v.mask == nil then
      v.mask = m.mask
      if v.mask == nil then
        v.mask = maskOf(v.path) or false
        if v.key and os.time() - v.t > 60 then m.mask = v.mask; vmeta[v.key] = m; saveVmetaSoon() end
      end
    end
    table.insert(out, { id = v.id, name = v.name, ext = v.ext, t = v.t, size = v.size, dir = shortDir(v.path), dl = v.dl or nil,
      dur = m.dur, w = m.w, h = m.h, mask = v.mask or nil, frames = m.frames })
  end
  return out
end

-- Rec's result card: poster + metadata of one saved movie
function M.videoInfo(path, cb)
  local key = videoKey(path)
  if not key then return end
  queueVideo(path, key, function()
    local m = vmeta[key] or {}
    local a = hs.fs.attributes(path)
    cb({ poster = fileURI(posterPath(key), "image/jpeg"), dur = m.dur, w = m.w, h = m.h, size = a and a.size })
  end)
end

local function urlPath(p)
  return (p:gsub("[^%w%-%._~/]", function(c) return string.format("%%%02X", c:byte()) end))
end

-- ---------------------------------------------------------------- items sent to the page

local currentItems = {}
-- Preview and counts per text entry, worked out once: every open used to re-validate and scan every
-- text in the history (up to 512 KB each) just to count lines and words. Keyed weakly by the entry and
-- checked against its text, so an edit or a removed entry never serves a stale answer.
local textMeta = setmetatable({}, { __mode = "k" })
local function metaFor(e)
  local m = textMeta[e]
  if m and m.src == e.text then return m end
  local text = safeText(e.text)
  local preview = utf8Cut(text, PREVIEW_CHARS)
  m = { src = e.text, text = preview, truncated = #preview < #text, len = utf8.len(text) or #text,
    lines = select(2, text:gsub("\n", "")) + 1, words = select(2, text:gsub("%S+", "")) }
  textMeta[e] = m
  return m
end

local function buildItems()
  local list = {}
  for _, e in ipairs(history) do
    local it = { id = e.id, kind = e.kind, t = e.t, app = e.app, pinned = e.pinned == true, edited = e.edited == true }
    if e.kind == "text" then
      local m = metaFor(e)
      it.text, it.truncated, it.len, it.lines, it.words = m.text, m.truncated, m.len, m.lines, m.words
      table.insert(list, it)
    elseif e.kind == "image" and fileExists(e.path) then
      local a = hs.fs.attributes(e.path)
      it.size = a and a.size
      it.src = e.path
      it.thumb = thumbPathFor(e.path)
      table.insert(list, it)
    end
  end
  for _, s in ipairs(shots) do
    table.insert(list, { id = s.id, kind = "shot", t = s.t, name = s.name, size = s.size,
      src = s.path, thumb = thumbPathFor(s.path), pinned = shotPins[s.name] == true })
  end
  local rank = {} -- the history is newest first already: it decides between copies of the same second
  for i, it in ipairs(list) do
    rank[it] = i
    local d = it.thumb and dims[it.thumb]
    if d then it.w, it.h = d[1], d[2] end
  end
  -- Newest first. (The old comparator compared pinned=nil on screenshots with pinned=false on text,
  -- never reached the time check and mixed the two lists.) Pinned items live under their own filter.
  table.sort(list, function(a, b)
    if a.t ~= b.t then return a.t > b.t end
    return rank[a] < rank[b]
  end)
  currentItems = list
  return list
end

-- ---------------------------------------------------------------- panel

local Panel = require("panel")
local panel -- created below
local sent = {} -- id -> thumb path already delivered to the page
local pushTimer

local function pushThumbs()
  if pushTimer then pushTimer:stop(); pushTimer = nil end
  local pending = {}
  for _, it in ipairs(currentItems) do
    if it.thumb and sent[it.id] ~= it.thumb then
      if fileExists(it.thumb) then table.insert(pending, it) else queueThumb(it.src, it.thumb) end
    end
  end
  local i = 1
  local function step()
    pushTimer = nil
    if not panel.visible then return end
    local batch, n = {}, 0
    while i <= #pending and n < 12 do
      local it = pending[i]; i = i + 1
      local uri = thumbURI(it.thumb)
      if uri then
        local d = dims[it.thumb]
        batch[it.id] = { u = uri, w = d and d[1], h = d and d[2] }
        sent[it.id] = it.thumb
        n = n + 1
      end
    end
    if n > 0 then panel:js("Clip.thumbs(" .. hs.json.encode(batch) .. ")") end
    if i <= #pending then pushTimer = hs.timer.doAfter(0.015, step) end
  end
  step()
end

-- Icons of the apps the items were copied from: { [app name] = data URI }. Entries saved before the
-- bundle id was recorded fall back to a running app of that name.
local function sourceIcons()
  local out, seen = {}, {}
  for _, e in ipairs(history) do
    if e.app and not seen[e.app] then
      seen[e.app] = true
      local bid = e.bid
      if not bid then
        local ok, app = pcall(hs.application.get, e.app)
        bid = ok and app and app:bundleID() or nil
      end
      out[e.app] = Panel.appIcon(bid)
    end
  end
  return out
end

-- Posters and scrub strips of the recordings, as data URIs, a few at a time.
local vSent = {} -- id -> key already delivered
local sentPage -- the page both were delivered to
local vPushTimer
local requested = {}
local function pushVideoThumbs()
  if vPushTimer then vPushTimer:stop(); vPushTimer = nil end
  local pending = {}
  for _, v in ipairs(videos) do
    if requested[v.id] and v.key and vSent[v.id] ~= v.key then
      local m = vmeta[v.key]
      if m and m.done then table.insert(pending, v) else queueVideo(v.path, v.key) end
    end
  end
  local i = 1
  local function step()
    vPushTimer = nil
    if not panel.visible then return end
    local batch, n = {}, 0
    while i <= #pending and n < 6 do
      local v = pending[i]; i = i + 1
      local m = vmeta[v.key] or {}
      batch[v.id] = { p = fileURI(posterPath(v.key), "image/jpeg") or false,
        s = m.frames and fileURI(stripPath(v.key), "image/jpeg") or nil, n = m.frames, dur = m.dur, w = m.w, h = m.h }
      vSent[v.id] = v.key
      n = n + 1
    end
    if n > 0 then panel:js("Clip.videoThumbs(" .. hs.json.encode(batch) .. ")") end
    if i <= #pending then vPushTimer = hs.timer.doAfter(0.02, step) end
  end
  step()
end

local function pushItems(andOpen, selectId)
  local json = hs.json.encode({ items = buildItems(), videos = buildVideos(), recDir = shortDir(M.recDir .. "/x"), now = os.time(),
    downloads = M.downloadState and M.downloadState() or nil,
    select = selectId, apps = sourceIcons(), gif = tool("ffmpeg") ~= nil })
  panel:js((andOpen and "Clip.open(" or "Clip.setItems(") .. json .. ")")
  pushThumbs()
  if andOpen then requested = {} end
end

onThumbReady = function()
  if panel and panel.visible then pushThumbs() end
end
onVideoReady = function()
  if panel and panel.visible then pushVideoThumbs() end
end

-- ---------------------------------------------------------------- actions from the page

local ownChange = -1

-- iCloud Drive may keep only the name of an old screenshot on this Mac; reading it would wait for the download with
-- the keyboard held. The first try starts the download in the background; once it is done the file can be read.
local asked = {}
local function inCloud(path)
  local a = hs.fs.attributes(path)
  if not a or a.blocks ~= 0 or a.size == 0 then asked[path] = nil; return false end
  if asked[path] == "here" then return false end -- read to the end: a small file may count no blocks at all
  asked[path] = asked[path] or Keep.task("/bin/dd", function(code) asked[path] = code == 0 and "here" or nil end,
    { "if=" .. path, "of=/dev/null", "bs=1m" })
  return true
end

local function writeToPasteboard(e)
  if e.kind == "text" then
    hs.pasteboard.setContents(e.text)
  else
    if not fileExists(e.path) then return false end
    if inCloud(e.path) then return false, "iCloud’dan indiriliyor · Birazdan yeniden dene" end
    if e.path:lower():match("%.png$") then
      local d = readFile(e.path)
      if not d then return false end
      hs.pasteboard.writeAllData({ ["public.png"] = d })
    else
      local img = hs.image.imageFromPath(e.path)
      if not img then return false end
      hs.pasteboard.writeObjects(img)
    end
  end
  ownChange = hs.pasteboard.changeCount()
  return true
end

local function bump(e, i)
  table.remove(history, i)
  e.t = os.time()
  table.insert(history, 1, e)
  save()
end

-- The player's hard link to a recording (see vplay)
local function linkOf(v) return VLINK_DIR .. "/" .. (v.key or hs.hash.MD5(v.path)) .. "." .. v.ext end

-- Videolar actions (ids from videoId)
local lastTrash = nil -- { from = original path, to = path in the Trash, side = sidecar pair } for Geri Al
local function videoAction(p, msg)
  local a = msg.action
  if a == "vrecord" then
    -- empty state: start a recording (Clipstia in video mode)
    p:hide(false)
    if Shot and Shot.start then Keep.after(0.2, function() Shot.start({ mode = "video" }) end) end
    return
  elseif a == "vundo" then
    local t = lastTrash
    lastTrash = nil
    if t and not hs.fs.attributes(t.from) and os.rename(t.to, t.from) then
      if t.sideTo then os.rename(t.sideTo, t.sideFrom) end
      scanVideos(); pushItems(false, videoId(t.from))
      p:js("Clip.toast('Geri alındı')")
    else
      p:js("Clip.toast('Geri alınamadı')")
    end
    return
  elseif a == "vfolder" then
    hs.fs.mkdir(M.recDir); p:leave(); open(M.recDir); return
  elseif a == "vmeta" then
    -- the player read the duration / size the background job could not (no ffprobe, Spotlight not ready)
    local v = findVideo(msg.id)
    if v and v.key and tonumber(msg.dur) then
      local m = vmeta[v.key] or {}
      if not m.dur then m.dur = tonumber(msg.dur) end
      if not m.w then m.w, m.h = tonumber(msg.w), tonumber(msg.h) end
      vmeta[v.key] = m; saveVmetaSoon()
    end
    return
  end
  local v = findVideo(msg.id)
  if not v or not hs.fs.attributes(v.path) then p:js("Clip.toast('Dosya bulunamadı')"); scanVideos(); pushItems(false); return end
  if a == "vplay" then
    -- the page plays file:// URLs below ~/.hammerspoon (its base URL): a hard link there, else the file itself
    local link = linkOf(v)
    local function send(path) p:js("Clip.vplay(" .. hs.json.encode({ id = v.id, src = "file://" .. urlPath(path) }) .. ")") end
    if hs.fs.attributes(link) then return send(link) end
    Keep.task("/bin/ln", function(code) send(code == 0 and link or v.path) end, { v.path, link })
  elseif a == "vopen" then
    p:leave(); open(v.path)
  elseif a == "vedit" then
    if v.ext == "gif" then p:js("Clip.toast('GIF düzenlenemez: önce kaydı aç')"); return end
    p:hide(false)
    if Rec and Rec.openEditor then Keep.after(0.15, function() Rec.openEditor(v.path) end) end
  elseif a == "vcopy" then
    local ok = pcall(function()
      local url = hs.sharing.fileURL(v.path)
      if not url then error("no url") end
      hs.pasteboard.writeObjects({ url })
    end)
    ownChange = hs.pasteboard.changeCount()
    p:js(ok and "Clip.toast('Video panoya kopyalandı')" or "Clip.toast('Kopyalanamadı')")
  elseif a == "vreveal" then
    p:leave(); open("-R", v.path)
  elseif a == "vrename" then
    local name = type(msg.name) == "string" and msg.name or ""
    name = name:gsub("[/:%c]", " "):gsub("^[%s%.]+", ""):gsub("%s+$", "")
    name = name:gsub("%." .. v.ext .. "$", "")
    if name == "" then p:js("Clip.toast('Ad boş olamaz')"); return end
    if #name > 160 then -- never in the middle of a letter
      local n = 160
      while n > 0 and (name:byte(n + 1) or 0) & 0xC0 == 0x80 do n = n - 1 end
      name = name:sub(1, n)
    end
    local dest = (v.path:match("^(.*)/[^/]+$") or M.recDir) .. "/" .. name .. "." .. v.ext
    if dest == v.path then return end
    -- a change of case only finds the video itself there
    local there = hs.fs.attributes(dest, "ino")
    if there and there ~= hs.fs.attributes(v.path, "ino") then p:js("Clip.toast('Bu adda bir video var')"); return end
    local oldSide = sidecarOf(v.path)
    if not os.rename(v.path, dest) then p:js("Clip.toast('Yeniden adlandırılamadı')"); return end
    if v.dl then trackDownload(dest, v.path) end
    if oldSide and hs.fs.attributes(oldSide) then os.rename(oldSide, sidecarOf(dest)) end
    scanVideos(); pushItems(false, videoId(dest))
    p:js("Clip.toast('Yeniden adlandırıldı')")
  elseif a == "vdelete" then
    local side = sidecarOf(v.path)
    local to = toTrash(v.path)
    if not to then p:js("Clip.toast('Silinemedi')"); return end
    local sideTo = side and hs.fs.attributes(side) and toTrash(side) or nil
    lastTrash = { from = v.path, to = to, sideFrom = side, sideTo = sideTo }
    os.remove(linkOf(v)) -- a second link would keep the movie on disk after the Trash is emptied
    scanVideos(); pushItems(false)
    p:js("Clip.vdeleted(" .. hs.json.encode({ name = v.name }) .. ")")
  end
end

-- Geri Al for the last deleted text, image or screenshot
local lastDelete
local function undoDelete(p)
  local d = lastDelete
  lastDelete = nil
  if not d then return end
  if d.to and (fileExists(d.from) or not os.rename(d.to, d.from)) then p:js("Clip.toast('Geri alınamadı')"); return end
  if d.shot then
    if d.pinned then shotPins[d.shot] = true; saveShotPins() end
    scanShots()
  else
    for i, x in ipairs(history) do -- copied again meanwhile: one entry, with the pin
      if (d.entry.kind == "text" and x.text == d.entry.text) or (d.entry.kind == "image" and x.path == d.entry.path) then
        d.entry.pinned = d.entry.pinned or x.pinned
        table.remove(history, i)
        break
      end
    end
    table.insert(history, math.min(d.idx, #history + 1), d.entry)
    save()
  end
  pushItems(false, d.shot and "shot:" .. d.shot or d.entry.id)
  p:js("Clip.toast('Geri alındı')")
end

-- The page has the first 6000 bytes of a long text; a search looks through the rest here. Same folding as NB.fold.
local FOLD = { ["İ"] = "i", ["I"] = "i", ["ı"] = "i", ["Ş"] = "s", ["ş"] = "s", ["Ğ"] = "g", ["ğ"] = "g", ["Ü"] = "u", ["ü"] = "u",
  ["Ö"] = "o", ["ö"] = "o", ["Ç"] = "c", ["ç"] = "c", ["Â"] = "a", ["â"] = "a", ["Î"] = "i", ["î"] = "i", ["Û"] = "u", ["û"] = "u" }
local function fold(s) return (s:gsub("[\195-\197][\128-\191]", FOLD):lower()) end
local function searchLong(p, q)
  local words, ids = {}, {}
  for w in fold(q):gmatch("%S+") do words[#words + 1] = w end
  if #words == 0 then return end
  for _, e in ipairs(history) do
    if e.kind == "text" and metaFor(e).truncated then
      local text, all = fold(e.text), true
      for _, w in ipairs(words) do if not text:find(w, 1, true) then all = false; break end end
      if all then ids[#ids + 1] = e.id end
    end
  end
  p:js("Clip.found(" .. hs.json.encode({ q = q, ids = ids }) .. ")")
end

local downloadAction -- below: the İndir sheet and the download list

local function handle(p, msg)
  local a, id = msg.action, msg.id
  if type(a) == "string" and a:sub(1, 2) == "dl" then return downloadAction(p, msg) end
  if a == "videoRange" and type(msg.ids) == "table" then
    requested = {}
    if p.visible then
      for _, key in ipairs(msg.ids) do requested[key] = true end
      pushVideoThumbs()
    end
    return
  end
  if type(a) == "string" and a:sub(1, 1) == "v" and (a == "vrecord" or a == "vundo" or a == "vfolder" or (type(id) == "string" and id:sub(1, 4) == "vid:")) then
    return videoAction(p, msg)
  end
  if a == "stay" then
    p:setStay(msg.on == true)
    hs.settings.set(K_STAY, p.stay)
    return p:js("Clip.stay(" .. tostring(p.stay) .. ")")
  end
  if a == "undo" then return undoDelete(p) end
  if a == "search" and type(msg.q) == "string" then return searchLong(p, msg.q) end
  local e, idx = findEntry(id)
  if not e then e = findShot(id) end
  if not e then return end

  if a == "paste" then
    local ok, why = writeToPasteboard(e)
    if not ok then hs.alert.show(why or "Öğe okunamadı", why and 2 or 1); return end
    if idx and not p.stay then bump(e, idx) end -- an open list does not jump, as with copying
    p:leave(true)
    PB.paste(p.prevApp)
  elseif a == "copy" then
    -- Copy keeps the panel open so several items can be picked one after another; the list does not jump.
    local ok, why = writeToPasteboard(e)
    if not ok then p:js("Clip.toast('" .. (why or "Öğe okunamadı") .. "')"); return end
    p:js("Clip.toast('Panoya kopyalandı')")
  elseif a == "edit" and idx and e.kind == "text" and type(msg.text) == "string" and msg.text:match("%S") then
    for i = #history, 1, -1 do
      if i ~= idx and history[i].kind == "text" and history[i].text == msg.text then
        e.pinned = e.pinned or history[i].pinned
        table.remove(history, i)
        if i < idx then idx = idx - 1 end
      end
    end
    e.text, e.edited = msg.text, true
    bump(e, idx)
    pushItems(false, e.id)
    p:js("Clip.toast('Güncellendi')")
  elseif a == "editImage" and (e.kind == "shot" or e.kind == "image") and e.path then
    -- open the image in Clipstia to crop / mark it up; saving there writes a new file
    p:hide(false)
    if Shot and Shot.editFile then Keep.after(0.2, function() Shot.editFile(e.path) end) end
  elseif a == "delete" and e.kind == "shot" then
    -- Screenshot files go to the Trash (recoverable), never straight to deletion.
    local to = toTrash(e.path)
    if to then
      lastDelete = { shot = e.name, from = e.path, to = to, pinned = shotPins[e.name] }
      if shotPins[e.name] then shotPins[e.name] = nil; saveShotPins() end
      scanShots()
      pushItems(false)
      p:js("Clip.deleted(true)")
    else
      p:js("Clip.toast('Silinemedi')")
    end
  elseif a == "delete" and idx then
    local to
    if e.kind == "image" and fileExists(e.path) then
      to = toTrash(e.path)
      if not to then p:js("Clip.toast('Silinemedi')"); return end
    end
    table.remove(history, idx)
    lastDelete = { entry = e, idx = idx, from = to and e.path, to = to }
    save()
    pushItems(false)
    p:js("Clip.deleted(" .. (to and "true" or "false") .. ")")
  elseif a == "pin" and e.kind == "shot" then
    -- a pinned screenshot is never cleaned up after SHOT_KEEP_DAYS
    shotPins[e.name] = (not shotPins[e.name]) or nil
    saveShotPins()
    pushItems(false)
  elseif a == "pin" and idx then
    e.pinned = not e.pinned or nil
    save()
    pushItems(false)
  elseif a == "reveal" then
    if e.kind == "text" then
      local url = e.text:match("^%s*(https?://%S+)%s*$")
      if not url then return end
      p:leave()
      hs.urlevent.openURL(url)
    else
      p:leave()
      open("-R", e.path)
    end
  end
end

local pendingSheet = nil -- ⌃⌥D: open the İndir sheet once the panel is up
local pendingVideo = nil -- Videolar'da Aç: the view (and the file) to show once the panel is up
panel = Panel.new({
  name = "clip", html = HTML_FILE, w = W, h = H,
  -- Load once with a base URL so WebKit can open recordings under clipdata/vlinks.
  baseURL = "file://" .. urlPath(BASE) .. "/",
  onMessage = handle,
  onShow = function()
    if panel.page ~= sentPage then sentPage, sent, vSent = panel.page, {}, {} end -- a new page has no pictures yet
    scanShots(); scanVideos(); pushItems(true)
    panel:js("Clip.stay(" .. tostring(panel.stay == true) .. ")")
    if pendingSheet then local f = pendingSheet; pendingSheet = nil; f() end
    if pendingVideo then
      local pv = pendingVideo
      pendingVideo = nil
      panel:js("Clip.openVideos(" .. hs.json.encode({ id = type(pv) == "string" and videoId(pv) or nil }) .. ")")
    end
  end,
})
panel:setStay(hs.settings.get(K_STAY) ~= false)
M.panel = panel
shotsAnswered = function() if scanShots() and panel.visible then pushItems(false) end end
videosAnswered = function() scanVideos(); if panel.visible then pushItems(false) end end
function M.toggle() panel:toggle() end

-- path (optional): select that recording in the Videolar view
function M.openVideos(path)
  pendingVideo = path or true
  if panel.visible then
    panel.opts.onShow(panel)
    panel:refocus()
  else
    panel:show()
  end
end

-- Unassigned shortcut in the registry: open Pastia straight on Videolar.
if Keys and Keys.define then
  Keep.after(0, function()
    Keys.define({ id = "download", group = "Araçlar", label = "Pastia · Tarayıcıdaki Videoyu İndir", default = "ctrl+alt+d",
      hidden = DL == nil, fn = function() M.downloadFront() end })
    Keys.define({ id = "videos", group = "Araçlar", label = "Pastia · Videolar (Ekran Kayıtları)", default = false, fn = function()
      if panel.visible then panel:hide(true) else M.openVideos() end
    end })
  end)
end

-- ---------------------------------------------------------------- pasteboard watcher

local imageQuietUntil, pauseUntil = 0, 0
-- Ignore every pasteboard change for a moment (used by helpers that borrow the pasteboard).
function M.pause(sec) pauseUntil = hs.timer.secondsSinceEpoch() + (sec or 0.5) end
function M.own(count) ownChange = count end -- this one change is ours (a snippet being pasted): never record it
-- Lightshot hands its capture over through the pasteboard; it is already saved to the screenshots folder.
function M.quietImages(sec) imageQuietUntil = hs.timer.secondsSinceEpoch() + (sec or 2) end

local function addEntry(e)
  for i, old in ipairs(history) do
    if (e.kind == "text" and old.text == e.text) or (e.kind == "image" and old.path == e.path) then
      -- the same entry moves up: an open editor or download sheet is still on it
      e.pinned, e.id, e.edited = old.pinned, old.id, old.edited
      table.remove(history, i)
      break
    end
  end
  local app = hs.application.frontmostApplication()
  e.id, e.t, e.app = e.id or newId(), os.time(), app and app:name() or nil
  e.bid = app and app:bundleID() or nil
  table.insert(history, 1, e)
  trim()
  save()
  if panel.visible then pushItems(false) end
end

-- ---------------------------------------------------------------- video downloads (download.lua)
-- A copied link's preview has İndir: the page asks for the video's details (dlInfo), shows the quality
-- sheet and starts the download (dlStart). Progress streams back as Clip.downloads(list); finished files are
-- listed in Videolar. ⌃⌥D does the same for the tab in front.

-- yt-dlp's name for the browser a link came from, for "Tarayıcı oturumuyla dene" (its cookies).
local COOKIE_BROWSER = {
  ["com.apple.Safari"] = "safari", ["com.google.Chrome"] = "chrome", ["com.brave.Browser"] = "brave",
  ["com.microsoft.edgemac"] = "edge", ["org.mozilla.firefox"] = "firefox", ["com.vivaldi.Vivaldi"] = "vivaldi",
  ["com.operasoftware.Opera"] = "opera", ["org.chromium.Chromium"] = "chromium",
}
local BROWSER_NAME = { safari = "Safari", chrome = "Chrome", brave = "Brave", edge = "Edge", firefox = "Firefox",
  vivaldi = "Vivaldi", opera = "Opera", chromium = "Chromium" }
-- AppleScript that returns the front tab's address (Automation permission is asked once per browser).
local TAB_SCRIPT = {
  ["com.apple.Safari"] = 'tell application id "com.apple.Safari" to return URL of front document',
}
for _, bid in ipairs({ "com.google.Chrome", "com.brave.Browser", "com.microsoft.edgemac", "company.thebrowser.Browser",
    "com.vivaldi.Vivaldi", "com.operasoftware.Opera", "org.chromium.Chromium" }) do
  TAB_SCRIPT[bid] = 'tell application id "' .. bid .. '" to return URL of active tab of front window'
end

local function jobView(j)
  local p = j.p or {}
  return { id = j.id, title = j.current or j.title, thumb = j.thumb, state = j.state, url = j.url,
    percent = p.percent, speed = p.speed, eta = p.eta, total = p.total, index = p.index, count = p.count,
    part = j.part, post = j.post or nil, note = j.note, partial = j.partial, error = j.error, hint = j.hint, audio = j.audio or nil,
    height = j.height, files = #j.files, browser = j.browser, cookies = j.cookies,
    name = j.files[1] and j.files[1]:match("[^/]+$") or nil }
end
function M.downloadState()
  if not DL then return nil end
  local out = {}
  for _, j in ipairs(DL.jobs) do out[#out + 1] = jobView(j) end
  local key = Keys and Keys.keys and Keys.keys("download") or nil
  return { jobs = out, ready = DL.ytdlp() ~= nil, ffmpeg = DL.ffmpeg() ~= nil, dir = shortDir(DL.dir() .. "/x"),
    key = key ~= "" and key or nil }
end

local dlPushTimer
local function pushDownloads()
  if dlPushTimer then return end
  dlPushTimer = hs.timer.doAfter(0.05, function()
    dlPushTimer = nil
    if panel and panel.visible then panel:js("Clip.downloads(" .. hs.json.encode(M.downloadState()) .. ")") end
  end)
end

if DL then
  DL.onChange = function(job)
    if job.state == "done" and not job.announced then
      job.announced = true
      for _, f in ipairs(job.files) do trackDownload(f) end
      scanVideos()
      if panel and panel.visible then
        pushItems(false)
      else
        local name = #job.files > 1 and string.format("%d video", #job.files) or (job.files[1] or ""):match("([^/]+)$") or ""
        pcall(function()
          hs.notify.new(function()
            if job.audio then open("-R", job.files[1]) else M.openVideos(job.files[1]) end
          end, { title = "İndirildi", informativeText = name,
            hasActionButton = true, actionButtonTitle = job.audio and "Finder'da Göster" or "Videolar'da Aç", withdrawAfter = 10 }):send()
        end)
      end
    elseif job.state == "failed" and not job.announced and not (panel and panel.visible) then
      job.announced = true
      hs.alert.show("İndirilemedi · ayrıntı Pastia'da", 2)
    end
    pushDownloads()
  end
end

downloadAction = function(p, msg)
  local a = msg.action
  if not DL then p:js("Clip.toast('İndirme modülü yüklenemedi')"); return end
  if a == "dlInstall" then p:hide(false); DL.install(); return end
  if a == "dlInfo" then
    local e = findEntry(msg.id)
    local url = e and e.kind == "text" and e.text:match("^%s*(https?://%S+)%s*$")
    if not url then return end
    local browser = e.bid and COOKIE_BROWSER[e.bid]
    DL.info(url, function(info, err)
      local out = info or { error = err ~= "missing" and err or nil, missing = err == "missing" or nil }
      out.id, out.browser, out.browserName = msg.id, browser, browser and BROWSER_NAME[browser]
      if panel.visible then panel:js("Clip.dlInfo(" .. hs.json.encode(out) .. ")") end
    end)
    return
  end
  if a == "dlStart" then
    local e = findEntry(msg.id)
    local url = e and e.kind == "text" and e.text:match("^%s*(https?://%S+)%s*$")
    if not url or type(msg.opts) ~= "table" then p:js("Clip.toast('Bağlantı listede yok, yeniden yapıştır')"); return end
    local o = msg.opts
    local job, err = DL.start({ url = url, title = type(o.title) == "string" and o.title or nil,
      thumb = type(o.thumb) == "string" and o.thumb:match("^https://") and o.thumb or nil,
      height = tonumber(o.height), audio = o.audio == true, subs = o.subs == true,
      from = tonumber(o.from), to = tonumber(o.to), playlist = o.playlist == true, anyCodec = o.anyCodec == true })
    if not job then
      if err == "missing" then p:js("Clip.dlInfo(" .. hs.json.encode({ id = msg.id, missing = true }) .. ")")
      else p:js("Clip.toast(" .. hs.json.encode(err or "Başlatılamadı") .. ")") end
      return
    end
    job.browser = e.bid and COOKIE_BROWSER[e.bid]
    pushDownloads()
    return
  end
  if a == "dlClear" then DL.clear(); pushDownloads(); return end
  if a == "dlFolder" then p:leave(); hs.fs.mkdir(DL.dir()); open(DL.dir()); return end
  -- a link typed or pasted on the İndir tab: it joins the history like a copy, then the sheet opens on it
  if a == "dlUrl" then
    local url = type(msg.url) == "string" and msg.url:match("^%s*(https?://%S+)%s*$")
    if not url or not DL.isUrl(url) then p:js("Clip.dlReject('Bu bir video bağlantısı değil')"); return end
    local e
    for _, x in ipairs(history) do if x.kind == "text" and x.text == url then e = x; break end end
    if not e then addEntry({ kind = "text", text = url }); e = history[1] end
    pushItems(false, e.id)
    p:js("Clip.dlOpen(" .. hs.json.encode({ id = e.id, tab = true }) .. ")")
    return
  end
  local job = DL.find(msg.job)
  if not job then return end
  if a == "dlCancel" then DL.cancel(job.id)
  elseif a == "dlRetry" then DL.retry(job.id, { cookies = msg.cookies and job.browser or nil })
  elseif a == "dlShow" and job.files[1] then
    if job.audio and #job.files == 1 then p:leave(); open("-R", job.files[1]) -- not a video
    elseif #job.files == 1 then M.openVideos(job.files[1]) else p:leave(); open(job.subdir or job.dir) end
  elseif a == "dlReveal" and job.files[1] then p:leave(); open("-R", job.files[1])
  end
  pushDownloads()
end

-- ⌃⌥D: the address of the browser tab in front (else a link on the clipboard) goes into Pastia's history,
-- Pastia opens on it and shows the İndir sheet.
local asking
function M.downloadFront()
  if asking then return end
  local app = hs.application.frontmostApplication()
  local bid = app and app:bundleID() or ""
  local function go(url)
    asking = nil
    if not url and not PB.currentIsSecret() then
      local c = hs.pasteboard.getContents()
      url = c and c:match("^%s*(https?://%S+)%s*$")
    end
    if not url then
      hs.alert.show("Video bağlantısı yok · tarayıcıda videonun sayfasını aç ya da bağlantıyı kopyala", 2.4)
      return
    end
    addEntry({ kind = "text", text = url })
    local e = history[1]
    if COOKIE_BROWSER[bid] then e.bid = bid end
    local function sheet() panel:js("Clip.dlOpen(" .. hs.json.encode({ id = e.id, tab = true }) .. ")") end
    if panel.visible then pushItems(false, e.id); sheet(); panel:refocus()
    else
      pendingSheet = sheet
      panel:show()
    end
  end
  if not TAB_SCRIPT[bid] then return go() end
  -- a busy browser, or the permission question of the first use, must not hold Hammerspoon
  asking = true
  Keep.timedTask(30, "/usr/bin/osascript", function(code, out)
    go(code == 0 and (out or ""):match("^%s*(https?://%S+)%s*$") or nil)
  end, { "-e", TAB_SCRIPT[bid] })
end

-- Hub tile / İndir: Pastia opens on its İndir tab.
function M.openDownloads()
  local function go() panel:js("Clip.openDownloads()") end
  if panel.visible then go(); panel:refocus() else pendingSheet = go; panel:show() end
end

local function captureImage()
  if hs.timer.secondsSinceEpoch() < imageQuietUntil then return end
  local data = hs.pasteboard.readDataForUTI("public.png")
  if not data or #data == 0 then
    local img = hs.pasteboard.readImage()
    if not img then return end
    local tmp = DATA_DIR .. "/incoming.png"
    if not img:saveToFile(tmp) then return end
    data = readFile(tmp)
    os.remove(tmp)
    if not data or #data == 0 then return end
  end
  local path = IMG_DIR .. "/" .. hs.hash.MD5(data) .. ".png"
  if not fileExists(path) and not writeFile(path, data) then
    return hs.alert.show("Görsel geçmişe eklenemedi · Boş alanı kontrol et", 2)
  end
  addEntry({ kind = "image", path = path })
  queueThumb(path, thumbPathFor(path))
end

M.watcher = hs.pasteboard.watcher.new(function(text)
  if hs.pasteboard.changeCount() == ownChange then return end
  if hs.timer.secondsSinceEpoch() < pauseUntil then return end
  local types = hs.pasteboard.pasteboardTypes() or {}
  if PB.isSecret(types) or PB.frontAppIsSecret() then return end
  local hasImage = false
  for _, t in ipairs(types) do
    if IMAGE_TYPES[t] then hasImage = true end
  end
  if text and #text > TEXT_BYTES_MAX then return end
  if text and text:match("%S") then
    addEntry({ kind = "text", text = text })
  elseif hasImage then
    captureImage()
  end
end)
M.watcher:start()

-- ---------------------------------------------------------------- screenshots folder watcher + warm-up

local scanTimer
local watchFolder
watchFolder = function(key, dir, onChange)
  if not answers(dir, function() watchFolder(key, dir, onChange) end) or not Media.ensureDir(dir) then return end
  local watcher = hs.pathwatcher.new(dir, onChange)
  if watcher then M[key] = watcher:start() end
end
watchFolder("shotWatcher", M.shotDir, function()
  if scanTimer then scanTimer:stop() end
  scanTimer = hs.timer.doAfter(0.5, function()
    scanShots()
    if panel.visible then pushItems(false) end
  end)
end)

-- Recordings folder: new recordings, exports, renames from Finder.
local vScanTimer
watchFolder("recWatcher", M.recDir, function()
  if vScanTimer then vScanTimer:stop() end
  vScanTimer = hs.timer.doAfter(0.6, function()
    scanVideos()
    if panel.visible then pushItems(false) end
  end)
end)

-- Clean up old unpinned screenshots at start and then a few times a day.
M.pruneTimer = hs.timer.doEvery(6 * 3600, function()
  if pruneShots() > 0 then scanShots(); if panel.visible then pushItems(false) end end
end)

-- Drop stale cache files. Rendering posters waits until their rows are visible.
Keep.after(1, function()
  pruneShots()
  local scannedShots, live = scanShots(), {}
  local function want(path)
    local tp = thumbPathFor(path)
    if tp then live[tp:match("[^/]+$")] = true end
  end
  for _, s in ipairs(shots) do want(s.path) end
  for _, e in ipairs(history) do if e.kind == "image" and e.path then want(e.path) end end
  for f in hs.fs.dir(THUMB_DIR) do
    if scannedShots and f:match("%.jpg$") and not live[f] then
      os.remove(THUMB_DIR .. "/" .. f)
      dims[THUMB_DIR .. "/" .. f] = nil
    end
  end
  -- Recordings: remove stale posters and player links.
  local scanned, vlive = scanVideos(), {}
  for _, v in ipairs(videos) do if v.key then vlive[v.key] = true end end
  for f in hs.fs.dir(VTHUMB_DIR) do
    local k = f:match("^(%x+)%.")
    if scanned and k and not vlive[k] then os.remove(VTHUMB_DIR .. "/" .. f); vmeta[k] = nil end
  end
  for f in hs.fs.dir(VLINK_DIR) do if f:sub(1, 1) ~= "." then os.remove(VLINK_DIR .. "/" .. f) end end
  saveVmetaSoon()
end)

if DL and DL.sweep then Keep.after(90, function() DL.recover(); DL.sweep() end) end
save()
return M
