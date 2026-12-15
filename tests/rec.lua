-- Where the recording control pill goes: it is always shown, and only as a last resort inside the movie.
assert(not hs, "run in standalone Lua")
local function noop() end
local screens = {}
hs = setmetatable({
  screen = { allScreens = function() return screens end },
  settings = { get = noop, set = noop }, json = { encode = function() return "{}" end },
}, { __index = function() return {} end })
package.loaded.keep, package.loaded.media, package.loaded.config = {}, {}, {}
package.loaded.panel = { lang = function() return "tr" end }
local Rec = require("rec")
local function scr(id, x, y, w, h) -- frame = visible area under a 25 pt menu bar
  return { id = function() return id end, frame = function() return { x = x, y = y + 25, w = w, h = h - 25 } end,
    fullFrame = function() return { x = x, y = y, w = w, h = h } end }
end
local main = scr(1, 0, 0, 1512, 982)
screens = { main }
local function plan(g, full) return Rec._pillPlan({ g = g, screen = main, full = full }) end
local function hits(a, b) return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h end

-- a small region: the full pill, outside
local g = { x = 400, y = 200, w = 600, h = 400 }
local p = plan(g)
assert(not p.compact and not p.within and not hits(p.frame, g))
-- a wide region leaving a narrow band: the compact pill still fits outside
g = { x = 0, y = 25, w = 1512, h = 820 }
p = plan(g)
assert(p.frame and not p.within and not hits(p.frame, g), "band below")
-- nearly everything recorded: before, no pill at all; now the compact pill inside, bottom centre
g = { x = 0, y = 0, w = 1512, h = 960 }
p = plan(g)
assert(p.compact and p.within and hits(p.frame, g))
assert(p.frame.y + p.frame.h <= 982 and p.frame.x >= 0 and p.frame.x + p.frame.w <= 1512)
-- full screen on one display: inside as well
p = plan({ x = 0, y = 0, w = 1512, h = 982 }, true)
assert(p.within and p.compact)
-- full screen with a second display: the full pill goes there
screens = { main, scr(2, 1512, 0, 1920, 1080) }
p = plan({ x = 0, y = 0, w = 1512, h = 982 }, true)
assert(not p.within and not p.compact and p.frame.x >= 1512)
print("Recording pill: full outside, compact outside, another display, inside as a last resort OK")
