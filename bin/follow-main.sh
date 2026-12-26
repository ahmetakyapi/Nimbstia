#!/bin/bash
# Moves the checkout to origin/main when a fast-forward is not possible because the published history was
# rewritten. Only a checkout without work of its own is moved, and files with local edits are never
# overwritten (git reset --keep refuses). git's reflog still has the previous version.
# Usage: follow-main.sh <checkout>   Exit: 0 moved, 3 there are commits made here, else git's error.
set -euo pipefail
dir=$1
g() { GIT_TERMINAL_PROMPT=0 git -C "$dir" "$@"; }
[[ "$(g rev-parse --abbrev-ref HEAD)" == main ]] || exit 3
g fetch --quiet origin +main:refs/remotes/origin/main
# What was published before: every earlier origin/main, and where a clone or a fast-forward left this branch.
# The logs expire; what they no longer prove counts as made here.
known=$( { g reflog show --format=%H origin/main 2>/dev/null || true
  g reflog show --format='%H %gs' main | sed -nE 's/^([0-9a-f]+) (clone:|pull.*: Fast-forward|reset: moving to origin\/main).*/\1/p'; } | sort -u)
own=$(g rev-list main --not origin/main $known)
if [[ -n "$own" ]]; then
  # A merge made here is never compared, only kept.
  [[ -z "$(g rev-list --merges main --not origin/main $known)" ]] || exit 3
  # Every other commit has to be in the new history with the very same change ("-"), not just the newest one.
  while read -r mark sha; do
    if [[ "$mark" == + ]] && grep -Fxq -- "$sha" <<<"$own"; then exit 3; fi
  done <<<"$(g cherry origin/main main)"
fi
g reset --quiet --keep origin/main
