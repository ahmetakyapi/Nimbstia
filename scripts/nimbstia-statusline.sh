#!/usr/bin/env bash
# Local Claude Code bridge. Cache only usage, then preserve the existing status line's stdin.
set -u
input=$(cat)
chain="$HOME/.claude/nimbstia-statusline.chain"
printf '%s' "$input" | /usr/bin/python3 -c '
import json, os, sys, tempfile, time
try:
    d = json.load(sys.stdin)
except ValueError:
    sys.exit(0)
if not isinstance(d, dict):
    sys.exit(0)
rl = d.get("rate_limits")
if isinstance(rl, dict) and rl:
    cache = os.path.expanduser("~/.claude/cache")
    tmp = None
    try:
        os.makedirs(cache, exist_ok=True)
        fd, tmp = tempfile.mkstemp(dir=cache, prefix=".rate-limits.")
        with os.fdopen(fd, "w") as f:
            json.dump({"fetchedAt": int(time.time()), "rate_limits": rl}, f)
        os.replace(tmp, os.path.join(cache, "rate-limits.json"))
    except OSError:
        if tmp and os.path.exists(tmp):
            os.unlink(tmp)
if not os.path.isfile(sys.argv[1]) or not os.path.getsize(sys.argv[1]):
    model = d.get("model") or {}
    workspace = d.get("workspace") or {}
    name = model.get("display_name") if isinstance(model, dict) else ""
    cwd = (workspace.get("current_dir") if isinstance(workspace, dict) else "") or d.get("cwd")
    folder = os.path.basename(cwd.rstrip("/")) if isinstance(cwd, str) else ""
    print(" · ".join(p for p in (name, folder) if isinstance(p, str) and p))
' "$chain" 2>/dev/null
if [[ -s "$chain" ]]; then
  printf '%s' "$input" | bash -c "$(cat "$chain")"
fi
