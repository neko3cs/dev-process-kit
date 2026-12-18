import unittest

from lib.gh_args import pr_create_is_draft


class PrCreateDraftTests(unittest.TestCase):
    def test_flag_after_multiline_body(self):
        self.assertTrue(pr_create_is_draft(["--body", "Closes #20\n\n## Notes", "--draft"]))
        self.assertTrue(pr_create_is_draft(["-d", "-F", "body.md"]))

    def test_draft_text_inside_values_does_not_enable_draft(self):
        for args in (
            ["--body", "Example: gh pr create --draft for later."],
            ["--body", "--draft"],
            ["-t", "-d"],
            ["--title=--draft"],
            ["--body", "Closes #20\n\n## Notes", "--", "--draft"],
        ):
            with self.subTest(args=args):
                self.assertFalse(pr_create_is_draft(args))

    def test_explicit_boolean_and_repeated_flags(self):
        self.assertTrue(pr_create_is_draft(["--draft=true"]))
        self.assertFalse(pr_create_is_draft(["--draft", "-d=false"]))

    def test_grouped_short_flags_enable_draft(self):
        self.assertTrue(pr_create_is_draft(["-fd"]))
        self.assertTrue(pr_create_is_draft(["-dF", "body.md"]))

    def test_grouped_short_boolean_overrides_earlier_draft_flag(self):
        self.assertFalse(pr_create_is_draft(["--draft", "-fd=false"]))

    def test_grouped_short_value_flag_consumes_its_value(self):
        self.assertFalse(pr_create_is_draft(["-fb--draft"]))
        self.assertFalse(pr_create_is_draft(["-fb", "-d"]))
        self.assertTrue(pr_create_is_draft(["-fb", "-d", "--draft"]))
