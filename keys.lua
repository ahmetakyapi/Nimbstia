-- Hotkey registry: every Nimbstia shortcut is defined here once (id, label, group, default) and can be
-- rebound live from the hub's Kısayollar view. Global `Keys` (init.lua loads it first).
--   Keys.define{ id, label, group, default = "cmd+.", fn, release = fn?, tap = bool? }
--   Keys.list()            every definition for the hub (grouped order, current keys, default, note)
--   Keys.set(id, spec|false[, force]) -> true[, nil, note] | false, conflictId
--   Keys.reset(id) / Keys.resetAll()
--   Keys.capture(cb)       suspends every shortcut, hands the next key combo to cb, resumes
--   Keys.help()            { { keys = "⌘.", label = … }, … } for assigned shortcuts
-- Spec: lower-case modifiers joined with "+" (ctrl, alt, shift, cmd), then the key name as
-- hs.keycodes.map spells it: "ctrl+alt+k", "cmd+.", "ctrl+space". false = unassigned.
-- Overrides persist in hs.settings "nimbstia.keys"; config.local.lua `hotkeys = { id = spec|false }`
-- is honoured too, but the settings win so the hub always shows what the user set last.
local Keep = require("keep")
local M = { defs = {}, order = {} }

local SETTINGS_KEY = "nimbstia.keys"
local MODS = { "ctrl", "alt", "shift", "cmd" } -- macOS display order: ⌃⌥⇧⌘
local SYM = { ctrl = "⌃", alt = "⌥", shift = "⇧", cmd = "⌘" }
local ALIAS = { control = "ctrl", option = "alt", opt = "alt", command = "cmd", ["⌃"] = "ctrl", ["⌥"] = "alt", ["⇧"] = "shift", ["⌘"] = "cmd" }
local NAMES = { space = "Space", ["return"] = "↩", padenter = "⌤", tab = "⇥", delete = "⌫", forwarddelete = "⌦",
  escape = "Esc", left = "←", right = "→", up = "↑", down = "↓", home = "Home", ["end"] = "End",
  pageup = "PgUp", pagedown = "PgDn" }
M.GROUPS = { "Araçlar", "Pencereler", "Uygulamalar", "Sistem" }

-- Well-known combos macOS (or every app) already uses: allowed, but the hub says what is lost.
local NOTES = {
  ["cmd+space"] = "Spotlight bu kısayolu kullanır",
  ["cmd+tab"] = "Uygulama değiştirici bu kısayolu kullanır",
  ["cmd+c"] = "Kopyala kısayolu, uygulamalarda çalışmaz olur",
  ["cmd+v"] = "Yapıştır kısayolu, uygulamalarda çalışmaz olur",
  ["cmd+x"] = "Kes kısayolu, uygulamalarda çalışmaz olur",
  ["cmd+z"] = "Geri Al kısayolu, uygulamalarda çalışmaz olur",
  ["ctrl+space"] = "macOS giriş kaynağı kısayolu: Klavye Ayarları'nda kapatılmalı",
  ["shift+cmd+3"] = "macOS ekran görüntüsü kısayolu",
  ["shift+cmd+4"] = "macOS ekran görüntüsü kısayolu",
  ["shift+cmd+5"] = "macOS ekran görüntüsü kısayolu",
}

-- ---------------------------------------------------------------- specs

local function isFKey(key) return type(key) == "string" and key:match("^f%d%d?$") ~= nil end

-- "Ctrl+Alt+K" / "⌃⌥k" style input -> { mods = {…}, key = "k", spec = "ctrl+alt+k" } or nil
local function parse(spec)
  if type(spec) ~= "string" or spec == "" then return nil end
  local parts = {}
  for p in spec:gmatch("[^+]+") do table.insert(parts, p) end
  if #parts == 0 then return nil end
  local key = parts[#parts]:lower() -- hs.keycodes.map names are lower case ("f5", "return", "k")
  local have = {}
  for i = 1, #parts - 1 do
    local m = parts[i]:lower()
    m = ALIAS[m] or m
    if not SYM[m] then return nil end
    have[m] = true
  end
  if hs.keycodes.map[key] == nil then return nil end
  local mods, out = {}, {}
  for _, m in ipairs(MODS) do if have[m] then table.insert(mods, m); table.insert(out, m) end end
  -- a bare key would fire while typing; only F-keys may go without a modifier
  if #mods == 0 and not isFKey(key) then return nil end
  table.insert(out, key)
  return { mods = mods, key = key, spec = table.concat(out, "+"), want = have }
end
M.parse = parse

local function norm(spec) local p = parse(spec); return p and p.spec or nil end

-- "ctrl+alt+left" -> "⌃⌥←"
function M.display(spec)
  local p = parse(spec)
  if not p then return "" end
  local s = ""
  for _, m in ipairs(p.mods) do s = s .. SYM[m] end
  local k = NAMES[p.key] or (isFKey(p.key) and p.key:upper()) or (p.key:match("^%a$") and p.key:upper()) or p.key
  return s .. k
end

function M.note(spec) return spec and NOTES[norm(spec) or ""] or nil end

-- ---------------------------------------------------------------- state

local function loadOverrides()
  local s = hs.settings.get(SETTINGS_KEY)
  return type(s) == "table" and s or {}
end
M.over = loadOverrides()

local fromConfig -- read once: the config does not change before a reload, and every look at the hub asks for each shortcut
local function configHotkeys()
  if not fromConfig then
    local ok, C = pcall(require, "config")
    fromConfig = ok and type(C) == "table" and type(C.hotkeys) == "table" and C.hotkeys or {}
  end
  return fromConfig
end

-- An override is a spec string or false; anything else (typos in config) is ignored.
local function valid(v) return v == false or norm(v) ~= nil end
local function canon(v) if v == false then return false end return norm(v) end

-- The user's own default: config.local.lua wins over the built-in one; Keys.reset returns here.
local function base(d)
  local c = configHotkeys()[d.id]
  if c ~= nil and valid(c) then return canon(c) end
  return d.default and norm(d.default) or false
end

local function current(d)
  local o = M.over[d.id]
  if o ~= nil and valid(o) then return canon(o) end
  return base(d)
end
function M.spec(id) local d = M.defs[id]; return d and current(d) or false end
function M.keys(id) local s = M.spec(id); return s and M.display(s) or "" end

local function save()
  local ok, err = pcall(hs.settings.set, SETTINGS_KEY, M.over)
  if not ok then print("keys: settings: " .. tostring(err)) end
end

local function changed() if M.onChange then pcall(M.onChange) end end

-- ---------------------------------------------------------------- binding

M.suspended = false
local tapDefs = {} -- only assigned tap shortcuts, parsed once per binding
local function dispatch(d)
  if M.suspended or not d.parsed or d.pending then return end
  local now = hs.timer.secondsSinceEpoch()
  -- A key can reach both the event tap and the native hotkey on a busy Mac.
  if d.lastPress and now >= d.lastPress and now - d.lastPress < 0.24 then return end
  d.lastPress = now
  d.pending = Keep.after(0, function()
    d.pending = nil
    if M.suspended or not d.parsed then return end
    local ok, err = pcall(d.fn)
    if not ok then print("keys: " .. d.id .. ": " .. tostring(err)) end
  end)
end

-- One keyDown tap for every tap = true definition: it sees the key before any app or open menu, so
-- Clipstia works while a menu is open (and the menu ends up in the shot). Only cmd/alt/ctrl/shift are
-- compared: arrow and F-keys carry the fn flag, which must not stop a match.
local function flagsMatch(f, want)
  for _, m in ipairs(MODS) do
    if (f[m] and true or false) ~= (want[m] and true or false) then return false end
  end
  return true
end

local function ensureTap()
  if M.tap then return end
  M.tap = hs.eventtap.new({ hs.eventtap.event.types.keyDown }, function(e)
    if M.suspended then return false end
    local key = hs.keycodes.map[e:getKeyCode()]
    if not key then return false end
    for _, d in pairs(tapDefs) do
      local p = d.parsed
      if p.key == key and flagsMatch(e:getFlags(), p.want) then
        if e:getProperty(hs.eventtap.event.properties.keyboardEventAutorepeat) ~= 1 then dispatch(d) end
        return true
      end
    end
    return false
  end)
  M.tap:start()
  -- macOS switches a tap off when a callback is slow once; turn it back on instead of losing ⌘.
  M.tapGuard = hs.timer.doEvery(30, function()
    if M.tap and not M.suspended and not M.tap:isEnabled() then M.tap:start() end
  end)
end

local function unbind(d)
  if d.tap then
    Keep.cancel(d.pending)
    tapDefs[d.id], d.parsed, d.pending, d.lastPress = nil, nil, nil, nil
  end
  if d.hk then pcall(function() d.hk:delete() end); d.hk = nil end
end

local function bind(d)
  unbind(d)
  local p = parse(current(d))
  if not p then return end
  local press = d.fn
  if d.tap then
    d.parsed, tapDefs[d.id] = p, d
    -- A native binding still fires if macOS suspended the tap. Repair on that very press.
    press = function()
      if M.suspended or d.parsed ~= p then return end
      dispatch(d)
      if M.tap and not M.tap:isEnabled() then M.tap:start() end
    end
  end
  local ok, hk = pcall(hs.hotkey.new, p.mods, p.key, press, d.release)
  if not ok or not hk then print("keys: cannot bind " .. d.id .. " (" .. p.spec .. "): " .. tostring(hk)); return end
  d.hk = hk
  if not M.suspended then hk:enable() end
end

function M.define(d)
  if type(d) ~= "table" or type(d.id) ~= "string" or type(d.fn) ~= "function" then
    print("keys: define needs id and fn"); return
  end
  if M.defs[d.id] then unbind(M.defs[d.id]) else table.insert(M.order, d.id) end
  d.group = d.group or "Araçlar"
  M.defs[d.id] = d
  if d.tap then ensureTap() end
  local s = current(d)
  if s then
    for _, id in ipairs(M.order) do
      if id ~= d.id and current(M.defs[id]) == s then print("keys: " .. d.id .. " and " .. id .. " share " .. s) end
    end
  end
  bind(d)
end

-- ---------------------------------------------------------------- changes

-- The id that already uses spec (other than id), or nil.
function M.conflict(id, spec)
  local s = norm(spec)
  if not s then return nil end
  for _, other in ipairs(M.order) do
    if other ~= id and current(M.defs[other]) == s then return other end
  end
  return nil
end

local function store(d, v)
  if v == base(d) then M.over[d.id] = nil else M.over[d.id] = v end
end

-- Assigns spec (or false = unassigned). A spec another shortcut uses is refused unless force, which
-- unassigns the other one (a swap). Returns true, nil, note | false, conflictId | false, nil, "invalid".
function M.set(id, spec, force)
  local d = M.defs[id]
  if not d then return false, nil, "unknown" end
  local v = false
  if spec then
    v = norm(spec)
    if not v then return false, nil, "invalid" end
    local other = M.conflict(id, v)
    if other then
      if not force then return false, other end
      local od = M.defs[other]
      store(od, false)
      bind(od)
    end
  end
  store(d, v)
  bind(d)
  save()
  changed()
  return true, nil, v and M.note(v) or nil
end

function M.reset(id)
  local d = M.defs[id]
  if not d then return false end
  local b = base(d)
  local other = b and M.conflict(id, b)
  if other then -- the default is taken by a later choice: that one gives way, as with a forced set
    store(M.defs[other], false); bind(M.defs[other])
  end
  M.over[id] = nil
  bind(d)
  save()
  changed()
  return true
end

function M.resetAll()
  M.over = {}
  for _, id in ipairs(M.order) do bind(M.defs[id]) end
  save()
  changed()
end

-- ---------------------------------------------------------------- capture (hub: "Tuşlara Bas…")

local function suspend()
  M.suspended = true
  for _, d in pairs(tapDefs) do Keep.cancel(d.pending); d.pending = nil end
  for _, id in ipairs(M.order) do local d = M.defs[id]; if d.hk then d.hk:disable() end end
end
local function resume()
  M.suspended = false
  for _, id in ipairs(M.order) do local d = M.defs[id]; if d.hk then d.hk:enable() end end
  if M.tap and not M.tap:isEnabled() then M.tap:start() end
end

-- Captures the next key combo. cb receives one of:
--   { spec = "ctrl+alt+k", keys = "⌃⌥K", note = … }   a combo with at least one modifier (or an F-key)
--   { clear = true }                                   ⌫ alone: unassign
--   { cancel = true }                                  Esc alone, a timeout or Keys.cancelCapture()
-- Every Keys shortcut and the shared tap are off meanwhile, so the combo reaches only this tap; keys
-- are swallowed, so nothing types into the app behind. The tap never takes focus, so the hub stays open.
function M.capture(cb)
  M.cancelCapture()
  suspend()
  local done = false
  local function finish(res)
    if done then return end
    done = true
    if M.capTap then M.capTap:stop(); M.capTap = nil end
    if M.capTimer then M.capTimer:stop(); M.capTimer = nil end
    M.capCb = nil
    resume()
    if cb then
      -- the result is handed over after the tap returns: the callback may push to a webview
      Keep.after(0, function() local ok, err = pcall(cb, res); if not ok then print("keys: capture: " .. tostring(err)) end end)
    end
  end
  M.capCb = finish
  M.capTap = hs.eventtap.new({ hs.eventtap.event.types.keyDown }, function(e)
    local key = hs.keycodes.map[e:getKeyCode()]
    if not key then return true end
    local f, mods = e:getFlags(), {}
    for _, m in ipairs(MODS) do if f[m] then table.insert(mods, m) end end
    if #mods == 0 and key == "escape" then finish({ cancel = true }); return true end
    if #mods == 0 and (key == "delete" or key == "forwarddelete") then finish({ clear = true }); return true end
    table.insert(mods, key)
    local p = parse(table.concat(mods, "+"))
    if not p then return true end -- a bare letter: keep waiting, swallow it
    finish({ spec = p.spec, keys = M.display(p.spec), note = M.note(p.spec) })
    return true
  end)
  M.capTap:start()
  -- never leave every shortcut off: give up after 15 s
  M.capTimer = hs.timer.doAfter(15, function() finish({ cancel = true, timeout = true }) end)
end

function M.cancelCapture()
  if M.capCb then M.capCb({ cancel = true }) end
end
function M.capturing() return M.capCb ~= nil end

-- ---------------------------------------------------------------- lists

local function entry(d)
  local s, b = current(d), base(d)
  return { id = d.id, label = d.label or d.id, group = d.group, spec = s or false, keys = s and M.display(s) or "",
    default = b or false, defaultKeys = b and M.display(b) or "", isDefault = s == b, note = s and NOTES[s] or nil,
    tap = d.tap or nil }
end

function M.list()
  local out, known = {}, {}
  for _, g in ipairs(M.GROUPS) do
    known[g] = true
    for _, id in ipairs(M.order) do
      local d = M.defs[id]
      if d.group == g and not d.hidden then table.insert(out, entry(d)) end
    end
  end
  -- groups outside the four known ones go last, in definition order
  for _, id in ipairs(M.order) do
    local d = M.defs[id]
    if not known[d.group] and not d.hidden then table.insert(out, entry(d)) end
  end
  return out
end

function M.help()
  local out = {}
  for _, x in ipairs(M.list()) do
    if x.spec then table.insert(out, { keys = x.keys, label = x.label }) end
  end
  return out
end

return M
