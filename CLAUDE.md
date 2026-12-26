# Nimbstia

A menu bar toolkit for macOS: Hammerspoon Lua (`*.lua`) with one HTML file per panel (`*.html`), shown in
a WKWebView. To install or configure it on a Mac, follow [AGENTS.md](AGENTS.md). This file is for changing
the code.

## Where things are

- README › *Project Layout* lists the main modules. A panel is a pair: `status.lua` + `pulstia.html` (the hub),
  `clipboard.lua` + `clipboard.html` (Pastia and the download page), and so on.
- `theme.css` (tokens, shared controls), `motion.js` (motion, focus, command bar) and `i18n.js` are shared
  by the panels. `panel.lua` inlines them, so a panel's own files never come from the network. The one remote
  resource is the video thumbnail on the download page.
- The interface is written in Turkish. `i18n.js` translates whole text nodes into English, so each new
  string needs an entry there, and a sentence with a number in it needs a rule or its own text node.
- The oldest WebKit is Safari 16.4. Animate `transform` and `opacity`, and respect reduced motion.
- `config.local.lua` belongs to the user and is not in git. Keep personal hosts, names and keys out of the repo.

## Checks

| Changed | Run |
|---|---|
| A panel or a shared web file | `node scripts/preview/check.js` |
| Lua | the matching file in `tests/`, e.g. `lua5.4 tests/download.lua` |
| `bin/setup.py` | `python3 tests/test_setup.py` |
| Everything, at the end | `scripts/check.sh` (`--fast` leaves the panels out) |

- Run the tests for what you changed, once. Run the full suite (`scripts/check.sh`) once at the end.
- Don't benchmark (`scripts/preview/bench.js`), compare old and new, or re-run passing tests unless asked.
- For a bug that is hard to reproduce, or a risky change such as moving stored data, check as much as you need to.
- Hammerspoon runs only on a Mac. Elsewhere, say what was not tried on a real one.

## Visual work

Render the panel, look at the picture at full size, fix what is wrong, and stop after three rounds:

```bash
node scripts/preview/shoot.js /tmp/shots pulstia clipboard-download            # dark and light, Turkish
node scripts/preview/shoot.js /tmp/shots-en pulstia --lang en                  # English, usually longer
```

If a panel shown in the README changed, regenerate it with `shoot.js --readme <panel>`, and again with `--lang tr`.
The README tour is filmed from the same panels by `scripts/preview/tour.js` (about 5 minutes; `--draft hub` is a quick look at one
scene). Film it again when a panel it shows has visibly changed.

## Commits and pushes

- Send related work together: one commit and one push to `main` when everything asked for is done and checked, not one
  per part. Every push starts a build (`check.yml`) and an update on the Macs that follow `main`.
- If a new request arrives while work is under way, add it to the same push. Split only what is unrelated or must be
  undone on its own.

## Scope and updates

- Do what was asked. If you notice other work worth doing, list it at the end and leave it alone.
- During long work, give a short update when something is found or decided.
