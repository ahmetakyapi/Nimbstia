#!/usr/bin/env bash
# Install Nimbstia into ~/.hammerspoon. Safe to re-run: an existing, different config is backed up first.
set -euo pipefail

REPO="https://github.com/ahmetakyapi/Nimbstia.git"
DEST="$HOME/.hammerspoon"

say() { printf '\033[1m▸ %s\033[0m\n' "$*"; }

if [[ "$(uname -s)" != "Darwin" ]]; then echo "Nimbstia only runs on macOS." >&2; exit 1; fi
version=$(sw_vers -productVersion)
IFS=. read -r major minor _ <<< "$version"
if (( major < 13 || (major == 13 && minor < 3) )); then
  echo "Nimbstia requires macOS 13.3 or newer (found $version)." >&2
  exit 1
fi
if ! git --version >/dev/null 2>&1 || ! /usr/bin/python3 --version >/dev/null 2>&1; then
  echo "Install the Command Line Tools with xcode-select --install, then retry." >&2
  exit 1
fi

if [[ ! -d "/Applications/Hammerspoon.app" && ! -d "$HOME/Applications/Hammerspoon.app" ]]; then
  if command -v brew >/dev/null 2>&1; then
    say "Installing Hammerspoon (Homebrew cask)"
    brew install --cask hammerspoon
  else
    echo "Hammerspoon is required: https://www.hammerspoon.org (or install Homebrew and re-run)." >&2
    exit 1
  fi
fi

origin=$(git -C "$DEST" remote get-url origin 2>/dev/null || true)
if [[ -d "$DEST/.git" ]] && [[ "$origin" =~ ^(https://github\.com/|git@github\.com:)ahmetakyapi/Nimbstia(\.git)?/?$ ]]; then
  branch=$(git -C "$DEST" branch --show-current)
  edits=$(git -C "$DEST" status --porcelain --untracked-files=no)
  if [[ "$branch" != main || -n "$edits" ]]; then
    echo "Local edits or a non-main branch in $DEST. No changes made." >&2
    exit 1
  fi
  say "Updating existing Nimbstia checkout"
  if ! git -C "$DEST" pull --ff-only origin main; then
    # The published history was rewritten once (2026-12, old pictures taken out). Move a checkout that has no
    # commits of its own; the same rules as bin/follow-main.sh, which an old checkout does not have yet.
    git -C "$DEST" fetch origin +main:refs/remotes/origin/main
    log=$(git -C "$DEST" reflog show --format=%gs main)
    tip=$(git -C "$DEST" log -1 --format='%ae %at %s' main)
    amended='^(commit \(amend\)|rebase)' # keeps author, time and subject, so it would look published
    if grep -Eq "$amended" <<<"$log" || ! grep -Fxq -- "$tip" <<<"$(git -C "$DEST" log --format='%ae %at %s' origin/main)"; then
      if [[ -z "$log" ]] || grep -Eqv '^(clone:|pull|fetch|reset: moving to origin/main|branch: (Created|Reset))' <<<"$log"; then
        echo "Could not update: $DEST has commits of its own. No changes made." >&2
        exit 1
      fi
    fi
    git -C "$DEST" reset --keep origin/main
  fi
else
  # Stage on the same volume. A failed download must leave the running config in place.
  stage=$(mktemp -d "$HOME/.nimbstia-install.XXXXXXXX")
  say "Cloning Nimbstia"
  if ! git clone --depth 1 --branch main "$REPO" "$stage"; then
    rmdir "$stage" 2>/dev/null || true
    exit 1
  fi
  test -f "$stage/init.lua"
  cp "$stage/config.example.lua" "$stage/config.local.lua"
  BACKUP=""
  if [[ -e "$DEST" || -L "$DEST" ]]; then
    BACKUP="$DEST.backup-$(date +%Y%m%d-%H%M%S)"
    if [[ -e "$BACKUP" || -L "$BACKUP" ]]; then echo "Backup already exists: $BACKUP" >&2; exit 1; fi
    say "Backing up current ~/.hammerspoon to $BACKUP"
    mv "$DEST" "$BACKUP"
  fi
  if ! mv "$stage" "$DEST"; then
    if [[ -n "$BACKUP" ]]; then mv "$BACKUP" "$DEST"; fi
    exit 1
  fi
fi

if [[ ! -f "$DEST/config.local.lua" ]]; then
  cp "$DEST/config.example.lua" "$DEST/config.local.lua"
  say "Created config.local.lua — edit it to enable the Jira, VPN/DEV and launcher features"
fi

say "Building Nimbstia.app (Applications) — drag it to the Dock if you like"
"$DEST/scripts/build-app.sh" >/dev/null || echo "Could not build Nimbstia.app; the menu bar icon works without it."

say "Starting Hammerspoon"
# A running Hammerspoon keeps the old config: restart it so Nimbstia loads.
if pgrep -x Hammerspoon >/dev/null; then pkill -x Hammerspoon; sleep 1; fi
open -a Hammerspoon
cat <<'MSG'

Almost done. macOS will ask for two permissions for Hammerspoon:
  • Accessibility      (System Settings › Privacy & Security › Accessibility)  — hotkeys, window moves, snippets
  • Screen Recording   (System Settings › Privacy & Security › Screen Recording) — ⌘. screenshots and recordings, ⌃⇧O text recognition
  • Microphone         (asked the first time) — only for your voice in screen recordings
Turn on "Launch Hammerspoon at login" in its preferences (Nimbstia also asks for it).
Click the Nimbstia icon in the menu bar for status, Claude usage, tools and every shortcut.

Set up VPN, Claude usage and shortcuts with a coding agent ("install Nimbstia, follow AGENTS.md"),
or see what this Mac has yourself:  python3 ~/.hammerspoon/bin/setup.py detect
MSG
