-- Video downloads (download.lua): the details read before a download, yt-dlp's arguments for each choice,
-- progress parsing, two at a time with a queue, cancel (partial files removed), error kinds with the one
-- automatic yt-dlp update, and the browser-cookie retry. No real yt-dlp, network or browser.
assert(not hs, "run in standalone Lua")
local HOME = os.tmpname(); os.remove(HOME); os.execute("mkdir -p '" .. HOME .. "/Downloads'")
local realGetenv = os.getenv
os.getenv = function(k) if k == "HOME" then return HOME end return realGetenv(k) end
package.loaded.config = { language = "tr", downloadDir = HOME .. "/Downloads" }

local files = { ["/opt/homebrew/bin/yt-dlp"] = true, ["/opt/homebrew/bin/ffmpeg"] = true, ["/opt/homebrew/bin/brew"] = true }
local tasks, timers = {}, {}
-- the disk counts only below the temporary home: a real ffmpeg on this machine must not leak into "no ffmpeg"
local function onDisk(p) local f = p:sub(1, #HOME) == HOME and io.open(p); if f then f:close() end return f and true end
local function decode(s) return assert(load("return " .. s))() end -- fixtures below are Lua tables
hs = {
  fs = {
    attributes = function(p, k)
      if not (files[p] or onDisk(p)) then return nil end
      local d = not files[p] and io.open(p .. "/."); if d then d:close() end
      return k == "mode" and (d and "directory" or "file") or {}
    end,
    mkdir = function(d) return os.execute("mkdir '" .. d .. "' 2>/dev/null") end,
    dir = function(d) local p = io.popen("ls -1 '" .. d .. "' 2>/dev/null"); local list = {}; for l in p:lines() do list[#list + 1] = l end; p:close()
      local i = 0; return function() i = i + 1; return list[i] end, nil end,
  },
  task = { new = function(bin, done, stream, args)
    local t = { bin = bin, done = done, stream = stream, args = args, running = false }
    function t:setEnvironment(e) self.env = e end
    function t:start() self.running = true; return true end
    function t:isRunning() return self.running end
    function t:terminate() self.running = false; self.done(15, "", "") end
    function t:finish(code, out, err) self.running = false; self.done(code, out or "", err or "") end
    tasks[#tasks + 1] = t
    return t
  end },
  json = { decode = decode },
  timer = { secondsSinceEpoch = function() return os.clock() * 1000 end,
    doAfter = function(_, fn) local t = { fn = fn }; function t:stop() self.fn = nil end; timers[#timers + 1] = t; return t end },
  osascript = { applescript = function() return true end },
}
local D = require("download")
local function has(t, ...) local s = " " .. table.concat(t.args, " ") .. " "; for _, x in ipairs({ ... }) do if not s:find(" " .. x .. " ", 1, true) then return false end end return true end
local changes = 0
D.onChange = function() changes = changes + 1 end

-- details: heights with sizes, H.264 or not, subtitles, playlist hint; yt-dlp sees Homebrew on PATH
local got
D.info("https://www.youtube.com/watch?v=abc&list=PL1", function(i, e) got = i or e end)
local it = tasks[1]
assert(it.args[1] == "-J" and it.args[#it.args] == "https://www.youtube.com/watch?v=abc&list=PL1")
assert(it.env.PATH:find("/opt/homebrew/bin", 1, true))
it:finish(0, [[{ title = "Talk", uploader = "Config", duration = 1834, thumbnail = "https://i.ytimg.com/x.jpg",
  formats = { { height = 2160, vcodec = "vp09", filesize = 2000 }, { height = 1080, vcodec = "avc1.640028", filesize = 600 },
    { height = 1080, vcodec = "vp09", filesize_approx = 500 }, { vcodec = "none", acodec = "mp4a", filesize = 30 } },
  subtitles = { ["en"] = {} }, automatic_captions = { ["tr-orig"] = {}, ["de"] = {} } }]])
assert(got.title == "Talk" and got.thumb and got.inList and got.ffmpeg)
assert(#got.heights == 2 and got.heights[1].height == 2160 and not got.heights[1].h264 and got.heights[1].size == 2030)
assert(got.heights[2].h264 and got.heights[2].size == 630 and got.audioSize == 30)
assert(got.subs[1] == "tr" and got.subs[2] == "en" and #got.subs == 2)
D.info("https://example.com/nothing", function(i, e) got = i or e end)
tasks[2]:finish(1, "", "ERROR: Unsupported URL: https://example.com/nothing\n")
assert(got == "Bu sayfada indirilebilir video yok")
assert(not timers[1].fn and not timers[2].fn) -- answered: the time limit is off

-- lines
local p = D.parse("NIMBP|524288|1048576|NA|2097152|3|2|12")
assert(p.percent == 50 and p.speed == 2097152 and p.eta == 3 and p.index == 2 and p.count == 12)
assert(D.parse("NIMBP|100|NA|400|NA|NA|NA|NA").percent == 25)
assert(D.parse("NIMBT|abc|A | B").title == "A | B" and D.parse("NIMBF|/x/y z.mp4").path == "/x/y z.mp4")
assert(D.parse("[Merger] Merging formats into \"x.mp4\"").kind == "post")
assert(D.classify("ERROR: [youtube] x: Sign in to confirm you're not a bot") == "cookies")
assert(D.classify("ERROR: Unable to extract uploader id") == "update" and D.classify("Unsupported URL: x") == "unsupported")
assert(D.tidy("ERROR: [generic] nope: Unable to download webpage: HTTP Error 404: Not Found (caused by <HTTPError 404>)") == "Sayfa ya da video bulunamadı (404)")
assert(D.tidy("[youtube] abc: Sign in to confirm you're not a bot (caused by x)") == "Sign in to confirm you're not a bot")

-- 1080p, subtitles, a trimmed part: H.264 first, merged MP4, 4 fragments at a time
local j1 = D.start({ url = "https://www.youtube.com/watch?v=abc", height = 1080, subs = true, from = 80, to = 125 })
local t1 = tasks[3]
assert(j1.state == "running" and has(t1, "-S", "res:1080,vcodec:h264,acodec:aac", "--merge-output-format", "mp4", "-N", "4"))
assert(has(t1, "--embed-subs", "--sub-langs", "tr,en", "--download-sections", "*0:01:20-0:02:05", "--force-keyframes-at-cuts", "--no-playlist"))
-- named by quality, subtitles and range, so that no other file is taken for it (yt-dlp skips a name that exists); partial files stay in the cache
assert(has(t1, "%(title).120B [%(id)s]%(height& {}p|)s altyazılı (1m20s-2m05s).%(ext)s", "temp:" .. j1.stage .. "/parts", "-P", D.dir()))
assert(j1.stage:find("/Library/Caches/Nimbstia/downloads/", 1, true))
-- the same file line twice counts once
t1.stream(t1, "NIMBF|/d/a.mp4\nNIMBF|/d/a.mp4\n", "")
assert(#j1.files == 1)
assert(has(t1, "--ffmpeg-location", "/opt/homebrew/bin/ffmpeg") and t1.args[#t1.args - 1] == "--")
-- sound only, and a playlist: the third waits (two at a time)
local j2 = D.start({ url = "https://example.com/song", audio = true })
assert(has(tasks[4], "-x", "--audio-format", "m4a") and not has(tasks[4], "--merge-output-format"))
local j3 = D.start({ url = "https://www.youtube.com/playlist?list=PL1", playlist = true })
assert(j3.state == "queued" and #tasks == 4)

-- progress streams in across chunks; a second stream (sound) counts as part 2
t1.stream(t1, "NIMBT|abc|Demo vid", "eo\nNIMBP|90|100|NA|50|2|NA|NA\nNIMBP|10|100|NA|50|2|NA|NA\n")
assert(j1.title == "Demo video" and j1.p.percent == 10 and j1.part == 2)
-- cancel: its partial files go, other files stay, and the queued playlist starts
local part = HOME .. "/Downloads/Demo video [abc].f137.mp4.part"
local keep = HOME .. "/Downloads/other.mp4"
io.open(part, "w"):close(); io.open(keep, "w"):close()
D.cancel(j1.id)
assert(j1.state == "canceled" and not io.open(part) and io.open(keep))
assert(j3.state == "running" and has(tasks[5], "--yes-playlist"))

-- finished: files reported by yt-dlp
local out = HOME .. "/Downloads/Song [s].m4a"
io.open(out, "w"):close()
tasks[4]:finish(0, "NIMBT|s|Song\nNIMBF|" .. out .. "\n")
assert(j2.state == "done" and j2.files[1] == out)

-- a site change: one `brew upgrade yt-dlp`, then the same download again
tasks[5]:finish(1, "", "ERROR: [youtube:tab] PL1: Unable to extract yt initial data\n")
assert(j3.state == "updating" and tasks[6].bin == "/opt/homebrew/bin/brew" and tasks[6].args[1] == "upgrade")
tasks[6]:finish(0)
assert(j3.state == "running" and tasks[7].bin == "/opt/homebrew/bin/yt-dlp")
tasks[7]:finish(1, "", "ERROR: Unable to extract yt initial data\n") -- no second upgrade
assert(j3.state == "failed" and j3.hint == "update" and #tasks == 7)

-- sign-in wall: retried only on request, with that browser's cookies
local j4 = D.start({ url = "https://www.youtube.com/watch?v=m" })
tasks[8]:finish(1, "", "ERROR: [youtube] m: Join this channel to get access to members-only content\n")
assert(j4.state == "failed" and j4.hint == "cookies" and #tasks == 8)
D.retry(j4.id, { cookies = "safari" })
assert(j4.state == "running" and has(tasks[9], "--cookies-from-browser", "safari"))

-- without ffmpeg: a single MP4, no trimming or subtitles
files["/opt/homebrew/bin/ffmpeg"] = nil
D.start({ url = "https://example.com/v", subs = true, from = 5 })
local t = tasks[10]
assert(has(t, "-f", "b[ext=mp4]/b") and not has(t, "--embed-subs") and not has(t, "--download-sections"))
assert(changes > 10)

D.clear()
for _, j in ipairs(D.jobs) do assert(j.state == "running" or j.state == "queued") end
-- yt-dlp missing
files["/opt/homebrew/bin/yt-dlp"] = nil
local none, why = D.start({ url = "https://example.com/e" })
assert(none == nil and why == "missing")

-- details that arrive in pieces, and a site that never answers
files["/opt/homebrew/bin/yt-dlp"], files["/opt/homebrew/bin/ffmpeg"] = true, true
D.info("https://example.com/long", function(i, e) got = i or e end)
local long = tasks[#tasks]
long.stream(long, '{ title = "Lo', "")
long.stream(long, 'ng" }', "")
long:finish(0)
assert(got.title == "Long")
local answers = 0
D.info("https://example.com/slow", function(i, e) answers = answers + 1; got = i or e end)
timers[#timers].fn()
assert(got == "Site yanıt vermedi, yeniden dene" and answers == 1)

-- a playlist with one private video: what arrived is kept and announced
for _, j in ipairs(D.jobs) do D.cancel(j.id) end
local j5 = D.start({ url = "https://www.youtube.com/playlist?list=PL2", playlist = true, audio = true })
local one = HOME .. "/Downloads/One [1].m4a"
io.open(one, "w"):close()
tasks[#tasks]:finish(1, "NIMBF|" .. one .. "\n", "ERROR: [youtube] 2: Private video\n")
assert(j5.state == "done" and j5.partial and not j5.error and #j5.files == 1)
-- a cancel during the yt-dlp upgrade stays a cancel
local j6 = D.start({ url = "https://www.youtube.com/watch?v=u" })
tasks[#tasks]:finish(1, "", "ERROR: Unable to extract uploader id\n")
if j6.state == "updating" then
  local up = tasks[#tasks]
  D.cancel(j6.id)
  if up.running then up:finish(0) end
  assert(j6.state == "canceled")
end

-- cancelling downloads that wait for the upgrade lets the queued one start
for _, j in ipairs(D.jobs) do D.cancel(j.id) end
local w1, w2, w3 = D.start({ url = "https://x.y/1" }), D.start({ url = "https://x.y/2" }), D.start({ url = "https://x.y/3" })
w1.task:finish(1, "", "ERROR: Unable to extract a\n"); w2.task:finish(1, "", "ERROR: Unable to extract b\n")
D.cancel(w1.id); D.cancel(w2.id)
assert(w3.state == "running")
-- the site is named as it writes itself
for key, name in pairs({ YoutubeTab = "YouTube", Twitter = "X", Vimeo = "Vimeo", Generic = "example.com" }) do
  D.info("https://example.com/" .. key, function(i, e) got = i or e end)
  tasks[#tasks]:finish(0, ('{ title = "T", extractor_key = "%s", webpage_url_domain = "example.com" }'):format(key))
  assert(got.site == name, tostring(got.site))
end
-- the last piece of the details arrives after the end
D.info("https://example.com/late", function(i, e) got = i or e end)
local late = tasks[#tasks]
late:finish(0)
late.stream(late, '{ title = "Late" }', "")
timers[#timers].fn()
assert(got.title == "Late")

-- sound-only files are made in the cache. One that cannot be moved to the download folder is kept there and said so;
-- "Tekrar Dene" moves it, without downloading again
local function staged(job, rel, text)
  local f = job.stage .. "/" .. rel
  os.execute("mkdir -p '" .. f:match("^(.*)/") .. "'")
  local h = assert(io.open(f, "w")); h:write(text or "x"); h:close()
  return f
end
for _, j in ipairs(D.jobs) do D.cancel(j.id) end
local blocked = HOME .. "/blocked"
io.open(blocked, "w"):close() -- a file where the folder should be: neither rename nor mv can put anything in it
local s1 = D.start({ url = "https://example.com/s1", audio = true, dir = blocked })
local kept, before = staged(s1, "Song [s1].m4a"), #tasks
s1.task:finish(0, "NIMBF|" .. kept .. "\n")
if tasks[#tasks].bin == "/bin/mv" then tasks[#tasks]:finish(1, "", "mv: No space left on device") end
assert(s1.state == "failed" and s1.error:find("taşınamadı"), "a failed move is not a finished download")
assert(io.open(kept) and s1.files[1] == kept, "the only copy stays")
os.remove(blocked); os.execute("mkdir '" .. blocked .. "'")
local n = #tasks
D.retry(s1.id)
assert(s1.state == "done" and #tasks == n and io.open(blocked .. "/Song [s1].m4a") and not io.open(kept), "retry only moves it")
-- another volume: rename fails, mv runs on its own and the job ends when it does
local rename = os.rename
os.rename = function() return nil, "Invalid cross-device link" end
local s2 = D.start({ url = "https://example.com/s2", audio = true })
kept = staged(s2, "Song [s2].m4a")
s2.task:finish(0, "NIMBF|" .. kept .. "\n")
local mv = tasks[#tasks]
assert(mv.bin == "/bin/mv" and s2.state == "running", "the copy to another disk does not block")
D.cancel(s2.id) -- too late to cancel
os.rename = rename
rename(mv.args[#mv.args - 1], mv.args[#mv.args]); mv:finish(0)
assert(s2.state == "done" and s2.files[1] == HOME .. "/Downloads/Song [s2].m4a" and io.open(s2.files[1]))
-- a cancelled sound playlist keeps the tracks that were finished
local s3 = D.start({ url = "https://example.com/list", audio = true, playlist = true })
s3.task.stream(s3.task, "NIMBF|" .. staged(s3, "Mix/001 A [a].m4a") .. "\n", "")
D.cancel(s3.id)
assert(s3.state == "canceled" and io.open(HOME .. "/Downloads/Mix/001 A [a].m4a"), "finished tracks stay")
-- the line with the file name arrives after the end
local s4 = D.start({ url = "https://example.com/late2" })
local lt = s4.task
lt:finish(0)
assert(s4.state == "running")
lt.stream(lt, "NIMBF|" .. HOME .. "/Downloads/late.mp4\n", "")
timers[#timers].fn()
assert(s4.state == "done" and #s4.files == 1)

os.execute("rm -rf '" .. HOME .. "'")
-- cancel in the moment between the end of yt-dlp and its callback: the finished video counts, no third one starts
do
  local e1 = D.start({ url = "https://x.y/e1" }); D.start({ url = "https://x.y/e2" }); D.start({ url = "https://x.y/e3" })
  local function active() local n = 0; for _, j in ipairs(D.jobs) do if j.state == "running" then n = n + 1 end end return n end
  assert(active() == 2 and e1.state == "running")
  e1.task.running = false
  local t = e1.task
  D.cancel(e1.id)
  t.done(0, "NIMBF|" .. HOME .. "/Downloads/e1.mp4\n", "")
  assert(e1.state == "done" and active() == 2, "two at a time")
  for _, j in ipairs(D.jobs) do D.cancel(j.id) end
end

print("Downloads: details, arguments, progress, two at a time, cancel cleanup, auto update, cookie retry, moves and no ffmpeg OK")

-- pieces of downloads that a crash cut off go after a week; finished files and fresh pieces stay
do
  local cache = os.tmpname(); os.remove(cache)
  os.execute("mkdir -p " .. cache .. "/old/parts " .. cache .. "/new/parts && touch " .. cache .. "/old/song.mp3 " .. cache .. "/old/parts/a.part " ..
    cache .. "/new/parts/b.part && touch -t 202001010000 " .. cache .. "/old/song.mp3 " .. cache .. "/old/parts/a.part")
  local keep, D2 = D.CACHE, D; D2.CACHE = cache
  local n = #tasks; D2.sweep(); local t = tasks[n + 1]
  local f = assert(io.open(cache .. ".sh", "w")); f:write((t.args or t.stream)[2]); f:close()
  assert(os.execute("sh " .. cache .. ".sh " .. cache) == true)
  local left = io.popen("cd " .. cache .. " && find . -type f | sort"):read("a")
  assert(left == "./new/parts/b.part\n./old/song.mp3\n", left)
  os.execute("rm -rf " .. cache .. " " .. cache .. ".sh"); D2.CACHE = keep
end
-- a file that could not be moved keeps its row, a hanging move can be ended, and a reload brings the file home
do
  local stage = D.CACHE .. "/dl9"
  local job = { id = "dl9", state = "failed", stuck = true, stage = stage, files = {} }
  table.insert(D.jobs, 1, job); D.clear()
  assert(D.find("dl9"), "still the way to the file"); for _, j in ipairs(D.jobs) do j.stuck = nil end; D.clear(); assert(not D.find("dl9"))
  local ended
  table.insert(D.jobs, { id = "m", state = "running", moving = true, files = {}, moverAt = 0, mover = { isRunning = function() return true end, terminate = function() ended = true end } })
  D.cancel("m"); assert(ended); table.remove(D.jobs)
  os.execute("mkdir -p '" .. stage .. "/parts' '" .. D.dir() .. "' && echo sound >'" .. stage .. "/Lost song.m4a'")
  D.recover(); tasks[#tasks]:finish(0, stage .. "/Lost song.m4a\n" .. stage .. "/cover.webp\n")
  local f = io.open(D.dir() .. "/Lost song.m4a"); assert(f, "the file waits in the cache for ever"); f:close(); os.remove(D.dir() .. "/Lost song.m4a")
end
print("Leftover pieces swept, stuck and lost files brought home OK")
