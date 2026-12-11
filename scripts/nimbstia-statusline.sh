#!/usr/bin/env bash
# Claude Code status line bridge for Nimbstia's Claude card.
# Claude Code pipes a JSON object to the status line command after every response; newer versions put
# the plan limits in it as `rate_limits`. This saves them to ~/.claude/cache/rate-limits.json as
# { fetchedAt, rate_limits } (claude.lua reads that file and status.lua watches its folder), then prints
# the status line: the previous command's output when setup.py chained one, else "model · folder".
# Installed by `python3 ~/.hammerspoon/bin/setup.py statusline`. Nothing leaves the Mac.
set -u
input=$(cat)
cache="$HOME/.claude/cache"
mkdir -p "$cache"

printf '%s' "$input" | /usr/bin/python3 -c '
import json, os, sys, tempfile, time
try:
    d = json.load(sys.stdin)
except ValueError:
    sys.exit(0)
rl = d.get("rate_limits") if isinstance(d, dict) else None
if not isinstance(rl, dict):
    sys.exit(0)
cache = os.path.expanduser("~/.claude/cache")
fd, tmp = tempfile.mkstemp(dir=cache, prefix=".rate-limits.")
with os.fdopen(fd, "w") as f:
    json.dump({"fetchedAt": int(time.time()), "rate_limits": rl}, f)
os.replace(tmp, os.path.join(cache, "rate-limits.json"))  # atomic: the watcher never sees half a file
' 2>/dev/null

chain="$HOME/.claude/nimbstia-statusline.chain"
if [[ -s "$chain" ]]; then
  printf '%s' "$input" | bash -c "$(cat "$chain")"
  exit 0
fi

printf '%s' "$input" | /usr/bin/python3 -c '
import json, os, sys
try:
    d = json.load(sys.stdin)
except ValueError:
    sys.exit(0)
model = (d.get("model") or {}).get("display_name") or ""
cwd = (d.get("workspace") or {}).get("current_dir") or d.get("cwd") or ""
parts = [p for p in (model, os.path.basename(cwd.rstrip("/"))) if p]
print(" · ".join(parts))
' 2>/dev/null
