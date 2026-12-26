-- Media destinations and ownership of Clipstia exports. Never infer ownership from
-- a file's name, extension, age or location in a shared directory.
local Keep = require("keep")
local M = {}
local INDEX = "clip.exports.v1"

-- hs.fs waits for the disk, and a network drive that is gone can keep every shortcut waiting for minutes. A drive
-- under /Volumes is asked in a separate process first: false until it answered, then again() runs.
local drives, DRIVE_FRESH = {}, 20
function M.answers(path, again)
  local root = path:match("^/Volumes/[^/]+")
  if not root then return true end
  local d = drives[root] or { again = {} }
  drives[root] = d
  if d.at and os.time() - d.at < DRIVE_FRESH then return true end
  if again then d.again[again] = true end
  if not d.task then
    d.task = Keep.task("/usr/bin/stat", function() -- "no such drive" is an answer too
      d.task, d.at = nil, os.time()
      local waiting = d.again
      d.again = {}
      for fn in pairs(waiting) do fn() end
    end, { "-f", "%m", root .. "/." })
  end
  return false
end

function M.ensureDir(path)
  if hs.fs.attributes(path, "mode") == "directory" then return true end
  local parent = path:match("^(.+)/[^/]+/?$")
  if parent and not M.ensureDir(parent) then return false end
  return hs.fs.mkdir(path) == true
end

local function identity(path)
  local a = hs.fs.symlinkAttributes(path)
  if not a or a.mode ~= "file" or not a.ino or not a.modification or not a.size then return end
  return table.concat({ tostring(a.dev), a.ino, a.modification, a.size }, ":"), a.modification
end

local function records()
  local index = hs.settings.get(INDEX)
  return type(index) == "table" and index or {}
end

function M.remember(path)
  local stamp = identity(path)
  if not stamp then return end
  local index = records()
  index[path] = stamp
  hs.settings.set(INDEX, index)
end

-- Only inspect files in the configured directory, and retire stale identities.
-- If a volume is unavailable, the caller skips the whole pass.
function M.prune(dir, pins, cutoff, trash)
  local index, changed, moved = records(), false, 0
  for path, stamp in pairs(index) do
    if type(path) == "string" and path:match("^(.*)/[^/]+$") == dir then
      local current, modified = identity(path)
      if not current or current ~= stamp then
        index[path], changed = nil, true
      elseif modified < cutoff and not pins[path:match("[^/]+$")] and trash(path) then
        index[path], changed, moved = nil, true, moved + 1
      end
    end
  end
  if changed then hs.settings.set(INDEX, index) end
  return moved
end

return M
