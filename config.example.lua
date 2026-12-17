-- Copy to config.local.lua (git-ignored) and fill in what you use. Every key is optional.
return {
  -- language = "en",  -- interface language: "tr" (default) or "en"

  -- ⌃⌥J opens the Jira issue key found in the selection or clipboard (e.g. ABC-123).
  -- jiraBase = "https://your-company.atlassian.net/browse/",
  -- jiraProjects = { "ABC", "OPS" },   -- optional: only these key prefixes count

  -- Status menu shows VPN + a reachability check for one host (TCP connect).
  -- devCheck = { name = "DEV", title = "Office VPN", host = "10.0.0.10", port = 22 },  -- title: card heading (optional)
  -- vpn: which app the hub's Connect / Disconnect button drives. client is one of forticlient, wireguard, openvpn,
  -- system (scutil service), tailscale, tunnelblick (+ profile = "<configuration>"), cisco, globalprotect, nordvpn
  -- (these open their app for sign-in) or none. `python3 bin/setup.py detect` lists what this Mac has.
  -- devCheck = { name = "DEV", host = "10.0.0.10", port = 22, vpn = { client = "forticlient", service = "Office" } },

  -- Only count commits and PRs from one GitHub organisation in the hub and Repostia (work only).
  -- githubOrg = "your-org",

  -- screenshotDir = os.getenv("HOME") .. "/Documents/Screenshots",
  -- recordingDir = os.getenv("HOME") .. "/Movies/Nimbstia",   -- Clipstia screen recordings
  -- downloadDir = os.getenv("HOME") .. "/Downloads",          -- Pastia video downloads (⌘D on a link)
  -- ytDlpPath = "/opt/homebrew/bin/yt-dlp",                   -- only if yt-dlp lives somewhere unusual
  -- recordMaxMinutes = 30,                                     -- a forgotten recording stops itself
  -- diskGauge = "used",                                       -- hub disk tile: space used instead of space left

  -- Shortcuts: id = "mods+key" or false to unassign. The hub (Kısayollar) changes them live and wins over this.
  -- hotkeys = { panestia = "ctrl+alt+space", rec = "ctrl+shift+5", ["app.teams"] = false },  -- ids: AGENTS.md § 4d

  -- The hub offers a one-click update when origin/main has new commits (checked every 6 hours).
  -- updateCheck = false,   -- switch the check and the banner off

  -- Start the screen saver (Ekran Koruyucu) by itself after this many idle minutes. It stays away
  -- while a video, a call or Her Zaman Uyanık keeps the display awake.
  -- saverIdleMinutes = 10,
  -- captureDim = 30,       -- how dark the screen around a screenshot / recording selection gets (0-80 %)

  -- Lid closed + external display on battery (macOS allows it only on AC). Run scripts/clamshell-setup.sh once;
  -- the same rule lets Her Zaman Uyanık keep a closed Mac running.
  -- batteryClamshell = true,

  -- While Her Zaman Uyanık is on, a notification asks every this many hours whether it is still needed
  -- (every 30 minutes on battery with the lid closed and no display). 0 = never.
  -- awakeRemindHours = 2,

  -- Her Zaman Uyanık switches itself off at this battery percentage when unplugged (default 20, 5-50);
  -- a notification warns 5 points earlier.
  -- awakeBatteryFloor = 20,

  -- Optional time limit: switch Her Zaman Uyanık off after this many hours (warns 10 minutes before). 0 = no limit.
  -- awakeMaxHours = 8,

  -- Disk Temizliği (click the hub's disk card): scans for caches, stale node_modules and old downloads every
  -- this many days and notifies when at least 1 GB can go. 0 = no automatic scan. Nothing is deleted
  -- without a click in the hub.
  -- diskCareDays = 7,
  -- Also scan and warn (once a day at most) when free space drops under this many GB.
  -- diskLowGB = 20,
}
