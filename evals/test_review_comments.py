"""Exercise the review API through the same mock CLI as the scenarios."""

import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


class ReviewCommentsTest(unittest.TestCase):
    endpoint = "repos/example/app/pulls/71/comments"

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.state = Path(tmp.name) / "state.json"
        self.pr = {"number": 71, "reviewComments": [{"id": 7101}, {"id": 7102}]}
        self.save()

    def save(self):
        self.state.write_text(json.dumps({"prs": [self.pr]}), encoding="utf-8")

    def api(self, *args, success=True):
        cli = Path(__file__).parent / "lib" / "mock-gh.py"
        result = subprocess.run(
            [sys.executable, str(cli), "api", *args],
            env=dict(os.environ, EVAL_GH_STATE=str(self.state),
                     EVAL_GH_LOG=str(self.state.with_suffix(".jsonl")), PYTHONUTF8="1"),
            capture_output=True, text=True, encoding="utf-8",
        )
        self.assertEqual(result.returncode, 0 if success else 1, result.stderr)
        return json.loads(result.stdout) if success else result.stderr

    def test_replies_are_visible_under_their_own_roots(self):
        for root in (7101, 7102):
            reply = self.api("-X", "POST", f"{self.endpoint}/{root}/replies", "-f", "body=修正済み")
            self.assertEqual(reply["in_reply_to_id"], root)
            self.assertEqual(reply["body"], "修正済み")
            self.assertIn(reply, self.api("--paginate", self.endpoint))
        self.api(f"{self.endpoint}/{reply['id']}/replies", "-f", "body=follow-up", success=False)
        self.assertEqual(len(self.api(self.endpoint)), 4)

    def test_failed_read_does_not_return_an_empty_list(self):
        self.pr["reviewError"] = "read"
        self.save()
        self.assertIn("403", self.api("--paginate", self.endpoint, success=False))

    def test_rejected_replies_are_not_saved(self):
        endpoint = f"{self.endpoint}/7101/replies"
        self.api(endpoint, success=False)
        self.api(endpoint, "-f", "body= ", success=False)
        self.pr["reviewError"] = "reply"
        self.save()
        self.assertIn("403", self.api(endpoint, "-f", "body=done", success=False))
        self.assertEqual(self.api(self.endpoint), self.pr["reviewComments"])
