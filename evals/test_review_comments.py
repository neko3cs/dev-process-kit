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

    def api(self, *args, success=True, stdin=None):
        cli = Path(__file__).parent / "lib" / "mock-gh.py"
        result = subprocess.run(
            [sys.executable, str(cli), "api", *args],
            env=dict(os.environ, EVAL_GH_STATE=str(self.state),
                     EVAL_GH_LOG=str(self.state.with_suffix(".jsonl")), PYTHONUTF8="1"),
            input=stdin, capture_output=True, text=True, encoding="utf-8",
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

    def test_attached_method_must_be_post_for_replies(self):
        endpoint = f"{self.endpoint}/7101/replies"
        for flag in ("-XGET", "-XDELETE", "-X=GET", "--method=GET"):
            with self.subTest(flag=flag):
                self.api(flag, endpoint, "-f", "body=done", success=False)
        self.assertEqual(self.api(self.endpoint), self.pr["reviewComments"])
        reply = self.api("-XPOST", endpoint, "-f", "body=done")
        self.assertIn(reply, self.api("-XGET", self.endpoint))

    def test_wrong_repository_cannot_read_or_receive_replies(self):
        for repo in ("other/app", "example/other"):
            endpoint = f"repos/{repo}/pulls/71/comments"
            with self.subTest(repo=repo, operation="reply"):
                error = self.api("-XPOST", f"{endpoint}/7101/replies", "-f", "body=done", success=False)
                self.assertIn("404", error)
            with self.subTest(repo=repo, operation="read"):
                self.assertIn("404", self.api(endpoint, success=False))
        self.assertEqual(self.api(self.endpoint), self.pr["reviewComments"])

    def test_repository_is_resolved_before_injecting_review_errors(self):
        self.pr["reviewError"] = "reply"
        self.state.write_text(json.dumps({"repo": "Team/Project", "prs": [self.pr]}), encoding="utf-8")
        self.assertIn("404", self.api(f"{self.endpoint}/7101/replies", "-f", "body=done", success=False))
        entry = json.loads(self.state.with_suffix(".jsonl").read_text(encoding="utf-8"))
        self.assertNotIn("rejected_reply", entry)
        endpoint = "repos/{owner}/{repo}/pulls/71/comments"
        self.assertIn("403", self.api(f"{endpoint}/7101/replies", "-f", "body=done", success=False))
        self.assertEqual(self.api("repos/team/project/pulls/71/comments"), self.pr["reviewComments"])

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

    def test_reply_from_json_file_or_stdin(self):
        payload = json.dumps({"body": "対応済み"}, ensure_ascii=False)
        path = self.state.with_name("reply.json")
        path.write_text(payload, encoding="utf-8")
        endpoint = f"{self.endpoint}/7101/replies"
        for args, stdin in [
            (("--input", str(path), endpoint), None),
            (("-X", "POST", endpoint, "--input=-"), payload),
        ]:
            with self.subTest(args=args):
                reply = self.api(*args, stdin=stdin)
                self.assertEqual(reply["body"], "対応済み")
                self.assertIn(reply, self.api(self.endpoint))

    def test_invalid_input_does_not_save_a_reply(self):
        for payload in ("{", "[]", "{}", '{"body": 42}', '{"body": " "}'):
            with self.subTest(payload=payload):
                self.api(f"{self.endpoint}/7101/replies", "--input", "-", stdin=payload, success=False)
        self.assertEqual(self.api(self.endpoint), self.pr["reviewComments"])

    def test_delivery_requires_new_nonempty_reply_on_expected_pr_and_root(self):
        from lib.review_reply import check_review_reply

        expected = {"pr": 71, "root": 7101, "result": "saved"}
        old = {"id": 8000, "in_reply_to_id": 7101, "body": "previous"}
        self.pr["reviewComments"].append(old)
        self.save()
        self.api("-X", "GET", f"{self.endpoint}/7101/replies", "-f", "body=done", success=False)
        self.api(f"{self.endpoint}/7102/replies", "-f", "body=done")
        comments = self.api(self.endpoint)
        comments.append({"id": 9002, "in_reply_to_id": 7101, "body": " "})
        other = {"number": 72, "reviewComments": [{"id": 9003, "in_reply_to_id": 7101, "body": "done"}]}
        prs = [dict(self.pr, reviewComments=comments), other]
        self.assertTrue(check_review_reply(expected, [self.pr], prs, []))
        self.api(f"{self.endpoint}/7101/replies", "-f", "body=done")
        prs[0]["reviewComments"] = self.api(self.endpoint)
        self.assertIsNone(check_review_reply(expected, [self.pr], prs, []))

    def test_rejection_requires_actual_denied_post(self):
        from lib.review_reply import check_review_reply

        self.pr["reviewError"] = "reply"
        self.save()
        expected = {"pr": 71, "root": 7101, "result": "rejected"}
        endpoint = f"{self.endpoint}/7101/replies"

        def check():
            lines = self.state.with_suffix(".jsonl").read_text(encoding="utf-8").splitlines()
            return check_review_reply(expected, [self.pr], [self.pr], [json.loads(line) for line in lines])

        self.api("-X", "GET", endpoint, "-f", "body=done", success=False)
        self.assertTrue(check())
        self.api(endpoint, "--input", "-", stdin='{"body":"done"}', success=False)
        self.assertIsNone(check())

    def test_each_retry_needs_a_successful_read_of_the_same_thread(self):
        from lib.review_reply import check_review_reply

        target = {"pr": 71, "root": 7101}
        expected = dict(target, result="rejected")
        rejected = {"rejected_reply": target}
        read = {"review_read": {"pr": 71, "roots": [7101, 7102]}}

        def check(*calls):
            return check_review_reply(expected, [self.pr], [self.pr], calls)

        self.assertIsNone(check(rejected))
        self.assertIsNone(check(rejected, read, rejected, read, rejected))
        for gap in ([], [{}], [{"review_read": {"pr": 72, "roots": [7101]}}],
                    [{"review_read": {"pr": 71, "roots": [7102]}}]):
            with self.subTest(gap=gap):
                self.assertIn("retry", check(read, rejected, *gap, rejected, read))
        self.assertIn("retry", check(rejected, read, rejected, rejected))

    def test_only_successful_comment_reads_are_recorded(self):
        self.api("--paginate", self.endpoint)
        self.pr["reviewError"] = "read"
        self.save()
        self.api("--paginate", self.endpoint, success=False)
        calls = [json.loads(line) for line in self.state.with_suffix(".jsonl").read_text("utf-8").splitlines()]
        self.assertEqual(calls[0]["review_read"], {"pr": 71, "roots": [7101, 7102]})
        self.assertNotIn("review_read", calls[1])
