# Installing Nimbstia with an AI agent

This file is the runbook for coding agents (Claude Code, Codex, Cursor, Copilot agent mode, …) asked to
install or reconfigure Nimbstia on a user's Mac. Follow the steps in order, run every check, and ask the
user where a step says so. Humans can follow it too.

Changing Nimbstia's own code instead? Read [CLAUDE.md](CLAUDE.md).

The flow is: check → install → **detect** → **interview** → apply → permissions → verify. Detection and
the config writer are scripted (`bin/setup.py`), so you never hand-edit Lua and never guess what is
installed.

## Ground rules

- **macOS only.** Stop if `uname -s` is not `Darwin`.
- **Never delete the user's existing `~/.hammerspoon`.** The installer moves it to
  `~/.hammerspoon.backup-<date>`. Tell the user where the backup is.
- **Ask before you write personal values** (VPN host, Jira URL, GitHub organisation) and before you change
  Claude Code's settings. Every value is optional; an empty config is a valid install.
- **Never ask for or store passwords, tokens or VPN credentials.** Nimbstia drives the VPN app the user
  already signed in to; it never holds a secret.
- **You cannot grant macOS privacy permissions.** Guide the user through them (step 6) and wait.
- Speak the user's language. Ask at most four questions per message, each with a recommended answer
  taken from the detection result, so a short "yes" is enough.

## 1. Check prerequisites

```bash
uname -s                                   # must print Darwin
sw_vers -productVersion                    # macOS 13.3 or newer (the panels need Safari 16.4 WebKit)
ls -d /Applications/Hammerspoon.app ~/Applications/Hammerspoon.app 2>/dev/null
command -v brew git                        # brew is only needed when Hammerspoon is missing
ls -A ~/.hammerspoon 2>/dev/null | head    # anything here will be backed up
```

If `~/.hammerspoon` already holds a config that is **not** Nimbstia, tell the user it will be backed up
and get a yes before continuing.

## 2. Run the installer

```bash
curl -fsSL https://raw.githubusercontent.com/ahmetakyapi/Nimbstia/main/install.sh | bash
```

It installs Hammerspoon with Homebrew if needed, backs up and clones into `~/.hammerspoon`, creates
`config.local.lua` from `config.example.lua`, builds `/Applications/Nimbstia.app` and restarts
Hammerspoon. Re-running it is safe: an existing Nimbstia checkout is updated with `git pull --ff-only`.

Prefer to read the script first? `curl -fsSL <same url> -o /tmp/nimbstia-install.sh`, show it to the user,
then `bash /tmp/nimbstia-install.sh`.

## 3. Detect what this Mac has

```bash
python3 ~/.hammerspoon/bin/setup.py detect
```

Read-only JSON, no secrets. The parts you use in the interview:

| Field | Meaning |
|---|---|
| `vpn.clients[]` | Installed VPN apps Nimbstia can drive (`id`, `name`, `services` = their macOS VPN service names, `connect` = how the hub's button works) |
| `vpn.builtinServices[]` | VPN services from System Settings (IKEv2, L2TP) |
| `vpn.suggestion` | `{ client, service }` when exactly one candidate exists |
| `claude.cli`, `claude.statusLine`, `claude.statusLineIsNimbstia` | Claude Code installed, status line state (configured, nimbstia, unreadable or null), whether the usage bridge is already in place |
| `claude.desktopApp` | Claude desktop app path (⌃⌥⌘A opens it) |
| `github.authenticated` | `gh` logged in (PR numbers in the hub and Repostia) |
| `hotkeyNeighbours[]` | Apps whose shortcuts overlap Nimbstia's (Rectangle, Magnet, Raycast, Alfred, CleanShot…) |
| `inputSourceUsesCtrlSpace` | macOS still uses ⌃Space for "previous input source" (it would fight Panestia) |
| `ffmpeg` | Present: Clipstia can also export recordings as GIF |
| `projectsDir` | `~/Projects` exists and how many repositories it holds (Repostia) |
| `config.managedBlock`, `config.activeKeys` | What `config.local.lua` sets today |

## 4. Interview (ask the user)

Build one `answers.json` object as you go. Only include keys the user said yes to.

### 4a. Language
"Panels in Turkish or English?" → `"language": "tr"` (default) or `"en"`.

### 4b. VPN and the connection card
Ask: "Do you connect to a work network over VPN? Which app do you use?"
Recommend what `vpn.suggestion` / `vpn.clients` show ("I see FortiClient with the profile *Office*; shall
I connect the hub to it?").

Then ask for **one host inside that network** that should answer when the VPN is up (an SSH or web
server, e.g. `10.0.0.10`, port `22`) and a short name for the card. This is what turns the card green.

```json
"devCheck": { "name": "DEV", "title": "Ofis VPN", "host": "10.0.0.10", "port": 22,
              "vpn": { "client": "forticlient", "service": "Office" } }
```

`vpn.client` decides what the hub's **Bağlan / Bağlantıyı Kes** button does:

| client | Connect | Disconnect | Notes |
|---|---|---|---|
| `forticlient` | Presses "Connect to <profile>" in FortiTray (it holds the saved login) | `scutil --nc stop` | Needs Accessibility (already granted for Nimbstia). With several connections the hub uses the one named in `profile`, `service` or the card title; otherwise it asks once and remembers. If FortiClient opens its window instead, its Connect button is pressed there; a missing password is left to the user. If FortiTray is not running, the FortiClient window opens. |
| `wireguard`, `openvpn`, `system` | `scutil --nc start "<service>"` | `scutil --nc stop` | `service` = the name from `vpn.clients[].services` or `vpn.builtinServices` |
| `tailscale` | `tailscale up` (the CLI shipped inside Tailscale.app) | `tailscale down` | Uses the account already signed in to Tailscale |
| `tunnelblick` | Tunnelblick connects the configuration named in `profile` | Tunnelblick disconnects it | Add `"profile": "<configuration name>"` |
| `cisco`, `globalprotect`, `nordvpn` | Opens the app so the user signs in (these apps take credentials or SSO themselves) | Opens the app | The card still shows connected/disconnected and latency |
| `none` | No button; the card only checks the host | | For a network that is always reachable |

Connection state never depends on the button: Nimbstia checks the route to the host (VPN interface) and
a TCP connect every 30 seconds and right after wake or a network change, whatever app made the tunnel.

### 4c. Claude
If `claude.cli` is set, ask: "Shall the hub show your Claude plan usage live? It needs a small status
line bridge in Claude Code's settings; your current status line keeps working."
On yes, run (after the apply step is fine too):

```bash
python3 ~/.hammerspoon/bin/setup.py statusline
```

It backs up `~/.claude/settings.json` to `settings.json.nimbstia.bak`, points `statusLine` at
`~/.hammerspoon/scripts/nimbstia-statusline.sh` and, when a status line already existed, saves its
command to `~/.claude/nimbstia-statusline.chain` so its output still shows. Usage numbers stay on the Mac.

If `claude.desktopApp` is empty, tell the user ⌃⌥⌘A (open Claude) does nothing until the Claude app is
installed; offer to unassign it (`"hotkeys": { "app.claude": false }`).

### 4d. Shortcuts
Show the defaults (README → *Tüm Kısayollar*) and the overlaps from `hotkeyNeighbours`:

- Rectangle or Magnet installed → both want ⌃⌥ + arrows. Ask which app should keep window snapping;
  if the other app keeps it, unassign Nimbstia's snapping ids or move them.
- `inputSourceUsesCtrlSpace` is true → ⌃Space (Panestia) fights the input source switch. Offer to
  turn that macOS shortcut off (System Settings › Keyboard › Keyboard Shortcuts › Input Sources; the user
  does it) or move Panestia to another combination.
- CleanShot X or Lightshot installed → ⌘. is Clipstia (screenshots and screen recording). Ask which
  tool keeps the screenshot shortcut.
- Ask whether they want a separate shortcut for screen recording. By default the Clipstia shortcut does
  both: drag a region, press V for video; press the same shortcut again to stop the recording.

```json
"hotkeys": { "panestia": "ctrl+alt+space", "snapLeft": false, "snapRight": false, "rec": "ctrl+shift+5" }
```

| Group | id = default |
|---|---|
| Araçlar | `pastia` ⌃V · `panestia` ⌃Space · `clipstia` ⌘. · `clipstiaAlt` ⌃. · `rec` unassigned (start/stop recording) · `repostia` ⌃⇧P · `lexstia` ⌃⇧O · `twistia` ⌃⌥T · `snipstia` ⌃⌥S · `jira` ⌃⌥J · `download` ⌃⌥D (Pastia: download the video in the browser tab) |
| Pencereler | `snapLeft` ⌃⌥← · `snapRight` ⌃⌥→ · `snapTop` ⌃⌥↑ · `snapBottom` ⌃⌥↓ · `snapFull` ⌃⌥↩ · `snapCenter` ⌃⌥C · `snapUndo` ⌃⌥Z · `screenNext` ⌃⌥⌘→ · `screenPrev` ⌃⌥⌘← |
| Uygulamalar | `app.vscode` ⌃⌥⌘V · `app.chrome` ⌃⌥⌘C · `app.claude` ⌃⌥⌘A · `app.teams` ⌃⌥⌘T · `app.terminal` ⌃⌥⌘X · `app.outlook` ⌃⌥⌘O · `app.whatsapp` ⌃⌥⌘W · `app.github` ⌃⌥⌘G · `app.finder` ⌃⌥⌘F |
| Sistem | `quitHold` ⌘Q (tap types @, hold quits) · `lock` ⌘L · `lockAlt` ⌃⌘L · `awake` ⌃⌥K · `mic` ⌃⌥M |

Spec format: modifiers `ctrl`, `alt`, `cmd`, `shift` joined with `+`, then the key as Hammerspoon names it
(`a`–`z`, `0`–`9`, `.`, `space`, `return`, `left`, `f5`…). `false` unassigns. The user can change any of
them later in the hub: **N** icon › **Kısayollar** › click a row › press the new keys (conflicts are
shown before anything changes). Shortcuts set in the hub win over the config file.

### 4e. Everything else (one message)

| Key | Ask the user | Enables |
|---|---|---|
| `jiraBase`, `jiraProjects` | "Do you use Jira? Browse URL and project keys?" | ⌃⌥J opens an issue key |
| `githubOrg` | "Count only one GitHub organisation's commits and PRs (work)?" | Hub and Repostia numbers |
| `screenshotDir` | Only if not `~/Documents/Screenshots` | Clipstia screenshots |
| `recordingDir` | Only if not `~/Movies/Nimbstia` | Clipstia recordings |
| `downloadDir` | Only if not `~/Downloads` | Pastia video downloads (⌘D on a link, ⌃⌥D; needs `brew install yt-dlp ffmpeg deno`) |
| `saverIdleMinutes` | "Start the screen saver by itself after N idle minutes?" | Ekran Koruyucu |
| `updateCheck` | Only if they do not want one-click updates | `false` switches the check off |

If `github.authenticated` is false and they want PR numbers: `brew install gh && gh auth login` (the
user runs the login).

## 5. Apply

```bash
python3 ~/.hammerspoon/bin/setup.py apply answers.json --dry-run   # show the user the new config
python3 ~/.hammerspoon/bin/setup.py apply answers.json             # write it (backup: config.local.lua.bak)
hs -c 'hs.reload()'                                                # or menu bar icon › Yeniden Yükle
```

`apply` validates the answers, writes only the block between the `nimbstia:setup` markers and comments out
a hand-written line that sets the same key (it says so in `notes`). Re-running it replaces the block.

## 6. Permissions (the user does this)

Tell the user, in their language, to open **System Settings › Privacy & Security** and switch on
**Hammerspoon** under:

1. **Accessibility**: hotkeys, window moves, snippets, FortiTray connect.
2. **Screen Recording**: screenshots and screen recordings (⌘.) and text recognition (⌃⇧O).
   macOS may ask to quit and reopen Hammerspoon; that is expected.
3. **Microphone**: only if they want their voice in screen recordings (macOS asks the first time).

Shortcuts to the right pane:
`open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"`,
`open "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"`.

Then ask them to enable **Launch Hammerspoon at login** in Hammerspoon's preferences.

## 7. Verify

```bash
hs -c 'return #LOAD_ERRORS == 0 and "ok" or hs.inspect(LOAD_ERRORS)'   # expect: ok
ls /Applications/Nimbstia.app >/dev/null && echo app-ok
```

If `hs` is not found, the IPC CLI is not linked yet. Run
`/Applications/Hammerspoon.app/Contents/Frameworks/hs/hs -c 'hs.ipc.cliInstall()'` once, or skip this
check and ask the user to look at the Hammerspoon console for red lines.

Ask the user to try:
- the **N** icon in the menu bar (the hub), and its VPN card if they set one up
- <kbd>Ctrl V</kbd> (clipboard history)
- <kbd>Cmd .</kbd> (screenshot; drag a region, press <kbd>V</kbd> and Enter to record, <kbd>Cmd .</kbd> again to stop)
- <kbd>Ctrl Space</kbd> (window layouts, or the shortcut they chose)
- <kbd>Ctrl Shift P</kbd> (projects)

## 8. Troubleshooting

| Symptom | Fix |
|---|---|
| Hotkeys do nothing | Accessibility is off, or Hammerspoon was not restarted after enabling it. |
| A shortcut does nothing but others work | Another app holds it. Hub › Kısayollar: pick another combination there. |
| Screenshot or recording shows only the wallpaper | Screen Recording is off; enable it, then quit and reopen Hammerspoon. |
| Recording has no sound | Microphone was off in Clipstia's video bar, or Hammerspoon has no Microphone permission. |
| <kbd>Ctrl Space</kbd> switches the keyboard language | Turn off "Select the previous input source" in System Settings › Keyboard › Keyboard Shortcuts › Input Sources, or move Panestia in the hub. |
| VPN button does nothing | Check `devCheck.vpn.client` and `service` against `setup.py detect`; Cisco, GlobalProtect and NordVPN only open their app by design. |
| Repostia is empty | Projects are scanned under `~/Projects`; clone repositories there. |
| No PR numbers in the hub | Install and log in to the GitHub CLI: `brew install gh && gh auth login` (the user runs the login). |
| Claude card says "Kullanım verisi yok" | Run `setup.py statusline`, then send one message in Claude Code. `hs -c 'return require("claude").debug()'` prints only the field names (no values); share that output in an issue. |
| Lightshot keeps opening | Nimbstia quits Lightshot on start; remove it from Login Items if it is still there. |

## Uninstall

Quit Hammerspoon, then `rm -rf ~/.hammerspoon /Applications/Nimbstia.app`. Restore the backup with
`mv ~/.hammerspoon.backup-<date> ~/.hammerspoon` if one was made. If the Claude status line bridge was
installed, restore `~/.claude/settings.json.nimbstia.bak`. Confirm with the user before deleting.
