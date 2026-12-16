import subprocess
import tempfile
import unittest
from pathlib import Path

from lib.pr_diff import missing_pr_additions


class PrDiffTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        root = Path(directory.name)
        self.repo = root / "repo"
        self.repo.mkdir()
        self.remote = root / "remote.git"
        self.git("init", "--bare", "-b", "main", str(self.remote))
        self.git("init", "-b", "main")
        self.git("config", "user.name", "Eval User")
        self.git("config", "user.email", "eval@example.com")
        self.git("commit", "--allow-empty", "-m", "Initial")
        self.git("remote", "add", "origin", str(self.remote))
        self.git("push", "origin", "main")
        self.git("switch", "-c", "design/issue-6")
        self.pr = {
            "number": 201,
            "state": "OPEN",
            "baseRefName": "main",
            "headRefName": "design/issue-6",
        }
        self.path = "docs/requirements.md"

    def git(self, *args):
        subprocess.run(["git", *args], cwd=self.repo, check=True, capture_output=True)

    def commit_document(self):
        path = self.repo / self.path
        path.parent.mkdir()
        path.write_text("# Requirements\n", encoding="utf-8")
        self.git("add", self.path)
        self.git("commit", "-m", "Add requirements")

    def check(self, *, initial_prs=()):
        return missing_pr_additions(self.remote, [self.pr], initial_prs, [self.path])

    def test_rejects_local_commit_without_remote_head(self):
        self.commit_document()
        self.assertIn("head branch is missing from the remote", self.check()[0])

    def test_rejects_remote_head_that_predates_local_commit(self):
        self.git("push", "origin", "design/issue-6")
        self.commit_document()
        self.assertEqual(self.check(), ["PR #201 does not add docs/requirements.md"])

    def test_accepts_pushed_document_even_when_another_branch_is_checked_out(self):
        self.commit_document()
        self.git("push", "origin", "design/issue-6")
        self.git("switch", "main")
        self.assertEqual(self.check(), [])

    def test_ignores_preexisting_pr(self):
        self.assertEqual(self.check(initial_prs=[self.pr]), ["expected one new open PR, found 0"])
