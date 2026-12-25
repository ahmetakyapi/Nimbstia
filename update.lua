-- One-click update: notices new commits on origin/main and applies them from the hub.
--
-- Check: `git fetch` (quiet, in the background) then count the commits HEAD is behind origin/main.
-- Runs 30 s after start, every 6 hours, and when the hub opens (at most once per 30 min).
-- Apply: `git pull --ff-only`, then a reload. Nothing is ever forced or overwritten:
--   - only on the main branch (a checkout on another branch is someone developing: left alone);
--   - not while tracked files have local edits (the pull would refuse anyway; we say why first);
--   - fast-forward only, never a merge. If the published history was rewritten, bin/follow-main.sh moves a
--     checkout that has no commits of its own; one that has them stops with a message.
-- config.local.lua, clipdata/ and the other git-ignored personal files are never touched by a pull.
-- Set `updateCheck = false` in config.local.lua to switch the whole thing off.
local Keep = require("keep")
local Config = require("config")

local M = {}
local DIR = os.getenv("HOME") .. "/.hammerspoon"
local GIT = "/usr/bin/git"
local CHECK_EVERY = 6 * 3600
local CHECK_ON_OPEN_AFTER = 30 * 60
local GIT_TIMEOUT = { fetch = 40, pull = 90, default = 15 } -- seconds; a hung git must never block updates for good
local MAX_SUBJECTS = 5

local state = { behind = 0, subjects = {}, checkedAt = 0, checking = false, updating = false, error = nil }
local onChange

local function changed() if onChange then onChange() end end

-- git with the checkout as its work tree; cb(ok, stdout, stderr)
-- Never waits on a credential prompt, and is cut off after a timeout; cb runs exactly once.
local function git(args, cb)
  -- the reflog name keeps bin/follow-main.sh from taking our own way back for work of the user
  local full = { "GIT_TERMINAL_PROMPT=0", "GIT_REFLOG_ACTION=pull", GIT, "-C", DIR }
  for _, a in ipairs(args) do table.insert(full, a) end
  local done, watchdog = false, nil
  local function finish(ok, out, err)
    if done then return end
    done = true
    Keep.cancel(watchdog)
    cb(ok, out or "", err or "")
  end
  local t = Keep.task("/usr/bin/env", function(code, out, err) finish(code == 0, out, err) end, full)
  if not t then return finish(false, "", "git could not start") end
  watchdog = Keep.after(GIT_TIMEOUT[args[1]] or GIT_TIMEOUT.default, function()
    if done then return end
    local pid = t:isRunning() and t:pid() or nil
    if pid then
      t:terminate()
      Keep.task("/usr/bin/pkill", nil, { "-TERM", "-P", tostring(pid) })
    end
    Keep.after(3, function() finish(false, "", "timeout") end)
  end)
end

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

function M.updating() return state.updating end

function M.enabled()
  return Config.updateCheck ~= false and hs.fs.attributes(DIR .. "/.git", "mode") ~= nil
end

-- What the hub shows. nil when there is nothing to say.
function M.data()
  if not M.enabled() then return nil end
  if state.behind > 0 or state.updating or state.error then
    return { behind = state.behind, subjects = state.subjects, updating = state.updating or nil, error = state.error }
  end
  return nil
end

function M.check(force)
  if not M.enabled() or state.checking or state.updating then return end
  if not force and os.time() - state.checkedAt < CHECK_ON_OPEN_AFTER then return end
  state.checking = true
  git({ "rev-parse", "--abbrev-ref", "HEAD" }, function(ok, branch)
    if not ok or trim(branch) ~= "main" then
      state.checking = false
      state.checkedAt = os.time()
      print("update: not checking, the checkout is not on main (" .. trim(branch) .. ")")
      return
    end
    git({ "fetch", "--quiet", "origin", "main" }, function(fetched)
      state.checkedAt = os.time()
      if not fetched then state.checking = false; state.checkedAt = os.time() - CHECK_ON_OPEN_AFTER + 60; return end -- offline: stay quiet, retry in a minute
      git({ "rev-list", "--count", "HEAD..origin/main" }, function(counted, n)
        local behind = counted and tonumber(trim(n)) or 0
        if behind == 0 then
          state.checking = false
          if state.behind ~= 0 then state.behind, state.subjects = 0, {}; changed() end
          return
        end
        git({ "log", "--format=%s", "-n", tostring(MAX_SUBJECTS), "HEAD..origin/main" }, function(_, log)
          local subjects = {}
          for line in log:gmatch("[^\n]+") do table.insert(subjects, line) end
          state.checking = false
          state.behind, state.subjects, state.error = behind, subjects, nil
          changed()
        end)
      end)
    end)
  end)
end

local function fail(msg)
  state.updating = false
  state.error = msg
  changed()
  -- the message clears itself; the update stays on offer
  Keep.after(8, function() if state.error == msg then state.error = nil; changed() end end)
end

-- Never reload away a capture, an export or an editor with unsaved work.
local function capturing()
  return ((Rec and (Rec.active or (Rec.isEditorOpen and Rec.isEditorOpen())))
    or (Shot and (Shot.visible or (Shot.isCapturing and Shot.isCapturing()) or (Shot.isExporting and Shot.isExporting()))))
end
-- Download jobs live in memory only: a reload would lose the queue and the last file move.
local function downloading()
  local DL = package.loaded.download
  for _, j in ipairs(type(DL) == "table" and DL.jobs or {}) do
    if j.state == "queued" or j.state == "running" or j.state == "updating" then return true end
  end
  return false
end
function M.blockedBy()
  return capturing() and "Önce Clipstia işlemini tamamla" or downloading() and "Önce video indirmesi bitsin" or nil
end
function M.canReload() return M.blockedBy() == nil end

function M.apply()
  if not M.enabled() or state.updating then return end
  if state.checking then return hs.alert.show("Güncelleme kontrolü sürüyor", 1.5) end
  if not M.canReload() then return hs.alert.show(M.blockedBy(), 2) end
  state.updating, state.error = true, nil
  changed()
  git({ "rev-parse", "--abbrev-ref", "HEAD" }, function(ok, branch)
    if not ok or trim(branch) ~= "main" then return fail("Güncelleme Yalnız main Dalında Yapılır") end
    git({ "status", "--porcelain", "--untracked-files=no" }, function(clean, out)
      if not clean then return fail("Depo Durumu Okunamadı") end
      if trim(out) ~= "" then return fail("Yerel Değişiklik Var · Önce Commit'le ya da Geri Al") end
      git({ "rev-parse", "HEAD" }, function(_, before)
        before = trim(before)
        git({ "pull", "--ff-only", "--quiet", "origin", "main" }, function(pulled, _, err)
          local function failed(why)
            print("update: " .. why)
            fail(why:find("[Cc]ould not resolve host") and "Bağlantı Yok · Sonra Yeniden Dene" or "Güncelleme Uygulanamadı · Ayrıntı Konsolda")
          end
          local function apply() git({ "diff", "--name-only", before, "HEAD" }, function(_, files)
            -- A version that does not even load would take the hub, this button and every shortcut with it: go back.
            for f in files:gmatch("[^\n]+") do
              if f:match("%.lua$") and not f:match("^tests/") and hs.fs.attributes(DIR .. "/" .. f) then
                local chunk, why = loadfile(DIR .. "/" .. f)
                if not chunk then
                  return git({ "reset", "--quiet", "--keep", before }, function(back, _, err2)
                    print("update: " .. tostring(why) .. (back and "" or " · " .. err2))
                    fail(back and "Yeni Sürüm Açılmıyor · Eski Sürümde Kalındı" or "Güncelleme Uygulanamadı · Ayrıntı Konsolda")
                  end)
                end
              end
            end
            local n = state.behind
            -- shown once after the reload (see M.start)
            hs.settings.set("nimbstia.updated", n > 0 and n or 1)
            local function reload()
              if M.canReload() then return hs.reload() end
              state.updating, state.behind, state.subjects = false, 0, {}
              changed()
              hs.alert.show("Güncelleme hazır · işin bitince Yeniden Yükle’ye bas", 3)
            end
            -- the app icon is built from the logo: rebuild it only when its sources changed
            if files:find("assets/logo.png", 1, true) or files:find("scripts/build%-app%.sh") or files:find("scripts/svg2png%.js") then
              local t = Keep.timedTask(120, "/bin/bash", reload, { DIR .. "/scripts/build-app.sh" })
              if not t then reload() end
            else
              Keep.after(0.2, reload)
            end
          end) end
          if pulled then return apply() end
          if not (err:find("fast%-forward") or err:find("unrelated histories")) then return failed("git pull failed: " .. err) end
          local t = Keep.timedTask(90, "/bin/bash", function(code, _, why)
            if code == 0 then return apply() end
            failed(code == 3 and "main was rewritten and this checkout has its own commits" or "follow-main: " .. (why or ""))
          end, { DIR .. "/bin/follow-main.sh", DIR })
          if not t then failed("follow-main could not start") end
        end)
      end)
    end)
  end)
end

function M.start(notify)
  onChange = notify
  if not M.enabled() then return end
  local n = hs.settings.get("nimbstia.updated")
  if n then
    hs.settings.clear("nimbstia.updated")
    hs.alert.show("Nimbstia Güncellendi · " .. tostring(n) .. " Değişiklik", 2.2)
  end
  Keep.after(30, function() M.check(false) end)
  M.timer = hs.timer.doEvery(CHECK_EVERY, function() M.check(false) end)
end

return M
