#!/usr/bin/env python3
"""Disk cleanup suggestions for the Nimbstia hub (Disk Temizliği), printed as one JSON object.

  disk-scan.py                 scan, print the suggestions and keep them in CACHE_FILE
  disk-scan.py --clean ID...   clean the given suggestions of the last scan, print what was freed

Every suggestion is one of four kinds:
  cache   regenerable caches (package managers, build caches, updater leftovers, browser caches):
          the folder's contents are deleted; the tool rebuilds them when it needs them. Big folders in
          ~/Library/Caches that no rule here knows are offered too, never selected.
  trash   old, large files and used installers in Downloads: moved to the Trash (reversible).
  deps    what a project can make again (node_modules, .next, Rust's target, .venv …), of projects not touched
          for STALE_DAYS: deleted, an install or a build brings it back.
  bin     the Trash itself: emptied through Finder. The only permanent one; the hub asks twice.

--clean never takes a path from its caller: it re-reads its own last scan and re-checks every path
against the rules below before touching it, so a page can only pick ids, never paths.
"""
import json
import os
import shutil
import stat
import subprocess
import sys
import time

HOME = os.path.expanduser("~")
CACHE_FILE = os.path.join(HOME, "Library/Caches/nimbstia/disk-scan.json")
MIN_BYTES = 50 * 1024 ** 2          # smaller suggestions are not worth a row
DOWNLOAD_MIN = 100 * 1024 ** 2      # a Downloads item must be this big…
DOWNLOAD_DAYS = 30                  # …and untouched this long
INSTALLERS = (".dmg", ".pkg", ".iso", ".xip")
INSTALLER_MIN = 50 * 1024 ** 2      # an installer has done its work much sooner than other downloads
INSTALLER_DAYS = 14
OTHER_MIN = 200 * 1024 ** 2         # a cache no rule knows by name must be this big
STALE_DAYS = 60                     # projects untouched this long
PROJECT_ROOTS = ["Projects", "Desktop/Projects", "Developer", "code", "dev", "src", "repos", "workspace", "GitHub", "Sites"]
DU_TIMEOUT = 120

H = lambda p: os.path.join(HOME, p)

# id, title, note, path (contents are deleted), selected by default
CACHES = [
    ("npm", "npm Önbelleği", "Paketler gerekince yeniden iner", H(".npm/_cacache"), True),
    ("uv", "uv Önbelleği", "Python paketleri gerekince yeniden iner", H(".cache/uv"), True),
    ("pip", "pip Önbelleği", "Python paketleri gerekince yeniden iner", H("Library/Caches/pip"), True),
    ("brew", "Homebrew İndirmeleri", "Kurulmuş paketlerin eski indirmeleri", H("Library/Caches/Homebrew"), True),
    ("yarn", "Yarn Önbelleği", "Paketler gerekince yeniden iner", H("Library/Caches/Yarn"), True),
    ("swc", "Next.js Derleyici Önbelleği", "İlk derlemede yeniden oluşur", H("Library/Caches/next-swc"), True),
    ("go", "Go Derleme Önbelleği", "İlk derlemede yeniden oluşur", H("Library/Caches/go-build"), True),
    ("xcode", "Xcode Derleme Artıkları", "DerivedData: ilk derlemede yeniden oluşur", H("Library/Developer/Xcode/DerivedData"), True),
    ("ccache", "Derleme Önbelleği (ccache)", "İlk derlemede yeniden oluşur", H("Library/Caches/ccache"), True),
    ("cargo", "Cargo İndirmeleri", "Paketler gerekince yeniden iner", H(".cargo/registry/cache"), True),
    ("bun", "Bun Önbelleği", "Paketler gerekince yeniden iner", H(".bun/install/cache"), True),
    ("nodegyp", "node-gyp Önbelleği", "Paketler gerekince yeniden iner", H("Library/Caches/node-gyp"), True),
    ("tsc", "TypeScript Önbelleği", "Paketler gerekince yeniden iner", H("Library/Caches/typescript"), True),
    ("electron", "Electron İndirmeleri", "Paketler gerekince yeniden iner", H("Library/Caches/electron"), True),
    ("ebuilder", "electron-builder Önbelleği", "Paketler gerekince yeniden iner", H("Library/Caches/electron-builder"), True),
    ("pods", "CocoaPods Önbelleği", "Paketler gerekince yeniden iner", H("Library/Caches/CocoaPods"), True),
    ("swiftpm", "Swift Paket Önbelleği", "Paketler gerekince yeniden iner", H("Library/Caches/org.swift.swiftpm"), True),
    ("simcache", "Simülatör Önbelleği", "Simülatör açılınca yeniden oluşur", H("Library/Developer/CoreSimulator/Caches"), True),
    # an install step brings these back, not the tool by itself: never selected
    ("npx", "npx Paketleri", "npx ile çalışan araçlar bir sonraki açılışta yeniden iner", H(".npm/_npx"), False),
    ("pnpm", "pnpm Deposu", "Projeler çalışmaya devam eder; yeni kurulumda paketler yeniden iner", H("Library/pnpm/store"), False),
    ("gradle", "Gradle Önbelleği", "İlk derlemede yeniden iner", H(".gradle/caches"), False),
    ("playwright", "Playwright Tarayıcıları", "npx playwright install ile geri gelir", H("Library/Caches/ms-playwright"), False),
    ("puppeteer", "Puppeteer Tarayıcıları", "npx puppeteer browsers install ile geri gelir", H(".cache/puppeteer"), False),
    ("cypress", "Cypress Sürümleri", "npx cypress install ile geri gelir", H("Library/Caches/Cypress"), False),
    ("hf", "Hugging Face Modelleri", "İndirilmiş yapay zekâ modelleri; gerekince yeniden iner", H(".cache/huggingface/hub"), False),
    ("devsupport", "iOS Aygıt Destek Dosyaları", "iPhone yeniden bağlanınca Xcode kopyalar", H("Library/Developer/Xcode/iOS DeviceSupport"), False),
    ("chrome", "Chrome Önbelleği", "Oturumlar ve geçmiş kalır; siteler ilk açılışta biraz yavaş yüklenir", H("Library/Caches/Google/Chrome"), False),
    ("opera", "Opera GX Önbelleği", "Oturumlar ve geçmiş kalır", H("Library/Caches/com.operasoftware.OperaGX"), False),
    ("brave", "Brave Önbelleği", "Oturumlar ve geçmiş kalır", H("Library/Caches/BraveSoftware"), False),
    ("firefox", "Firefox Önbelleği", "Oturumlar ve geçmiş kalır", H("Library/Caches/Firefox"), False),
    ("edge", "Edge Önbelleği", "Oturumlar ve geçmiş kalır", H("Library/Caches/Microsoft Edge"), False),
    ("arc", "Arc Önbelleği", "Oturumlar ve geçmiş kalır", H("Library/Caches/Arc"), False),
]
CACHE_PATHS = {c[3] for c in CACHES}
REVIEW = {"npx", "pnpm", "gradle", "playwright", "puppeteer", "cypress", "hf", "devsupport"}
# Chromium-based apps (Slack, Discord, VS Code, …) keep their caches in Application Support, next to real data:
# only these folders, by name, directly in the app's own folder.
APP_CACHE_DIRS = ("Cache", "Code Cache", "GPUCache", "CachedData", "CachedExtensionVSIXs")


def du(path, unknown=0):
    """Size in bytes (allocated blocks, like Finder), `unknown` when unreadable or too slow."""
    try:
        out = subprocess.run(["/usr/bin/du", "-sk", path], capture_output=True, text=True, timeout=DU_TIMEOUT).stdout
        return int(out.split()[0]) * 1024 if out.strip() else unknown
    except (subprocess.TimeoutExpired, ValueError, IndexError, OSError):
        return unknown


def shipit():
    """Updater leftovers: ~/Library/Caches/*.ShipIt (VS Code, Slack, … keep old update bundles here)."""
    base = H("Library/Caches")
    try:
        names = sorted(n for n in os.listdir(base) if n.endswith(".ShipIt"))
    except OSError:
        return []
    return [os.path.join(base, n) for n in names]


def app_caches():
    """[(app folder name, [its cache folders])] for the apps that keep them in Application Support."""
    base, out = H("Library/Application Support"), []
    try:
        apps = sorted(e.name for e in os.scandir(base) if e.is_dir(follow_symlinks=False))
    except OSError:
        return out
    for a in apps:
        found = [p for p in (os.path.join(base, a, n) for n in APP_CACHE_DIRS) if os.path.isdir(p) and not os.path.islink(p)]
        if found:
            out.append((a, found))
    return out


def other_cache(path):
    """A folder in ~/Library/Caches that no other rule covers. macOS's own and Nimbstia's stay out."""
    name = os.path.basename(path)
    return (os.path.dirname(path) == H("Library/Caches") and os.path.isdir(path) and not os.path.islink(path)
            and not name.lower().startswith(("com.apple.", "apple", ".", "nimbstia", "cloudkit", "org.hammerspoon"))
            and not name.endswith(".ShipIt") and not any(c == path or c.startswith(path + os.sep) for c in CACHE_PATHS))


def other_caches():
    """[(path, bytes)], measured in one walk."""
    try:
        text = subprocess.run(["/usr/bin/du", "-k", "-d", "1", H("Library/Caches")], capture_output=True, text=True,
                              errors="replace", timeout=DU_TIMEOUT).stdout
    except (subprocess.TimeoutExpired, OSError):
        return []
    out = []
    for line in text.splitlines():
        kb, _, path = line.partition("\t")
        if kb.strip().isdigit() and int(kb) * 1024 >= OTHER_MIN and other_cache(path):
            out.append((path, int(kb) * 1024))
    return out


def app_name(folder):
    """com.spotify.client -> Spotify, asked of Spotlight; the folder's own name when it does not know."""
    if folder.count(".") < 2 or "'" in folder or "\\" in folder:
        return folder
    try:
        out = subprocess.run(["/usr/bin/mdfind", f"kMDItemCFBundleIdentifier == '{folder}'"], capture_output=True, text=True,
                             timeout=5).stdout.splitlines()
    except (subprocess.SubprocessError, OSError):
        return folder
    return next((os.path.basename(p)[:-4] for p in out if p.endswith(".app")), folder)


GENERATED = {"node_modules", ".next", ".git", ".turbo", "dist", "build"}


# Folders a project makes again, and the file beside (or in) them that proves what they are.
ARTIFACTS = {
    "node_modules": (),
    ".next": ("package.json",), ".nuxt": ("package.json",), ".svelte-kit": ("package.json",), ".turbo": ("package.json",),
    ".parcel-cache": ("package.json",), ".angular": ("package.json",),
    "target": ("Cargo.toml",),
    ".build": ("Package.swift",),
    ".venv": ("requirements.txt", "pyproject.toml", "uv.lock", "Pipfile"),
    "venv": ("requirements.txt", "pyproject.toml", "uv.lock", "Pipfile"),
}


def artifact(parent, name):
    proof = ARTIFACTS.get(name)
    if proof is None or name in (".venv", "venv") and not os.path.isfile(os.path.join(parent, name, "pyvenv.cfg")):
        return False
    return not proof or any(os.path.isfile(os.path.join(parent, f)) for f in proof)


def artifacts_in(project, depth=4):
    """Every such folder of a project, packages of a monorepo included; nothing inside one is looked at."""
    out, stack = [], [(project, 0)]
    while stack:
        d, lvl = stack.pop()
        try:
            entries = [e for e in os.scandir(d) if e.is_dir(follow_symlinks=False) and e.name != ".git"]
        except OSError:
            continue
        for e in entries:
            if artifact(d, e.name):
                out.append(e.path)
            elif lvl < depth:
                stack.append((e.path, lvl + 1))
    return sorted(out, key=lambda p: (p.count(os.sep), p))


def touched_since(path, cutoff, limit=50000, skip=GENERATED):
    """Was anything of this project changed after cutoff? Its files at any depth, and git (a commit, a checkout).
    Stops at the first answer. A project too big to read to the end counts as touched: never offer what we do not know."""
    for g in ("logs/HEAD", "HEAD", "index"):
        try:
            if os.stat(os.path.join(path, ".git", g)).st_mtime >= cutoff:
                return True
        except OSError:
            pass
    stack, seen = [path], 0
    while stack:
        d = stack.pop()
        try:
            for e in os.scandir(d):
                seen += 1
                if seen > limit:
                    return True
                if e.name in skip or skip and e.name in ARTIFACTS and artifact(d, e.name):
                    continue
                if e.stat(follow_symlinks=False).st_mtime >= cutoff:
                    return True
                if e.is_dir(follow_symlinks=False):
                    stack.append(e.path)
        except OSError:
            return True
    return False


def project_roots():
    seen, roots = set(), []
    for r in PROJECT_ROOTS:
        p = os.path.realpath(H(r))
        if os.path.isdir(p) and p not in seen:
            seen.add(p)
            roots.append(p)
    return roots


def stale_projects():
    """[(project, [folders it can make again])] of projects (up to three levels under a root) untouched for STALE_DAYS."""
    out, cutoff = [], time.time() - STALE_DAYS * 86400
    for root in project_roots():
        stack = [(root, 0)]
        while stack:
            d, lvl = stack.pop()
            try:
                entries = [e for e in os.scandir(d) if e.is_dir(follow_symlinks=False)]
            except OSError:
                continue
            made = any(artifact(d, e.name) for e in entries)
            if made or (lvl > 0 and os.path.lexists(os.path.join(d, ".git"))):
                if not touched_since(d, cutoff):
                    found = artifacts_in(d)
                    if found:
                        out.append((d, found))
                    continue
                if made:
                    continue  # a project's own subfolders are not separate projects
            if lvl < 3:
                for e in entries:
                    if not e.name.startswith("."):
                        stack.append((e.path, lvl + 1))
    return out


def changed(st):
    """When the content or the entry itself changed. An archive unpacked today brings its old dates along; only
    ctime tells that it is new here."""
    return max(st.st_mtime, st.st_ctime)


def installer(path):
    return path.lower().endswith(INSTALLERS) and os.path.isfile(path)


def unused_download(path):
    """Not opened or changed for DOWNLOAD_DAYS (an installer: INSTALLER_DAYS). A folder's own dates say nothing about the files deep inside it."""
    cutoff = time.time() - (INSTALLER_DAYS if installer(path) else DOWNLOAD_DAYS) * 86400
    st = os.stat(path, follow_symlinks=False)
    if stat.S_ISDIR(st.st_mode):  # its access date changes when it is only listed, by this scan too
        return changed(st) < cutoff and not touched_since(path, cutoff, skip=())
    return max(changed(st), st.st_atime) < cutoff


def old_downloads():
    base, out = H("Downloads"), []
    try:
        entries = list(os.scandir(base))
    except OSError:
        return out
    for e in entries:
        if e.name.startswith(".") or e.is_symlink():
            continue
        try:
            if unused_download(e.path):
                out.append(e.path)
        except OSError:
            continue
    return out


def scan():
    items = []
    for cid, title, note, path, on in CACHES:
        if os.path.isdir(path):
            size = du(path)
            if size >= MIN_BYTES:
                items.append({"id": cid, "group": "safe", "kind": "cache", "title": title, "note": note,
                              "paths": [path], "bytes": size, "on": on})
                if cid in REVIEW:
                    items[-1]["group"] = "review"
    ships = shipit()
    size = sum(du(p) for p in ships)
    if size >= MIN_BYTES:
        items.append({"id": "shipit", "group": "safe", "kind": "cache", "title": "Uygulama Güncelleme Artıkları",
                      "note": "Güncelleme sonrası kalan eski kurulum dosyaları", "paths": ships, "bytes": size, "on": True})
    for name, paths in app_caches():
        size = sum(du(p) for p in paths)
        if size >= MIN_BYTES:
            items.append({"id": "app:" + name, "group": "safe", "kind": "cache", "title": name + " Önbelleği",
                          "note": "Oturumun ve verilerin kalır; önce uygulamayı kapatman iyi olur", "paths": paths,
                          "bytes": size, "on": False})
    for p, size in other_caches():
        items.append({"id": "cache:" + os.path.basename(p), "group": "review", "kind": "cache",
                      "title": app_name(os.path.basename(p)) + " Önbelleği",
                      "note": "Library/Caches klasöründe; uygulama gerekince yeniden oluşturur", "paths": [p],
                      "bytes": size, "on": False})
    for proj, paths in stale_projects():
        size = sum(du(p) for p in paths)
        if size >= MIN_BYTES:
            names = list(dict.fromkeys(os.path.basename(p) for p in paths))
            back = "npm install ile geri gelir" if names == ["node_modules"] else "kurulum ya da derlemeyle geri gelir"
            items.append({"id": "deps:" + proj, "group": "review", "kind": "deps",
                          "title": os.path.basename(proj) + " · " + ", ".join(names),
                          "note": f"{STALE_DAYS}+ gündür dokunulmamış proje; {back}",
                          "project": proj, "paths": paths, "bytes": size, "on": False})
    for p in old_downloads():
        try:
            size = du(p) if os.path.isdir(p) else os.path.getsize(p)
        except OSError:
            continue
        inst = installer(p)
        if size >= (INSTALLER_MIN if inst else DOWNLOAD_MIN):
            items.append({"id": "dl:" + p, "group": "review", "kind": "trash", "title": os.path.basename(p),
                          "note": (f"Kurulum dosyası · {INSTALLER_DAYS}+ gündür açılmadı; Çöp Kutusu'na taşınır" if inst else
                                   f"İndirilenler · {DOWNLOAD_DAYS}+ gündür açılmadı; Çöp Kutusu'na taşınır"),
                          "paths": [p], "bytes": size, "on": False})
    trash = H(".Trash")
    tsize = du(trash) if os.access(trash, os.R_OK) else 0
    if tsize >= MIN_BYTES:
        items.append({"id": "bin", "group": "bin", "kind": "bin", "title": "Çöp Kutusu",
                      "note": "Kalıcı olarak silinir, geri alınamaz", "paths": [], "bytes": tsize, "on": False})
    items.sort(key=lambda x: ({"safe": 0, "review": 1, "bin": 2}[x["group"]], -x["bytes"]))
    st = shutil.disk_usage("/")
    res = {"at": int(time.time()), "items": items, "free": st.free, "total": st.total,
           "reclaim": sum(i["bytes"] for i in items if i["on"]), "possible": sum(i["bytes"] for i in items)}
    os.makedirs(os.path.dirname(CACHE_FILE), exist_ok=True)
    with open(CACHE_FILE, "w") as f:
        json.dump(res, f)
    return res


# ---------------------------------------------------------------- clean

def allowed(item, path):
    """Re-check a path from the stored scan against the rule of its kind."""
    real = os.path.realpath(path)
    if real in (HOME, "/") or not real.startswith(HOME + os.sep) or os.path.islink(path):
        return False
    k = item.get("kind")
    if k == "cache":
        return (path in CACHE_PATHS or (os.path.dirname(path) == H("Library/Caches") and path.endswith(".ShipIt"))
                or other_cache(path) or (os.path.basename(path) in APP_CACHE_DIRS
                                         and os.path.dirname(os.path.dirname(path)) == H("Library/Application Support")))
    if k == "deps":
        roots = project_roots()
        proj = item.get("project") or os.path.dirname(real)
        return (artifact(os.path.dirname(real), os.path.basename(real)) and real.startswith(proj + os.sep)
                and any(proj.startswith(r + os.sep) or proj == r for r in roots)
                and not touched_since(proj, time.time() - STALE_DAYS * 86400))
    if k == "trash":
        return os.path.dirname(real) == os.path.realpath(H("Downloads")) and unused_download(real)
    return False


def clear_contents(path):
    for e in os.scandir(path):
        if e.is_dir(follow_symlinks=False):
            shutil.rmtree(e.path, ignore_errors=True)
        else:
            try:
                os.remove(e.path)
            except OSError:
                pass


def to_trash(path):
    """Move to the Trash; older macOS has no /usr/bin/trash, so there the item is renamed into ~/.Trash."""
    if os.path.exists("/usr/bin/trash"):
        subprocess.run(["/usr/bin/trash", path], check=True, timeout=120, capture_output=True)
        return
    base, ext = os.path.splitext(os.path.basename(path))
    dest, n = H(".Trash/" + base + ext), 2
    while os.path.lexists(dest):
        dest, n = H(f".Trash/{base} {n}{ext}"), n + 1
    os.rename(path, dest)


def remove(item, path):
    """Delete or move one path. False when most of it is still there (no permission, files in use)."""
    if item["kind"] == "trash":
        to_trash(path)
        return not os.path.lexists(path)
    before = du(path, None)
    if item["kind"] == "cache" and not path.endswith(".ShipIt"):
        clear_contents(path)
    else:
        shutil.rmtree(path, ignore_errors=True)
    if not os.path.exists(path):
        return True
    after = du(path, None)
    return before is not None and after is not None and after <= before / 2


def clean(ids):
    ids = sorted(ids, key=lambda c: c != "bin")  # the Trash first: what is moved there now must stay recoverable
    try:
        with open(CACHE_FILE) as f:
            last = json.load(f)
    except (OSError, ValueError):
        return {"ok": False, "error": "Önce tarama gerekli"}
    by_id = {i["id"]: i for i in last.get("items", [])}
    before = shutil.disk_usage("/").free
    done, failed = [], []
    for cid in ids:
        item = by_id.get(cid)
        if not item:
            failed.append(cid)
            continue
        try:
            if item["kind"] == "bin":
                subprocess.run(["/usr/bin/osascript", "-e", 'tell application "Finder" to empty trash'],
                               check=True, timeout=600, capture_output=True)
            else:
                # every path is checked before the first one goes: a deletion changes its project's own dates
                paths = [p for p in item["paths"] if os.path.exists(p)]
                if not all(allowed(item, p) for p in paths) or not all([remove(item, p) for p in paths]):
                    failed.append(cid)
                    continue
            done.append(cid)
        except (subprocess.SubprocessError, OSError):
            failed.append(cid)
    freed = max(0, shutil.disk_usage("/").free - before)
    # cleaned rows leave the stored scan, so the hub never offers them again
    last["items"] = [i for i in last["items"] if i["id"] not in done]
    last["reclaim"] = sum(i["bytes"] for i in last["items"] if i["on"])
    last["possible"] = sum(i["bytes"] for i in last["items"])
    st = shutil.disk_usage("/")
    last["free"], last["total"] = st.free, st.total
    with open(CACHE_FILE, "w") as f:
        json.dump(last, f)
    return {"ok": not failed, "done": done, "failed": failed, "freed": freed, "scan": last}


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--clean":
        print(json.dumps(clean(sys.argv[2:])))
    else:
        print(json.dumps(scan()))
