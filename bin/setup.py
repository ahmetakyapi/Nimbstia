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
import os
import platform
import plistlib
import re
import shutil
import subprocess
import sys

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
    if len(clients) == 1:
        c = clients[0]
        suggestion = {"client": c["id"], "service": c["services"][0] if c["services"] else None}
    elif not clients and len(builtin) == 1:
        suggestion = {"client": "system", "service": builtin[0]}
    return {"services": services, "clients": clients, "builtinServices": builtin, "suggestion": suggestion}


def detect_claude():
    claude = shutil.which("claude") or first_file([os.path.join(HOME, ".claude/local/claude"),
                                                   "/opt/homebrew/bin/claude", "/usr/local/bin/claude"])
    settings_path = os.path.join(HOME, ".claude", "settings.json")
    status_line = None
    if os.path.isfile(settings_path):
        try:
            with open(settings_path, encoding="utf-8") as f:
                sl = (json.load(f) or {}).get("statusLine")
            if isinstance(sl, dict):
                status_line = sl.get("command")
        except (OSError, ValueError):
            status_line = "unreadable"
    ours = bool(status_line and "nimbstia-statusline" in status_line)
    return {
        "cli": claude,
        "stateFile": os.path.isfile(os.path.join(HOME, ".claude.json")),
        "settingsFile": os.path.isfile(settings_path),
        "statusLine": status_line,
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

IDENT = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")
ALLOWED = {
    "language", "jiraBase", "jiraProjects", "devCheck", "githubOrg", "screenshotDir", "recordingDir",
    "updateCheck", "saverIdleMinutes", "batteryClamshell", "awakeRemindHours", "awakeBatteryFloor",
    "awakeMaxHours", "diskCareDays", "diskLowGB", "hotkeys", "recordMaxMinutes",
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
            key = k if IDENT.match(k) else "[" + json.dumps(k) + "]"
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
    dc = answers.get("devCheck")
    if dc is not None:
        if not isinstance(dc, dict) or not dc.get("host"):
            errors.append("devCheck needs at least { host = ..., port = ... }")
        elif not isinstance(dc.get("port", 22), int):
            errors.append("devCheck.port must be a number")
        vpn = (dc or {}).get("vpn") if isinstance(dc, dict) else None
        if vpn is not None:
            ids = {c["id"] for c in VPN_CLIENTS} | {"system", "none"}
            if not isinstance(vpn, dict) or vpn.get("client") not in ids:
                errors.append("devCheck.vpn.client must be one of: " + ", ".join(sorted(ids)))
    hk = answers.get("hotkeys")
    if hk is not None:
        spec = re.compile(r"^((ctrl|alt|cmd|shift|fn)\+)*[a-z0-9.,;'/\\\[\]`=\-]+$|^((ctrl|alt|cmd|shift|fn)\+)*(space|return|tab|escape|delete|left|right|up|down|f\d{1,2})$")
        if not isinstance(hk, dict):
            errors.append("hotkeys must be a table of id = \"spec\" | false")
        else:
            for k, v in hk.items():
                if v is not False and (not isinstance(v, str) or not spec.match(v)):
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
    if "nimbstia:setup:begin" in text:
        text = re.sub(r"[ \t]*-- nimbstia:setup:begin.*?-- nimbstia:setup:end[^\n]*", block, text, count=1, flags=re.S)
    else:
        m = re.search(r"return\s*\{[^\n]*\n", text)
        if not m:
            text = "return {\n" + block + "\n}\n"
            return text, notes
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
                if line.rstrip().endswith(",") or line.rstrip().endswith("}"):
                    out.append(f"{m.group(1)}-- (set by setup above) {line.strip()}")
                    notes.append(f"commented out your own {m.group(2)}: the setup block sets it now")
                    continue
                notes.append(f"{m.group(2)} is also set by hand below the block over several lines; remove one of them")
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
    new, notes = merge(text, render_block(answers), set(answers))
    if dry:
        print(new)
        return
    if os.path.isfile(CONFIG):
        shutil.copyfile(CONFIG, CONFIG + ".bak")
    with open(CONFIG, "w", encoding="utf-8") as f:
        f.write(new)
    print(json.dumps({"ok": True, "file": CONFIG, "backup": CONFIG + ".bak" if os.path.isfile(CONFIG + ".bak") else None,
                      "keys": sorted(answers), "notes": notes}, ensure_ascii=False, indent=1))


# ---------------------------------------------------------------- Claude Code status line bridge

def statusline():
    """Point Claude Code's status line at scripts/nimbstia-statusline.sh. An existing status line keeps
    working: its command is saved and the bridge runs it after saving the usage numbers."""
    script = os.path.join(HS, "scripts", "nimbstia-statusline.sh")
    settings_path = os.path.join(HOME, ".claude", "settings.json")
    os.makedirs(os.path.dirname(settings_path), exist_ok=True)
    data = {}
    if os.path.isfile(settings_path):
        with open(settings_path, encoding="utf-8") as f:
            data = json.load(f) or {}
        shutil.copyfile(settings_path, settings_path + ".nimbstia.bak")
    prev = data.get("statusLine") if isinstance(data.get("statusLine"), dict) else None
    if prev and "nimbstia-statusline" in str(prev.get("command", "")):
        print(json.dumps({"ok": True, "changed": False, "note": "already installed"}))
        return
    chain = os.path.join(HOME, ".claude", "nimbstia-statusline.chain")
    if prev and prev.get("command"):
        with open(chain, "w", encoding="utf-8") as f:
            f.write(prev["command"])
    data["statusLine"] = {"type": "command", "command": script}
    if prev and "padding" in prev:
        data["statusLine"]["padding"] = prev["padding"]
    with open(settings_path, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
        f.write("\n")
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
