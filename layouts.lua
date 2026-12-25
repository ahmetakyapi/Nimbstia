-- Window layout picker (⌃Space): multi-app layouts with adjustable split, plus quick
-- placement actions for the window that was focused when the picker opened.
local Panel = require("panel")
local Keep = require("keep")
local M = {}

local RATIO_KEY = "layout.ratios"
local LAST_KEY = "layout.last"
local RATIO_MIN, RATIO_MAX, RATIO_STEP = 0.2, 0.8, 0.05

local APPS = {
  code     = { bid = "com.microsoft.VSCode",            name = "VS Code",  color = "#2f80ed" },
  chrome   = { bid = "com.google.Chrome",               name = "Chrome",   color = "#f2b100" },
  claude   = { bid = "com.anthropic.claudefordesktop",  name = "Claude",   color = "#d97757" },
  teams    = { bid = "com.microsoft.teams2",            name = "Teams",    color = "#6264a7" },
  outlook  = { bid = "com.microsoft.Outlook",           name = "Outlook",  color = "#0f6cbd" },
  whatsapp = { bid = "net.whatsapp.WhatsApp",           name = "WhatsApp", color = "#25d366" },
  terminal = { bid = "com.apple.Terminal",              name = "Terminal", color = "#7c7c88" },
  spotify  = { bid = "com.spotify.client",              name = "Spotify",  color = "#1db954" },
}

-- The small window previews have room for one short name: "VS Code", "Word".
local SHORT = {}
for _, a in pairs(APPS) do SHORT[a.bid] = a.name end
local function shortName(app)
  local name = app:name() or "?"
  return SHORT[app:bundleID() or ""] or name:match("^Microsoft (.+)$") or name:match("^Google (.+)$") or name:match("^Adobe (.+)$") or name
end

-- Rect builders; r is the adjustable split (width of the first column).
local function cols(a, b)
  return function(r) return { { a, { 0, 0, r, 1 } }, { b, { r, 0, 1 - r, 1 } } } end
end
local function mainStack(a, b, c)
  return function(r) return { { a, { 0, 0, r, 1 } }, { b, { r, 0, 1 - r, 0.5 } }, { c, { r, 0.5, 1 - r, 0.5 } } } end
end
local function three(a, b, c, share)
  return function(r)
    local w2 = (1 - r) * share
    return { { a, { 0, 0, r, 1 } }, { b, { r, 0, w2, 1 } }, { c, { r + w2, 0, 1 - r - w2, 1 } } }
  end
end
-- One app on the left, the rest stacked on the same right-hand rect (first of them in front).
local function leftStack(a, ...)
  local rest = { ... }
  return function(r)
    local t = { { a, { 0, 0, r, 1 } } }
    for _, b in ipairs(rest) do table.insert(t, { b, { r, 0, 1 - r, 1 } }) end
    return t
  end
end
local function single(a, rect) return function() return { { a, rect } } end end

local LAYOUTS = {
  -- The owner's daily default comes first (key 1): code 35 %, with Chrome and Teams parked on the
  -- same right-hand 65 % rect (Chrome in front), so either one opens at that size.
  { id = "browserTeams", group = "İki Uygulama", name = "Tarayıcı ve Teams Sağda", ratio = 0.35, build = leftStack("code", "chrome", "teams") },
  { id = "browser",  group = "İki Uygulama", name = "Tarayıcı Ağırlıklı", ratio = 0.35, build = cols("code", "chrome") },
  -- "pair" uses the two most recently focused windows, whatever apps they are.
  { id = "pair",     group = "İki Uygulama", name = "Son İki Pencere", ratio = 0.50, pair = true,
    build = function(r) return { { "win1", { 0, 0, r, 1 } }, { "win2", { r, 0, 1 - r, 1 } } } end },
  { id = "code",     group = "İki Uygulama", name = "Kod Ağırlıklı",      ratio = 0.60, build = cols("code", "chrome") },
  { id = "half",     group = "İki Uygulama", name = "Yarı Yarıya",        ratio = 0.50, build = cols("code", "chrome") },
  { id = "claude",   group = "İki Uygulama", name = "Claude Yanında",     ratio = 0.65, build = cols("code", "claude") },
  { id = "terminal", group = "İki Uygulama", name = "Terminal Yanında",   ratio = 0.60, build = cols("code", "terminal") },
  { id = "meeting",  group = "İki Uygulama", name = "Toplantı",           ratio = 0.60, build = cols("teams", "chrome") },
  { id = "teams",    group = "İki Uygulama", name = "Teams Yanında",      ratio = 0.35, build = cols("code", "teams") },
  { id = "dev",      group = "Üç Uygulama",  name = "Geliştirme",          ratio = 0.50, build = mainStack("code", "chrome", "terminal") },
  { id = "ai",       group = "Üç Uygulama",  name = "Kod · Tarayıcı · Claude", ratio = 0.42, build = three("code", "chrome", "claude", 0.55) },
  { id = "comms",    group = "Üç Uygulama",  name = "İletişim",            ratio = 0.50, build = mainStack("outlook", "teams", "whatsapp") },
  { id = "focusCode",   group = "Odak", name = "Odak: VS Code", hideOthers = true, build = single("code", { 0.08, 0.04, 0.84, 0.92 }) },
  { id = "focusChrome", group = "Odak", name = "Odak: Chrome",  hideOthers = true, build = single("chrome", { 0.08, 0.04, 0.84, 0.92 }) },
  { id = "focusTeams",  group = "Odak", name = "Odak: Teams",   hideOthers = true, build = single("teams", { 0, 0, 1, 1 }) },
}

local ACTIONS = {
  { id = "left",    name = "Sol Yarı",      rect = { 0, 0, 0.5, 1 } },
  { id = "right",   name = "Sağ Yarı",      rect = { 0.5, 0, 0.5, 1 } },
  { id = "top",     name = "Üst Yarı",      rect = { 0, 0, 1, 0.5 } },
  { id = "bottom",  name = "Alt Yarı",      rect = { 0, 0.5, 1, 0.5 } },
  { id = "max",     name = "Tam Ekran",     rect = { 0, 0, 1, 1 } },
  { id = "center",  name = "Ortala",        rect = { 0.15, 0.08, 0.7, 0.84 } },
  { id = "l3",      name = "Sol Üçte Bir",  rect = { 0, 0, 1 / 3, 1 } },
  { id = "c3",      name = "Orta Üçte Bir", rect = { 1 / 3, 0, 1 / 3, 1 } },
  { id = "r3",      name = "Sağ Üçte Bir",  rect = { 2 / 3, 0, 1 / 3, 1 } },
  { id = "l23",     name = "Sol Üçte İki",  rect = { 0, 0, 2 / 3, 1 } },
  { id = "r23",     name = "Sağ Üçte İki",  rect = { 1 / 3, 0, 2 / 3, 1 } },
  { id = "tl",      name = "Sol Üst",       rect = { 0, 0, 0.5, 0.5 } },
  { id = "tr",      name = "Sağ Üst",       rect = { 0.5, 0, 0.5, 0.5 } },
  { id = "bl",      name = "Sol Alt",       rect = { 0, 0.5, 0.5, 0.5 } },
  { id = "br",      name = "Sağ Alt",       rect = { 0.5, 0.5, 0.5, 0.5 } },
  { id = "screen",  name = "Diğer Ekrana",  rect = { 0, 0, 1, 1 }, nextScreen = true },
}

-- ---------------------------------------------------------------- helpers

local ratios = hs.settings.get(RATIO_KEY) or {}
local lastId = hs.settings.get(LAST_KEY)

-- Undo: frames of the windows moved by the last placement (⌃⌥Z or the panel's ⌘Z).
local undoStack = {}
function M.remember(wins, count) -- count: with gaps in the list (an app that did not open)
  local snap = { hidden = {} }
  for i = 1, count or #wins do
    local w = wins[i]
    if w and w:id() then table.insert(snap, { win = w, frame = w:frame() }) end
  end
  if #snap > 0 then
    table.insert(undoStack, snap)
    if #undoStack > 20 then table.remove(undoStack, 1) end
  end
  return snap
end
-- The frame itself, or the same size on the main screen when its own screen is gone.
local function reachable(f)
  for _, s in ipairs(hs.screen.allScreens()) do
    local r = s:frame()
    if math.min(f.x + f.w, r.x + r.w) - math.max(f.x, r.x) > 60 and math.min(f.y + f.h, r.y + r.h) - math.max(f.y, r.y) > 40 then return f end
  end
  local r = hs.screen.mainScreen():frame()
  local w, h = math.min(f.w, r.w), math.min(f.h, r.h)
  return { x = math.max(r.x, math.min(f.x, r.x + r.w - w)), y = math.max(r.y, math.min(f.y, r.y + r.h - h)), w = w, h = h }
end
-- A later placement or an undo of the same window replaces one that is still waiting.
local turn = {}
local function nextTurn(win)
  local id = win:id() or 0
  turn[id] = (turn[id] or 0) + 1
  return id, turn[id]
end
function M.undo()
  local snap = table.remove(undoStack)
  if not snap then hs.alert.show("Geri alınacak yerleşim yok", 0.8); return end
  for _, s in ipairs(snap) do
    nextTurn(s.win)
    if s.win:application() then s.win:setFrame(reachable(s.frame)) end
  end
  for _, app in ipairs(snap.hidden) do pcall(function() app:unhide() end) end
  hs.alert.show("Yerleşim geri alındı", 0.7)
end

-- The two most recently focused standard windows (front to back), on any app.
local function recentPair(first)
  local a = first and first:isStandard() and first or nil
  local b
  for _, w in ipairs(hs.window.orderedWindows()) do
    if w:isStandard() and w:isVisible() and w:application() and
       (w:application():bundleID() ~= "org.hammerspoon.Hammerspoon") then
      if not a then a = w
      elseif w:id() ~= a:id() and not b then b = w end
    end
  end
  return a, b
end

local function ratioOf(L)
  return L.ratio and (ratios[L.id] or L.ratio) or nil
end

local function installed(bid)
  local ok, p = pcall(hs.application.pathForBundleID, bid)
  if ok then return p ~= nil and p ~= "" end
  return hs.image.imageFromAppBundle(bid) ~= nil
end

local iconCache = {}
local function iconURI(bid)
  if iconCache[bid] ~= nil then return iconCache[bid] or nil end
  local img = hs.image.imageFromAppBundle(bid)
  local uri = img and img:setSize({ w = 64, h = 64 }):encodeAsURLString() or false
  iconCache[bid] = uri
  return uri or nil
end

local function frameIn(f, r)
  return { x = f.x + r[1] * f.w, y = f.y + r[2] * f.h, w = r[3] * f.w, h = r[4] * f.h }
end

local function mainWindowOf(app)
  local w = app:mainWindow() or app:focusedWindow()
  if w and w:isStandard() then return w end
  for _, win in ipairs(app:allWindows()) do
    if win:isStandard() then return win end
  end
  return w
end

-- Runs fn once the window can be placed. Leaving full screen is animated, and a frame set meanwhile is ignored.
function M.prepare(win, fn)
  local id, mine = nextTurn(win)
  if win:isMinimized() then win:unminimize() end
  if not win:isFullScreen() then return fn() end
  win:setFullScreen(false)
  local tries = 0
  local function wait()
    if turn[id] ~= mine then return end
    tries = tries + 1
    if win:isFullScreen() and tries < 20 then return Keep.after(0.1, wait) end
    Keep.after(0.35, function() if turn[id] == mine and win:screen() then fn() end end) -- it may be closed by now
  end
  Keep.after(0.4, wait)
end

-- ---------------------------------------------------------------- applying

local applyTimer

local function applyLayout(L, screen, focused)
  local cells = L.build(ratioOf(L))
  local f = screen:frame()
  if L.pair then
    local a, b = recentPair(focused)
    if not (a and b) then hs.alert.show("Yan yana koymak için iki pencere gerekiyor", 1); return end
    M.remember({ a, b })
    for i, w in ipairs({ a, b }) do M.prepare(w, function() w:setFrame(frameIn(f, cells[i][2])) end) end
    b:raise(); a:focus()
    return
  end
  for _, c in ipairs(cells) do
    local app = hs.application.get(APPS[c[1]].bid)
    if app then app:unhide() end
    if not (app and mainWindowOf(app)) then hs.application.launchOrFocusByBundleID(APPS[c[1]].bid) end
  end
  if applyTimer then applyTimer:stop() end
  local tries = 0
  applyTimer = hs.timer.doEvery(0.1, function()
    tries = tries + 1
    local wins = {}
    for i, c in ipairs(cells) do
      local app = hs.application.get(APPS[c[1]].bid)
      wins[i] = app and mainWindowOf(app)
    end
    local all = true
    for i = 1, #cells do if not wins[i] then all = false end end
    if not all and tries < 60 then return end
    applyTimer:stop(); applyTimer = nil
    local snap = M.remember(wins, #cells)

    for i = #cells, 1, -1 do
      local win = wins[i]
      if win then
        M.prepare(win, function() win:setFrame(frameIn(f, cells[i][2])) end)
        win:raise()
      end
    end
    if L.hideOthers then
      local keep = { ["org.hammerspoon.Hammerspoon"] = true }
      for _, c in ipairs(cells) do keep[APPS[c[1]].bid] = true end
      for _, app in ipairs(hs.application.runningApplications()) do
        if app:kind() == 1 and not keep[app:bundleID() or ""] and not app:isHidden() then app:hide(); table.insert(snap.hidden, app) end
      end
    end
    if wins[1] then wins[1]:focus() end
    if not all then hs.alert.show("Bazı pencereler açılamadı", 1) end
  end)
end

local function applyAction(A, win)
  if not win then hs.alert.show("Yerleştirilecek pencere yok", 1); return end
  M.remember({ win })
  M.prepare(win, function()
    if A.nextScreen then
      local next = win:screen():next()
      if next == win:screen() then hs.alert.show("Tek ekran var", 0.8); return end
      win:moveToScreen(next, false, true)
    else
      win:setFrame(frameIn(win:screen():frame(), A.rect))
    end
    win:focus()
  end)
end

-- ---------------------------------------------------------------- page data

-- What the panel found when it opened: apps and the two front windows. A ratio step only changes numbers, so it
-- must not ask every window again (that is slow with many windows, and slower with one that hangs).
local seen
local function look(p)
  local apps = {}
  for key, a in pairs(APPS) do
    if installed(a.bid) then
      apps[key] = { name = a.name, color = a.color, icon = iconURI(a.bid), running = hs.application.get(a.bid) ~= nil }
    end
  end
  local w1, w2 = recentPair(p.prevWin)
  for key, w in pairs({ win1 = w1, win2 = w2 }) do
    local app = w:application()
    if app then
      apps[key] = { name = shortName(app), color = key == "win1" and "#0a84ff" or "#8e5cf7",
        icon = app:bundleID() and iconURI(app:bundleID()), running = true }
    end
  end
  return apps
end

local function buildData(p, fresh)
  if fresh or not seen then seen = look(p) end
  local apps = seen
  local layouts = {}
  for _, L in ipairs(LAYOUTS) do
    local cells, ok = {}, true
    for _, c in ipairs(L.build(ratioOf(L))) do
      if not apps[c[1]] then ok = false end
      table.insert(cells, { app = c[1], rect = c[2] })
    end
    if ok then
      table.insert(layouts, { id = L.id, group = L.group, name = L.name, cells = cells,
        adjustable = L.ratio ~= nil, ratio = ratioOf(L), custom = ratios[L.id] ~= nil, hideOthers = L.hideOthers or false })
    end
  end
  local actions = {}
  local multi = #hs.screen.allScreens() > 1
  for _, A in ipairs(ACTIONS) do
    if not A.nextScreen or multi then table.insert(actions, { id = A.id, name = A.name, rect = A.rect, nextScreen = A.nextScreen or false }) end
  end
  local win, winInfo = p.prevWin, nil
  if win and win:application() then
    local app = win:application()
    -- key: which APPS entry is in front, so the panel can ring that window in each thumbnail.
    local key
    for k, a in pairs(APPS) do
      if a.bid == app:bundleID() then key = k; break end
    end
    winInfo = { app = app:name(), key = key, title = win:title(), icon = app:bundleID() and iconURI(app:bundleID()) }
  end
  local screen = (win and win:screen()) or hs.screen.mainScreen()
  local f = screen:frame()
  return { apps = apps, layouts = layouts, actions = actions, win = winInfo, aspect = f.w / f.h,
    last = lastId, canUndo = #undoStack > 0 }
end

local function push(p, andOpen)
  p:js((andOpen and "Layouts.open(" or "Layouts.setData(") .. hs.json.encode(buildData(p, andOpen)) .. ")")
end

local function findById(list, id)
  for _, x in ipairs(list) do if x.id == id then return x end end
end

local panel = Panel.new({
  name = "layouts", lazy = true,
  html = os.getenv("HOME") .. "/.hammerspoon/layouts.html",
  w = 980, h = 680,
  onShow = function(p) push(p, true) end,
  onMessage = function(p, msg)
    if msg.action == "apply" then
      local L = findById(LAYOUTS, msg.id)
      local A = findById(ACTIONS, msg.id)
      local win = p.prevWin
      local screen = (win and win:screen()) or hs.screen.mainScreen()
      p:hide(false)
      if L or A then lastId = msg.id; hs.settings.set(LAST_KEY, lastId) end
      if L then applyLayout(L, screen, win)
      elseif A then applyAction(A, win) end
    elseif msg.action == "undo" then
      p:hide(false)
      M.undo()
    elseif msg.action == "ratio" then
      local L = findById(LAYOUTS, msg.id)
      if not L or not L.ratio then return end
      if msg.reset then
        ratios[L.id] = nil
      else
        local r = tonumber(msg.value) or ratioOf(L) + (msg.delta or 0) -- value: the line was dragged there
        r = math.max(RATIO_MIN, math.min(RATIO_MAX, math.floor(r * 100 + 0.5) / 100))
        if math.abs(r - L.ratio) < 0.001 then ratios[L.id] = nil else ratios[L.id] = r end
      end
      hs.settings.set(RATIO_KEY, ratios)
      push(p, false)
    end
  end,
})

M.panel = panel
M.RATIO_STEP = RATIO_STEP
function M.toggle() panel:toggle() end

return M
