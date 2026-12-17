#!/usr/bin/env python3
"""Nimbstia setup helper for coding agents (and humans).

    python3 ~/.hammerspoon/bin/setup.py detect            # JSON: what this Mac has (VPN clients, Claude Code, conflicts…)
    python3 ~/.hammerspoon/bin/setup.py apply answers.json # writes the managed block of config.local.lua
    python3 ~/.hammerspoon/bin/setup.py apply answers.json --dry-run
    python3 ~/.hammerspoon/bin/setup.py statusline        # installs the Claude Code status line bridge (usage card)

`detect` only reads: it never changes a setting and never prints a secret (no tokens, no hosts from
other apps' configs, no account names). `apply` touches only the block between the two
`nimbstia:setup` markers in ~/.hammerspoon/config.local.lua, so keys the user wrote by hand survive a
re-run. AGENTS.md describes the interview that fills answers.json.

Standard library only: macOS ships /usr/bin/python3 with the Command Line Tools.
"""
import json
import math
import os
import platform
import plistlib
import re
import shlex
import shutil
import subprocess
import sys
import tempfile

HOME = os.path.expanduser("~")
HS = os.path.join(HOME, ".hammerspoon")
CONFIG = os.path.join(HS, "config.local.lua")
BEGIN = "  -- nimbstia:setup:begin (bin/setup.py writes this block; re-running setup replaces only these lines)"
END = "  -- nimbstia:setup:end"

# VPN clients Nimbstia knows how to drive. `provider` matches the NetworkExtension provider id that
# `scutil --nc list` prints; `connect` is how the hub's connect button works for that client.
VPN_CLIENTS = [
    {"id": "forticlient", "name": "FortiClient", "bundles": ["com.fortinet.FortiClient"],
     "apps": ["FortiClient.app"], "provider": "fortinet", "connect": "forti-tray"},
    {"id": "cisco", "name": "Cisco Secure Client", "bundles": ["com.cisco.secureclient.gui", "com.cisco.anyconnect.gui"],
     "apps": ["Cisco/Cisco Secure Client.app", "Cisco/Cisco AnyConnect Secure Mobility Client.app"],
     "provider": "com.cisco", "connect": "app",
     "cli": ["/opt/cisco/secureclient/bin/vpn", "/opt/cisco/anyconnect/bin/vpn"]},
    {"id": "globalprotect", "name": "GlobalProtect", "bundles": ["com.paloaltonetworks.GlobalProtect.client"],
     "apps": ["GlobalProtect.app"], "provider": "paloaltonetworks", "connect": "app"},
    {"id": "wireguard", "name": "WireGuard", "bundles": ["com.wireguard.macos"],
     "apps": ["WireGuard.app"], "provider": "com.wireguard", "connect": "nc"},
    {"id": "tailscale", "name": "Tailscale", "bundles": ["io.tailscale.ipn.macos", "io.tailscale.ipn.macsys"],
     "apps": ["Tailscale.app"], "provider": "io.tailscale", "connect": "tailscale",
     "cli": ["/Applications/Tailscale.app/Contents/MacOS/Tailscale", "/opt/homebrew/bin/tailscale", "/usr/local/bin/tailscale"]},
    {"id": "tunnelblick", "name": "Tunnelblick", "bundles": ["net.tunnelblick.tunnelblick"],
     "apps": ["Tunnelblick.app"], "provider": None, "connect": "tunnelblick"},
    {"id": "openvpn", "name": "OpenVPN Connect", "bundles": ["org.openvpn.client.app"],
     "apps": ["OpenVPN Connect.app", "OpenVPN Connect/OpenVPN Connect.app"], "provider": "org.openvpn", "connect": "nc"},
    {"id": "nordvpn", "name": "NordVPN", "bundles": ["com.nordvpn.macos"], "apps": ["NordVPN.app"],
     "provider": "com.nordvpn", "connect": "app"},
]

# Apps whose default shortcuts overlap Nimbstia's defaults; the interview asks before keeping both.
HOTKEY_NEIGHBOURS = [
    {"id": "rectangle", "name": "Rectangle", "bundles": ["com.knollsoft.Rectangle"], "apps": ["Rectangle.app"],
     "overlap": "⌃⌥ + arrows (window snapping)"},
    {"id": "magnet", "name": "Magnet", "bundles": ["com.crowdcafe.windowmagnet"], "apps": ["Magnet.app"],
     "overlap": "⌃⌥ + arrows (window snapping)"},
    {"id": "raycast", "name": "Raycast", "bundles": ["com.raycast.macos"], "apps": ["Raycast.app"],
     "overlap": "window management and clipboard history extensions, if enabled"},
    {"id": "alfred", "name": "Alfred", "bundles": ["com.runningwithcrayons.Alfred"], "apps": ["Alfred 5.app", "Alfred 4.app"],
     "overlap": "clipboard history (⌥⌘C by default), if enabled"},
    {"id": "cleanshot", "name": "CleanShot X", "bundles": ["pl.maketheweb.cleanshotx"], "apps": ["CleanShot X.app"],
     "overlap": "screenshots and screen recording"},
    {"id": "lightshot", "name": "Lightshot", "bundles": ["com.skillbrains.lightshot"], "apps": ["Lightshot Screenshot.app"],
     "overlap": "screenshots (Nimbstia quits it on start)"},
    {"id": "maccy", "name": "Maccy", "bundles": ["org.p0deje.Maccy"], "apps": ["Maccy.app"],
     "overlap": "clipboard history"},
]


def run(cmd, timeout=6):
    try:
        out = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        return out.returncode, out.stdout, out.stderr
    except (OSError, subprocess.TimeoutExpired):
        return 127, "", ""


def app_path(bundles, apps):
    """Path of the first installed app among the bundle ids (Spotlight) or the usual folders."""
    for b in bundles:
        code, out, _ = run(["/usr/bin/mdfind", f"kMDItemCFBundleIdentifier == '{b}'"], timeout=4)
        for line in out.splitlines():
            if line.endswith(".app") and os.path.isdir(line):
                return line
    for a in apps:
        for root in ("/Applications", os.path.join(HOME, "Applications")):
            p = os.path.join(root, a)
            if os.path.isdir(p):
                return p
    return None


def first_file(paths):
    for p in paths or []:
        if os.path.isfile(p) and os.access(p, os.X_OK):
            return p
    return None


NC_LINE = re.compile(r'^\*?\s*\((?P<status>[^)]*)\)\s+(?P<uuid>[0-9A-F-]{36})\s+(?P<kind>\S+)\s+(?:\((?P<provider>[^)]*)\)\s+)?"(?P<name>[^"]+)"')


def parse_nc_list(text):
    """Services from `scutil --nc list`: name, status, kind and provider (no secrets in there)."""
    services = []
    for line in text.splitlines():
        m = NC_LINE.match(line.strip())
        if m:
            services.append({"name": m["name"], "status": m["status"].strip(), "kind": m["kind"],
                             "provider": (m["provider"] or "").strip()})
    return services


def detect_vpn():
    code, out, _ = run(["/usr/sbin/scutil", "--nc", "list"])
    services = parse_nc_list(out) if code == 0 else []
    clients = []
    for c in VPN_CLIENTS:
        path = app_path(c["bundles"], c["apps"])
        svc = [s["name"] for s in services if c["provider"] and c["provider"].lower() in s["provider"].lower()]
        if path or svc:
            clients.append({"id": c["id"], "name": c["name"], "app": path, "services": svc,
                            "cli": first_file(c.get("cli")), "connect": c["connect"]})
    builtin = [s["name"] for s in services
               if not any(c["provider"] and c["provider"].lower() in s["provider"].lower() for c in VPN_CLIENTS)]
    suggestion = None
    if len(clients) == 1 and not builtin and len(clients[0]["services"]) <= 1:
        c = clients[0]
        suggestion = {"client": c["id"], "service": c["services"][0] if c["services"] else None}
    elif not clients and len(builtin) == 1:
        suggestion = {"client": "system", "service": builtin[0]}
    return {"services": services, "clients": clients, "builtinServices": builtin, "suggestion": suggestion}


def detect_claude():
    claude = shutil.which("claude") or first_file([os.path.join(HOME, ".claude/local/claude"),
                                                   "/opt/homebrew/bin/claude", "/usr/local/bin/claude"])
    settings_path = os.path.join(HOME, ".claude", "settings.json")
    status_line, unreadable = None, False
    if os.path.isfile(settings_path):
        try:
            with open(settings_path, encoding="utf-8") as f:
                data = json.load(f)
                sl = data.get("statusLine") if isinstance(data, dict) else None
            if isinstance(sl, dict):
                status_line = sl.get("command")
        except (OSError, ValueError):
            unreadable = True
    ours = isinstance(status_line, str) and "nimbstia-statusline" in status_line
    return {
        "cli": claude,
        "stateFile": os.path.isfile(os.path.join(HOME, ".claude.json")),
        "settingsFile": os.path.isfile(settings_path),
        "statusLine": ("unreadable" if unreadable else "nimbstia" if ours else "configured" if status_line else None),
        "statusLineIsNimbstia": ours,
        "rateLimitsCache": os.path.isfile(os.path.join(HOME, ".claude", "cache", "rate-limits.json")),
        "desktopApp": app_path(["com.anthropic.claudefordesktop"], ["Claude.app"]),
    }


def detect_config():
    info = {"exists": os.path.isfile(CONFIG), "managedBlock": False, "activeKeys": []}
    if info["exists"]:
        with open(CONFIG, encoding="utf-8") as f:
            text = f.read()
        info["managedBlock"] = "nimbstia:setup:begin" in text
        info["activeKeys"] = sorted(set(re.findall(r"^\s{2}([A-Za-z_][A-Za-z0-9_]*)\s*=", text, re.M)))
    return info


def detect():
    mac = platform.mac_ver()[0] or None
    gh = shutil.which("gh") or first_file(["/opt/homebrew/bin/gh", "/usr/local/bin/gh"])
    gh_auth = None
    if gh:
        code, _, _ = run([gh, "auth", "status"], timeout=8)
        gh_auth = code == 0
    hs_app = app_path(["org.hammerspoon.Hammerspoon"], ["Hammerspoon.app"])
    hs_git = os.path.join(HS, ".git")
    is_nimbstia = False
    if os.path.isdir(hs_git):
        code, out, _ = run(["git", "-C", HS, "remote", "get-url", "origin"])
        is_nimbstia = "nimbstia" in out.lower()
    projects = os.path.join(HOME, "Projects")
    neighbours = []
    for n in HOTKEY_NEIGHBOURS:
        p = app_path(n["bundles"], n["apps"])
        if p:
            neighbours.append({"id": n["id"], "name": n["name"], "app": p, "overlap": n["overlap"]})
    input_source_hotkey = None
    try:
        with open(os.path.join(HOME, "Library/Preferences/com.apple.symbolichotkeys.plist"), "rb") as f:
            hk = plistlib.load(f).get("AppleSymbolicHotKeys", {})
        # 60 = "Select the previous input source" (⌃Space by default)
        input_source_hotkey = bool(hk.get("60", {}).get("enabled", False))
    except (OSError, ValueError, plistlib.InvalidFileException):
        pass
    return {
        "macos": mac,
        "arch": platform.machine(),
        "hammerspoon": {"app": hs_app, "configExists": os.path.isdir(HS), "isNimbstia": is_nimbstia},
        "vpn": detect_vpn(),
        "claude": detect_claude(),
        "github": {"cli": gh, "authenticated": gh_auth},
        "ffmpeg": first_file(["/opt/homebrew/bin/ffmpeg", "/usr/local/bin/ffmpeg"]) or shutil.which("ffmpeg"),
        "projectsDir": {"path": projects, "exists": os.path.isdir(projects),
                        "repos": sum(1 for d in (os.listdir(projects) if os.path.isdir(projects) else [])
                                     if os.path.isdir(os.path.join(projects, d, ".git")))},
        "hotkeyNeighbours": neighbours,
        "inputSourceUsesCtrlSpace": input_source_hotkey,
        "config": detect_config(),
    }


# ---------------------------------------------------------------- apply: answers.json -> Lua block

LUA_KEYWORDS = set("and break do else elseif end false for function goto if in local nil not or repeat return then true until while".split())
IDENT = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")
ALLOWED = {
    "language", "jiraBase", "jiraProjects", "devCheck", "githubOrg", "screenshotDir", "recordingDir", "downloadDir",
    "updateCheck", "saverIdleMinutes", "batteryClamshell", "awakeRemindHours", "awakeBatteryFloor",
    "awakeMaxHours", "diskCareDays", "diskLowGB", "hotkeys", "recordMaxMinutes", "diskGauge", "recordSounds",
}


def lua(v, indent=2):
    pad = " " * indent
    if v is None:
        return "nil"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(v)
    if isinstance(v, str):
        if v.startswith("~/"):
            return 'os.getenv("HOME") .. ' + json.dumps(v[1:], ensure_ascii=False)
        return json.dumps(v, ensure_ascii=False)
    if isinstance(v, list):
        return "{ " + ", ".join(lua(x, indent) for x in v) + " }"
    if isinstance(v, dict):
        parts = []
        for k, x in v.items():
            key = k if IDENT.fullmatch(k) and k not in LUA_KEYWORDS else "[" + json.dumps(k, ensure_ascii=False) + "]"
            parts.append(f"{key} = {lua(x, indent + 2)}")
        one = "{ " + ", ".join(parts) + " }"
        if len(one) <= 100:
            return one
        inner = (",\n" + pad + "  ").join(parts)
        return "{\n" + pad + "  " + inner + ",\n" + pad + "}"
    raise ValueError(f"cannot write {type(v).__name__} to Lua")


def validate(answers):
    errors = []
    for k in answers:
        if k not in ALLOWED:
            errors.append(f"unknown key: {k}")
    def nonempty(v):
        return isinstance(v, str) and v.strip() and not any(ord(c) < 32 for c in v)

    for k in ("updateCheck", "batteryClamshell", "recordSounds"):
        if k in answers and type(answers[k]) is not bool:
            errors.append(f"{k} must be true or false")
    for k in ("recordMaxMinutes", "saverIdleMinutes", "awakeRemindHours", "awakeMaxHours",
              "diskCareDays", "diskLowGB", "awakeBatteryFloor"):
        if k not in answers:
            continue
        n = answers[k]
        if type(n) not in (int, float) or not 0 <= n < math.inf:
            errors.append(f"{k} must be a finite non-negative number")
        elif k == "recordMaxMinutes" and n < 1:
            errors.append("recordMaxMinutes must be at least 1")
        elif k == "awakeBatteryFloor" and not 5 <= n <= 50:
            errors.append("awakeBatteryFloor must be between 5 and 50")
    if answers.get("diskGauge", "free") not in ("free", "used"):
        errors.append('diskGauge must be "free" or "used"')
    for k in ("screenshotDir", "recordingDir", "downloadDir", "githubOrg", "jiraBase"):
        if k in answers and not nonempty(answers[k]):
            errors.append(f"{k} must be a non-empty string")
        elif k in ("screenshotDir", "recordingDir", "downloadDir") and k in answers and not re.match(r"^~?/.+", answers[k]):
            errors.append(f"{k} must start with / or ~/ and include a directory")
    projects = answers.get("jiraProjects", [])
    if not isinstance(projects, list) or not all(nonempty(key) for key in projects):
        errors.append("jiraProjects must be a list of project keys")
    dc = answers.get("devCheck")
    if dc is not None:
        if not isinstance(dc, dict) or not nonempty(dc.get("host")) or not re.fullmatch(r"[a-zA-Z0-9:][a-zA-Z0-9_.:%-]*", dc["host"]):
            errors.append("devCheck needs at least { host = ..., port = ... }")
        elif type(dc.get("port", 22)) is not int or not 1 <= dc.get("port", 22) <= 65535:
            errors.append("devCheck.port must be an integer between 1 and 65535")
        if isinstance(dc, dict):
            if set(dc) - {"host", "port", "name", "title", "vpn", "vpnService"}:
                errors.append("unknown devCheck field")
            for k in ("title", "name", "vpnService"):
                if k in dc and not nonempty(dc[k]):
                    errors.append(f"devCheck.{k} must be a non-empty string")
        vpn = (dc or {}).get("vpn") if isinstance(dc, dict) else None
        if vpn is not None:
            ids = {c["id"] for c in VPN_CLIENTS} | {"system", "none"}
            if not isinstance(vpn, dict) or not nonempty(vpn.get("client")) or vpn["client"] not in ids:
                errors.append("devCheck.vpn.client must be one of: " + ", ".join(sorted(ids)))
            elif set(vpn) - {"client", "service", "profile"}:
                errors.append("unknown VPN field, only client/service/profile are accepted")
            else:
                for k in ("service", "profile"):
                    if vpn.get(k) is not None and not nonempty(vpn[k]):
                        errors.append(f"devCheck.vpn.{k} must be a non-empty string")
                if vpn["client"] == "tunnelblick" and not nonempty(vpn.get("profile")):
                    errors.append("Tunnelblick requires a profile")
                if vpn["client"] in ("system", "wireguard", "openvpn") and not nonempty(vpn.get("service")):
                    errors.append("select a VPN service")
    hk = answers.get("hotkeys")
    if hk is not None:
        spec = re.compile(r"(?:(?:ctrl|alt|cmd|shift)\+)+(?:[a-z0-9.,;'/\\\[\]`=\-]|space|return|tab|escape|delete|forwarddelete|left|right|up|down|home|end|pageup|pagedown|padenter|f(?:[1-9]|1[0-9]|20))|f(?:[1-9]|1[0-9]|20)")
        if not isinstance(hk, dict):
            errors.append("hotkeys must be a table of id = \"spec\" | false")
        else:
            for k, v in hk.items():
                if not re.fullmatch(r"[a-zA-Z_][a-zA-Z0-9_.-]*", k):
                    errors.append("invalid shortcut id")
                if v is not False and (not isinstance(v, str) or not spec.fullmatch(v.lower())):
                    errors.append(f"hotkeys.{k}: use a spec like \"ctrl+alt+k\" or false")
    if answers.get("language") not in (None, "tr", "en"):
        errors.append('language must be "tr" or "en"')
    return errors


def render_block(answers):
    lines = [BEGIN]
    for k in sorted(answers):
        lines.append(f"  {k} = {lua(answers[k], 2)},")
    lines.append(END)
    return "\n".join(lines)


def merge(text, block, keys):
    """Put `block` into the config text. Hand-written lines that set the same keys are commented out
    so the managed value wins visibly instead of silently (a later duplicate key would win in Lua)."""
    notes = []
    if "nimbstia:setup:" in text:
        markers = r"^[ \t]*-- nimbstia:setup:begin.*?^[ \t]*-- nimbstia:setup:end[^\n]*"
        if text.count("nimbstia:setup:begin") != 1 or text.count("nimbstia:setup:end") != 1 or not re.search(markers, text, re.S | re.M):
            raise ValueError("incomplete setup markers; config left unchanged")
        text = re.sub(markers, lambda _: block, text, count=1, flags=re.S | re.M)
    else:
        if not text.strip() or re.fullmatch(r"\s*return\s*\{\s*\}\s*", text):
            text = "return {\n}\n"
        m = re.search(r"^\s*return\s*\{[ \t]*(?:--[^\n]*)?\n", text, re.M)
        if not m:
            raise ValueError("expected a multiline return table; config left unchanged")
        text = text[:m.end()] + block + "\n" + text[m.end():]
    out = []
    inside = False
    for line in text.split("\n"):
        if "nimbstia:setup:begin" in line:
            inside = True
        elif "nimbstia:setup:end" in line:
            inside = False
            out.append(line)
            continue
        if not inside:
            m = re.match(r"^(\s*)([A-Za-z_][A-Za-z0-9_]*)\s*=", line)
            if m and m.group(2) in keys and not line.lstrip().startswith("--"):
                # Never turn a partial table or an adjacent setting into a comment.
                value = line[m.end():].strip()
                if re.search(r",\s*(?:[A-Za-z_]\w*|\[.*?\])\s*=", value) and not value.startswith("{"):
                    raise ValueError(f"put {m.group(2)} on a separate line; config left unchanged")
                if value.startswith("{") and (value.count("{") != value.count("}") or re.search(r"}\s*,\s*[^-\s]", value)):
                    raise ValueError(f"cannot safely replace multiline {m.group(2)}; config left unchanged")
                if re.search(r"[,}]\s*(?:--.*)?$", value):
                    out.append(f"{m.group(1)}-- (set by setup above) {line.strip()}")
                    notes.append(f"commented out your own {m.group(2)}: the setup block sets it now")
                    continue
                raise ValueError(f"cannot safely replace {m.group(2)}; config left unchanged")
        out.append(line)
    return "\n".join(out), notes


def apply(path, dry):
    with open(path, encoding="utf-8") as f:
        answers = json.load(f)
    if not isinstance(answers, dict):
        sys.exit("answers.json must hold one JSON object")
    errors = validate(answers)
    if errors:
        print(json.dumps({"ok": False, "errors": errors}, ensure_ascii=False, indent=1))
        sys.exit(2)
    if os.path.isfile(CONFIG):
        with open(CONFIG, encoding="utf-8") as f:
            text = f.read()
    else:
        example = os.path.join(HS, "config.example.lua")
        text = open(example, encoding="utf-8").read() if os.path.isfile(example) else "return {\n}\n"
    try:
        new, notes = merge(text, render_block(answers), set(answers))
    except ValueError as err:
        sys.exit(str(err))
    if dry:
        print(new)
        return
    if os.path.isfile(CONFIG):
        shutil.copyfile(CONFIG, CONFIG + ".bak")
    atomic_write(CONFIG, new)
    print(json.dumps({"ok": True, "file": CONFIG, "backup": CONFIG + ".bak" if os.path.isfile(CONFIG + ".bak") else None,
                      "keys": sorted(answers), "notes": notes}, ensure_ascii=False, indent=1))


# ---------------------------------------------------------------- Claude Code status line bridge

def atomic_write(path, text):
    """Stage beside the destination, preserving symlinks and replacing only a complete file."""
    path = os.path.realpath(path)
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.replace(tmp, path)
    finally:
        if os.path.exists(tmp):
            os.unlink(tmp)


def statusline():
    """Point Claude Code's status line at scripts/nimbstia-statusline.sh. An existing status line keeps
    working: its command is saved and the bridge runs it after saving the usage numbers."""
    script = os.path.join(HS, "scripts", "nimbstia-statusline.sh")
    settings_path = os.path.join(HOME, ".claude", "settings.json")
    os.makedirs(os.path.dirname(settings_path), exist_ok=True)
    data = {}
    if os.path.isfile(settings_path):
        with open(settings_path, encoding="utf-8") as f:
            data = json.load(f)
        if not isinstance(data, dict):
            sys.exit("Expected a JSON object; Claude settings left unchanged")
    prev = data.get("statusLine") if isinstance(data.get("statusLine"), dict) else None
    command = prev.get("command") if prev else None
    if data.get("statusLine") is not None and (not isinstance(command, str) or not command.strip()):
        sys.exit("Unsupported statusLine; Claude settings left unchanged")
    if command and "nimbstia-statusline" in command:
        print(json.dumps({"ok": True, "changed": False, "note": "already installed"}))
        return
    if os.path.isfile(settings_path):
        shutil.copyfile(settings_path, settings_path + ".nimbstia.bak")
    chain = os.path.join(HOME, ".claude", "nimbstia-statusline.chain")
    atomic_write(chain, command or "")
    data["statusLine"] = {"type": "command", "command": shlex.quote(script)}
    if prev and "padding" in prev:
        data["statusLine"]["padding"] = prev["padding"]
    atomic_write(settings_path, json.dumps(data, indent=2, ensure_ascii=False) + "\n")
    print(json.dumps({"ok": True, "changed": True, "settings": settings_path,
                      "backup": settings_path + ".nimbstia.bak" if os.path.isfile(settings_path + ".nimbstia.bak") else None,
                      "chainedPrevious": bool(prev and prev.get("command"))}, ensure_ascii=False))


def main(argv):
    if len(argv) < 2 or argv[1] not in ("detect", "apply", "statusline"):
        print(__doc__.strip())
        return 1
    if argv[1] == "detect":
        print(json.dumps(detect(), ensure_ascii=False, indent=1))
    elif argv[1] == "apply":
        if len(argv) < 3:
            sys.exit("usage: setup.py apply answers.json [--dry-run]")
        apply(argv[2], "--dry-run" in argv)
    else:
        statusline()
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
