-- Removing a worktree, with real git. Run from the checkout with Lua 5.4. Do not load in a live Hammerspoon console.
assert(not hs, "run in a standalone Lua process")
local root = os.tmpname(); os.remove(root)
local function q(s) return "'" .. s:gsub("'", "'\\''") .. "'" end
local function sh(cmd)
  local ok = os.execute("{ " .. cmd .. "; } >/dev/null 2>&1")
  assert(ok, cmd)
end
local function exists(path) return (os.execute("test -e " .. q(path))) == true end

hs = {
  timer = { doAfter = function() return { stop = function() end } end },
  settings = { get = function() end, set = function() end },
  fs = { attributes = function(path)
    if os.execute("test -d " .. q(path)) then return { mode = "directory", size = 0 } end
    local f = io.open(path, "rb")
    if not f then return nil end
    local size = f:seek("end"); f:close()
    return { mode = "file", size = size }
  end },
  -- like the real one at its worst: what a command prints is lost, only the exit code arrives
  task = { new = function(path, done, stream, args)
    args = type(stream) == "table" and stream or args
    local t = { isRunning = function() return false end }
    function t:start()
      local c = { q(path) }
      for _, a in ipairs(args) do c[#c + 1] = q(a) end
      local _, _, code = os.execute(table.concat(c, " ") .. " >/dev/null 2>&1")
      done(code, "", "")
      return self
    end
    return t
  end },
}

-- the module needs all of Hammerspoon: take the functions under test out of it
local f = assert(io.open("projects.lua")); local src = f:read("a"); f:close()
local task = assert(src:match("(local function gitTask.-\nend\n)"))
local remove = assert(src:match("(local REBUILT = .-)\nlocal function removeWorktrees"))
local current = {}
local removeWorktree = assert(load([[
local current = ...
local Keep, GIT, order, opens, pins, K_OPENS, K_PINS = require("keep"), "git", {}, {}, {}, "", ""
local function validPath() return true end
local function saveCache() end
local function gitError(e, code) return code .. ": " .. e end
]] .. task .. remove .. "\nreturn removeWorktree"))(current)

local git = "git -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false -c push.negotiate=false "
local function case(name, setup, gone)
  local dir = root .. "/" .. name
  sh(("mkdir -p %s && cd %s && git init -q --bare o.git && git clone -q o.git main && cd main && printf '.env*\\n*.db\\nnode_modules\\n' >.gitignore && git add . && %scommit -qm 1 && %spush -q origin HEAD && git worktree add -q ../wt -b feat && cd ../wt && %s")
    :format(q(dir), q(dir), git, git, setup:gsub("%%", "%%%%"):gsub("GIT ", git)))
  local path, ok, why = dir .. "/wt", nil, nil
  current[path] = { mainPath = dir .. "/main", branch = "feat", gone = gone }
  removeWorktree(path, function(a, b) ok, why = a, b end)
  return ok, why or "", exists(path)
end

local ok, why, there = case("clean", "mkdir node_modules && echo x >node_modules/x")
assert(ok and not there, why)
ok, why, there = case("edited", "echo x >new.txt")
assert(not ok and there and why:find("commit’lenmemiş"), why)
ok, why, there = case("unpushed", "echo x >a && git add a && GIT commit -qm 2")
assert(not ok and there and why:find("push edilmemiş"), why)
ok, why, there = case("secret", "echo KEY=1 >.env.local")
assert(not ok and there and why:find(".env.local", 1, true), why)
-- the folder went on to another branch after the last scan: the old one has a commit that is nowhere else
ok, why, there = case("switched", "echo x >a && git add a && GIT commit -qm 2 && git switch -q -c other HEAD~1", true)
assert(ok and not there, why)
sh("git -C " .. q(root .. "/switched/main") .. " rev-parse --verify refs/heads/feat")
-- its branch is deleted with it when GitHub no longer has it
ok, why, there = case("gone", "true", true)
assert(ok and not there and not os.execute("git -C " .. q(root .. "/gone/main") .. " rev-parse --verify -q refs/heads/feat >/dev/null"), "a finished branch goes")
-- more output than one read brings, with letters of two bytes in it
ok, why, there = case("many", "for i in $(seq 1 120); do cp .gitignore \"şöğü $i.db\"; cp .gitignore \"../main/şöğü $i.db\"; done; echo KEY=1 >.env.local")
assert(not ok and there and why:find(".env.local", 1, true), why)
sh("rm -rf " .. q(root))
print("Worktree removal: clean goes; edits, unpushed commits and local files stay OK")
