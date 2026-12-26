"""bin/follow-main.sh with real git: a rewritten history is followed, work of one's own is never dropped."""
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "bin/follow-main.sh"
ENV = {**os.environ, "GIT_AUTHOR_NAME": "t", "GIT_AUTHOR_EMAIL": "t@example.com", "GIT_COMMITTER_NAME": "t",
       "GIT_COMMITTER_EMAIL": "t@example.com", "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_SYSTEM": "/dev/null",
       "FILTER_BRANCH_SQUELCH_WARNING": "1"}  # git waits ten seconds before every filter-branch otherwise


class Follow(unittest.TestCase):
    def setUp(self):
        self.dir = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.dir, True)
        self.git(self.dir, "init", "-q", "--bare", "-b", "main", "origin.git")
        self.git(self.dir, "clone", "-q", "origin.git", "work")
        self.work, self.mac = self.dir / "work", self.dir / "mac"
        self.git(self.work, "checkout", "-q", "-B", "main")
        self.commit(self.work, "a.lua", "one", "first")
        self.commit(self.work, "b.lua", "two", "second")
        self.git(self.work, "push", "-q", "origin", "main")
        self.git(self.dir, "clone", "-q", "origin.git", "mac")

    def git(self, where, *args):
        return subprocess.run(["git", "-c", "commit.gpgsign=false", *args], cwd=where, env=ENV, check=True, capture_output=True, text=True).stdout.strip()

    def commit(self, where, name, text, subject):
        (where / name).write_text(text)
        self.git(where, "add", "-A")
        self.git(where, "commit", "-qm", subject)

    def follow(self):
        return subprocess.run(["bash", str(SCRIPT), str(self.mac)], env=ENV, capture_output=True).returncode

    def rewrite(self):
        """The same commits under new ids, and one more on top."""
        self.git(self.work, "-c", "user.name=t", "filter-branch", "-f", "--msg-filter", "cat", "--env-filter", "export GIT_COMMITTER_NAME=other", "main")
        self.commit(self.work, "c.lua", "three", "third")
        self.git(self.work, "push", "-qf", "origin", "main")

    def test_rewritten_history_is_followed(self):
        self.rewrite()
        self.assertEqual(self.follow(), 0)
        self.assertEqual((self.mac / "c.lua").read_text(), "three")

    def test_own_commit_stays(self):
        self.commit(self.mac, "mine.lua", "x", "mine")
        self.rewrite()
        self.assertEqual(self.follow(), 3)
        self.assertTrue((self.mac / "mine.lua").exists())

    def test_amended_commit_stays(self):
        (self.mac / "b.lua").write_text("my edit")
        self.git(self.mac, "commit", "-qa", "--amend", "--no-edit")
        self.commit(self.work, "c.lua", "three", "third")
        self.git(self.work, "push", "-q", "origin", "main")
        self.assertEqual(self.follow(), 3)
        self.assertEqual((self.mac / "b.lua").read_text(), "my edit")

    def test_own_commit_under_a_published_one_stays(self):
        self.commit(self.mac, "mine.lua", "x", "mine")
        self.commit(self.work, "c.lua", "three", "third")
        self.git(self.work, "push", "-q", "origin", "main")
        self.git(self.mac, "fetch", "-q")
        self.git(self.mac, "cherry-pick", "origin/main")
        self.assertEqual(self.follow(), 3)
        self.assertTrue((self.mac / "mine.lua").exists())

    def test_own_commit_under_a_merge_stays_without_a_log(self):
        self.commit(self.mac, "mine.lua", "x", "mine")
        self.commit(self.work, "c.lua", "three", "third")
        self.git(self.work, "push", "-q", "origin", "main")
        self.git(self.mac, "pull", "-q", "--no-rebase", "--no-edit")
        self.git(self.mac, "reflog", "expire", "--expire=all", "--all")
        self.assertEqual(self.follow(), 3)
        self.assertTrue((self.mac / "mine.lua").exists())

    def test_published_commits_that_were_squashed_are_followed(self):
        self.commit(self.work, "c.lua", "three", "third")
        self.git(self.work, "push", "-q", "origin", "main")
        self.git(self.mac, "pull", "-q", "--ff-only")
        self.git(self.work, "reset", "-q", "--soft", "HEAD~2")
        self.git(self.work, "commit", "-qm", "all in one")
        self.git(self.work, "push", "-qf", "origin", "main")
        self.assertEqual(self.follow(), 0)
        self.assertEqual((self.mac / "c.lua").read_text(), "three")

    def test_uncommitted_edit_stays(self):
        self.rewrite()
        self.commit(self.work, "b.lua", "newer", "fourth")
        self.git(self.work, "push", "-q", "origin", "main")
        (self.mac / "b.lua").write_text("my edit")
        self.assertNotEqual(self.follow(), 0)
        self.assertEqual((self.mac / "b.lua").read_text(), "my edit")


if __name__ == "__main__":
    unittest.main()
