-- Panestia: ratios, placing, undo and a newer placement. Run with Lua 5.4. Do not load in a live Hammerspoon console.
assert(not hs, "run in a standalone Lua process")
local timers, sets, pushed, options = {}, {}, nil, nil
local function run() while #timers > 0 do table.remove(timers, 1)() end end
local screen = { frame = function() return { x = 0, y = 0, w = 1000, h = 500 } end }
local function window(id, bid, full)
  local w = { full = full, f = { x = 1, y = 2, w = 3, h = 4 } }
  local app = { name = function() return bid == "com.microsoft.VSCode" and "Visual Studio Code" or "Google Chrome" end,
    bundleID = function() return bid end, unhide = function() end, kind = function() return 1 end, isHidden = function() return false end }
  app.mainWindow = function() return w end
  w.application = function() return app end
  w.id = function() return id end
  w.title = function() return "t" end
  w.isStandard, w.isVisible = function() return true end, function() return true end
  w.isMinimized = function() return false end
  w.isFullScreen = function() return w.full end
  w.setFullScreen = function(_, v) w.leaving = v == false end
  w.screen = function() return not w.closed and screen or nil end
  w.frame = function() return w.f end
  w.setFrame = function(_, f) assert(not w.closed, "placed a closed window"); w.f = f; w.placed = (w.placed or 0) + 1 end
  w.focus, w.raise = function() end, function() end
  return w
end
local code, chrome = window(1, "com.microsoft.VSCode"), window(2, "com.google.Chrome")
hs = {
  settings = { get = function(k) return sets[k] end, set = function(k, v) sets[k] = v end },
  timer = { doAfter = function(_, fn) timers[#timers + 1] = fn; return { stop = function() end } end,
    doEvery = function(_, fn) local t = {}; function t.stop() t.off = true end
      local function tick() if not t.off then fn(); if not t.off then timers[#timers + 1] = tick end end end
      timers[#timers + 1] = tick; return t end },
  alert = { show = function() end },
  application = { get = function(bid) return bid == "com.microsoft.VSCode" and code:application() or bid == "com.google.Chrome" and chrome:application() or nil end,
    pathForBundleID = function(bid) return (bid:find("VSCode") or bid:find("Chrome")) and "/Applications/x.app" or nil end,
    runningApplications = function() return {} end, launchOrFocusByBundleID = function() end },
  image = { imageFromAppBundle = function() end },
  window = { orderedWindows = function() return { code, chrome } end },
  screen = { mainScreen = function() return screen end, allScreens = function() return { screen } end },
  json = { encode = function(d) pushed = d; return "" end },
}
local panel = { prevWin = code, js = function() end, hide = function() end }
package.loaded.panel = { new = function(o) options = o; return panel end }
local M = require("layouts")
local function send(m) options.onMessage(panel, m) end
local function layout(id) for _, L in ipairs(pushed.layouts) do if L.id == id then return L end end end
local function near(a, b) return math.abs(a - b) < 1e-6 end

options.onShow(panel)
assert(pushed.apps.win1.name == "VS Code" and pushed.apps.win2.name == "Chrome", "short names in the previews")
assert(layout("code") and not layout("claude"), "only layouts of installed apps")
send({ action = "ratio", id = "code", delta = 0.05 }); assert(near(layout("code").ratio, 0.65) and layout("code").custom)
send({ action = "ratio", id = "code", value = 0.3 }); assert(near(layout("code").ratio, 0.3) and near(layout("code").cells[2].rect[1], 0.3))
send({ action = "ratio", id = "code", value = 5 }); assert(near(layout("code").ratio, 0.8), "kept inside its limits")
send({ action = "ratio", id = "code", value = "x" }); assert(near(layout("code").ratio, 0.8), "not a number: unchanged")
send({ action = "ratio", id = "code", reset = true }); assert(near(layout("code").ratio, 0.6) and not layout("code").custom)

send({ action = "apply", id = "code" }); run()
assert(near(code.f.w, 600) and near(chrome.f.x, 600) and sets["layout.last"] == "code")
M.undo(); assert(code.f.x == 1 and chrome.f.h == 4)

-- one app of the layout never opens: the window that did move can still be put back
local getApp = hs.application.get
hs.application.get = function(bid) if bid == "com.microsoft.VSCode" then return nil end return getApp(bid) end
send({ action = "apply", id = "code" }); run()
assert(near(chrome.f.x, 600))
hs.application.get = getApp
M.undo(); assert(chrome.f.x == 1, "undo after a layout with a missing app")
-- undo shows the apps that a focus layout hid, and never puts a window where no screen is any more
local other = window(3, "com.apple.Notes")
local otherApp, hidden = other:application(), false
otherApp.isHidden, otherApp.hide, otherApp.unhide = function() return hidden end, function() hidden = true end, function() hidden = false end
hs.application.runningApplications = function() return { otherApp } end
local focusLayout = "focusCode"
assert(layout(focusLayout).hideOthers)
code.f, chrome.f = { x = 3000, y = 100, w = 700, h = 400 }, { x = 1, y = 2, w = 3, h = 4 }
send({ action = "apply", id = focusLayout }); run()
assert(hidden)
M.undo(); run()
assert(not hidden, "undo brings the hidden apps back")
assert(code.f.x + code.f.w <= 1000 and code.f.x >= 0 and code.f.w == 700, "back on a screen that exists")
code.f = { x = 1, y = 2, w = 3, h = 4 }
-- a ratio step does not read every window again
local reads, ordered = 0, hs.window.orderedWindows
hs.window.orderedWindows = function() reads = reads + 1; return ordered() end
options.onShow(panel)
for _ = 1, 10 do send({ action = "ratio", id = "code", delta = 0.01 }) end
assert(reads == 1, "windows are read once per opening")
send({ action = "ratio", id = "code", reset = true })

-- a window leaving full screen: the newer placement wins, and it is placed once
code.full, code.placed = true, 0
send({ action = "apply", id = "left" }); send({ action = "apply", id = "right" })
code.full = false; run()
assert(code.placed == 1 and near(code.f.x, 500))
-- closed while it was leaving full screen
code.full = true
send({ action = "apply", id = "left" }); code.closed, code.full = true, false; run()
print("Panestia: ratios, placement, undo, full screen and closed windows OK")
