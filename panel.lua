-- Shared floating webview panel (Spotlight-style): opens on the screen of the focused window,
-- takes keyboard focus, hides when it loses focus and can hand focus back to the previous window.
-- A panel told to stay (Panel:setStay) is closed only by Esc, its button or its shortcut.
local Keep = require("keep")
local Panel = {}
Panel.__index = Panel

-- Theme for every panel: "auto" follows macOS, "light"/"dark" force it (status menu → Tema).
local THEME_KEY = "nimbstia.theme"
local all = {} -- every panel, so a theme change reaches all of them at once
local origin = {} -- { win, app } the panels were called from: where focus goes back to and a paste lands
function Panel.theme() return hs.settings.get(THEME_KEY) or "auto" end
function Panel.setTheme(t)
  hs.settings.set(THEME_KEY, t)
  for _, p in ipairs(all) do p:js(Panel.themeJS()) end
  if Panel.onThemeChange then pcall(Panel.onThemeChange, t) end
end

-- The header button flips between light and dark; "auto" resolves to what macOS shows right now.
function Panel.toggleTheme()
  local t = Panel.theme()
  if t == "auto" then t = (hs.host.interfaceStyle() == "Dark") and "dark" or "light" end
  Panel.setTheme(t == "dark" and "light" or "dark")
end
function Panel.themeJS()
  local t = Panel.theme()
  if t == "light" or t == "dark" then return "document.documentElement.dataset.theme='" .. t .. "'" end
  return "delete document.documentElement.dataset.theme"
end

-- Real app icons for the panels: the installed app's own icon as a data URI (64 px), cached per
-- bundle id for the session. nil when the app is not installed. Nothing is bundled with Nimbstia.
local iconCache = {}
function Panel.appIcon(bid)
  if type(bid) ~= "string" or bid == "" then return nil end
  if iconCache[bid] ~= nil then return iconCache[bid] or nil end
  local ok, img = pcall(hs.image.imageFromAppBundle, bid)
  local uri = ok and img and img:setSize({ w = 64, h = 64 }):encodeAsURLString() or false
  iconCache[bid] = uri
  return uri or nil
end

local function readFile(p)
  local f = io.open(p, "rb")
  if not f then return nil end
  local d = f:read("a"); f:close()
  return d
end

-- The shared design system (theme.css + Geist fonts). Panels load their HTML as a string, which has
-- no base URL, so the <link> to theme.css is replaced with the stylesheet itself and the fonts it
-- references become data URIs. Built once per load and reused by every panel.
local BASE = os.getenv("HOME") .. "/.hammerspoon/"
local themeCSS
function Panel.themeCSS()
  if themeCSS then return themeCSS end
  local css = readFile(BASE .. "theme.css") or ""
  css = css:gsub('url%("(assets/fonts/[^"]+%.woff2)"%)', function(rel)
    local data = readFile(BASE .. rel)
    if not data then return 'url("' .. rel .. '")' end
    return 'url("data:font/woff2;base64,' .. hs.base64.encode(data) .. '")'
  end)
  themeCSS = css
  return css
end
-- Interface language (config.language): "tr" (default) or "en". i18n.js translates the panels in place.
function Panel.lang()
  local ok, C = pcall(require, "config")
  local l = ok and type(C) == "table" and C.language or "tr"
  if type(l) ~= "string" or not l:match("^%a%a$") then return "tr" end
  return l:lower()
end
local i18nJS
function Panel.i18nJS()
  if i18nJS == nil then
    -- an inline script ends at the first "</script", so that sequence must not appear in the source
    i18nJS = (readFile(BASE .. "i18n.js") or ""):gsub("</script", "<\\/script")
  end
  return i18nJS
end

local motionJS
function Panel.motionJS()
  if motionJS == nil then
    motionJS = (readFile(BASE .. "motion.js") or ""):gsub("</script", "<\\/script")
  end
  return motionJS
end

function Panel.inline(html)
  html = html:gsub('<link rel="stylesheet" href="theme%.css">', function()
    return "<style>" .. Panel.themeCSS() .. "</style>"
  end, 1)
  -- The <script src> has no base URL to resolve against either: inline it, with the language first.
  html = html:gsub('<script src="i18n%.js"></script>', function()
    local js = Panel.i18nJS()
    local out = '<script>window.NB_NATIVE=true;window.NB_LANG="' .. Panel.lang() .. '";</script>'
    if js ~= "" then out = out .. "<script>" .. js .. "</script>" end
    return out
  end, 1)
  -- motion.js (shared motion helpers) is inlined the same way; a missing file leaves the tag out.
  html = html:gsub('<script src="motion%.js"></script>', function()
    local js = Panel.motionJS()
    return js ~= "" and ("<script>" .. js .. "</script>") or ""
  end, 1)
  -- Only embed the small interface assets referenced by this particular panel.
  local types = { jpg = "image/jpeg", svg = "image/svg+xml", png = "image/png" }
  html = html:gsub("(assets/ui/%l+%.(%l+))", function(path, ext)
    if not types[ext] then return path end
    local image = readFile(BASE .. path)
    return image and ("data:" .. types[ext] .. ";base64," .. hs.base64.encode(image)) or ""
  end)
  return html
end

-- opts: name (JS message handler), html (file path), baseURL?, lazy?, w, h, onMessage(panel, body), onShow(panel),
--       position(panel, w, h) -> frame (optional; default: centred on the focused window's screen)
function Panel.new(opts)
  local self = setmetatable({ opts = opts, ready = false, visible = false, pendingOpen = false }, Panel)
  table.insert(all, self)
  if not opts.lazy then self:_load() end
  return self
end

-- A cold panel owns no WebKit window. Queue at most one open until its page is ready.
function Panel:_load()
  if self.wv then return end
  local opts = self.opts
  local page = assert(readFile(opts.html), "Missing panel: " .. opts.html)
  local uc = hs.webview.usercontent.new(opts.name)
  uc:setCallback(function(msg)
    local body = msg.body or {}
    if body.action == "ready" then
      self.ready = true
      if self.pendingOpen then self.pendingOpen = false; self:_present() end
      return
    elseif body.action == "close" then
      return self:hide(true)
    elseif body.action == "toggleTheme" then
      return Panel.toggleTheme()
    elseif body.action == "drag" then
      return self:_drag()
    end
    local ok, err = pcall(opts.onMessage, self, body)
    if not ok then print(opts.name .. ": " .. tostring(err)) end
  end)
  self.uc, self.page = uc, (self.page or 0) + 1
  self.wv = hs.webview.new({ x = 0, y = 0, w = opts.w, h = opts.h }, { developerExtrasEnabled = false }, uc)
    :windowStyle({ "borderless" })
    :allowTextEntry(true)
    :transparent(true)
    :shadow(false)
    :closeOnEscape(false)
    :deleteOnClose(false)
    :level(hs.drawing.windowLevels.modalPanel)
    :windowCallback(function(action, _, state)
      if action ~= "focusChange" then return end
      self.focused = state
      if state == false and self.visible and not self.stay then self:hide(false) end
    end)
  if opts.baseURL then self.wv:html(Panel.inline(page), opts.baseURL)
  else self.wv:html(Panel.inline(page)) end
end

function Panel:js(code)
  if self.ready then self.wv:evaluateJavaScript(code) end
end

function Panel:_frame(h)
  if self.opts.position then return self.opts.position(self, self.opts.w, h or self.opts.h) end
  local screen = (self.prevWin and self.prevWin:screen()) or hs.screen.mainScreen()
  local f = screen:frame()
  local w, hh = math.min(self.opts.w, f.w), math.min(h or self.opts.h, f.h)
  local at = self.stay and self.at -- where it was dragged to, unless that is on another screen
  if at and at.x + w / 2 >= f.x and at.x + w / 2 < f.x + f.w and at.y >= f.y and at.y < f.y + f.h - 60 then
    return { x = at.x, y = at.y, w = w, h = hh }
  end
  return { x = f.x + (f.w - w) / 2, y = f.y + math.max(0, (f.h - hh) * 0.36), w = w, h = hh }
end

-- Content-sized panels (the status popover) report their height; keep the top edge where it is.
function Panel:resize(h)
  self.opts.h = h
  if self.visible then self.wv:frame(self:_frame(h)) end
end

-- WebKit can end a page's process (memory pressure, a crash). Nothing tells Hammerspoon: `ready` stays true and the
-- window comes up empty, without even an Esc. So every opening asks the page for a sign of life; a dead one is
-- answered with an error, or not at all, and gets a new page.
local ANSWER_WITHIN = 3
function Panel:_checkAlive()
  -- counted, not compared: hs.webview raises an error when a deleted view is compared with ==
  local seq, page, wv, timer = self.hideSeq, self.page, self.wv, nil
  local function verdict(alive)
    if not timer then return end
    Keep.cancel(timer); timer = nil
    if alive or self.page ~= page or self.hideSeq ~= seq or not self.visible then return end
    print(self.opts.name .. ": the page did not answer, making a new one")
    self.visible = false -- so that the old window's loss of focus is not taken for the user leaving
    wv:delete()
    self.wv, self.uc, self.ready = nil, nil, false
    self.visible, self.pendingOpen = true, true
    self:_load()
  end
  timer = Keep.after(ANSWER_WITHIN, function() verdict(false) end)
  wv:evaluateJavaScript("1", function(result) verdict(tonumber(result) == 1) end)
end

function Panel:_present()
  self.wv:frame(self:_frame())
  self.wv:evaluateJavaScript(Panel.themeJS())
  if self.opts.onShow then self.opts.onShow(self) end
  self:_applyStay() -- before it shows: over a full-screen app it must already belong to every Space
  self.wv:show()
  self:_focus()
  self:_checkAlive()
end

-- Asked for again while it stays open behind the app in use.
function Panel:refocus()
  if self.visible and self.stay and self.ready and self.focused == false then self:_focus(); return true end
  return false
end

function Panel:_focus()
  self.wv:bringToFront(true)
  if self.stay then self.wv:level(hs.drawing.windowLevels.floating) end -- bringToFront puts it above menus and alerts
  local win = self.wv:hswindow()
  if win then win:focus() end
  self.focused = true
end

-- A panel that stays floats above the other windows on every Space, comes along to the display that is worked on,
-- and follows which app is in use: that one is the target of the next paste and gets the focus back.
function Panel:setStay(on)
  self.stay = on and true or false
  if self.visible and self.wv then self:_applyStay() end
end

local function holds(f, x, y) return x >= f.x and x < f.x + f.w and y >= f.y and y < f.y + f.h end
-- To the same place on another display. One that was dragged to a display of its own stays there until it closes.
function Panel:_toScreen(screen)
  if not (screen and self.visible and self.stay and self.wv) or self.dragTap or self.parked then return end
  local f, to = self.wv:frame(), screen:frame()
  local cx, cy, from = f.x + f.w / 2, f.y + f.h / 2, nil
  if holds(screen:fullFrame(), cx, cy) then return end
  for _, s in ipairs(hs.screen.allScreens()) do if holds(s:fullFrame(), cx, cy) then from = s:frame() end end
  from = from or to
  local w, h = math.min(self.opts.w, to.w), math.min(self.opts.h, to.h)
  local function place(at, start, room, size, start2, room2, size2)
    local part = room > size and math.max(0, math.min(1, (at - start) / (room - size))) or 0.5
    return start2 + part * (room2 - size2)
  end
  self.at = { x = place(f.x, from.x, from.w, f.w, to.x, to.w, w), y = place(f.y, from.y, from.h, f.h, to.y, to.h, h) }
  self.wv:frame({ x = self.at.x, y = self.at.y, w = w, h = h })
end

local function isOurs(app) return app:bundleID() == "org.hammerspoon.Hammerspoon" end
function Panel:_applyStay()
  if not self.stay then
    if self.stayed then -- back to an ordinary panel
      self.stayed = false
      self.wv:level(hs.drawing.windowLevels.modalPanel):behavior(hs.drawing.windowBehaviors.default)
    end
    return self:_unfollow()
  end
  self.stayed = true
  local B = hs.drawing.windowBehaviors
  self.wv:level(hs.drawing.windowLevels.floating):behavior(B.canJoinAllSpaces + B.fullScreenAuxiliary)
  if self.follow then return end
  self.follow = hs.application.watcher.new(function(_, event, app)
    if event ~= hs.application.watcher.activated or not app or isOurs(app) then return end
    self.prevWin, self.prevApp = nil, app -- the app's own front window
    origin = { app = app }
    -- by the keyboard (⌘Tab, a shortcut); after a click the pointer has already said which display it is
    if hs.timer.secondsSinceEpoch() - (self.clickedAt or 0) < 0.6 then return end
    Keep.after(0.1, function()
      local ok, win = pcall(app.focusedWindow, app)
      if ok and win then self:_toScreen(win:screen()) end
    end)
  end)
  self.follow:start()
  self.clicks = hs.eventtap.new({ hs.eventtap.event.types.leftMouseDown }, function(e)
    local p = e:location()
    if holds(self.wv:frame(), p.x, p.y) then return false end
    self.clickedAt = hs.timer.secondsSinceEpoch()
    Keep.after(0, function() self:_toScreen(hs.mouse.getCurrentScreen()) end)
    return false -- observe only
  end)
  self.clicks:start()
  -- a full-screen app's Space can bring its window in front of ours
  self.spaces = hs.spaces.watcher.new(function() if self.visible and self.wv then self.wv:orderAbove() end end)
  self.spaces:start()
end

function Panel:_unfollow()
  for _, k in ipairs({ "follow", "clicks", "spaces" }) do
    if self[k] then self[k]:stop(); self[k] = nil end
  end
  self.parked = nil
end

function Panel:_restoreFocus()
  if self.prevWin and self.prevWin:application() then self.prevWin:focus()
  elseif self.prevApp then self.prevApp:activate() end
end

-- After a paste, or when something opens elsewhere: a panel that stays only hands the focus over.
function Panel:leave(restoreFocus)
  if not self.stay then return self:hide(restoreFocus) end
  if restoreFocus then self:_restoreFocus() end
end

-- The page's top bar was pressed: the window follows the pointer until the button is up.
function Panel:_drag()
  if not (self.stay and self.visible) then return end
  if self.dragTap then self.dragTap:stop(); self.dragTap = nil end
  if not hs.eventtap.checkMouseButtons().left then return end -- a quick click: already up again
  local T, from, f = hs.eventtap.event.types, hs.mouse.absolutePosition(), self.wv:frame()
  self.dragTap = hs.eventtap.new({ T.leftMouseDragged, T.leftMouseUp }, function(e)
    if e:getType() == T.leftMouseUp or not self.visible then
      self.dragTap:stop(); self.dragTap = nil
      local now, before = self.wv:frame(), nil
      for _, s in ipairs(hs.screen.allScreens()) do if holds(s:fullFrame(), f.x + f.w / 2, f.y + f.h / 2) then before = s:fullFrame() end end
      if before and not holds(before, now.x + now.w / 2, now.y + now.h / 2) then self.parked = true end
      return false
    end
    local p = e:location()
    self.at = { x = f.x + p.x - from.x, y = f.y + p.y - from.y }
    self.wv:topLeft(self.at)
    return false
  end)
  self.dragTap:start()
end

function Panel:show()
  if not self.wv then
    local ok, err = pcall(self._load, self)
    if not ok then
      self.wv, self.uc = nil, nil
      print(self.opts.name .. ": " .. tostring(err))
      hs.alert.show("Panel açılamadı · " .. self.opts.name, 2)
      return
    end
  end
  -- Opened from another panel (the hub), the window in front is ours or none: the target is still the one that
  -- panel was opened over. The Hammerspoon console is a standard window and counts as a target.
  local win, app = hs.window.focusedWindow(), hs.application.frontmostApplication()
  local ours = app and app:bundleID() == "org.hammerspoon.Hammerspoon" and not (win and win:isStandard())
  if not ours or not origin.app then origin = { win = win, app = app } end
  self.prevWin, self.prevApp = origin.win, origin.app
  self.visible = true
  self.hideSeq = (self.hideSeq or 0) + 1 -- cancels a pending delayed hide
  if self.ready then self:_present() else self.pendingOpen = true end
end

function Panel:hide(restoreFocus)
  if not self.visible then return end
  self.visible = false
  self.pendingOpen = false
  self:_unfollow()
  self:js("window.Panel && Panel.close && Panel.close()")
  -- Let the exit animation play (theme.css --dur-exit, 120 ms) before the window goes away. The
  -- sequence number cancels this hide when the panel is shown again in the meantime.
  self.hideSeq = (self.hideSeq or 0) + 1
  local seq = self.hideSeq
  self.hideTimer = hs.timer.doAfter(0.12, function()
    if self.hideSeq == seq and not self.visible then self.wv:hide() end
  end)
  if restoreFocus then self:_restoreFocus() end
end

function Panel:toggle()
  -- open beside the app in use: the shortcut goes back to it, and closes it from there
  if self:refocus() then return end
  if self.visible then self:hide(true) else self:show() end
end

return Panel
