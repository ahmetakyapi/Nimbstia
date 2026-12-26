<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/hero-dark.webp"><img src="assets/hero-light.webp" width="1000" alt="Nimbstia · Five tools in your Mac’s menu bar"></picture>
</p>

<p align="center">
  <a href="README.tr.md">Türkçe</a> · <a href="#install">Install</a> · <a href="#tools">Tools</a> · <a href="#screen-saver">Screen Saver</a> · <a href="#all-shortcuts">Shortcuts</a> · <a href="#configure">Configure</a> · <a href="#privacy">Privacy</a>
</p>

# Nimbstia

Copy an error message from a screenshot, jump to the right repository and record the steps to reproduce it. Nimbstia brings these everyday tasks to your Mac’s menu bar and keyboard through [Hammerspoon](https://www.hammerspoon.org).

**macOS 13.3+** · English and Turkish · Light and dark themes · [Watch the tour](assets/tour-en.mp4) · [MIT](LICENSE)

<p align="center">
  <a href="assets/tour-en.mp4"><picture><source media="(prefers-reduced-motion: reduce)" srcset="assets/tour-en.jpg"><img src="assets/tour-en.webp" width="100%" alt="The hub opens from the menu bar, keeps the Mac awake, mutes the microphone and searches"></picture></a>
</p>

<a id="tools"></a>

## Five Tools

| | Tool | Shortcut | Try It |
|---|---|---|---|
| <img src="assets/ui/pastia.svg" width="36" alt=""> | **Pastia** | <kbd>⌃ V</kbd> | Find a previous copy and press **Return** to paste it. |
| <img src="assets/ui/clipstia.svg" width="36" alt=""> | **Clipstia** | <kbd>⌘ .</kbd> | Select an area to annotate or press **V** to record it. |
| <img src="assets/ui/panestia.svg" width="36" alt=""> | **Panestia** | <kbd>⌃ Space</kbd> | Pick a layout for several apps, or place the window in front. Drag the line to set the split. |
| <img src="assets/ui/repostia.svg" width="36" alt=""> | **Repostia** | <kbd>⌃ ⇧ P</kbd> | Find a Git repository and review recent changes. |
| <img src="assets/ui/indir.svg" width="36" alt=""> | **Download Video** | <kbd>⌃ ⌥ D</kbd> | Paste a link, or press the keys on the page you are watching. |

Lexstia reads text from the screen, Twistia transforms it and Snipstia expands snippets. See [Keyboard Tools](#keyboard-tools).

## Install

**Before installing**, check the global shortcuts. **⌘ L** locks your Mac. Tap **⌘ Q** to type `@` or hold it to quit the current app. **⌃ Space** can conflict with input switching, and **⌘ .** with editor commands. Clipstia quits Lightshot at startup and whenever Lightshot launches. Change key bindings under **N › Shortcuts**.

### From Terminal

```bash
curl -fsSL https://raw.githubusercontent.com/ahmetakyapi/Nimbstia/main/install.sh | bash
```

The [installer](install.sh) uses Homebrew if Hammerspoon is missing. It backs up a different configuration to `~/.hammerspoon.backup-<date>`, installs Nimbstia in `~/.hammerspoon` and builds **Nimbstia.app** for the Dock. Running the script again updates an existing Nimbstia checkout.

1. In **System Settings › Privacy & Security**, allow Hammerspoon to use **Accessibility** for shortcuts and window management.
2. Enable **Screen Recording** for screenshots, recording and text recognition. Allow **Microphone** if you want to record your voice. Restart Hammerspoon if macOS asks.
3. Enable **Launch Hammerspoon at login** in its preferences. Click the **N** in the menu bar. Copy a line and press **⌃ V** to find it in your history.

**For English**, set `language = "en"` inside the table in `~/.hammerspoon/config.local.lua`, then click the reload button (**Yeniden Yükle**) at the bottom right of the hub. The default language is Turkish.

<details>
<summary>Install With Claude Code, Codex or Cursor</summary>

Give a coding agent with terminal access the following request.

```text
Install Nimbstia on this Mac by following https://github.com/ahmetakyapi/Nimbstia/blob/main/AGENTS.md
step by step. Ask before backing up my existing Hammerspoon configuration, writing personal values
or changing Claude Code settings. Walk me through macOS permissions and verify that everything loaded.
```

The [agent guide](AGENTS.md) checks for VPN clients, an existing Claude status line and potential shortcut conflicts. `bin/setup.py apply` backs up the local configuration and writes approved choices to a marked section of `config.local.lua`.

</details>

## Menu Bar

Hover over **N** for microphone status, your configured VPN connection and the end time of an active wake timer. Click to open the hub. The Bosphorus panorama follows local time. Use the sun or moon to switch themes.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/screens/popover-dark.webp"><img src="assets/screens/popover-light.webp" width="365" alt="Office VPN, Claude usage and development servers"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/screens/en-pulstia-awake-dark.webp"><img src="assets/screens/en-pulstia-awake-light.webp" width="365" alt="Keep Awake countdown and battery protection"></picture>
</p>

- **Connection** separates VPN status from the server’s TCP response. Checks run every 30 seconds, after wake and when the network changes. A disconnect alert needs two negative checks at least three seconds apart. The chart shows up to 24 consecutive successful checks.
- **Claude** shows plan usage, reset times, data age and open sessions. One full-width limit gets a dial. Multiple limits use bars for comparison.
- **Dev Servers** lists local servers by port and project. Open one in the browser or confirm a stop. Nimbstia rechecks the process ID, command and listening socket first.
- **Search** starts as soon as you type in the hub (or press **/**). It finds tools, switches, shortcuts, servers and system details. Press **Return** to open the selected one.
- **CPU**, **Memory** and **Battery** open app-level details. The battery view also shows energy use, cycle count, health and charger wattage.

### Quick Actions

| | Card | What a Click Does |
|---|---|---|
| <img src="assets/ui/awake.png" width="36" alt=""> | **Keep Awake** | Toggles sleep prevention. Click the clock for 30 minutes, 1 hour, 2 hours or no timer. |
| <img src="assets/ui/lock.png" width="36" alt=""> | **Lock Screen** | Locks your Mac immediately. |
| <img src="assets/ui/mic.png" width="36" alt=""> | **Microphone** | Mutes or unmutes the default input. A diagonal line marks a muted microphone. |
| <img src="assets/ui/saver.png" width="36" alt=""> | **Screen Saver** | Starts the selected scene. Click the settings icon to browse the gallery. |

### Screen Saver

<p align="center">
  <a href="assets/saver/istanbul-5k.jpg"><img src="assets/saver/istanbul-preview.jpg" width="31%" alt="Istanbul"></a>
  <a href="assets/saver/moonsea-5k.jpg"><img src="assets/saver/moonsea-preview.jpg" width="31%" alt="Moonlight"></a>
  <a href="assets/saver/aurora-5k.jpg"><img src="assets/saver/aurora-preview.jpg" width="31%" alt="Northern Lights"></a>
</p>

Click a picture to open its **5120 × 2880** version. All [ten artworks](assets/saver/ARTWORK.md) are upscaled ahead of time. The gallery loads small previews. At full screen, Nimbstia checks the pixel dimensions of every display and shares the selected image across them.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/screens/en-pulstia-saver-dark.webp"><img src="assets/screens/en-pulstia-saver-light.webp" width="370" alt="Screen Saver gallery, clock controls and idle delay"></picture>
</p>

Browse with the arrow keys. Choose Istanbul, nine nature and art scenes, Midnight or Desktop. Hide the clock or use **Show in Hub** to bring one of the nine scenes into the header. Automatic start is off by default. An idle delay set here overrides `saverIdleMinutes` until reset.

**The screen saver leaves your Mac unlocked.** Move the mouse deliberately, click or press a key to return to the desktop. Choose **Lock Screen** when you step away.

## Using the Tools

### Pastia and Clipstia

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/screens/clipboard-dark.webp"><img src="assets/screens/clipboard-light.webp" width="48%" alt="Pastia clipboard history"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/screens/screenshot-dark.webp"><img src="assets/screens/screenshot-light.webp" width="48%" alt="Clipstia annotation tools"></picture>
</p>

**Pastia** groups text, links, colours and images by kind or day. Preview code with line numbers and switch line wrapping on or off. Edit, pin or copy an item with **⌘ C** without closing the panel. Pastia stays open beside your other apps until **Esc**, so you can paste several items in a row: it pastes into the app you used last, comes along to the display you work on and moves by its top bar. Turn off the pin at the top (**⌘ ⇧ P**) to have it close when you click elsewhere. Use [Videos](assets/screens/clipboard-videos-dark.webp) to play, rename or edit recordings. After 30 days, Clipstia moves its own unpinned, unmodified screenshots to the Trash. Files without an export record stay in place.

**Clipstia** freezes the screen, including open menus. Select an area, a window, the full screen, a square or a circle. Add arrows, labels, numbered steps or blur. **⌃ C** saves and copies. **⌘ S** saves to disk only.

1. Press **⌘ .**, drag a region and press **V** for the [recording controls](assets/screens/shot-video-dark.webp). Choose microphone, cursor and countdown settings.
2. Press **Return** to start. Pause or resume as needed. Press **⌘ .** again to finish. The raw recording goes to `~/Movies/Nimbstia`. The default limit is 30 minutes.
3. In the [editor](assets/screens/rec-dark.webp), trim the video, add zooms and style the cursor. Export MP4 directly. Install `ffmpeg` to export GIFs as well. Find save errors in `clipdata/rec/last.log`.

### Download Video

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/screens/clipboard-download-sheet-dark.webp"><img src="assets/screens/clipboard-download-sheet-light.webp" width="70%" alt="Download page with quality choices and a trim track"></picture>
</p>

Open it from the hub, with the button at the top of Pastia, with **⌘ D** on a copied link or with **⌃ ⌥ D** for the video in your browser tab.

1. Paste a link and press **Return**. Video links you have copied are suggested.
2. Pick a quality with **↑ ↓** and compare the sizes. Files that QuickTime and iPhone can play come first. You can also take only the sound, the subtitles or a whole playlist.
3. For only a part, drag the ends of the timeline. Press **Return** again to start.

Two downloads run at a time. Follow them on the page or on the hub tile, and find finished files under Videos. When a site changes, Nimbstia updates `yt-dlp` once and tries again. A video that needs a sign-in can be retried with your browser’s own session. The first use offers to install what it needs: `brew install yt-dlp ffmpeg deno`. Download only what you have the right to.

### Panestia and Repostia

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/screens/layouts-dark.webp"><img src="assets/screens/layouts-light.webp" width="48%" alt="Panestia window layouts"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/screens/projects-dark.webp"><img src="assets/screens/projects-light.webp" width="48%" alt="Repostia repositories and changes"></picture>
</p>

**Panestia** places several apps into a layout together. Snap a window to either side with **⌃ ⌥ ←** or **⌃ ⌥ →**. Press again for one third or two thirds. **⌃ ⌥ Z** undoes a placement.

**Repostia** scans Git repositories in `~/Projects`. Check the branch, local changes, ahead and behind counts and recent commits. Click the copy icon next to the project path or press **⌘ C** to copy it. Open a project in VS Code, Terminal, Claude Code, GitHub Desktop or Finder. The activity strip shows contributions by day, week or month and opens a searchable 90-day commit history.

### Keyboard Tools

These have no tile in the hub. They work from anywhere.

| Tool | Shortcut | What It Does |
|---|---|---|
| **Lexstia** · read text | <kbd>Ctrl</kbd> <kbd>Shift</kbd> <kbd>O</kbd> | Drag around text in an image or a video. It is recognised on your Mac, in English or Turkish, and copied. |
| **Twistia** · transform text | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>T</kbd> | Replaces the selection: format or minify JSON, decode a JWT, Base64, URL, timestamps and dates, letter case, sort or deduplicate lines, SQL `IN` list, UUID. |
| **Snipstia** · snippets | `;key` · <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>S</kbd> | Type `;tarih`, `;daily` or `;pr` and it expands. Edit them in `snippets.lua`. |
| **Hopstia** · app keys | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>Cmd</kbd> + letter | V VS Code · C Chrome · A Claude · T Teams · X Terminal · O Outlook · W WhatsApp · G GitHub Desktop · F Finder. Press again to cycle windows. |
| **Jira** | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>J</kbd> | Opens the issue key found in the selection or clipboard (`ABC-123`). |

## All Shortcuts

In **N › Shortcuts**, click a row and press a new combination. Conflicts with other Nimbstia bindings appear before the change takes effect. Choices in the hub take precedence over the configuration file.

| Keys | Action | Keys | Action |
|---|---|---|---|
| <kbd>Ctrl</kbd> <kbd>V</kbd> | Pastia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>←</kbd> <kbd>→</kbd> | Snap left / right (again for ⅓ · ⅔) |
| <kbd>Cmd</kbd> <kbd>.</kbd> | Clipstia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>↑</kbd> <kbd>↓</kbd> <kbd>↩</kbd> | Top / bottom / full |
| <kbd>Ctrl</kbd> <kbd>Space</kbd> | Panestia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>C</kbd> · <kbd>Z</kbd> | Centre · undo placement |
| <kbd>Ctrl</kbd> <kbd>Shift</kbd> <kbd>P</kbd> | Repostia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>Cmd</kbd> <kbd>←</kbd> <kbd>→</kbd> | Move to the other display |
| <kbd>Ctrl</kbd> <kbd>Shift</kbd> <kbd>O</kbd> | Lexstia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>K</kbd> | Keep awake |
| <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>T</kbd> | Twistia | <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>M</kbd> | Microphone mute |
| <kbd>Ctrl</kbd> <kbd>Opt</kbd> <kbd>S</kbd> | Snipstia | <kbd>Cmd</kbd> <kbd>L</kbd> / <kbd>Ctrl</kbd> <kbd>Cmd</kbd> <kbd>L</kbd> | Lock screen |
| <kbd>Ctrl</kbd> <kbd>.</kbd> | Alternate Clipstia shortcut | <kbd>Cmd</kbd> <kbd>Q</kbd> | Tap for @, hold to quit |

## Configure

Personal settings live in `~/.hammerspoon/config.local.lua` and stay out of Git. Copy only the fields you want from the [example configuration](config.example.lua), then click the reload button in the hub.

<details>
<summary>Example Settings and Closed-Lid Operation</summary>

```lua
return {
  jiraBase = "https://your-company.atlassian.net/browse/",          -- Ctrl Opt J
  jiraProjects = { "ABC", "OPS" },                                    -- only these key prefixes
  devCheck = { name = "DEV", host = "10.0.0.10", port = 22,           -- connection card
               vpn = { client = "forticlient", service = "Office" } },
  language = "en",                                                    -- interface language ("tr" by default)
  screenshotDir = os.getenv("HOME") .. "/Documents/Screenshots",
  saverIdleMinutes = 10,                                              -- start the screen saver after 10 idle minutes
  recordingDir = os.getenv("HOME") .. "/Movies/Nimbstia",            -- where recordings are exported
  downloadDir = os.getenv("HOME") .. "/Downloads",                   -- where Pastia saves downloaded videos
  diskGauge = "used",                                                 -- disk tile: space used instead of free
  hotkeys = { rec = "ctrl+shift+5", ["app.teams"] = false },          -- reassign or switch off any shortcut
}
```

- Set `devCheck` to a host on your network and the profile name in your VPN app. Use `client = "none"` for a TCP-only check. See [supported clients](AGENTS.md).
- Edit [snippets.lua](snippets.lua) for snippets, [layouts.lua](layouts.lua) for layouts and [tools.lua](tools.lua) for app keys.
- **Keep Awake** keeps its deadline across reloads. `awakeMaxHours` limits total time. The default reminder interval is two hours (`awakeRemindHours`) and the default battery floor is 20% (`awakeBatteryFloor`).
- For closed-lid use, review the optional [clamshell setup](scripts/clamshell-setup.sh). It adds a sudoers rule limited to `pmset disablesleep 0|1`. The `--uninstall` option removes it. Set `batteryClamshell = true` to prevent sleep with an external display on battery. The [sleep guard](scripts/sleep-guard.sh) checks every 15 seconds and restores sleep if Hammerspoon exits.

</details>

**Claude usage** is optional. Running `python3 ~/.hammerspoon/bin/setup.py statusline` backs up Claude Code settings to `~/.claude/settings.json.nimbstia.bak` and chains your existing status line. Send a message in Claude Code to populate the usage card.

**Updates** are checked 30 seconds after launch, every six hours and when opening the hub at least 30 minutes after a successful check. **Update** fast-forwards `main` and stops if tracked files have local edits. Updates and reloads wait while Clipstia is capturing, recording or editing. Set `updateCheck = false` to turn checking off.

## Privacy

- Clipboard history stays in Hammerspoon settings. Images and thumbnails live in the Git-ignored `clipdata/` directory. Copies marked as concealed by password managers are excluded.
- The Claude card reads local session files and the optional `~/.claude/cache/rate-limits.json` cache. Every 5 minutes (`claudeUsageMinutes`, `0` turns it off) it also asks Claude's usage endpoint with the sign-in Claude Code keeps in your keychain; the token is read for that request only, sent only to `api.anthropic.com` and never stored or refreshed. Your VPN client handles authentication. Nimbstia does not require your password or token.
- Update checks contact the Git remote. Repostia can access remote repositories and GitHub. The connection check contacts the host you configure.

## Design and Previews

The panels share [theme.css](theme.css), Geist and Geist Mono. In Pastia, Panestia and Repostia, press **F6** to move from search to the toolbar. Use **Tab** or the arrow keys to move, **Return** to activate a button and **Esc** to return to search.

[Artwork and generation prompts](assets/saver/ARTWORK.md) · [Light theme](assets/hero-light.webp) · [Dark theme](assets/hero-dark.webp)

```sh
npm i -D playwright && npx playwright install chromium
scripts/check.sh                        # every check: Lua, Python and the panels
node scripts/preview/shoot.js --readme
node scripts/preview/shoot.js --readme --lang tr
node scripts/preview/showcase.js        # the hub as one offline page
node scripts/preview/tour.js            # the tour above, in both languages (needs ffmpeg)
```

<details>
<summary>Project Layout</summary>

```
init.lua            entry point: loads every module safely and registers the shortcuts
keys.lua            shortcut registry: defaults, config hotkeys, changes made in the hub, clash check
config.lua          defaults + config.local.lua override
panel.lua           shared floating webview panel (focus, theme switch, inlines theme.css + i18n.js + motion.js)
i18n.js             English interface (language = "en"): one DOM translation table for every panel
theme.css           shared colours, fonts, keycaps and motion
media.lua           media directories and screenshot retention
motion.js           motion helpers shared by every panel: gliding selection, sliding thumb, count-up, keycap feedback
ui.lua              shared style for toasts and pickers
native.lua          English toasts, notifications and pickers (language = "en")
keep.lua            keeps fire-and-forget timers/tasks alive until they finish
pb.lua              pasteboard helpers: secret detection, safe save/restore
status.lua          Nimbstia hub: menu bar icon + status popover (pulstia.html)
saver.lua           multi-display screen saver, timer and wake handling
claude.lua          Claude plan usage and open Claude Code sessions (read-only)
clipboard.lua/.html Pastia: clipboard history
shot.lua/.html      Clipstia: screenshot overlay and annotation editor
rec.lua/.html       Clipstia screen recording, the video editor and the stop control (rec.hud.html)
vpn.lua             VPN clients: macOS services, FortiClient, Tailscale, Tunnelblick and app-based clients
layouts.lua/.html   Panestia: window layouts
projects.lua/.html  Repostia: project opener (+ bin/projects-scan.py)
tools.lua           Hopstia app keys, Lexstia OCR, Twistia transforms, Snipstia snippets, Jira
download.lua        Pastia İndir: video and sound downloads with yt-dlp
bin/                small helpers (OCR via JavaScript for Automation, transforms, setup.py for agents)
scripts/            maintenance (README screenshots and hero image, demo data only, Claude status line bridge)
scripts/preview/    browser preview of every panel with demo data (no Mac needed)
assets/fonts/       Geist + Geist Mono (SIL Open Font License)
AGENTS.md           install runbook for AI coding agents
```

</details>

## Uninstall

Quit Hammerspoon. Save any local settings and clipboard data you want to keep. Move the Nimbstia checkout out of `~/.hammerspoon`, restore your previous configuration if applicable and remove Nimbstia.app. If you enabled the Claude bridge, restore the previous status line while preserving later edits to your settings.

## License

[MIT](LICENSE) © Ahmet Akyapı
