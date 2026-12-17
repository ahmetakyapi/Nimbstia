-- Vidstia: yt-dlp arguments, progress parsing, the queue, cancel (partial files removed), a finished file,
-- and the install offer when yt-dlp is missing. No real yt-dlp, network or browser.
assert(not hs, "run in standalone Lua")
local HOME = os.tmpname(); os.remove(HOME); os.execute("mkdir -p '" .. HOME .. "/Downloads'")
local realGetenv = os.getenv
os.getenv = function(k) if k == "HOME" then return HOME end return realGetenv(k) end
package.loaded.config = { language = "tr", downloadDir = HOME .. "/Downloads" }
package.loaded.keep = {}

local files = { ["/opt/homebrew/bin/yt-dlp"] = true, ["/opt/homebrew/bin/ffmpeg"] = true }
local tasks, alerts, dialogs, scripts, clip = {}, {}, 0, {}, nil
local function canvasMock()
  local c = {}
  return setmetatable(c, { __index = {
    level = function() end, behavior = function() end, mouseCallback = function(_, f) c.mouse = f end,
    show = function() end, delete = function() c.deleted = true end, frame = function() end } })
end
hs = {
  fs = {
    attributes = function(p, k) if files[p] or io.open(p) then return k == "mode" and "file" or {} end end,
    mkdir = function() end,
    dir = function(d) local p = io.popen("ls -1 '" .. d .. "'"); local list = {}; for l in p:lines() do list[#list + 1] = l end; p:close()
      local i = 0; return function() i = i + 1; return list[i] end, nil end,
  },
  task = { new = function(bin, done, stream, args)
    local t = { bin = bin, done = done, stream = stream, args = args, running = false }
    function t:start() self.running = true; return true end
    function t:isRunning() return self.running end
    function t:terminate() self.running = false; self.done(15, "", "") end
    tasks[#tasks + 1] = t
    return t
  end },
  timer = { secondsSinceEpoch = function() return os.clock() * 1000 end },
  alert = { show = function(s) alerts[#alerts + 1] = s end },
  notify = { new = function() return { send = function() end } end },
  dialog = { blockAlert = function() dialogs = dialogs + 1; return "Vazgeç" end },
  osascript = { applescript = function(s) scripts[#scripts + 1] = s; return false end },
  application = { frontmostApplication = function() return { bundleID = function() return "com.apple.finder" end } end },
  pasteboard = { getContents = function() return clip end },
  screen = { mainScreen = function() return { frame = function() return { x = 0, y = 0, w = 1440, h = 900 } end } end },
  canvas = { new = canvasMock, windowLevels = { floating = 3 }, windowBehaviors = { canJoinAllSpaces = 1, stationary = 16 } },
  styledtext = { new = function(s) return s end },
  execute = function() end,
}
local V = require("download")

-- progress lines
local p = V.parse("NIMBP|524288|1048576|NA|2097152|3")
assert(p.kind == "progress" and p.percent == 50 and p.speed == 2097152 and p.eta == 3)
p = V.parse("NIMBP|100|NA|400|NA|NA")
assert(p.percent == 25 and not p.speed)
assert(V.parse("NIMBT|abc123|A | B").title == "A | B")
assert(V.parse("NIMBF|/x/y z.mp4").path == "/x/y z.mp4")
assert(V.parse("ERROR: [youtube] x: Video unavailable").text:find("unavailable"))
assert(V.parse("[download] whatever") == nil)

-- no link anywhere: nothing starts
V.start()
assert(#tasks == 0 and alerts[#alerts]:find("bulunamadı"))
-- a link on the clipboard (the front app is not a browser)
clip = "  https://example.com/watch?v=abc123  "
V.start()
assert(#tasks == 1)
local a = table.concat(tasks[1].args, " ")
assert(a:find("--merge-output-format mp4", 1, true) and a:find("--ffmpeg-location /opt/homebrew/bin/ffmpeg", 1, true))
assert(tasks[1].args[#tasks[1].args] == "https://example.com/watch?v=abc123" and tasks[1].args[#tasks[1].args - 1] == "--")
assert(a:find("-P " .. HOME .. "/Downloads", 1, true))
-- a second one is queued, audio only
V.start("https://example.com/b", { audio = true })
assert(#tasks == 1 and #V.queue == 1 and alerts[#alerts]:find("Sıraya"))

-- progress streams in, split across chunks
local t = tasks[1]
t.stream(t, "NIMBT|abc123|Demo vid", "eo\nNIMBP|10|100|NA|50|2\n")
assert(V.active.title == "Demo video" and V.active.p.percent == 10)
-- cancel: partial files with the id are removed, the queue is dropped
local part = HOME .. "/Downloads/Demo video [abc123].mp4.part"
local keep = HOME .. "/Downloads/other.mp4"
io.open(part, "w"):close(); io.open(keep, "w"):close()
V.cancel()
assert(not V.active and #V.queue == 0 and not io.open(part) and io.open(keep))
assert(alerts[#alerts]:find("iptal"))

-- audio only, without ffmpeg: no conversion, best m4a stream
files["/opt/homebrew/bin/ffmpeg"] = nil
V.start("https://example.com/c", { audio = true })
t = tasks[2]
a = table.concat(t.args, " ")
assert(a:find("-f ba[ext=m4a]/ba", 1, true) and not a:find("-x", 1, true) and not a:find("ffmpeg", 1, true))
-- finished: the file reported by yt-dlp is announced
local out = HOME .. "/Downloads/Song [c].m4a"
io.open(out, "w"):close()
t.done(0, "NIMBT|c|Song\nNIMBF|" .. out .. "\n", "")
assert(not V.active and alerts[#alerts]:find("İndirildi"))
-- a failure reports yt-dlp's error
V.start("https://example.com/d")
tasks[3].done(1, "", "ERROR: Unsupported URL: https://example.com/d\n")
assert(alerts[#alerts]:find("Unsupported URL"))

-- yt-dlp missing: one install dialog, nothing runs
files["/opt/homebrew/bin/yt-dlp"] = nil
V.start("https://example.com/e")
assert(dialogs == 1 and #tasks == 3)

os.execute("rm -rf '" .. HOME .. "'")
print("Vidstia: arguments, progress, queue, cancel cleanup, finish, failure and missing yt-dlp OK")
