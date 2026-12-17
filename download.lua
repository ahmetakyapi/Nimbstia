-- Vidstia: download a video (or only its sound) from a web page with yt-dlp.
-- ⌃⌥D video, ⌃⌥⇧D sound only (ids "vidstia" / "vidstiaAudio"; rebind in the hub).
-- The address comes from the browser in front (Safari, Chrome, Brave, Edge, Arc, Vivaldi, Opera) or,
-- when no browser is in front, from a link on the clipboard. Files go to config.downloadDir (~/Downloads).
--
-- yt-dlp runs out of process (hs.task) and reports with --progress-template lines this module parses;
-- nothing is downloaded in Lua. With ffmpeg the best video and sound are merged into one MP4; without it
-- the best single MP4 file is taken. One download runs at a time, the rest wait in a queue. A small card
-- in the bottom-right corner shows the title, percent, speed and time left; its × cancels (the partial
-- files are removed). yt-dlp missing: one dialog offers to install it with Homebrew in Terminal.
-- API: M.start(url?, { audio = bool }), M.cancel(), M.queue, M.active, M.ytdlp(), M.parse(line) (tests)
local Keep = require("keep")
local M = { queue = {} }

local HOME = os.getenv("HOME")
local function cfg()
  local ok, C = pcall(require, "config")
  return ok and type(C) == "table" and C or {}
end
local EN = cfg().language == "en"
local function T(tr, en) return EN and en or tr end

local function exists(p) return p and hs.fs.attributes(p, "mode") == "file" end
local function firstFile(list) for _, p in ipairs(list) do if exists(p) then return p end end end

function M.ytdlp()
  local own = cfg().ytDlpPath
  if type(own) == "string" and exists(own) then return own end
  return firstFile({ "/opt/homebrew/bin/yt-dlp", "/usr/local/bin/yt-dlp", HOME .. "/.local/bin/yt-dlp" })
end
local function ffmpeg() return firstFile({ "/opt/homebrew/bin/ffmpeg", "/usr/local/bin/ffmpeg" }) end
local function outDir() return cfg().downloadDir or (HOME .. "/Downloads") end

local function isUrl(s) return type(s) == "string" and s:match("^https?://[%w%-%._~:/%?#%[%]@!%$&'%(%)%*%+,;=%%]+$") ~= nil end

---------------------------------------------------------------------------------------------------- address
-- AppleScript that returns the address of the front tab, per browser (Automation permission on first use).
local BROWSERS = {
  ["com.apple.Safari"] = 'tell application id "com.apple.Safari" to return URL of front document',
  ["com.apple.SafariTechnologyPreview"] = 'tell application id "com.apple.SafariTechnologyPreview" to return URL of front document',
}
for _, id in ipairs({ "com.google.Chrome", "com.google.Chrome.canary", "com.brave.Browser", "com.microsoft.edgemac",
    "company.thebrowser.Browser", "com.vivaldi.Vivaldi", "com.operasoftware.Opera", "org.chromium.Chromium" }) do
  BROWSERS[id] = 'tell application id "' .. id .. '" to return URL of active tab of front window'
end

local function frontTabUrl()
  local app = hs.application.frontmostApplication()
  local script = app and BROWSERS[app:bundleID() or ""]
  if not script then return nil end
  local ok, res = hs.osascript.applescript(script)
  if ok and isUrl(res) then return res end
end

local function clipboardUrl()
  local s = hs.pasteboard.getContents()
  s = s and s:match("^%s*(.-)%s*$")
  if isUrl(s) then return s end
end

---------------------------------------------------------------------------------------------------- yt-dlp lines
-- Lines this module asks yt-dlp to print (one per line, fields split by "|"):
--   NIMBP|downloaded|total|estimate|speed|eta   progress of the current stream (numbers or NA)
--   NIMBT|id|title                              before the download: what is being fetched
--   NIMBF|path                                  after the move: the finished file
local function num(v) return tonumber(v) end
function M.parse(line)
  local kind, rest = line:match("^(NIMB%u)|(.*)$")
  if not kind then
    local err = line:match("^ERROR:%s*(.+)$")
    if err then return { kind = "error", text = err } end
    return nil
  end
  local f = {}
  for part in (rest .. "|"):gmatch("(.-)|") do table.insert(f, part) end
  if kind == "NIMBP" then
    local done, total = num(f[1]), num(f[2]) or num(f[3])
    return { kind = "progress", done = done, total = total, percent = (done and total and total > 0) and math.min(100, done / total * 100) or nil,
      speed = num(f[4]), eta = num(f[5]) }
  elseif kind == "NIMBT" then
    return { kind = "title", id = f[1], title = table.concat(f, "|", 2) }
  elseif kind == "NIMBF" then
    return { kind = "file", path = rest }
  end
end

local function args(job)
  local a = { "--newline", "--progress", "--no-colors", "--no-playlist", "--no-mtime", "--no-simulate",
    "--progress-template", "download:NIMBP|%(progress.downloaded_bytes)s|%(progress.total_bytes)s|%(progress.total_bytes_estimate)s|%(progress.speed)s|%(progress.eta)s",
    "--print", "before_dl:NIMBT|%(id)s|%(title)s",
    "--print", "after_move:NIMBF|%(filepath)s",
    "-P", job.dir, "-o", "%(title).120B [%(id)s].%(ext)s" }
  local ff = ffmpeg()
  if ff then table.insert(a, "--ffmpeg-location"); table.insert(a, ff) end
  if job.audio then
    if ff then for _, x in ipairs({ "-x", "--audio-format", "m4a" }) do table.insert(a, x) end
    else for _, x in ipairs({ "-f", "ba[ext=m4a]/ba" }) do table.insert(a, x) end end
  elseif ff then
    for _, x in ipairs({ "-f", "bv*[ext=mp4]+ba[ext=m4a]/b[ext=mp4]/bv*+ba/b", "--merge-output-format", "mp4" }) do table.insert(a, x) end
  else
    for _, x in ipairs({ "-f", "b[ext=mp4]/b" }) do table.insert(a, x) end
  end
  table.insert(a, "--")
  table.insert(a, job.url)
  return a
end
M._args = args -- tests

---------------------------------------------------------------------------------------------------- card
local CARD_W, CARD_H = 340, 78
local card
local function fmtBytes(n)
  if not n then return "" end
  if n >= 1073741824 then return string.format("%.1f GB", n / 1073741824) end
  if n >= 1048576 then return string.format("%.1f MB", n / 1048576) end
  return string.format("%d KB", math.max(1, math.floor(n / 1024)))
end
local function fmtEta(s)
  if not s then return "" end
  s = math.floor(s)
  if s >= 3600 then return string.format("%d:%02d:%02d", s // 3600, s // 60 % 60, s % 60) end
  return string.format("%d:%02d", s // 60, s % 60)
end
local function styled(s, size, alpha, weight)
  return hs.styledtext.new(s, { font = { name = weight or ".AppleSystemUIFont", size = size },
    color = { white = 1, alpha = alpha }, paragraphStyle = { lineBreak = "truncateTail" } })
end

local function closeCard() if card then pcall(function() card:delete() end); card = nil end end

local function paintCard(job)
  local sf = (hs.screen.mainScreen() or hs.screen.primaryScreen()):frame()
  local fr = { x = sf.x + sf.w - CARD_W - 16, y = sf.y + sf.h - CARD_H - 16, w = CARD_W, h = CARD_H }
  if not card then
    card = hs.canvas.new(fr)
    card:level(hs.canvas.windowLevels.floating)
    card:behavior(hs.canvas.windowBehaviors.canJoinAllSpaces + hs.canvas.windowBehaviors.stationary)
    card[1] = { type = "rectangle", action = "fill", roundedRectRadii = { xRadius = 14, yRadius = 14 },
      fillColor = { red = 0.09, green = 0.1, blue = 0.13, alpha = 0.92 } }
    card[2] = { type = "text", frame = { x = 16, y = 12, w = CARD_W - 52, h = 20 } }                 -- title
    card[3] = { type = "text", frame = { x = 16, y = 34, w = CARD_W - 32, h = 18 } }                 -- status line
    card[4] = { type = "rectangle", action = "fill", frame = { x = 16, y = 58, w = CARD_W - 32, h = 5 },
      roundedRectRadii = { xRadius = 2.5, yRadius = 2.5 }, fillColor = { white = 1, alpha = 0.14 } }
    card[5] = { type = "rectangle", action = "fill", frame = { x = 16, y = 58, w = 0, h = 5 },
      roundedRectRadii = { xRadius = 2.5, yRadius = 2.5 }, fillColor = { red = 0.22, green = 0.74, blue = 0.97, alpha = 1 } }
    card[6] = { type = "text", text = styled("✕", 13, 0.6), frame = { x = CARD_W - 32, y = 11, w = 20, h = 20 },
      trackMouseUp = true, id = "x" }
    card:mouseCallback(function(_, ev, id) if ev == "mouseUp" and id == "x" then M.cancel() end end)
    card:show()
  else
    card:frame(fr)
  end
  local p = job.p or {}
  local head = job.title or T("Bağlantı açılıyor…", "Opening link…")
  card[2].text = styled((job.audio and "♪ " or "") .. head, 13, 1, ".AppleSystemUIFontBold")
  local parts = {}
  if p.percent then table.insert(parts, string.format("%%%d", math.floor(p.percent))) end
  if job.streams and job.streams > 1 then table.insert(parts, string.format(T("parça %d", "part %d"), job.streams)) end
  if p.total then table.insert(parts, fmtBytes(p.total)) end
  if p.speed then table.insert(parts, fmtBytes(p.speed) .. "/s") end
  if p.eta then table.insert(parts, T("kalan ", "left ") .. fmtEta(p.eta)) end
  if job.merging then parts = { T("Birleştiriliyor…", "Merging…") } end
  local waiting = #M.queue > 0 and (" · " .. string.format(T("%d sırada", "%d queued"), #M.queue)) or ""
  card[3].text = styled((#parts > 0 and table.concat(parts, " · ") or T("Hazırlanıyor…", "Preparing…")) .. waiting, 11.5, 0.7)
  card[5].frame = { x = 16, y = 58, w = math.max(0, (CARD_W - 32) * (p.percent or 0) / 100), h = 5 }
end

---------------------------------------------------------------------------------------------------- run
local function removePartials(job)
  if not job.id then return end
  local tag = "[" .. job.id .. "]"
  local ok, iter, d = pcall(hs.fs.dir, job.dir)
  if not ok or not iter then return end
  for f in iter, d do
    if f:find(tag, 1, true) and (f:match("%.part$") or f:match("%.ytdl$") or f:match("%.part%-Frag%d+") or f:match("%.f%d+%.%w+$") or f:match("%.temp%.%w+$")) then
      os.remove(job.dir .. "/" .. f)
    end
  end
end

local runNext

local function finished(job, code)
  if M.active ~= job then return end
  M.active = nil
  if job.canceled then
    removePartials(job)
    hs.alert.show(T("İndirme iptal edildi", "Download canceled"), 1.2)
  elseif code == 0 and job.file and exists(job.file) then
    local name = job.file:match("([^/]+)$")
    hs.alert.show(T("İndirildi: ", "Downloaded: ") .. name, 1.8)
    pcall(function()
      hs.notify.new(function() hs.execute("/usr/bin/open -R " .. string.format("%q", job.file)) end, {
        title = T("Video İndirildi", "Video Downloaded"), informativeText = name,
        hasActionButton = true, actionButtonTitle = T("Finder'da Göster", "Show in Finder"), withdrawAfter = 8 }):send()
    end)
  else
    removePartials(job)
    local why = job.error or T("bilinmeyen hata", "unknown error")
    print("vidstia: " .. tostring(why))
    hs.alert.show(T("İndirilemedi: ", "Download failed: ") .. why:sub(1, 120), 3)
  end
  if #M.queue > 0 then runNext() else closeCard() end
end

runNext = function()
  local job = table.remove(M.queue, 1)
  if not job then closeCard(); return end
  M.active = job
  local buf = ""
  local function line(l)
    local r = M.parse(l)
    if not r then return end
    if r.kind == "progress" then
      -- a new stream (video, then sound) starts again from 0
      if job.p and job.p.percent and r.percent and r.percent + 5 < job.p.percent then job.streams = (job.streams or 1) + 1 end
      job.p = r
      if r.percent and r.percent >= 100 and job.streams and job.streams > 1 then job.merging = true end
    elseif r.kind == "title" then job.id, job.title = r.id, r.title
    elseif r.kind == "file" then job.file = r.path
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
  local lastPaint = 0
  local task = hs.task.new(job.bin, function(code, out, err)
    feed(out); feed(err); feed("\n")
    finished(job, code)
  end, function(_, out, err)
    feed(out); feed(err)
    local t = hs.timer.secondsSinceEpoch()
    if t - lastPaint > 0.25 and M.active == job then lastPaint = t; paintCard(job) end -- at most 4 repaints a second
    return true
  end, args(job))
  job.task = task
  if not task or not task:start() then
    job.error = T("yt-dlp başlatılamadı", "yt-dlp did not start")
    return finished(job, -1)
  end
  paintCard(job)
end

local function offerInstall()
  local ok, choice = pcall(hs.dialog.blockAlert, T("Video indirmek için yt-dlp gerekli", "Downloading videos needs yt-dlp"),
    T("Homebrew ile kurulsun mu? (ffmpeg de kurulur: en iyi görüntü ve ses birleştirilir)",
      "Install it with Homebrew? (ffmpeg too, to merge the best picture and sound)"),
    T("Terminal'de Kur", "Install in Terminal"), T("Vazgeç", "Cancel"))
  if ok and choice == T("Terminal'de Kur", "Install in Terminal") then
    hs.osascript.applescript('tell application "Terminal"\n  activate\n  do script "brew install yt-dlp ffmpeg"\nend tell')
  end
end

-- Download `url` (default: the front browser tab, else a link on the clipboard).
function M.start(url, opts)
  opts = type(opts) == "table" and opts or {}
  local bin = M.ytdlp()
  if not bin then return offerInstall() end
  url = url or frontTabUrl() or clipboardUrl()
  if not isUrl(url) then
    hs.alert.show(T("Video bağlantısı bulunamadı · tarayıcıda videonun sayfasını aç ya da bağlantıyı kopyala",
      "No video link · open the video's page in the browser or copy its link"), 2.4)
    return
  end
  local dir = outDir()
  hs.fs.mkdir(dir)
  table.insert(M.queue, { url = url, audio = opts.audio == true, bin = bin, dir = dir })
  if M.active then
    hs.alert.show(string.format(T("Sıraya eklendi (%d)", "Queued (%d)"), #M.queue), 1)
    paintCard(M.active)
  else
    runNext()
  end
end

function M.cancel()
  local job = M.active
  if not job then return end
  job.canceled = true
  M.queue = {}
  if job.task and job.task:isRunning() then job.task:terminate() else finished(job, -1) end
end

return M
