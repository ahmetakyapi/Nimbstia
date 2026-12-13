<p align="center">
  <img src="assets/logo.svg" width="112" height="112" alt="Nimbstia logo">
</p>

<h1 align="center">Nimbstia</h1>

<p align="center">
  <b>A calm, keyboard-first workbench for macOS.</b><br>
  Clipboard history, Lightshot-style screenshots and screen recording, window layouts, a project opener and a status hub —<br>
  one Hammerspoon config, native on Apple Silicon, private by default.
</p>

<p align="center">
  <img alt="macOS 13.3+" src="https://img.shields.io/badge/macOS-13.3%2B-0f1222?logo=apple&logoColor=white">
  <img alt="Apple Silicon native" src="https://img.shields.io/badge/Apple%20Silicon-native-2563ff">
  <img alt="Hammerspoon 1.0+" src="https://img.shields.io/badge/Hammerspoon-1.0%2B-d97706">
  <img alt="MIT license" src="https://img.shields.io/badge/license-MIT-16a34a">
  <a href="README.tr.md"><img alt="Türkçe" src="https://img.shields.io/badge/README-T%C3%BCrk%C3%A7e-e11d48"></a>
</p>

<p align="center">
  <img src="assets/hero-dark.png" width="960" alt="Nimbstia: status hub and panels">
</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="#with-an-ai-agent-easiest">Install With AI</a> ·
  <a href="#the-tools">Tools</a> ·
  <a href="#all-shortcuts">Shortcuts</a> ·
  <a href="#configure">Configure</a> ·
  <a href="#privacy">Privacy</a>
</p>

---

**Why.** A few everyday moves cost too many clicks on macOS: finding what you copied an hour ago, putting two windows side by side, grabbing a marked-up screenshot, jumping into the right repository. Nimbstia turns each one into a single shortcut and a panel that gets out of your way.

- **Native and light** — plain Lua and small HTML panels inside [Hammerspoon](https://www.hammerspoon.org). Tool panels load on demand. Full-size screen saver art stays on local disk.
- **Private by default** — everything stays on your Mac. Password-manager copies are never recorded.
- **Light and dark themes** — Choose a theme or follow macOS. Each tool has a distinct icon. A shared teal highlight marks focus, selected rows and primary actions.

> The interface is Turkish by default (the author's daily language) and fully English with `language = "en"` in `config.local.lua`. One small layer, [`i18n.js`](i18n.js), translates every panel; adding a language is one table — PRs welcome.

## Nimbstia — the hub

Click the N in the menu bar to check your VPN, local servers, Claude usage and running sessions. [Watch the 17-second tour](assets/screens/pulstia-demo.mp4).

<p align="center">
  <img src="assets/screens/popover-dark.png" width="360" alt="Nimbstia status popover">
</p>

- **Connection** — VPN + TCP check to your host every 30 s and right after wake or a network change; a chart shows the last 24 consecutive successful checks. A disconnect alert requires two negative checks at least three seconds apart. The card separates server reachability from VPN status. Choose `none` as the VPN client for a TCP-only check.
- **Claude usage** — a dial for a single full-width limit or bars for comparing usage, reset time and open sessions (opens the session on claude.ai), read from the files Claude Code keeps locally.
- **Dev servers** — recognised local servers with ports and project folders. Open one in the browser or confirm a stop. The hub rechecks the process ID, command and listening socket before sending the stop signal.
- **Quick Actions** — Click anywhere on a card to toggle the microphone <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>M</kbd> or Always Awake <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>K</kbd>. The calendar icon controls meeting alerts.
- **Always Awake** — Use the clock icon for 30 minutes, 1 hour, 2 hours or no timer. The configured `awakeMaxHours` cap and battery floor still apply. Reloading preserves the deadline.
- **Screen Saver** — Click the card to start. Open the [gallery](assets/screens/pulstia-saver-light.png) for Istanbul, nine nature and art scenes, Midnight or Desktop. Use the arrow keys to browse and **Hide Clock** to remove the date and time. **Show in Hub** brings any of the nine new scenes to the [header](assets/screens/pulstia-art-dark.png). Otherwise the Bosphorus panorama follows local time. Choose an optional idle delay below the gallery. Automatic start is off by default. Your selection overrides `saverIdleMinutes` until you reset it. Press a key or click to exit. The screen stays unlocked. Use Lock Screen to secure the Mac.
- **System** — CPU and memory (tap either for the apps using it), battery and free disk at a glance.
- **Battery** — tap the battery tile: which apps are drawing the most energy right now, how long the Mac has been up and since its last wake, time on battery since you unplugged, charge cycles, health and the charger's wattage.
- **Shortcuts** — every shortcut in one searchable list, grouped by tools, windows, apps and system. Click a row and press the new keys to reassign it; a clash with another Nimbstia shortcut is shown before anything changes, and each row resets to its default. Changes apply at once, no reload.

## The tools

### Pastia · clipboard history — <kbd>Ctrl</kbd> <kbd>V</kbd>

<img src="assets/screens/clipboard-dark.png" width="880" alt="Pastia clipboard history">

Text, links, colours, copied images and your screenshots folder — grouped by kind (text first, then screenshots, links and images; one click switches to days), newest first inside each group. Code is shown with syntax colours. Filter by kind and time, search, pin, edit in place, copy without closing (<kbd>Cmd</kbd> <kbd>C</kbd>) or paste (<kbd>↩</kbd>). Clipstia moves its own unpinned screenshots to the Trash after 30 days. Modified files and files without an export record, including older screenshots, are left in place. **Videolar** lists every screen recording as a poster grid by day: play it in place, scrub on hover, rename, copy, edit or move it to the Trash (with undo).

### Clipstia · screenshots and screen recording — <kbd>Cmd</kbd> <kbd>.</kbd>

<img src="assets/screens/screenshot-dark.png" width="720" alt="Clipstia screenshot editor">

Freezes the screen — even with a menu open — then you drag the region and mark it up: pen, line, arrow, box, ellipse, marker, text, blur, numbered steps. <kbd>Ctrl</kbd> <kbd>C</kbd> saves **and** copies, <kbd>Cmd</kbd> <kbd>S</kbd> only saves.

**Capture modes.** Area, Full Screen, Window, Square and Circle (a round cut-out), for photos and videos alike; **Direct** takes the area the moment you let go.

**Record instead of shoot.** Switch the same overlay to video, pick a mode, choose microphone and cursor, and an optional 3-2-1 countdown starts it. A thin outline marks the area (never in the movie) and a red dot with the elapsed time sits in the menu bar. A small control sits beside the area (never in the movie) with the time, **Pause**, **Finish and Save** and **Discard**; while paused it offers **Resume**, **Save** and **Delete**, and the parts are joined into one movie. <kbd>Cmd</kbd> <kbd>.</kbd> finishes and saves. If saving ever fails, the card shows a log (`clipdata/rec/last.log`) you can copy. The raw recording is saved to `~/Movies/Nimbstia` at once and a card shows where, with Edit, Copy, Show in Finder and Open in Videos. The editor opens on the recording: trim, add zooms that follow your clicks, click ripples and a smooth cursor, a background and padding, then export MP4 (or GIF with `ffmpeg`) to `~/Movies/Nimbstia`. Recordings stop on their own after `recordMaxMinutes` (30).

### Panestia · window layouts — <kbd>Ctrl</kbd> <kbd>Space</kbd>

<img src="assets/screens/layouts-dark.png" width="880" alt="Panestia window layouts">

Multi-app layouts in one key, "last two windows side by side", adjustable splits and undo. Snap the focused window with <kbd>Ctrl</kbd> <kbd>Opt</kbd> + arrows — press again for ⅓ → ⅔.

### Repostia · projects — <kbd>Ctrl</kbd> <kbd>Shift</kbd> <kbd>P</kbd>

<img src="assets/screens/projects-dark.png" width="880" alt="Repostia project opener">

Every repository in `~/Projects` with branch, changes, ahead/behind and recent commits. Opens in VS Code, Terminal, Claude Code, GitHub Desktop or Finder. The strip on top counts your commits, PRs and lines added / deleted for today, this week or this month, with a bar per day; click its title for the last 90 days of commits, day by day, filtered by repo or search.

### And the small ones

| Tool | Shortcut | What it does |
|---|---|---|
| **Lexstia** · text from screen | <kbd>Ctrl</kbd> <kbd>Shift</kbd> <kbd>O</kbd> | Select an area; its text (Turkish + English) lands on the clipboard. |
| **Twistia** · transform text | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>T</kbd> | JSON pretty/minify, JWT decode, Base64, URL, timestamps ↔ dates, case, sort/unique lines, SQL `IN` list, UUID — replaces the selection. |
| **Snipstia** · snippets | `;key` · <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>S</kbd> | Type `;tarih`, `;daily`, `;pr`… and it expands. Edit them in `snippets.lua`. |
| **Hopstia** · app keys | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>Cmd</kbd> + letter | V VS Code · C Chrome · A Claude · T Teams · X Terminal · O Outlook · W WhatsApp · G GitHub Desktop · F Finder. Press again to cycle windows. |
| **Jira** | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>J</kbd> | Opens the issue key found in the selection or clipboard (`ABC-123`). |

<div align="center">
<details>
<summary><b>Light theme</b>: every panel also comes in light, one click on the sun/moon button</summary>
<br>
<img src="assets/hero-light.png" width="880" alt="Nimbstia, light theme"><br><br>
<img src="assets/screens/popover-light.png" width="420" alt="Hub, light theme"><br><br>
<img src="assets/screens/clipboard-light.png" width="880" alt="Pastia, light theme"><br><br>
<img src="assets/screens/screenshot-light.png" width="720" alt="Clipstia, light theme"><br><br>
<img src="assets/screens/layouts-light.png" width="880" alt="Panestia, light theme"><br><br>
<img src="assets/screens/projects-light.png" width="880" alt="Repostia, light theme"><br><br>
</details>
</div>

## All shortcuts

| Keys | Action | Keys | Action |
|---|---|---|---|
| <kbd>Ctrl</kbd> <kbd>V</kbd> | Pastia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>←</kbd> <kbd>→</kbd> | Snap left / right (again: ⅓ · ⅔) |
| <kbd>Cmd</kbd> <kbd>.</kbd> | Clipstia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>↑</kbd> <kbd>↓</kbd> <kbd>↩</kbd> | Top / bottom / full |
| <kbd>Ctrl</kbd> <kbd>Space</kbd> | Panestia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>C</kbd> · <kbd>Z</kbd> | Centre · undo placement |
| <kbd>Ctrl</kbd> <kbd>Shift</kbd> <kbd>P</kbd> | Repostia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>Cmd</kbd> <kbd>←</kbd> <kbd>→</kbd> | Move to the other display |
| <kbd>Ctrl</kbd> <kbd>Shift</kbd> <kbd>O</kbd> | Lexstia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>K</kbd> | Keep awake |
| <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>T</kbd> | Twistia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>M</kbd> | Microphone mute |
| <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>S</kbd> | Snipstia | <kbd>Cmd</kbd> <kbd>L</kbd> / <kbd>Ctrl</kbd> <kbd>Cmd</kbd> <kbd>L</kbd> | Lock screen |

## Install

### With an AI agent (easiest)

Paste this into Claude Code, Codex, Cursor or any coding agent that can run shell commands:

```text
Install Nimbstia on this Mac by following https://github.com/ahmetakyapi/Nimbstia/blob/main/AGENTS.md
step by step. Ask me before backing up my current Hammerspoon config and before filling in any
personal settings, then walk me through the macOS permissions and verify that everything loaded.
```

[`AGENTS.md`](AGENTS.md) is a runbook written for agents. The agent first runs `bin/setup.py detect`, which looks
at this Mac and reports what is there: VPN services and clients (FortiClient, Cisco, GlobalProtect, WireGuard,
Tailscale, Tunnelblick, OpenVPN, NordVPN), Claude Code and its status line, other apps that own the same
shortcuts. Then it interviews you with that in hand: which language, which VPN and how to reach your dev host,
whether to show your Claude limits, which shortcuts to change. Say "FortiClient" and it wires the hub's connect
button to FortiClient; say a key combination and it is assigned. `bin/setup.py apply` writes the answers into a
marked block of `config.local.lua` (with a backup) and never asks for or stores a password, token or VPN
credential. Then come the permissions you switch on yourself, a verification step and fixes for common problems.

### With one command

```bash
curl -fsSL https://raw.githubusercontent.com/ahmetakyapi/Nimbstia/main/install.sh | bash
```

The script installs Hammerspoon with Homebrew if it is missing, backs up an existing `~/.hammerspoon` (to `~/.hammerspoon.backup-<date>`), clones Nimbstia there and starts it. Prefer to look first? Clone it yourself:

```bash
git clone https://github.com/ahmetakyapi/Nimbstia.git ~/.hammerspoon
cp ~/.hammerspoon/config.example.lua ~/.hammerspoon/config.local.lua
open -a Hammerspoon
```

**Updates.** Nimbstia checks `main` 30 seconds after launch and every six hours. Opening the hub also triggers a check when the last successful check is at least 30 minutes old. The hub waits for Clipstia to finish capturing, recording or editing before updating or reloading. When there are some, the hub shows a "New Version Ready" banner; **Update** pulls them (fast-forward only) and reloads. It never overwrites anything: with local edits to tracked files it stops and says so, and `config.local.lua` is untouched. Switch it off with `updateCheck = false`.

It also builds **Nimbstia.app** in Applications — keep it in the Dock and one click opens the hub (`scripts/build-app.sh` rebuilds it).

Then give Hammerspoon its permissions in **System Settings › Privacy & Security**: **Accessibility** (hotkeys, windows, snippets), **Screen Recording** (screenshots, recordings, text recognition) and, only if you record your voice, **Microphone**. Nimbstia starts with your Mac.

## Configure

Personal values live in `config.local.lua` (git-ignored). Every key is optional — features that need a missing value hide themselves.

```lua
return {
  jiraBase = "https://your-company.atlassian.net/browse/",          -- Ctrl Opt J
  jiraProjects = { "ABC", "OPS" },                                    -- only these key prefixes
  devCheck = { name = "DEV", host = "10.0.0.10", port = 22,           -- connection card
               vpn = { client = "forticlient" } },                    -- or "Office VPN", wireguard, tailscale…
  language = "en",                                                    -- interface language ("tr" by default)
  screenshotDir = os.getenv("HOME") .. "/Documents/Screenshots",
  batteryClamshell = true,                                            -- closed lid + external display on battery
  saverIdleMinutes = 10,                                              -- start the screen saver after 10 idle minutes
  recordingDir = os.getenv("HOME") .. "/Movies/Nimbstia",            -- where recordings are exported
  diskGauge = "used",                                                 -- disk tile: space used instead of free
  hotkeys = { rec = "ctrl+shift+5", ["app.teams"] = false },          -- reassign or switch off any shortcut
}
```

- **Snippets:** `snippets.lua` — a plain list of `{ key, label, text }`; `text` may be a function (dates).
- **Layouts and app keys:** the tables at the top of `layouts.lua` and `tools.lua`.
- **Closed lid:** run `scripts/clamshell-setup.sh` once: it installs a sudoers rule that allows only `pmset disablesleep 0|1` (`--uninstall` removes it). Then **Her Zaman Uyanık** (<kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>K</kbd>) keeps the Mac running with the lid closed too, with or without a display, on AC and on battery, so Remote Control, the VPN and long jobs survive. A notification asks every `awakeRemindHours` (2) whether it is still needed, every 30 minutes on battery with the lid closed and no display, and it lets go at 20% battery (`awakeBatteryFloor`, with a warning 5 points earlier). An optional `awakeMaxHours` limit switches it off after that many hours (warning 10 minutes before). With `batteryClamshell = true`, Nimbstia also disables sleep while an external display is connected (macOS allows a closed lid with a display only on AC). Sleep comes back the moment neither applies, or within 15 seconds after Hammerspoon quits or crashes (`scripts/sleep-guard.sh`), so the Mac still sleeps in a bag. When a USB-C → DisplayPort adapter is plugged in, Nimbstia wakes the display pipeline so the screen comes up without opening the lid.
- **Theme:** the sun/moon button in the header of every panel and of the hub.
- **Shortcuts:** change them in the hub's **Kısayollar** view, or with `hotkeys` above (ids in [`AGENTS.md`](AGENTS.md)). Keys set in the hub win over the file. <kbd>Ctrl</kbd> <kbd>V</kbd> replaces Vim's visual-block key and <kbd>Ctrl</kbd> <kbd>Space</kbd> replaces macOS "previous input source": the setup interview checks for both.
- **Claude limits:** `bin/setup.py statusline` adds a small status line to Claude Code that saves your plan limits locally for the hub (your existing status line keeps working, chained behind it).

## Privacy

- Clipboard history is stored locally in Hammerspoon's settings; copied images and thumbnails in `clipdata/` (git-ignored).
- Items marked by password managers (`org.nspasteboard.ConcealedType`, 1Password, Bitwarden, KeePassXC…) are never stored, and the tools that briefly borrow the clipboard restore it without re-publishing secrets.
- Claude usage and sessions are read from the files Claude Code keeps on your Mac (`~/.claude.json`, `~/.claude/sessions` and the optional bridge cache `~/.claude/cache/rate-limits.json`). The usage card works locally.
- The dev servers card reads listening ports locally with `lsof`; the stop button only signals a process the hub listed itself.
- Update checks contact the Git remote. Repostia can access remote repositories and GitHub. The optional connection card checks the configured host via TCP. Meeting alerts read the macOS Calendar locally and only after you turn them on.

## Project layout

```
init.lua            entry point: loads every module safely and registers the shortcuts
keys.lua            shortcut registry: defaults, config hotkeys, changes made in the hub, clash check
config.lua          defaults + config.local.lua override
panel.lua           shared floating webview panel (focus, theme switch, inlines theme.css + i18n.js + motion.js)
i18n.js             English interface (language = "en"): one DOM translation table for every panel
theme.css           shared colours, system type, keycaps and motion
media.lua           media directories and screenshot retention
motion.js           motion helpers shared by every panel: gliding selection, sliding thumb, count-up, keycap feedback
ui.lua              shared style for toasts and pickers
keep.lua            keeps fire-and-forget timers/tasks alive until they finish
pb.lua              pasteboard helpers: secret detection, safe save/restore
status.lua          Nimbstia hub: menu bar icon + status popover (pulstia.html)
claude.lua          Claude plan usage and open Claude Code sessions (read-only)
clipboard.lua/.html Pastia: clipboard history
shot.lua/.html      Clipstia: screenshot overlay and annotation editor
rec.lua/.html       Clipstia screen recording, the video editor and the stop control (rec.hud.html)
vpn.lua             VPN clients: macOS services, FortiClient, Tailscale, Tunnelblick and app-based clients
layouts.lua/.html   Panestia: window layouts
projects.lua/.html  Repostia: project opener (+ bin/projects-scan.py)
tools.lua           Hopstia app keys, Lexstia OCR, Twistia transforms, Snipstia snippets, Jira
bin/                small helpers (OCR and Calendar via JavaScript for Automation, transforms, setup.py for agents)
scripts/            maintenance (README screenshots and hero image, demo data only, Claude status line bridge)
scripts/preview/    browser preview of every panel with demo data (no Mac needed)
assets/fonts/       Geist + Geist Mono (SIL Open Font License)
AGENTS.md           install runbook for AI coding agents
```

## Design and previews

Every panel uses [the shared stylesheet](theme.css) for colour, typography and motion. The panels use Geist for text and Geist Mono for code, hashes and hosts. Both fonts and all six SVG icons ship with the app. The native Lexstia notification uses the system font and a PNG rendered from the same icon.

In Pastia, Panestia and Repostia, press **F6** in search to move to the toolbar. Use **Tab** or the left and right arrows to move between buttons. Press **Enter** to activate a button or **Esc** to return to search.

To work on the UI without a Mac, open the panels in a browser with demo data:

```bash
npm i -D playwright && npx playwright install chromium   # once
node scripts/preview/check.js                            # test panel interactions
node scripts/preview/shoot.js out clipboard pulstia      # out/<panel>-light.png and -dark.png
node scripts/preview/shoot.js --readme                   # regenerate every README image
```

## Uninstall

Quit Hammerspoon, delete `~/.hammerspoon` (or restore your backup) and, if you like, Hammerspoon itself.

## License

[MIT](LICENSE) © Ahmet Akyapı
