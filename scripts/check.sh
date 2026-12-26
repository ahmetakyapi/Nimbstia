#!/bin/bash
# Every check in one command: Lua syntax and tests, the setup helper, and all panels in Chromium.
# Runs side by side, prints one line per check and the output of what failed. Needs lua 5.4, python3 and node + playwright.
#   scripts/check.sh            everything
#   scripts/check.sh --fast     without the panels
cd "$(dirname "$0")/.." || exit 2
lua=$(command -v lua5.4 || ls /opt/homebrew/opt/lua@5.4/bin/lua5.4 /usr/local/opt/lua@5.4/bin/lua5.4 2>/dev/null | head -1)
[ -n "$lua" ] || lua=$(command -v lua) || { echo "lua 5.4 is missing (brew install lua@5.4)"; exit 2; }
case $("$lua" -v 2>&1) in *" 5.4"*) ;; *) echo "note: tests are written for Lua 5.4, this is $("$lua" -v 2>&1 | cut -c1-8)" ;; esac
out=$(mktemp -d) || exit 2
trap 'rm -rf "$out"' EXIT
names=() pids=()
run() { local name=$1; shift; "$@" >"$out/$name" 2>&1 & names+=("$name"); pids+=($!); }

syntax() { local f bad=0; for f in *.lua tests/*.lua; do echo 'assert(loadfile(arg[1]))' | "$lua" - "$f" || bad=1; done
  for f in install.sh bin/*.sh scripts/*.sh; do bash -n "$f" || bad=1; done; return $bad; }
run syntax syntax
for t in tests/*.lua; do
  [ "$t" = tests/shim.lua ] || run "$(basename "$t" .lua)" "$lua" "$t"
done
for t in tests/test_*.py; do n=$(basename "$t" .py); run "${n#test_}" python3 -B "$t"; done
# The panel parts are independent; on a small machine (CI) they run one after the other so that nothing times out.
if [ "$1" != --fast ]; then
  cores=$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 1)
  if [ "$cores" -ge 8 ]; then for p in $(node scripts/preview/check.js --list); do run "panels-$p" node scripts/preview/check.js "$p"; done
  else run panels node scripts/preview/check.js; fi
fi

failed=0
for i in "${!pids[@]}"; do
  if wait "${pids[$i]}"; then echo "ok    ${names[$i]}"
  else failed=$((failed + 1)); echo "FAIL  ${names[$i]}"; sed 's/^/      /' "$out/${names[$i]}"; fi
done
[ $failed = 0 ] && echo "all ${#pids[@]} checks passed" || echo "$failed of ${#pids[@]} checks failed"
[ $failed = 0 ]
