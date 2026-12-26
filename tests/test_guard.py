"""scripts/sleep-guard.sh with stand-ins for pmset, sudo and pgrep: sleep comes back when Hammerspoon or the session ends."""
import shutil
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "scripts/sleep-guard.sh"


class Guard(unittest.TestCase):
    def setUp(self):
        self.dir = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.dir, True)
        self.flag, self.app = self.dir / "flag", self.dir / "app"
        self.flag.write_text("SleepDisabled 1\n")
        self.app.touch()
        tools = {"/usr/bin/sudo": 'shift; exec "$@"', "/usr/bin/pgrep": f"test -e {self.app}",
                 "/usr/bin/pmset": f'if [ "$1" = -g ]; then cat {self.flag}; else echo "SleepDisabled $2" > {self.flag}; fi'}
        text = SCRIPT.read_text().replace("/bin/sleep 15", "/bin/sleep 0.2")
        for path, body in tools.items():
            stub = self.dir / Path(path).name
            stub.write_text("#!/bin/sh\n" + body + "\n")
            stub.chmod(0o755)
            text = text.replace(path, str(stub))
        (self.dir / "guard.sh").write_text(text)
        self.p = subprocess.Popen(["/bin/sh", str(self.dir / "guard.sh")])
        self.addCleanup(self.p.kill)
        time.sleep(0.5)

    def test_waits_while_the_app_runs(self):
        self.assertIsNone(self.p.poll())
        self.assertIn("1", self.flag.read_text())

    def test_app_gone(self):
        self.app.unlink()
        self.p.wait(5)
        self.assertIn("0", self.flag.read_text())

    def test_logging_out(self):
        self.p.terminate()
        self.p.wait(5)
        self.assertIn("0", self.flag.read_text())


if __name__ == "__main__":
    unittest.main()
