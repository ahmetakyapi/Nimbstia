#!/bin/bash
# Moves the checkout to origin/main when a fast-forward is not possible because the published history was
# rewritten. Only a checkout that nobody committed to is moved, and files with local edits are never
# overwritten (git reset --keep refuses). git's reflog still has the previous version.
# Usage: follow-main.sh <checkout>   Exit: 0 moved, 3 there are commits made here, else git's error.
set -euo pipefail
dir=$1
g() { GIT_TERMINAL_PROMPT=0 git -C "$dir" "$@"; }
[[ "$(g rev-parse --abbrev-ref HEAD)" == main ]] || exit 3
log=$(g reflog show --format=%gs main) # no log: we cannot tell, so do not touch it
[[ -n "$log" ]] || exit 3
if grep -Eqv '^(clone:|pull|fetch|reset: moving to origin/main|branch: (Created|Reset))' <<<"$log"; then exit 3; fi
g fetch --quiet origin +main:refs/remotes/origin/main
g reset --quiet --keep origin/main
