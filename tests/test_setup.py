"""Offline installer and Claude bridge checks. HOME and external commands are isolated."""
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
HELPER = ROOT / "bin/setup.py"
spec = importlib.util.spec_from_file_location("setup", HELPER)
setup = importlib.util.module_from_spec(spec)
spec.loader.exec_module(setup)


class SetupTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.home = Path(temp.name)
        self.hs = self.home / ".hammerspoon"
        self.hs.mkdir()
        self.config = self.hs / "config.local.lua"
        self.env = dict(os.environ, HOME=str(self.home), PYTHONDONTWRITEBYTECODE="1")

    def cli(self, *args, check=True):
        return subprocess.run([sys.executable, HELPER, *args], env=self.env, check=check,
                              text=True, capture_output=True)

    def test_validation(self):
        for answers in [{"updateCheck": 1}, {"recordMaxMinutes": True}, {"saverIdleMinutes": float("nan")},
                        {"recordingDir": "relative"}, {"language": "xx"}, {"hotkeys": {"rec": "a"}},
                        {"devCheck": {"host": "test.invalid", "port": 70000}},
                        {"devCheck": {"host": "test.invalid", "vpn": {"client": "tunnelblick"}}},
                        {"devCheck": {"host": "test.invalid", "vpn": {"client": "system", "unknown": "x"}}}]:
            with self.subTest(answers=answers):
                self.assertTrue(setup.validate(answers))
        self.assertFalse(setup.validate({"hotkeys": {"panestia": "ctrl+alt+space", "rec": False},
                          "recordingDir": "~/Movies/Test", "devCheck": {"host": "test.invalid",
                          "port": 22, "vpn": {"client": "wireguard", "service": "Work"}}}))

    def test_apply_dry_run_backup_and_repeat(self):
        original = 'return {\n  language = "tr", -- mine\n  recordSounds = false,\n}\n'
        self.config.write_text(original)
        answers = self.home / "answers.json"
        answers.write_text(json.dumps({"language": "en", "screenshotDir": "~/Screens/Çalışma"}))
        preview = self.cli("apply", answers, "--dry-run").stdout
        self.assertIn('os.getenv("HOME") .. "/Screens/Çalışma"', preview)
        self.assertEqual(self.config.read_text(), original)
        self.cli("apply", answers)
        self.assertEqual(Path(str(self.config) + ".bak").read_text(), original)
        self.cli("apply", answers)
        self.assertEqual(self.config.read_text(), preview.rstrip("\n") + "\n")
        self.assertEqual(self.config.read_text().count(setup.BEGIN), 1)
        self.assertIn("recordSounds = false,", self.config.read_text())

    def test_ambiguous_config_is_preserved(self):
        answers = self.home / "answers.json"
        answers.write_text('{"language": "en"}')
        for text in ['return {language="tr"}', 'return {\n' + setup.BEGIN + '\n}',
                     'return {\n  language="tr", recordSounds=false,\n}']:
            self.config.write_text(text)
            self.assertNotEqual(self.cli("apply", answers, check=False).returncode, 0)
            self.assertEqual(self.config.read_text(), text)

    def test_vpn_with_two_services(self):
        line = '* (Disconnected) 00000000-0000-0000-0000-000000000001 VPN (com.wireguard.macos) '
        with patch.object(setup, "app_path", return_value=None), patch.object(setup, "run") as run:
            run.return_value = (0, line + '"North"', '')
            self.assertEqual(setup.detect_vpn()["suggestion"]["service"], "North")
            run.return_value = (0, line + '"North"\n' + line + '"West"', '')
            self.assertIsNone(setup.detect_vpn()["suggestion"])

    def test_bridge_chains_and_caches_only_usage(self):
        claude = self.home / ".claude"
        claude.mkdir()
        settings = claude / "settings.json"
        original = json.dumps({"statusLine": {"command": "printf previous-line", "padding": 2}})
        settings.write_text(original)
        with patch.object(setup, "HOME", str(self.home)), patch.object(setup, "app_path", return_value=None):
            self.assertEqual(setup.detect_claude()["statusLine"], "configured")
            self.assertNotIn("previous-line", str(setup.detect_claude()))
        self.assertTrue(json.loads(self.cli("statusline").stdout)["changed"])
        self.assertFalse(json.loads(self.cli("statusline").stdout)["changed"])
        self.assertEqual((claude / "settings.json.nimbstia.bak").read_text(), original)
        self.assertEqual(json.loads(settings.read_text())["statusLine"]["padding"], 2)
        limits = {"five_hour": {"used_percentage": 55}}
        for data in [json.dumps({"rate_limits": limits, "cwd": "ignored"}), '{"rate_limits":{}}', 'bad']:
            result = subprocess.run(["bash", ROOT / "scripts/nimbstia-statusline.sh"],
                                    input=data, capture_output=True, text=True, check=True, env=self.env)
            self.assertEqual(result.stdout, "previous-line")
            cache = json.loads((claude / "cache/rate-limits.json").read_text())
            self.assertEqual(set(cache), {"rate_limits", "fetchedAt"})
            self.assertEqual(cache["rate_limits"], limits)

    def test_transform(self):
        source = self.home / "text"
        source.write_text("İstanbul ışıkları APIYanıtı")
        result = subprocess.check_output([sys.executable, ROOT / "bin/transform.py", source], env=self.env)
        values = {row["id"]: row["result"] for row in json.loads(result)}
        self.assertEqual(values["upper"], "İSTANBUL IŞIKLARI APIYANITI")
        self.assertEqual(values["camel"], "istanbulIsiklariApiYaniti")
        self.assertEqual(values["snake"], "istanbul_isiklari_api_yaniti")

    def test_scan_local_project(self):
        repo = self.home / "Projects/Çalışma"
        repo.mkdir(parents=True)
        subprocess.run(["/usr/bin/git", "init", "-q", "-b", "main", repo], env=self.env, check=True)
        (repo / "draft.txt").write_text("example")
        output = subprocess.check_output([sys.executable, ROOT / "bin/projects-scan.py", repo.parent], env=self.env)
        rows = [json.loads(line) for line in output.splitlines()]
        self.assertEqual([r["type"] for r in rows], ["base", "phase", "dirty", "done"])
        self.assertEqual(rows[0]["p"]["branch"], "main")
        self.assertEqual(rows[2]["dirty"], 1)

    def test_installer(self):
        # Never invoke real git, package managers, application launchers or process control.
        commands = self.home / "bin"
        commands.mkdir()
        (self.home / "Applications/Hammerspoon.app").mkdir(parents=True)
        stubs = {"uname": "echo Darwin", "sw_vers": 'echo "$VERSION"', "pgrep": "exit 1",
                 "open": "exit 0", "pkill": "exit 77", "brew": "exit 77", "git": """
case "$*" in
  --version) exit 0 ;;
  *'remote get-url origin') echo https://github.com/ahmetakyapi/Nimbstia.git ;;
  *'branch --show-current') echo "$BRANCH" ;;
  *'status --porcelain'*) echo "$EDITS" ;;
  *'pull --ff-only origin main') touch "$HOME/pulled" ;;
  clone*)
    [[ $FAIL == 0 ]] || exit 1
    dest="${!#}"
    mkdir "$dest/scripts" "$dest/.git"
    touch "$dest/init.lua" "$dest/config.example.lua"
    printf '#!/bin/bash\\nexit 0\\n' > "$dest/scripts/build-app.sh"
    chmod +x "$dest/scripts/build-app.sh" ;;
  *) exit 77 ;;
esac"""}
        for command, body in stubs.items():
            script = commands / command
            script.write_text("#!/bin/bash\n" + body + "\n")
            script.chmod(0o700)
        def install(**opts):
            env = dict(self.env, PATH=str(commands) + ":/bin:/usr/bin", VERSION="13.3", FAIL="0", BRANCH="main", EDITS="")
            env.update(opts)
            return subprocess.run(["/bin/bash", ROOT / "install.sh"], env=env, capture_output=True).returncode
        self.config.write_text("old")
        self.assertNotEqual(install(VERSION="13.2"), 0)
        self.assertNotEqual(install(FAIL="1"), 0)
        self.assertEqual(self.config.read_text(), "old")
        self.assertEqual(install(), 0)
        self.assertEqual(next(self.home.glob(".hammerspoon.backup-*/config.local.lua")).read_text(), "old")
        self.assertTrue(self.config.is_file())
        self.assertNotEqual(install(BRANCH="work"), 0)
        self.assertNotEqual(install(EDITS=" M init.lua"), 0)
        self.assertFalse((self.home / "pulled").exists())
        self.assertEqual(install(), 0)
        self.assertTrue((self.home / "pulled").is_file())


if __name__ == "__main__":
    unittest.main()
