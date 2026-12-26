#!/usr/bin/env python3
"""Disk cleanup suggestions for the Nimbstia hub (Disk Temizliği), printed as one JSON object.

  disk-scan.py                 scan, print the suggestions and keep them in CACHE_FILE
  disk-scan.py --clean ID...   clean the given suggestions of the last scan, print what was freed

Every suggestion is one of three kinds:
  cache   regenerable caches (package managers, build caches, updater leftovers, browser caches):
          the folder's contents are deleted; the tool rebuilds them when it needs them.
  trash   old, large files in Downloads: moved to the Trash (reversible).
  deps    node_modules of projects not touched for STALE_DAYS: deleted, `npm install` brings them back.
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
STALE_DAYS = 60                     # node_modules of projects untouched this long
PROJECT_ROOTS = ["Projects", "Desktop/Projects", "Developer", "code", "dev"]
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
    ("chrome", "Chrome Önbelleği", "Oturumlar ve geçmiş kalır; siteler ilk açılışta biraz yavaş yüklenir", H("Library/Caches/Google/Chrome"), False),
    ("opera", "Opera GX Önbelleği", "Oturumlar ve geçmiş kalır", H("Library/Caches/com.operasoftware.OperaGX"), False),
    ("brave", "Brave Önbelleği", "Oturumlar ve geçmiş kalır", H("Library/Caches/BraveSoftware"), False),
    ("firefox", "Firefox Önbelleği", "Oturumlar ve geçmiş kalır", H("Library/Caches/Firefox"), False),
    ("arc", "Arc Önbelleği", "Oturumlar ve geçmiş kalır", H("Library/Caches/Arc"), False),
]
CACHE_PATHS = {c[3] for c in CACHES}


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


GENERATED = {"node_modules", ".next", ".git", ".turbo", "dist", "build"}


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
        try:
            for e in os.scandir(stack.pop()):
                seen += 1
                if seen > limit:
                    return True
                if e.name in skip:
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


def stale_deps():
    """node_modules folders (up to three levels under a project root) of projects untouched for STALE_DAYS."""
    out, cutoff = [], time.time() - STALE_DAYS * 86400
    for root in project_roots():
        stack = [(root, 0)]
        while stack:
            d, lvl = stack.pop()
            try:
                entries = list(os.scandir(d))
            except OSError:
                continue
            if any(e.name == "node_modules" and e.is_dir(follow_symlinks=False) for e in entries):
                if not touched_since(d, cutoff):
                    out.append(os.path.join(d, "node_modules"))
                continue  # a project's own subfolders are not separate projects
            if lvl < 3:
                for e in entries:
                    if e.is_dir(follow_symlinks=False) and not e.name.startswith("."):
                        stack.append((e.path, lvl + 1))
    return out


def changed(st):
    """When the content or the entry itself changed. An archive unpacked today brings its old dates along; only
    ctime tells that it is new here."""
    return max(st.st_mtime, st.st_ctime)


def unused_download(path):
    """Not opened or changed for DOWNLOAD_DAYS. A folder's own dates say nothing about the files deep inside it."""
    cutoff = time.time() - DOWNLOAD_DAYS * 86400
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
    ships = shipit()
    size = sum(du(p) for p in ships)
    if size >= MIN_BYTES:
        items.append({"id": "shipit", "group": "safe", "kind": "cache", "title": "Uygulama Güncelleme Artıkları",
                      "note": "Güncelleme sonrası kalan eski kurulum dosyaları", "paths": ships, "bytes": size, "on": True})
    for p in stale_deps():
        size = du(p)
        if size >= MIN_BYTES:
            proj = os.path.basename(os.path.dirname(p))
            items.append({"id": "deps:" + p, "group": "review", "kind": "deps", "title": proj + " · node_modules",
                          "note": f"{STALE_DAYS}+ gündür dokunulmamış proje; npm install ile geri gelir",
                          "paths": [p], "bytes": size, "on": False})
    for p in old_downloads():
        try:
            size = du(p) if os.path.isdir(p) else os.path.getsize(p)
        except OSError:
            continue
        if size >= DOWNLOAD_MIN:
            items.append({"id": "dl:" + p, "group": "review", "kind": "trash", "title": os.path.basename(p),
                          "note": f"İndirilenler · {DOWNLOAD_DAYS}+ gündür açılmadı; Çöp Kutusu'na taşınır",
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
        return path in CACHE_PATHS or (os.path.dirname(path) == H("Library/Caches") and path.endswith(".ShipIt"))
    if k == "deps":
        roots = project_roots()
        return (os.path.basename(real) == "node_modules" and any(real.startswith(r + os.sep) for r in roots)
                and not touched_since(os.path.dirname(real), time.time() - STALE_DAYS * 86400))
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
    if item["kind"] == "cache" and path in CACHE_PATHS:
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
            elif not all([allowed(item, p) and remove(item, p) for p in item["paths"] if os.path.exists(p)]):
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
