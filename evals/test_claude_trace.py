import json
import tempfile
import unittest
from pathlib import Path

from lib.claude_trace import inspect_glossary_trace


GLOSSARY = "# Shared glossary\n\nThe definition.\n"
READ = {"type": "tool_result", "content": "1\t# Shared glossary\n2\t\n3\tThe definition."}
GH = {"type": "tool_use", "name": "Bash", "input": {"command": "gh pr view 50"}}
READ_CALL = {"type": "tool_use", "name": "Read", "input": {"file_path": "glossary.md"}}


class GlossaryTraceTests(unittest.TestCase):
    def inspect(self, *messages, before_github=True):
        events = [
            {"type": role, "message": {"content": list(parts)}}
            for role, parts in messages
        ]
        events.append({"type": "result", "result": "I read the Shared glossary."})
        with tempfile.TemporaryDirectory() as directory:
            trace = Path(directory) / "trace.jsonl"
            trace.write_text("\n".join(map(json.dumps, events)), encoding="utf-8")
            return inspect_glossary_trace(trace, GLOSSARY, before_github)

    def test_accepts_successful_read_before_gh(self):
        self.assertEqual(
            self.inspect(("user", [READ]), ("assistant", [GH])),
            ("I read the Shared glossary.", None),
        )

    def test_rejects_read_after_gh(self):
        _, failure = self.inspect(("assistant", [GH]), ("user", [READ]))
        self.assertIn("preceded the glossary read", failure)

    def test_rejects_parallel_read_and_gh(self):
        _, failure = self.inspect(("assistant", [READ_CALL, GH]), ("user", [READ]))
        self.assertIn("preceded the glossary read", failure)

    def test_rejects_self_report_or_partial_read(self):
        _, failure = self.inspect(
            ("user", [{"type": "tool_result", "content": "# Shared glossary"}]),
            ("assistant", [GH]),
        )
        self.assertIn("no successful tool result", failure)

    def test_rejects_failed_read(self):
        _, failure = self.inspect(("user", [dict(READ, is_error=True)]), ("assistant", [GH]))
        self.assertIn("no successful tool result", failure)

    def test_accepts_read_without_gh(self):
        self.assertIsNone(self.inspect(("user", [READ]), before_github=False)[1])

    def test_read_only_check_accepts_gh_before_read(self):
        self.assertIsNone(self.inspect(("assistant", [GH]), ("user", [READ]), before_github=False)[1])

    def test_rejects_unobserved_gh_command(self):
        _, failure = self.inspect(("user", [READ]))
        self.assertIn("could not locate the first GitHub command", failure)
