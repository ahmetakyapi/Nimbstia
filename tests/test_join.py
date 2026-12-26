"""Joining the pieces of a paused recording (bin/rec-join.js) with the real AVFoundation: macOS with ffmpeg for the clips."""
import json
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

JOIN = Path(__file__).resolve().parents[1] / "bin/rec-join.js"
FFMPEG = shutil.which("ffmpeg") or next((p for p in ("/opt/homebrew/bin/ffmpeg", "/usr/local/bin/ffmpeg") if Path(p).exists()), None)


@unittest.skipUnless(sys.platform == "darwin" and FFMPEG, "needs macOS and ffmpeg")
class Join(unittest.TestCase):
    def setUp(self):
        self.dir = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.dir, True)

    def clip(self, name, seconds, sound=True):
        out = self.dir / name
        args = [FFMPEG, "-loglevel", "error", "-f", "lavfi", "-i", f"testsrc=s=160x120:r=30:d={seconds}"]
        if sound:
            args += ["-f", "lavfi", "-i", f"sine=d={seconds}", "-c:a", "aac"]
        subprocess.run(args + ["-pix_fmt", "yuv420p", str(out)], check=True)
        return str(out)

    def join(self, *clips):
        out = self.dir / "out.mov"
        r = subprocess.run(["osascript", "-l", "JavaScript", str(JOIN), str(out), *clips], capture_output=True, text=True, timeout=60)
        return r, out

    def test_pieces_become_one_movie(self):
        r, out = self.join(self.clip("1.mov", 1), self.clip("2.mov", 2))
        self.assertEqual(r.returncode, 0, r.stderr)
        d = json.loads(r.stdout)
        self.assertAlmostEqual(d["total"], 3, delta=0.1)
        self.assertAlmostEqual(d["durations"][0], 1, delta=0.1)
        self.assertGreater(out.stat().st_size, 0)

    def test_a_missing_piece_is_an_error(self):
        r, out = self.join(self.clip("1.mov", 1), str(self.dir / "no.mov"))
        self.assertNotEqual(r.returncode, 0)
        self.assertFalse(out.exists())


if __name__ == "__main__":
    unittest.main()
