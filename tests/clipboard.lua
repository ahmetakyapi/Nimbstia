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
package.loaded.panel = { new = function(o) P = { opts = o, visible = true, js = function(_, s) page = s end, hide = function() end, show = function() end,
  setStay = function(s, on) s.stay = on end, leave = function(s) s.left = true end, refocus = function() end }; return P end, appIcon = function() end }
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
local said
hs.alert.show = function(s) said = s end
watch(nil)
io.open = open
assert(said and said:find("eklenemedi"), "an image that is not kept is not kept silently")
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

-- a network drive that is gone: the folder is not touched before a separate process heard from it, the list stays
do
  local dir, attr, before, up = hs.fs.dir, hs.fs.attributes, Clip.shotDir, false
  local function guard(fn) return function(p, k)
    if p:find("^/Volumes/Away") then assert(up, "waits for the drive"); p = p:gsub("^/Volumes/Away", HOME) end
    return fn(p, k)
  end end
  hs.fs.dir, hs.fs.attributes = guard(listDir), guard(attributes)
  local function shot(name) for _, x in ipairs(items()) do if x.id == "shot:" .. name then return x end end end
  write(HOME .. "/Shots/old.png", "PNG"); assert(shot("old.png"))
  Clip.shotDir = "/Volumes/Away/Shots"
  write(HOME .. "/Shots/new.png", "PNG")
  local n = #tasks
  assert(shot("old.png") and not shot("new.png"))
  items()
  local asks = {}
  for i = n + 1, #tasks do if tasks[i].path == "/usr/bin/stat" then asks[#asks + 1] = tasks[i] end end
  assert(#asks == 1, "one question at a time")
  up = true; asks[1].done(0, "", "")
  assert(shot("new.png"), "the list is read once the drive answers")
  Clip.shotDir, hs.fs.dir, hs.fs.attributes = before, dir, attr
  items()
end

-- a screenshot whose data is only in iCloud is fetched in the background instead of holding the keyboard
do
  local attr, before, n = hs.fs.attributes, board, #tasks
  hs.fs.attributes = function(p, k) local a = attributes(p, k); if type(a) == "table" and p:find("old%.png$") then a.blocks = 0 end return a end
  send("copy", "shot:old.png")
  assert(board == before and page:find("iCloud") and tasks[#tasks].path == "/bin/dd" and #tasks > n)
  local dd = tasks[#tasks]
  send("copy", "shot:old.png")
  assert(board == before and tasks[#tasks] == dd, "still downloading: no reading, no second download")
  dd.done(0, "", "")
  send("copy", "shot:old.png")
  assert(board ~= before, "it is read once it is here")
  hs.fs.attributes = attr
end

-- a page that was rebuilt gets the pictures again
do
  local function pictures() local n = 0; for i = 1, #J do if type(J[i]) == "table" and J[i]["shot:old.png"] then n = n + 1 end end return n end
  for _, x in ipairs(items()) do if x.id == "shot:old.png" then write(x.thumb or (HOME .. "/.hammerspoon/clipdata/thumbs/x"), "JPG") end end
  items()
  for _, t in ipairs(timers) do if not t.off and not t.ran then t.ran = true; pcall(t.fn) end end
  local n = pictures()
  P.page = 2; items()
  for _, t in ipairs(timers) do if not t.off and not t.ran then t.ran = true; pcall(t.fn) end end
  assert(n > 0 and pictures() > n, "a rebuilt page has no pictures yet")
end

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
-- Açık Tut is remembered; pasting from an open list leaves its order alone, from an ordinary one the entry goes first
hs.application.frontmostApplication = function() return nil end
copy("stay A"); copy("stay B")
local function idOf(text) for _, it in ipairs(items()) do if it.text == text then return it.id end end end
local function firstText() for _, it in ipairs(items()) do if it.kind == "text" then return it.text end end end
assert(P.stay, "open until Esc unless switched off")
send("stay", nil, { on = true }); assert(P.stay and store["clip.stay.v2"] == true and page == "Clip.stay(true)")
clock = clock + 5; send("paste", idOf("stay A")); assert(board.text == "stay A" and P.left and firstText() == "stay B")
send("stay", nil, { on = false }); assert(store["clip.stay.v2"] == false)
send("paste", idOf("stay A")); assert(firstText() == "stay A")
print("Download the front tab without blocking OK")
