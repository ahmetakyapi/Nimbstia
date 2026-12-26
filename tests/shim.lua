-- Test helper: Keep.capture runs a command as /bin/sh -c 'exec "$@" >file 2>file' and reads the files at the end.
-- shim(new) lets a test's hs.task.new see the command itself, and puts what it answers into those files.
return function(new)
  return function(path, cb, a3, a4)
    local args = type(a3) == "table" and a3 or a4
    if not (path == "/bin/sh" and args and args[3] == "sh" and args[2]:find('exec "$@" >"$o"', 1, true)) then
      return new(path, cb, a3, a4)
    end
    local function put(file, text) local f = assert(io.open(file, "wb")); f:write(text or ""); f:close() end
    return new(args[6], function(code, out, err)
      put(args[4], out); put(args[5], err)
      cb(code, "", "")
    end, function() return true end, table.move(args, 7, #args, 1, {}))
  end
end
