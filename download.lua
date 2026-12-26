-- Video downloads for Pastia (clipboard.lua): a copied link's preview offers İndir. yt-dlp does the work out
-- of process (hs.task); this module only builds its arguments and reads the lines it is asked to print.
--
-- What it does beyond a plain yt-dlp call (and beyond most downloader apps):
--   * M.info first: title, poster, length, the heights on offer with an estimated size each, subtitles,
--     and whether the link is a playlist, so the user picks a quality before anything is fetched.
--   * QuickTime-friendly by default: H.264 + AAC is preferred up to the chosen height (4K and 1440p only
--     exist as VP9/AV1 on most sites and are taken as they are), merged into one MP4 with chapters and tags.
--   * 4 fragments at a time (-N 4) and 10 retries per fragment: faster, and a dropped connection resumes.
--   * Trim before download (from / to), subtitles (Turkish and English) embedded in the file, whole playlists
--     into their own folder, sound only as M4A.
--   * Two downloads run at once, the rest queue. Partial files live in a cache folder, never in Downloads,
--     and are removed on cancel or failure. Sound-only downloads are made there too and moved in when done,
--     so they never touch a video of the same name that is already in Downloads.
--   * yt-dlp finds ffmpeg and Deno (YouTube's JavaScript challenges) even though Hammerspoon's PATH has no
--     Homebrew directory. A site that changed its page ("Unable to extract"…) gets one automatic
--     `brew upgrade yt-dlp` and a retry. A page that wants a signed-in user can be retried with the
--     browser's cookies, but only when the user presses that button (macOS may ask for permission).
-- Nothing here stores credentials; cookies are read by yt-dlp for that one download and not kept.
--
-- API: M.ytdlp(), M.info(url, cb(info|nil, err)), M.start(opts) -> job, M.cancel(id), M.retry(id, { cookies })
--      M.jobs (newest first), M.onChange = function(job) end, M.parse(line), M._args(job) (tests)
local Keep = require("keep")
local Media = require("media")
local M = { jobs = {}, PARALLEL = 2, INFO_TIMEOUT = 60 }

local HOME = os.getenv("HOME")
local function cfg()
  local ok, C = pcall(require, "config")
  return ok and type(C) == "table" and C or {}
end
local EN = cfg().language == "en"
local function T(tr, en) return EN and en or tr end

local function exists(p) return p and hs.fs.attributes(p, "mode") == "file" end
local function firstFile(list) for _, p in ipairs(list) do if exists(p) then return p end end end
local BREW_DIRS = { "/opt/homebrew/bin", "/usr/local/bin" }
local function brewTool(name)
  local list = {}
  for _, d in ipairs(BREW_DIRS) do list[#list + 1] = d .. "/" .. name end
  list[#list + 1] = HOME .. "/.local/bin/" .. name
  list[#list + 1] = HOME .. "/.deno/bin/" .. name
  return firstFile(list)
end

function M.ytdlp()
  local own = cfg().ytDlpPath
  if type(own) == "string" and exists(own) then return own end
  return brewTool("yt-dlp")
end
function M.ffmpeg() return brewTool("ffmpeg") end
function M.dir() return cfg().downloadDir or (HOME .. "/Downloads") end
M.CACHE = HOME .. "/Library/Caches/Nimbstia/downloads"
local function sh(s) return "'" .. tostring(s):gsub("'", "'\\''") .. "'" end

-- yt-dlp's name for a site, as the site writes it: "YoutubeTab" is YouTube, "Generic" says nothing.
local SITES = { Youtube = "YouTube", Twitter = "X" }
local function siteName(key, domain)
  if type(key) ~= "string" or key == "Generic" then return domain end
  for prefix, name in pairs(SITES) do if key:sub(1, #prefix) == prefix then return name end end
  return key
end

-- yt-dlp's error line, shortened for a person: no "[extractor] id:" prefix, no "(caused by …)" tail.
function M.tidy(text)
  local s = tostring(text or ""):gsub("^ERROR:%s*", "")
  s = s:gsub("^%[[%w:_%-]+%]%s*[^:%s]+:%s*", ""):gsub("%s*%(caused by .*$", ""):gsub("%s*;%s*please report this issue.*$", "")
  if s:match("HTTP Error 404") then return T("Sayfa ya da video bulunamadı (404)", "Page or video not found (404)") end
  if s:match("^Unsupported URL") then return T("Bu sayfada indirilebilir video yok", "No downloadable video on this page") end
  if #s > 160 then s = s:sub(1, 157) .. "…" end
  return s
end

function M.isUrl(s) return type(s) == "string" and #s < 4096 and s:match("^https?://[%w%-%._~:/%?#%[%]@!%$&'%(%)%*%+,;=%%]+$") ~= nil end

-- yt-dlp runs with Homebrew on PATH so it finds deno / ffprobe / AtomicParsley like it does in Terminal.
local function env()
  local e = {}
  for _, k in ipairs({ "HOME", "LANG", "TMPDIR", "USER" }) do e[k] = os.getenv(k) end
  e.PATH = table.concat(BREW_DIRS, ":") .. ":" .. HOME .. "/.deno/bin:/usr/bin:/bin:/usr/sbin:/sbin"
  e.PYTHONUNBUFFERED = "1"
  return e
end

local function newTask(bin, args, done, stream)
  local t = hs.task.new(bin, done, stream, args)
  if t and t.setEnvironment then pcall(t.setEnvironment, t, env()) end
  return t
end

---------------------------------------------------------------------------------------------------- info
local function heightsOf(d)
  local by, audio = {}, 0
  for _, f in ipairs(type(d.formats) == "table" and d.formats or {}) do
    local h = tonumber(f.height)
    local size = tonumber(f.filesize) or tonumber(f.filesize_approx)
    if h and h >= 144 and f.vcodec and f.vcodec ~= "none" then
      local cur = by[h] or { height = h }
      if size and (not cur.size or size > cur.size) then cur.size = size end
      cur.h264 = cur.h264 or tostring(f.vcodec):match("^avc") ~= nil
      cur.fps = math.max(cur.fps or 0, tonumber(f.fps) or 0)
      by[h] = cur
    elseif f.vcodec == "none" and f.acodec and f.acodec ~= "none" then
      audio = math.max(audio, size or 0)
    end
  end
  local list = {}
  for _, v in pairs(by) do
    if v.size and audio > 0 then v.size = v.size + audio end
    list[#list + 1] = v
  end
  table.sort(list, function(a, b) return a.height > b.height end)
  return list, audio > 0 and audio or nil
end

local function subsOf(d)
  local langs, seen = {}, {}
  for _, key in ipairs({ "subtitles", "automatic_captions" }) do
    if type(d[key]) == "table" then
      for lang in pairs(d[key]) do
        local base = tostring(lang):match("^(%a%a)")
        if (base == "tr" or base == "en") and not seen[base] then seen[base] = true; langs[#langs + 1] = base end
      end
    end
  end
  table.sort(langs, function(a, b) return a > b end) -- tr before en
  return langs
end

function M.info(url, cb)
  local bin = M.ytdlp()
  if not bin then return cb(nil, "missing") end
  if not M.isUrl(url) then return cb(nil, T("Bağlantı geçersiz", "Invalid link")) end
  local args = { "-J", "--no-warnings", "--flat-playlist", "--no-playlist", "--socket-timeout", "15", "--", url }
  -- The answer is often larger than a pipe buffer: read it while yt-dlp runs, or it would block for ever.
  local outs, errs, answered, timer = {}, {}, false, nil
  local function collect(out, err) outs[#outs + 1] = out or ""; errs[#errs + 1] = err or "" end
  local function conclude(code, last)
    if answered then return end
    local out, err = table.concat(outs), table.concat(errs)
    -- the last piece can arrive a moment after the end
    if not last and code == 0 and not (out:match("%S") and pcall(hs.json.decode, out)) then
      return Keep.after(0.3, function() conclude(code, true) end)
    end
    answered = true
    Keep.cancel(timer)
    if code ~= 0 then
      local msg = (err or ""):match("ERROR:%s*([^\n]+)") or (out or ""):match("ERROR:%s*([^\n]+)")
      return cb(nil, msg and M.tidy(msg) or T("Bu sayfada video bulunamadı", "No video found on this page"))
    end
    local ok, d = pcall(hs.json.decode, out or "")
    if not ok or type(d) ~= "table" then return cb(nil, T("yt-dlp yanıtı okunamadı", "Could not read yt-dlp's answer")) end
    local info = { url = url, title = d.title or d.id or url, uploader = d.uploader or d.channel or d.playlist_uploader,
      site = siteName(d.extractor_key, d.webpage_url_domain), duration = tonumber(d.duration), live = d.is_live == true,
      thumb = type(d.thumbnail) == "string" and d.thumbnail:match("^https://") and d.thumbnail or nil }
    if d._type == "playlist" then
      info.playlist = true
      info.count = tonumber(d.playlist_count) or (type(d.entries) == "table" and #d.entries) or nil
      if not info.thumb and type(d.thumbnails) == "table" and d.thumbnails[#d.thumbnails] then
        local th = d.thumbnails[#d.thumbnails].url
        info.thumb = type(th) == "string" and th:match("^https://") and th or nil
      end
    else
      info.heights, info.audioSize = heightsOf(d)
      info.subs = subsOf(d)
      info.inList = url:match("[?&]list=") ~= nil
    end
    info.ffmpeg = M.ffmpeg() ~= nil
    cb(info)
  end
  local t = newTask(bin, args, function(code, out, err) collect(out, err); conclude(code) end, function(_, out, err) collect(out, err); return true end)
  if not t or not t:start() then return cb(nil, T("yt-dlp başlatılamadı", "yt-dlp did not start")) end
  if not answered then
    timer = Keep.after(M.INFO_TIMEOUT, function()
      if answered then return end
      answered = true
      if t:isRunning() then t:terminate() end
      cb(nil, T("Site yanıt vermedi, yeniden dene", "The site did not answer, try again"))
    end)
  end
  return t
end

---------------------------------------------------------------------------------------------------- lines
-- Lines yt-dlp is asked to print (fields split by "|"):
--   NIMBP|downloaded|total|estimate|speed|eta|index|count   progress of the current stream (NA when unknown)
--   NIMBT|id|title                                            before each video's download
--   NIMBF|path                                                after each finished file is in place
local function num(v) return tonumber(v) end
function M.parse(line)
  local kind, rest = line:match("^(NIMB%u)|(.*)$")
  if not kind then
    local err = line:match("^ERROR:%s*(.+)$")
    if err then return { kind = "error", text = err } end
    if line:match("^%[Merger%]") or line:match("^%[ExtractAudio%]") or line:match("^%[FFmpeg") or line:match("^%[EmbedSubtitle") then
      return { kind = "post" }
    end
    return nil
  end
  local f = {}
  for part in (rest .. "|"):gmatch("(.-)|") do f[#f + 1] = part end
  if kind == "NIMBP" then
    local done, total = num(f[1]), num(f[2]) or num(f[3])
    return { kind = "progress", done = done, total = total,
      percent = (done and total and total > 0) and math.min(100, done / total * 100) or nil,
      speed = num(f[4]), eta = num(f[5]), index = num(f[6]), count = num(f[7]) }
  elseif kind == "NIMBT" then
    return { kind = "title", id = f[1], title = table.concat(f, "|", 2) }
  elseif kind == "NIMBF" then
    return { kind = "file", path = rest }
  end
end

-- What a yt-dlp error means for the user: "cookies" (sign-in / bot check), "update" (the site changed),
-- "unsupported", or nil.
function M.classify(text)
  local s = (text or ""):lower()
  local function has(w) return s:find(w, 1, true) ~= nil end
  if has("sign in") or has("login") or has("log in") or has("not a bot") or (has("age") and has("restrict"))
    or has("private video") or has("members") or has("cookies") then
    return "cookies"
  end
  if has("unsupported url") then return "unsupported" end
  if has("unable to extract") or has("nsig") or has("signature") or has("http error 403")
    or has("please report this issue") or has("update") then
    return "update"
  end
end

local function clock(s)
  s = tonumber(s)
  if not s then return nil end
  s = math.max(0, math.floor(s))
  return string.format("%d:%02d:%02d", s // 3600, s // 60 % 60, s % 60)
end

local function stamp(s)
  s = tonumber(s)
  if not s then return nil end
  s = math.max(0, math.floor(s))
  if s >= 3600 then return string.format("%dh%02dm%02ds", s // 3600, s // 60 % 60, s % 60) end
  return string.format("%dm%02ds", s // 60, s % 60)
end

local function args(job)
  local ff = M.ffmpeg()
  local a = { "--newline", "--progress", "--no-colors", "--no-mtime", "--no-simulate", "--no-warnings",
    "-N", "4", "--retries", "10", "--fragment-retries", "10", "--socket-timeout", "20",
    "--progress-template",
    "download:NIMBP|%(progress.downloaded_bytes)s|%(progress.total_bytes)s|%(progress.total_bytes_estimate)s|%(progress.speed)s|%(progress.eta)s|%(info.playlist_index)s|%(info.n_entries)s",
    "--print", "before_dl:NIMBT|%(id)s|%(title)s",
    "--print", "after_move:NIMBF|%(filepath)s",
    "-P", job.audio and job.stage or job.dir, "-P", "temp:" .. job.stage .. "/parts" }
  local function add(...) for _, x in ipairs({ ... }) do a[#a + 1] = x end end
  -- The quality is part of the name: yt-dlp takes a file of the same name for the finished download, so 720p asked
  -- after 240p would be reported as done with the old file.
  local kind = job.audio and "" or "%(height& {}p|)s" .. (job.subs and ff and T(" altyazılı", " subtitled") or "")
  if job.playlist then
    add("--yes-playlist", "-o", "%(playlist_title,playlist_id).80B/%(playlist_index)03d %(title).100B [%(id)s]" .. kind .. ".%(ext)s")
  else
    -- a trimmed part gets its range in the name, so it never collides with (or is mistaken for) the whole video
    local cut = ""
    if ff and (job.from or job.to) then
      cut = " (" .. (stamp(job.from) or "0m00s") .. "-" .. (stamp(job.to) or T("son", "end")) .. ")"
    end
    add("--no-playlist", "-o", "%(title).120B [%(id)s]" .. kind .. cut .. ".%(ext)s")
  end
  if ff then add("--ffmpeg-location", ff) end
  if job.audio then
    if ff then add("-f", "ba/b", "-x", "--audio-format", "m4a", "--embed-metadata")
    else add("-f", "ba[ext=m4a]/ba/b") end
  else
    local h = tonumber(job.height)
    local sort = (h and ("res:" .. h .. ",") or "") .. "vcodec:h264,acodec:aac"
    if job.anyCodec then sort = h and ("res:" .. h) or "res" end
    if ff then
      add("-S", sort, "-f", "bv*+ba/b", "--merge-output-format", "mp4", "--embed-metadata", "--embed-chapters")
    else
      add("-S", sort, "-f", "b[ext=mp4]/b") -- no ffmpeg: one file that already has picture and sound
    end
    if job.subs and ff then add("--write-subs", "--write-auto-subs", "--sub-langs", "tr,en", "--embed-subs") end
  end
  if ff and (job.from or job.to) then
    add("--download-sections", "*" .. (clock(job.from) or "0:00:00") .. "-" .. (clock(job.to) or "inf"), "--force-keyframes-at-cuts")
  end
  if job.cookies then add("--cookies-from-browser", job.cookies) end
  add("--", job.url)
  return a
end
M._args = args

---------------------------------------------------------------------------------------------------- jobs
local seq = 0
local running = 0
local function changed(job) if M.onChange then pcall(M.onChange, job) end end

local removePartials
removePartials = function(job)
  if not Media.answers(job.dir, function() removePartials(job) end) then return end
  for id in pairs(job.ids or {}) do
    local tag = "[" .. id .. "]"
    for _, dir in ipairs({ job.dir, job.subdir }) do
      local ok, iter, d = pcall(hs.fs.dir, dir)
      if ok and iter then
        for f in iter, d do
          if f:find(tag, 1, true) and (f:match("%.part$") or f:match("%.ytdl$") or f:match("%.part%-Frag%d+") or f:match("%.f%d+%.%w+$")
              or f:match("%.temp%.%w+$") or f:match("%.%a%a%.vtt$") or f:match("%.webp$")) then
            os.remove(dir .. "/" .. f)
          end
        end
      end
    end
  end
end

local pump

local function upgradeThenRetry(job)
  local brew = firstFile({ "/opt/homebrew/bin/brew", "/usr/local/bin/brew" })
  local bin = M.ytdlp() or ""
  if not brew or not (bin:find("/opt/homebrew/", 1, true) or bin:find("/usr/local/", 1, true)) then return false end
  job.state, job.note = "updating", T("yt-dlp güncelleniyor…", "Updating yt-dlp…")
  changed(job)
  local t = newTask(brew, { "upgrade", "yt-dlp" }, function()
    if job.state ~= "updating" then return end -- cancelled meanwhile
    job.state, job.note, job.error, job.hint, job.p = "queued", nil, nil, nil, nil
    changed(job)
    pump()
  end)
  if not t or not t:start() then return false end
  return true
end

-- A free name in dir for file (adds " (2)", " (3)"… before the extension).
local function freeName(dir, file)
  local base, ext = file:match("^(.*)(%.[^.]+)$")
  if not base then base, ext = file, "" end
  local cand, n = dir .. "/" .. file, 1
  while exists(cand) do n = n + 1; cand = dir .. "/" .. base .. " (" .. n .. ")" .. ext end
  return cand
end
-- Sound-only files are made in the job's stage folder; move them into the download folder. done(ok) comes once
-- every file was tried. A file that cannot be moved stays where it is: it is the only copy. Another volume needs a
-- real copy, which runs on its own (mv) so a slow disk cannot freeze Hammerspoon.
local moveStaged
moveStaged = function(job, done)
  local waiting = true
  if not Media.answers(job.dir, function() if waiting then waiting = false; moveStaged(job, done) end end) then
    -- a drive that never answers: the file stays, the row says so and offers to try again
    Keep.after(60, function() if waiting then waiting = false; done(false) end end)
    return
  end
  local ok, i = true, 0
  local function step()
    i = i + 1
    local f = job.files[i]
    if not f then return done(ok) end
    local rel = f:sub(1, #job.stage + 1) == job.stage .. "/" and f:sub(#job.stage + 2)
    if not rel then return step() end
    local sub, name = rel:match("^(.*)/([^/]+)$")
    local dir = sub and (job.dir .. "/" .. sub) or job.dir
    Media.ensureDir(dir)
    local dst = freeName(dir, name or rel)
    local function moved()
      job.files[i] = dst
      if sub then job.subdir = dir end
      step()
    end
    if os.rename(f, dst) then return moved() end
    -- copied under a hidden name first: a copy that is cut short never looks like the finished file
    local part = dir .. "/.nimbstia-" .. job.id .. ".part"
    local t = newTask("/bin/mv", { "-f", f, part }, function(code)
      if code == 0 and os.rename(part, dst) then return moved() end
      if exists(f) then os.remove(part) elseif exists(part) then job.files[i] = part end
      ok = false
      step()
    end)
    if not t or not t:start() then ok = false; step() else job.mover, job.moverAt = t, os.time() end
  end
  step()
end

local conclude
local function finish(job, code)
  job.task = nil
  -- A playlist with one private or removed video ends with an error code although the rest is there; one that was
  -- cancelled keeps the tracks it had finished.
  local got = #job.files > 0 and (code == 0 or job.playlist)
  if not (got and job.audio) then return conclude(job, code, got, true) end
  job.moving = true
  moveStaged(job, function(ok) job.moving = nil; conclude(job, code, got, ok) end)
end

conclude = function(job, code, got, moved)
  running = math.max(0, running - 1)
  if moved then os.execute("/bin/rm -rf " .. sh(job.stage)) end
  if job.state == "canceled" then
    removePartials(job)
  elseif got and not moved then
    job.stuck = true
    job.state, job.hint, job.p = "failed", "move", nil
    job.error = T("Ses indi ama klasöre taşınamadı. Klasörü ve boş alanı kontrol et; dosya duruyor.",
      "Downloaded, but it could not be moved to the folder. Check the folder and free space; the file is kept.")
    print("download: could not move " .. table.concat(job.files, ", ") .. " to " .. job.dir)
  elseif got then
    job.state = "done"
    job.partial = code ~= 0 or nil
    if job.partial then removePartials(job); job.error = nil end
    job.p = job.p or {}
    job.p.percent = 100
  else
    job.raw = job.error
    job.hint = M.classify(job.raw)
    job.error = job.raw and M.tidy(job.raw) or T("İndirilemedi", "Download failed")
    removePartials(job)
    if job.hint == "update" and not job.upgraded then
      job.upgraded = true
      if upgradeThenRetry(job) then return end
    end
    job.state = "failed"
    print("download: " .. tostring(job.raw or job.error))
  end
  job.ended = os.time()
  changed(job)
  pump()
end

local function run(job)
  running = running + 1
  job.state, job.files, job.ids, job.p, job.error, job.hint, job.post, job.part = "running", {}, {}, nil, nil, nil, nil, nil
  local buf = ""
  local function line(l)
    local r = M.parse(l)
    if not r then return end
    if r.kind == "progress" then
      if job.p and job.p.percent and r.percent and r.percent + 5 < job.p.percent and (r.index or 0) == (job.p.index or 0) then
        job.part = (job.part or 1) + 1 -- picture done, sound starts
      end
      job.p, job.post = r, nil
    elseif r.kind == "title" then
      job.ids[r.id] = true
      if not job.playlist or not job.title then job.title = r.title end
      job.current = r.title
    elseif r.kind == "file" then
      for _, f in ipairs(job.files) do if f == r.path then return end end -- the same line can arrive twice
      job.files[#job.files + 1] = r.path
      local sub = r.path:match("^(.*)/[^/]+$")
      if sub ~= job.dir then job.subdir = sub end
    elseif r.kind == "post" then job.post = true
    elseif r.kind == "error" then job.error = r.text end
  end
  local function feed(chunk)
    buf = buf .. (chunk or ""):gsub("\r", "\n")
    while true do
      local l, rest = buf:match("^([^\n]*)\n(.*)$")
      if not l then break end
      buf = rest
      line(l)
    end
  end
  local last = 0
  local t = newTask(job.bin, args(job), function(code, out, err)
    feed(out); feed(err); feed("\n")
    -- the last lines (the file's name) can arrive after the end: wait for them once
    if code == 0 and #job.files == 0 and job.state == "running" then
      job.late = hs.timer.doAfter(0.3, function() job.late = nil; feed("\n"); finish(job, code) end)
      return
    end
    finish(job, code)
  end, function(_, out, err)
    feed(out); feed(err)
    local now = hs.timer.secondsSinceEpoch()
    if now - last > 0.25 then last = now; changed(job) end -- at most 4 updates a second
    return true
  end)
  job.task = t
  if not t or not t:start() then
    job.task = nil
    job.error = T("yt-dlp başlatılamadı", "yt-dlp did not start")
    return finish(job, -1)
  end
  changed(job)
end

pump = function()
  for i = #M.jobs, 1, -1 do -- oldest first
    if running >= M.PARALLEL then return end
    local job = M.jobs[i]
    if job.state == "queued" then run(job) end
  end
end

-- opts: url, title?, thumb?, height?, audio?, subs?, from?, to? (seconds), playlist?, anyCodec?, cookies? (browser)
function M.start(opts)
  local bin = M.ytdlp()
  if not bin then return nil, "missing" end
  if not M.isUrl(opts.url) then return nil, T("Bağlantı geçersiz", "Invalid link") end
  seq = seq + 1
  local job = { id = "dl" .. os.time() .. "-" .. seq, url = opts.url, title = opts.title, thumb = opts.thumb,
    height = tonumber(opts.height), audio = opts.audio == true, subs = opts.subs == true,
    from = tonumber(opts.from), to = tonumber(opts.to), playlist = opts.playlist == true, anyCodec = opts.anyCodec == true,
    cookies = opts.cookies, bin = bin, dir = opts.dir or M.dir(), state = "queued", files = {}, ids = {}, started = os.time() }
  job.stage = M.CACHE .. "/" .. job.id
  if Media.answers(job.dir) then Media.ensureDir(job.dir) end -- yt-dlp makes it as well
  table.insert(M.jobs, 1, job)
  for i = #M.jobs, 1, -1 do -- keep at most 30 rows; finished ones go first
    if #M.jobs <= 30 then break end
    local s = M.jobs[i].state
    if (s == "done" or s == "failed" or s == "canceled") and not M.jobs[i].stuck then table.remove(M.jobs, i) end
  end
  changed(job)
  pump()
  return job
end

function M.find(id) for _, j in ipairs(M.jobs) do if j.id == id then return j end end end

function M.cancel(id)
  local job = M.find(id)
  if not job then return end
  if job.state == "queued" or job.state == "updating" then
    job.state = "canceled"; changed(job); return pump() -- an upgrade held a place in the queue
  end
  if job.state ~= "running" then return end
  if job.moving then -- downloaded: let it land. A move that hangs for a minute is ended; the file stays and can be tried again
    if job.mover and job.mover:isRunning() and os.time() - job.moverAt > 60 then job.mover:terminate() end
    return
  end
  if job.task and not job.task:isRunning() and not job.late then return end -- it has just ended: its result is on the way
  job.state = "canceled"
  if job.late then job.late:stop(); job.late = nil end
  if job.task and job.task:isRunning() then job.task:terminate() else finish(job, -1) end
end

-- Again, optionally with the cookies of a browser ("safari", "chrome", "brave", "edge", "firefox", "vivaldi"…).
function M.retry(id, o)
  local job = M.find(id)
  if not job or job.state == "running" or job.state == "queued" or job.state == "updating" then return end
  job.state, job.error, job.hint, job.p, job.part = "queued", nil, nil, nil, nil
  job.announced, job.partial = nil, nil
  if job.stuck then -- it is all here: only the move is tried again
    job.stuck, job.state, job.moving = nil, "running", true
    running = running + 1
    changed(job)
    return moveStaged(job, function(ok) job.moving = nil; conclude(job, 0, true, ok) end)
  end
  if o and type(o.cookies) == "string" and o.cookies:match("^%a+$") then job.cookies = o.cookies end
  changed(job)
  pump()
end

-- Drop finished / failed / canceled rows. One whose file still waits to be moved stays: it is the way to the file.
function M.clear()
  for i = #M.jobs, 1, -1 do
    local s = M.jobs[i].state
    if (s == "done" or s == "failed" or s == "canceled") and not M.jobs[i].stuck then table.remove(M.jobs, i) end
  end
end

local AUDIO = { m4a = true, mp3 = true, opus = true, ogg = true, aac = true, flac = true, wav = true }
-- Finished sound files a reload left in the stage folders: put them where they were going.
function M.recover()
  Keep.task("/usr/bin/find", function(_, out)
    local byStage = {}
    for f in (out or ""):gmatch("[^\n]+") do
      local id = f:sub(#M.CACHE + 2):match("^([^/]+)/")
      if id and not M.find(id) and AUDIO[(f:match("%.(%w+)$") or ""):lower()] then
        byStage[id] = byStage[id] or {}
        table.insert(byStage[id], f)
      end
    end
    for id, files in pairs(byStage) do
      local job = { id = id, stage = M.CACHE .. "/" .. id, dir = M.dir(), files = files }
      moveStaged(job, function(ok) print("download: recovered " .. #files .. " file(s) from " .. id .. (ok and "" or ", some still wait")) end)
    end
  end, { M.CACHE, "-type", "f", "-not", "-path", "*/parts/*" }, true)
end

-- Half-loaded pieces of downloads that a quit or a crash cut off: nobody goes on with them. Only a job's parts
-- folder, a week old; a finished sound file that could not be moved waits beside it and stays.
function M.sweep()
  Keep.task("/bin/sh", nil, { "-c", 'cd "$1" 2>/dev/null || exit 0\n/usr/bin/find . -type f -path "./*/parts/*" -mtime +7 -delete\n' ..
    '/usr/bin/find . -mindepth 1 -type d -empty -mtime +7 -delete', "sh", M.CACHE })
end

function M.busy() return running > 0 end

-- Terminal install: yt-dlp, ffmpeg (merging, trimming, subtitles) and Deno (YouTube's JavaScript checks).
function M.install()
  Keep.task("/usr/bin/osascript", nil, { "-e", 'tell application "Terminal"\n  activate\n  do script "brew install yt-dlp ffmpeg deno"\nend tell' })
end

return M
