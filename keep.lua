-- Hammerspoon can garbage-collect timers and tasks that nothing references, so a fire-and-forget
-- hs.timer.doAfter / hs.task may silently never run. These helpers keep each one alive until it finishes.
local K = { live = {} }

function K.after(sec, fn)
  local t
  t = hs.timer.doAfter(sec, function()
    K.live[t] = nil
    fn()
  end)
  K.live[t] = true
  return t
end

function K.cancel(timer)
  if timer then timer:stop(); K.live[timer] = nil end
end

-- Starts the task and returns it (or nil if it could not start).
-- stream = true reads stdout/stderr while the task runs and hands the whole output to cb at the end. Use it
-- for helpers that print more than a pipe buffer (64 KB): without it the child blocks on write, never exits,
-- and cb never runs.
function K.task(path, cb, args, stream)
  local t
  local out, err = {}, {}
  local function done(code, o, e)
    K.live[t] = nil
    if stream then
      table.insert(out, o or ""); table.insert(err, e or "")
      o, e = table.concat(out), table.concat(err)
    end
    if cb then return cb(code, o, e) end
  end
  if stream then
    t = hs.task.new(path, done, function(_, o, e)
      if o and o ~= "" then table.insert(out, o) end
      if e and e ~= "" then table.insert(err, e) end
      return true
    end, args)
  else
    t = hs.task.new(path, done, args)
  end
  if not t then return nil end -- e.g. the executable does not exist
  K.live[t] = true
  if not t:start() then K.live[t] = nil; return nil end
  return t
end

-- Ends a task and what it started. The children go first: once their parent is gone they belong to launchd and
-- cannot be found by it any more.
function K.stop(task)
  if not task or not task:isRunning() then return end
  local function stop() if task:isRunning() then task:terminate() end end
  local pid = task:pid()
  if not pid or not K.task("/usr/bin/pkill", stop, { "-TERM", "-P", tostring(pid) }) then stop() end
end

-- The whole output of a command, through files instead of pipes: nothing is cut off, however long it is, a last
-- piece cannot arrive after the end, and a letter cannot be split between two reads. For answers that a decision
-- hangs on ("nothing to lose here"). cb(code, out, err); code is -1 when the output could not be read.
function K.capture(path, cb, args)
  local outFile, errFile = os.tmpname(), os.tmpname()
  local function take(file)
    local f = io.open(file, "rb")
    local s = f and f:read("a")
    if f then f:close() end
    os.remove(file)
    return s
  end
  local full = { "-c", 'o=$1 e=$2; shift 2; exec "$@" >"$o" 2>"$e"', "sh", outFile, errFile, path }
  for _, a in ipairs(args or {}) do full[#full + 1] = a end
  local t = K.task("/bin/sh", function(code)
    local out, err = take(outFile), take(errFile)
    cb(out and code or -1, out or "", err or "")
  end, full)
  if not t then os.remove(outFile); os.remove(errFile) end
  return t
end

-- Bounded operations (VPN, process inspection): complete exactly once, including startup failure.
-- Through K.capture: with a stream callback Hammerspoon may hand over the output after the end, and a short answer
-- such as `scutil --nc status` then reads as empty.
-- piped = true keeps the answer off the disk (secrets); such an answer must be short.
function K.timedTask(seconds, path, cb, args, piped)
  local done, timer = false, nil
  local function finish(code, out, err)
    if done then return end
    done = true
    K.cancel(timer)
    cb(code, out or "", err or "")
  end
  local t = (piped and K.task or K.capture)(path, finish, args)
  if not t then finish(-1, "", "start failed"); return end
  if not done then
    timer = K.after(seconds, function()
      if t:isRunning() then t:terminate() end
      finish(-1, "", "timeout")
    end)
  end
  return t
end

return K
