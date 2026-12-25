-- Pastia's history (clipboard.lua): deleting and undoing, copying the same text again, order within one second,
-- a full disk while an image is written, searching long texts and playing then deleting a recording.
-- Real files below a temporary home; the pasteboard, settings and the page are stand-ins.
assert(not hs, "run in standalone Lua")
local HOME = os.tmpname(); os.remove(HOME)
os.execute("mkdir -p '" .. HOME .. "/.Trash' '" .. HOME .. "/.hammerspoon/clipdata/images' '" .. HOME .. "/Shots' '" .. HOME .. "/Movies'")
local getenv = os.getenv
os.getenv = function(k) if k == "HOME" then return HOME end return getenv(k) end
package.loaded.config = { screenshotDir = HOME .. "/Shots", recordingDir = HOME .. "/Movies", language = "tr" }
local clock = 1000
os.time = function() return clock end
local function read(p) local f = io.open(p, "rb"); if not f then return nil end local s = f:read("a"); f:close(); return s end
local function write(p, s) local f = assert(io.open(p, "wb")); f:write(s); f:close() end
local function isDir(p) local f = io.open(p .. "/."); if f then f:close(); return true end end
local function attributes(p, k)
  local s = not isDir(p) and read(p)
  if not s and not isDir(p) then return nil end
  local a = { mode = s and "file" or "directory", size = s and #s or 0, modification = 500, ino = p, dev = 1 }
  if k then return a[k] end
  return a
end
local function listDir(d)
  local p, list = io.popen("ls -1A '" .. d .. "' 2>/dev/null"), {}
  for l in p:lines() do list[#list + 1] = l end
  p:close()
  local i = 0
  return function() i = i + 1; return list[i] end, nil
end
local timers, store, board, count, tasks = {}, {}, { types = {} }, 0, {}
local function timer(_, fn) local t = { fn = fn }; function t:stop() self.off = true end; function t:start() return self end; timers[#timers + 1] = t; return t end
local watch
local J = {}
hs = {
  settings = { get = function(k) return store[k] end, set = function(k, v) store[k] = v end },
  fs = { attributes = attributes, symlinkAttributes = attributes, dir = listDir, mkdir = function(d) return os.execute("mkdir -p '" .. d .. "'") end },
  timer = { doAfter = timer, doEvery = timer, secondsSinceEpoch = function() return clock end },
  json = { read = function() end, write = function() end, decode = function(s) return assert(load("return " .. s))() end,
    encode = function(v) J[#J + 1] = v; return "J" .. #J end },
  hash = { MD5 = function(s) return "h" .. (#s .. s:sub(1, 40)):gsub("%W", "") end },
  base64 = { encode = function(s) return s end },
  pasteboard = { changeCount = function() return count end, getContents = function() return board.text end,
    setContents = function(s) board, count = { text = s, types = {} }, count + 1 end, pasteboardTypes = function() return board.types end,
    readDataForUTI = function(t) return board[t] end, readImage = function() end, writeAllData = function(d) board, count = d, count + 1; board.types = {}; return true end,
    watcher = { new = function(fn) watch = fn; return { start = function() end } end } },
  pathwatcher = { new = function() return { start = function() return {} end } end },
  application = { frontmostApplication = function() return { name = function() return "Notes" end, bundleID = function() return "x.notes" end } end, get = function() end },
  task = { new = function(path, done, a, b) tasks[#tasks + 1] = { path = path, done = done, args = type(a) == "table" and a or b }
    return { start = function() return true end, isRunning = function() return true end, terminate = function() end } end },
  eventtap = { keyStroke = function() end }, alert = { show = function() end }, execute = function() end,
}
local P, page
package.loaded.panel = { new = function(o) P = { opts = o, visible = true, js = function(_, s) page = s end, hide = function() end, show = function() end }; return P end, appIcon = function() end }
package.loaded.download = { jobs = {}, ytdlp = function() end, ffmpeg = function() end, dir = function() return HOME end }
local function copy(text) board, count = { text = text, types = {} }, count + 1; watch(text) end
local Clip = require("clipboard")
local function items() P.opts.onShow(P); for i = #J, 1, -1 do if type(J[i]) == "table" and J[i].items then return J[i].items end end end
local function send(action, id, more) local m = { action = action, id = id }; for k, v in pairs(more or {}) do m[k] = v end; P.opts.onMessage(P, m) end

-- two copies in the same second: the later one is first
copy("one"); copy("two")
local l = items()
assert(l[1].text == "two" and l[2].text == "one", "same second: newest first")
-- copying the same text again keeps its id (an open editor or download sheet stays on it) and its pin
clock = clock + 5
send("pin", l[2].id)
copy("one")
local again = items()
assert(again[1].text == "one" and again[1].id == l[2].id and again[1].pinned, "same text, same entry")

-- deleting can be undone, in place, pin included
send("delete", again[1].id)
assert(#items() == 1 and page)
send("undo")
again = items()
assert(#again == 2 and again[1].id == l[2].id and again[1].pinned, "undo brings the text back")
send("undo") -- nothing left to undo
assert(#items() == 2)
-- an image too: its file waits in the Trash, not deleted
board, count = { ["public.png"] = "PNG-one", types = { "public.png" } }, count + 1
watch(nil)
local img = items()[1]
assert(img.kind == "image" and read(img.src) == "PNG-one")
send("delete", img.id)
assert(not read(img.src) and io.popen("ls '" .. HOME .. "/.Trash'"):read("a"):find("%.png"), "a deleted image goes to the Trash")
send("undo")
assert(read(img.src) == "PNG-one" and items()[1].id == img.id, "undo brings the image back")

-- the disk fills up while an image is written: no half file stays behind to be taken for the image later
local open = io.open
io.open = function(p, m)
  local f = open(p, m)
  if f and m == "wb" and p:find("/images/", 1, true) then return { write = function(_, d) f:write(d:sub(1, 2)); return nil end, close = function() f:close(); return true end } end
  return f
end
board, count = { ["public.png"] = "PNG-two", types = { "public.png" } }, count + 1
watch(nil)
io.open = open
assert(#items() == 3)
assert(io.popen("ls '" .. HOME .. "/.hammerspoon/clipdata/images' | wc -l"):read("n") == 1, "no truncated image is left")
watch(nil)
assert(#items() == 4 and read(items()[1].src) == "PNG-two")

-- a long text is found by a word beyond the part the page has, Turkish letters included
copy(("lorem ipsum "):rep(1000) .. "SONUNDAKİ kelime")
local long = items()[1]
assert(long.truncated and not long.text:find("kelime"))
send("search", nil, { q = "sonundaki kelime" })
local found = J[#J]
assert(page:find("^Clip%.found%(") and found.q == "sonundaki kelime" and #found.ids == 1 and found.ids[1] == long.id, "long texts are searched whole")

-- a recording that was played has a second link to its data; deleting it drops the link as well
write(HOME .. "/Movies/A.mov", "MOVIE")
P.opts.onShow(P)
local vid = "vid:A.mov"
send("vplay", vid)
local ln = tasks[#tasks]
assert(ln.path == "/bin/ln")
write(ln.args[2], "MOVIE"); ln.done(0)
send("vdelete", vid)
assert(not read(HOME .. "/Movies/A.mov") and read(HOME .. "/.Trash/A.mov") and not read(ln.args[2]), "no link keeps a deleted recording on disk")

os.execute("rm -rf '" .. HOME .. "'")
print("Pastia: order, same text, delete and undo, full disk, long search and played recordings OK")

-- "Download the video in front" asks the browser without waiting for it, asks once, and never sends a secret on
do
  local front, asked = hs.application.frontmostApplication, 0
  hs.application.frontmostApplication = function() return { name = function() return "Chrome" end, bundleID = function() return "com.google.Chrome" end } end
  hs.osascript = { applescript = function() error("blocks Hammerspoon until the browser answers") end }
  local Keep = require("keep")
  local timed, answer = Keep.timedTask, nil
  Keep.timedTask = function(_, path, cb) asked = asked + 1; answer = cb end
  local n = #items()
  Clip.downloadFront(); Clip.downloadFront()
  assert(asked == 1)
  answer(0, "https://example.com/watch\n")
  assert(#items() == n + 1 and items()[1].text == "https://example.com/watch")
  board = { text = "https://secret.example/token", types = { "org.nspasteboard.ConcealedType" } }
  Clip.downloadFront(); answer(1, "")
  assert(items()[1].text == "https://example.com/watch", "a password manager's link is not taken")
  Keep.timedTask = timed; hs.application.frontmostApplication = front
end
print("Download the front tab without blocking OK")
