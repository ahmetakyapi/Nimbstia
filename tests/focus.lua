-- What only shows on a real Mac: a panel whose web process died, a panel opened from another panel, a paste that
-- must wait for its target, and a borrowed pasteboard that has to come back whole. Stand-ins for every hs call.
assert(not hs, "run in standalone Lua")
local clock, timers = 100, {}
local function after(s, fn) local t = { at = clock + s, fn = fn }; function t:stop() self.fn = nil end; timers[#timers + 1] = t; return t end
local function run(sec) -- let time pass, firing what is due in order
  local stop = clock + sec
  while true do
    local best
    for _, t in ipairs(timers) do if t.fn and t.at <= stop and (not best or t.at < best.at) then best = t end end
    if not best then break end
    clock = math.max(clock, best.at)
    local fn = best.fn; best.fn = nil; fn()
  end
  clock = stop
end
local front, focused, sent, alerts
local function app(name, pid) return { name = name, bundleID = function() return name end, pid = function() return pid end, activate = function(s) front = s end } end
local HS, EDITOR, OTHER = app("org.hammerspoon.Hammerspoon", 1), app("editor", 2), app("other", 3)
local function window(a, standard) return { application = function() return a end, isStandard = function() return standard end, screen = function() end,
  focus = function(s) after(s.slow or 0, function() front, focused = a, s end) end } end
local follow
local alive, views, deleted, bridges = true, 0, 0, {}
hs = {
  settings = { get = function() end, set = function() end },
  host = { interfaceStyle = function() return "Dark" end },
  drawing = { windowLevels = { modalPanel = 1, floating = 0 }, windowBehaviors = { default = 0, canJoinAllSpaces = 1, fullScreenAuxiliary = 256 } },
  timer = { doAfter = after, secondsSinceEpoch = function() return clock end },
  alert = { show = function(m) alerts[#alerts + 1] = m end },
  screen = { mainScreen = function() end },
  window = { focusedWindow = function() return focused end },
  application = { frontmostApplication = function() return front end, watcher = { activated = 5, new = function(fn)
    return { start = function() follow = fn end, stop = function() follow = nil end } end } },
  eventtap = { keyStroke = function(m, k) sent[#sent + 1] = m[1] .. k .. ">" .. front.name end },
  webview = { usercontent = { new = function() local b = {}; function b:setCallback(cb) b.cb = cb end; bridges[#bridges + 1] = b; return b end },
    new = function()
      views = views + 1
      local w = setmetatable({}, { __eq = function() error("hs.webview expected, got userdata") end }) -- what a deleted view does
      for _, n in ipairs({ "windowStyle", "allowTextEntry", "transparent", "shadow", "closeOnEscape", "deleteOnClose", "level",
        "frame", "html", "bringToFront", "hide", "behavior", "topLeft" }) do w[n] = function(s) return s end end
      function w:windowCallback(fn) w.changed = function(on) fn("focusChange", w, on) end; return w end
      function w:hide() w.hidden = true; return w end
      function w:show() w.hidden = false; front, focused = HS, window(HS, false) end
      function w:hswindow() end
      function w:delete() deleted = deleted + 1 end
      function w:evaluateJavaScript(code, cb) if cb and alive then after(0.01, function() cb(code == "1" and 1 or nil, nil) end) end end
      return w
    end },
}
local Panel = require("panel")
Panel.inline = function(p) return p end
local function panel(name) return Panel.new({ name = name, lazy = true, html = "layouts.html", position = function() return {} end, onShow = function() end, w = 1, h = 1 }) end
local function reset(a) alerts, sent, front, focused = {}, {}, a, window(a, true); alive = true end

-- a page that answers is kept, however often it opens
reset(EDITOR)
local clip = panel("clip")
clip:show(); bridges[#bridges].cb({ body = { action = "ready" } }); run(5)
clip:hide(true); run(1); clip:show(); run(5)
assert(views == 1 and deleted == 0, "a living page is not rebuilt")
-- its web process died while it was hidden: the panel makes a new page and opens on it, once
clip:hide(true); run(1); alive = false
clip:show(); run(5)
assert(views == 2 and deleted == 1 and clip.visible, "a dead page is replaced")
alive = true; bridges[#bridges].cb({ body = { action = "ready" } }); run(5)
assert(views == 2 and clip.visible and clip.ready)
clip:hide(true); run(1)
-- opened, closed and opened again on a dead page: the first question is still open when the page is replaced
alive = false; clip:show(); run(1); clip:hide(true); run(0.2); clip:show(); run(6); assert(views == 3 and clip.visible)
alive = true; bridges[#bridges].cb({ body = { action = "ready" } }); run(5); clip:hide(true); run(1)
-- closed before the answer was due: nothing to rebuild
alive = false; clip:show(); run(0.2); clip:hide(true); run(5); assert(views == 3); alive = true

-- opened from the hub: the panel belongs to the app under the hub, not to Hammerspoon
reset(EDITOR); local under = focused
local hub = panel("hub")
hub:show(); bridges[#bridges].cb({ body = { action = "ready" } }); run(1)
hub:hide(false); run(0.12); clip:show(); run(1)
assert(clip.prevApp == EDITOR and clip.prevWin == under, "Pastia opened from the hub goes back to the editor")
clip:hide(true); run(1); assert(front == EDITOR)
-- the Hammerspoon console is a window of its own: that one is a real target
front, focused = HS, window(HS, true); local console = focused
clip:show(); assert(clip.prevWin == console); run(1); clip:hide(true); run(1)

-- what a panel that stays listens to: clicks, Spaces, displays
local function display(x) local f = { x = x, y = 0, w = 1000, h = 800 }; return { frame = function() return f end, fullFrame = function() return f end } end
local LEFT, RIGHT = display(0), display(1000)
local pointer, taps, spaceChanged = LEFT, {}, nil
hs.screen.allScreens = function() return { LEFT, RIGHT } end
hs.mouse = { getCurrentScreen = function() return pointer end, absolutePosition = function() return { x = 100, y = 100 } end }
hs.spaces = { watcher = { new = function(fn) return { start = function() spaceChanged = fn end, stop = function() spaceChanged = nil end } end } }
hs.eventtap.event = { types = { leftMouseDown = 1, leftMouseUp = 2, leftMouseDragged = 6 } }
hs.eventtap.checkMouseButtons = function() return { left = true } end
hs.eventtap.new = function(types, fn) local t = {}; function t:start() taps[types[1]] = fn end; function t:stop() taps[types[1]] = nil end; return t end
local function event(type, x, y) return { getType = function() return type end, location = function() return { x = x, y = y } end } end
local function click(screen, x) pointer = screen; taps[1](event(1, x, 700)); run(0.2) end

-- a panel that stays: a click elsewhere leaves it open, the app used last is the target, Esc closes it for good
reset(EDITOR); clip:setStay(true); clip:show(); run(1)
clip.wv.changed(false); run(1); assert(clip.visible and not clip.wv.hidden, "a click elsewhere does not close it")
front = OTHER; follow("other", 5, OTHER); follow("hs", 5, HS); assert(clip.prevApp == OTHER and not clip.prevWin)
-- it comes along to the display that is clicked, to the same place there, and back
clip.opts.w, clip.opts.h = 500, 400
local at = { x = 100, y = 100, w = 500, h = 400 }
clip.wv.frame = function(s, f) if f then at = f; return s end return at end
clip.wv.topLeft = function(_, p) at = { x = p.x, y = p.y, w = at.w, h = at.h } end
clip.wv.orderAbove = function(s) s.raised = true end
click(LEFT, 900); assert(at.x == 100, "same display: it does not move")
click(RIGHT, 1900); assert(at.x == 1100 and at.y == 100 and clip.visible)
click(LEFT, 900); assert(at.x == 100)
spaceChanged(); assert(clip.wv.raised and clip.visible, "another Space: still there")
-- ⌘Tab to an app on the other display
run(1); OTHER.focusedWindow = function() return { screen = function() return RIGHT end } end
follow("other", 5, OTHER); run(0.2); assert(at.x == 1100)
-- dragged to the left display on purpose: it stays there while the right one is used
clip.uc.cb({ body = { action = "drag" } }); taps[6](event(6, -900, 100)); taps[6](event(2, -900, 100)); assert(at.x == 100)
click(RIGHT, 1900); assert(at.x == 100, "parked")
clip:toggle(); assert(clip.visible and clip.focused, "the shortcut goes back to it first")
clip:leave(true); assert(clip.visible and front == OTHER, "a paste hands the focus over and leaves it open")
clip.wv.changed(false); clip:toggle(); clip:toggle(); run(1); assert(not clip.visible and clip.wv.hidden and not follow and not taps[1] and not spaceChanged and front == OTHER)
clip:setStay(false); clip:show(); run(1); clip.wv.changed(false); run(1); assert(not clip.visible, "an ordinary panel closes")

-- ⌘V waits for its target and never lands in another app
hs.pasteboard = { changeCount = function() return 1 end }
local PB = require("pb")
reset(OTHER); after(0.6, function() front = EDITOR end)
PB.paste(EDITOR); run(0.5); assert(#sent == 0, "not while another app is in front")
run(1); assert(#sent == 1 and sent[1] == "cmdv>editor")
reset(OTHER); PB.paste(EDITOR); run(5)
assert(#sent == 0 and #alerts == 1, "the target never came forward: said, not pasted elsewhere")
reset(EDITOR); PB.paste(EDITOR); run(0.2); assert(#sent == 1, "no added wait when it is in front")

-- borrowing the pasteboard keeps what an app needs to paste its own objects again
local board = { ["public.utf8-plain-text"] = "42", ["public.png"] = "png", ["com.microsoft.DataObject"] = "cells", ["com.adobe.pdf"] = "slow", ["CorePasteboardFlavorType 0x42494638"] = "biff" }
local reads = {}
hs.pasteboard = { changeCount = function() return 1 end, readURL = function() end, readAllData = function() error("renders everything") end,
  pasteboardTypes = function() local t = {}; for k in pairs(board) do t[#t + 1] = k end; return t end,
  readDataForUTI = function(t) reads[t] = true; return board[t] end, writeAllData = function(d) hs.written = d end, clearContents = function() hs.written = {} end }
PB.restore(PB.save())
assert(hs.written["com.microsoft.DataObject"] == "cells" and hs.written["CorePasteboardFlavorType 0x42494638"] == "biff" and hs.written["public.utf8-plain-text"] == "42")
assert(not reads["com.adobe.pdf"], "a rendering nobody asked for stays unread")
-- an app that is slow to hand them over does not hold the keyboard for long
board = { ["public.utf8-plain-text"] = "x" }
for i = 1, 20 do board["com.slow.type" .. i] = "v" end
hs.pasteboard.readDataForUTI = function(t) if t:find("slow") then clock = clock + 0.2 end; return board[t] end
local from = clock; PB.save(); assert(clock - from <= 0.8, "bounded: " .. clock - from)
print("Dead web page, panel opened from the hub, paste target and native clipboard types OK")
