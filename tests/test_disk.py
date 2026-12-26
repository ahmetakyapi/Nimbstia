"""Disk Temizliği (bin/disk-scan.py) on a temporary home: what is offered, what is cleaned and what it says."""
import importlib.util
import json
import os
import shutil
import tempfile
import time
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "bin/disk-scan.py"
OLD = time.time() - 200 * 86400


class Disk(unittest.TestCase):
    def setUp(self):
        self.home = Path(tempfile.mkdtemp()).resolve()
        self.addCleanup(shutil.rmtree, self.home, True)
        before = os.environ["HOME"]
        os.environ["HOME"] = str(self.home)
        self.addCleanup(os.environ.__setitem__, "HOME", before)
        spec = importlib.util.spec_from_file_location("disk_scan", SCRIPT)
        self.d = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(self.d)
        self.d.changed = lambda st: st.st_mtime  # utime() can set every date but ctime
        self.d.MIN_BYTES = self.d.DOWNLOAD_MIN = self.d.INSTALLER_MIN = self.d.OTHER_MIN = 1
        (self.home / ".Trash").mkdir()

    def put(self, rel, text="x" * 9000, when=None):
        p = self.home / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(text)
        if when:
            os.utime(p, (when, when))
        return p

    def age(self, rel):
        for root, dirs, files in os.walk(self.home / rel, topdown=False):
            for n in files + dirs + [""]:
                os.utime(os.path.join(root, n), (OLD, OLD))

    def scan(self):
        return {i["id"]: i for i in self.d.scan()["items"]}

    def test_bin_is_emptied_before_anything_moves_into_it(self):
        old = self.put("Downloads/old.zip", when=OLD)
        self.put(".Trash/junk")
        order, run = [], self.d.subprocess.run

        def fake(cmd, **kw):
            # /usr/bin/trash ignores $HOME: on a Mac the real one would fill the Trash of whoever runs the tests
            if cmd[0] == "/usr/bin/trash":
                return shutil.move(cmd[1], self.home / ".Trash")
            if cmd[0] != "/usr/bin/osascript":
                return run(cmd, **kw)
            order.append("bin")
            for f in (self.home / ".Trash").iterdir():
                f.unlink()
        self.d.subprocess.run = fake
        self.addCleanup(setattr, self.d.subprocess, "run", run)
        ids = list(self.scan())
        self.assertEqual(ids[-1], "bin")
        self.assertTrue(self.d.clean(ids)["ok"])
        self.assertEqual(order, ["bin"])
        self.assertFalse(old.exists())
        self.assertTrue((self.home / ".Trash/old.zip").exists(), "the download was promised a place in the Trash")

    def test_project_with_recent_work_deep_inside_is_not_stale(self):
        for name in ("busy", "committed", "idle"):
            self.put(f"Projects/{name}/node_modules/x/index.js")
            self.put(f"Projects/{name}/src/app/page/deep.tsx")
            self.put(f"Projects/{name}/.git/logs/HEAD")
            self.age(f"Projects/{name}")
        now = time.time()
        os.utime(self.home / "Projects/busy/src/app/page/deep.tsx", (now, now))
        os.utime(self.home / "Projects/committed/.git/logs/HEAD", (now, now))
        found = [i["title"] for i in self.scan().values() if i["kind"] == "deps"]
        self.assertEqual(found, ["idle · node_modules"])
        # worked on after the scan: left alone, and said so
        os.utime(self.home / "Projects/idle/src/app/page/deep.tsx", (now, now))
        res = self.d.clean([f"deps:{self.home}/Projects/idle"])
        self.assertTrue((self.home / "Projects/idle/node_modules/x/index.js").exists())
        self.assertFalse(res["ok"])

    def test_folder_with_a_new_file_deep_inside_is_not_an_old_download(self):
        for name in ("busy", "idle"):
            self.put(f"Downloads/{name}/dist/deep/a.bin")
            self.age(f"Downloads/{name}")
        now = time.time()
        os.utime(self.home / "Downloads/busy/dist/deep/a.bin", (now, now))
        found = [p for i in self.scan().values() if i["kind"] == "trash" for p in i["paths"]]
        self.assertEqual(found, [f"{self.home}/Downloads/idle"])
        # used after the scan: left alone, and said so
        os.utime(self.home / "Downloads/idle/dist/deep/a.bin", (now, now))
        self.assertFalse(self.d.clean([i["id"] for i in self.scan_file() if i["kind"] == "trash"])["ok"])
        self.assertTrue((self.home / "Downloads/idle/dist/deep/a.bin").exists())

    def test_archive_unpacked_today_is_not_an_old_download(self):
        self.put("Downloads/old-dates/a.bin")
        self.age("Downloads/old-dates")
        self.d.changed = lambda st: max(st.st_mtime, st.st_ctime)
        self.assertEqual(self.d.old_downloads(), [])

    def test_everything_a_stale_project_can_make_again_goes_in_one_row(self):
        for name in ("mono", "live"):
            self.put(f"Projects/{name}/.git/HEAD")
            self.put(f"Projects/{name}/packages/web/package.json")
            self.put(f"Projects/{name}/packages/web/node_modules/x/index.js")
            self.put(f"Projects/{name}/packages/web/.next/cache/a")
            self.put(f"Projects/{name}/core/Cargo.toml")
            self.put(f"Projects/{name}/core/target/debug/a")
            self.put(f"Projects/{name}/docs/target/notes.md")      # no Cargo.toml: somebody's own folder
            self.put(f"Projects/{name}/docs/venv/notes.md")
            self.age(f"Projects/{name}")
        now = time.time()
        for rel in ("Projects/live/.git/HEAD", "Projects/live/packages/web/package.json", "Projects/live/core/Cargo.toml"):
            os.utime(self.home / rel, (now, now))
        deps = [i for i in self.scan().values() if i["kind"] == "deps"]
        self.assertEqual([i["title"] for i in deps], ["mono · target, .next, node_modules"])
        self.assertTrue(self.d.clean([deps[0]["id"]])["ok"], "all three, although each deletion changes the project's dates")
        web, mono = self.home / "Projects/mono/packages/web", self.home / "Projects/mono"
        self.assertEqual([p.name for p in web.iterdir()], ["package.json"])
        self.assertFalse((mono / "core/target").exists())
        self.assertTrue((mono / "docs/target/notes.md").exists() and (mono / "docs/venv/notes.md").exists())
        self.assertTrue((self.home / "Projects/live/core/target/debug/a").exists())

    def test_caches_no_rule_knows_are_offered_but_never_selected(self):
        self.put("Library/Caches/com.example.big/a")
        self.put("Library/Caches/com.apple.Safari/a")
        self.put("Library/Caches/Google/Chrome/a")
        self.put("Library/Caches/Google/Other/a")
        self.put("Library/Application Support/Slack/Cache/a")
        keep = self.put("Library/Application Support/Slack/storage/messages")
        found = self.scan()
        self.assertEqual(set(found) - {"bin"}, {"chrome", "app:Slack", "cache:com.example.big"})
        self.assertFalse(any(i["on"] for i in found.values()))
        self.assertTrue(self.d.clean(["app:Slack", "cache:com.example.big"])["ok"])
        self.assertTrue(keep.exists())
        self.assertFalse((self.home / "Library/Caches/com.example.big/a").exists())
        self.assertTrue((self.home / "Library/Caches/com.apple.Safari/a").exists())

    def test_stored_scan_cannot_widen_what_may_go(self):
        keep = [self.put("Library/Application Support/Slack/storage/a"), self.put("Library/Caches/com.apple.x/a"),
                self.put("Projects/p/src/a", when=OLD)]
        self.scan()
        items = [{"id": str(n), "kind": k, "paths": [str(f.parent)], "bytes": 1, "on": False, "project": str(self.home / "Projects/p")}
                 for n, (k, f) in enumerate(zip(("cache", "cache", "deps"), keep))]
        Path(self.d.CACHE_FILE).write_text(json.dumps({"items": items}))
        self.assertEqual(len(self.d.clean(["0", "1", "2"])["failed"]), 3)
        self.assertTrue(all(f.exists() for f in keep))

    def test_installer_is_old_sooner(self):
        when = time.time() - 20 * 86400
        self.put("Downloads/App.dmg", when=when)
        self.put("Downloads/film.mov", when=when)
        self.assertEqual([i["title"] for i in self.scan().values() if i["kind"] == "trash"], ["App.dmg"])

    def scan_file(self):
        return json.loads(Path(self.d.CACHE_FILE).read_text())["items"]

    def test_unknown_size_is_not_success(self):
        self.put(".npm/_cacache/big")
        self.scan()
        du, clear = self.d.du, self.d.clear_contents
        self.addCleanup(setattr, self.d, "du", du)
        self.addCleanup(setattr, self.d, "clear_contents", clear)
        self.d.du, self.d.clear_contents = lambda path, unknown=0: unknown, lambda path: None
        self.assertEqual(self.d.clean(["npm"])["failed"], ["npm"])

    def test_cache_that_stays_is_reported(self):
        f = self.put(".npm/_cacache/big")
        self.scan()
        remove = self.d.os.remove
        self.d.os.remove = lambda p: (_ for _ in ()).throw(PermissionError(p))
        try:
            res = self.d.clean(["npm"])
        finally:
            self.d.os.remove = remove
        self.assertTrue(f.exists())
        self.assertEqual((res["ok"], res["failed"]), (False, ["npm"]))
        self.assertIn("npm", [i["id"] for i in json.loads(Path(self.d.CACHE_FILE).read_text())["items"]])
        self.assertTrue(self.d.clean(["npm"])["ok"])
        self.assertFalse(f.exists())


if __name__ == "__main__":
    unittest.main()
