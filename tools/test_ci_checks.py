import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import ci_checks


class StoryGateTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        ci_checks.errors.clear()

    def tearDown(self):
        ci_checks.errors.clear()
        self.temp.cleanup()

    def write_story(self, text):
        path = self.root / "assets" / "data" / "story.json"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")

    def check_story_without_other_gates(self):
        with patch.object(ci_checks, "ROOT", self.root), \
             patch.object(ci_checks, "check_locale_coverage"), \
             patch.object(ci_checks, "check_flag_references"):
            ci_checks.check_story()

    def test_duplicate_json_keys_are_rejected(self):
        self.write_story(
            '{"start_checkpoint":"S","start_checkpoint":"T",'
            '"total_endings":0,"chapters":{"1":{"checkpoints":{}}}}'
        )
        self.check_story_without_other_gates()
        self.assertTrue(any("duplicate key" in error for error in ci_checks.errors))

    def test_blank_choice_destination_is_rejected(self):
        self.write_story(
            '{"start_checkpoint":"S","total_endings":0,"chapters":{"1":{"checkpoints":{'
            '"S":{"type":"choice","choices":[{"id":"c","next":""}]}'
            '}}}}'
        )
        self.check_story_without_other_gates()
        self.assertTrue(any("S/c.next" in error for error in ci_checks.errors))

    def test_locale_gate_checks_rows_not_used_by_story(self):
        locale = self.root / "locale" / "en.csv"
        locale.parent.mkdir(parents=True, exist_ok=True)
        locale.write_text(",en,pt_BR\nOrphan,English,\n", encoding="utf-8")
        with patch.object(ci_checks, "ROOT", self.root):
            ci_checks.check_locale_coverage({})
        self.assertTrue(any("Orphan" in error for error in ci_checks.errors))

    def test_locale_gate_rejects_invalid_duplicate_row(self):
        locale = self.root / "locale" / "en.csv"
        locale.parent.mkdir(parents=True, exist_ok=True)
        locale.write_text(
            ",en,pt_BR\nOrphan,English,\nOrphan,English,Portuguese\n",
            encoding="utf-8",
        )
        with patch.object(ci_checks, "ROOT", self.root):
            ci_checks.check_locale_coverage({})
        self.assertTrue(any("Orphan" in error for error in ci_checks.errors))
        self.assertTrue(any("duplicate key" in error for error in ci_checks.errors))

    def test_padded_checkpoint_id_is_rejected(self):
        self.write_story(
            '{"start_checkpoint":"S","total_endings":0,"chapters":{"1":{"checkpoints":{'
            '"S":{"next":" T "},"T":{"type":"end"}'
            '}}}}'
        )
        self.check_story_without_other_gates()
        self.assertTrue(any("S.next" in error for error in ci_checks.errors))

    def test_padded_checkpoint_declaration_is_rejected(self):
        self.write_story(
            '{"start_checkpoint":" S ","total_endings":0,"chapters":{"1":{"checkpoints":{'
            '" S ":{"next":" T "}," T ":{"type":"end"}'
            '}}}}'
        )
        self.check_story_without_other_gates()
        self.assertTrue(any("checkpoint id" in error for error in ci_checks.errors))

    def test_ci_godot_runs_use_explicit_user_data_directory(self):
        root = Path(__file__).resolve().parent.parent
        workflow = (root / ".github" / "workflows" / "ci.yml").read_text(encoding="utf-8")
        runner = (root / "tests" / "test_runner.gd").read_text(encoding="utf-8")
        self.assertGreaterEqual(workflow.count("DEADHOURS_TEST_USER_DATA"), 2)
        self.assertGreaterEqual(workflow.count("XDG_DATA_HOME"), 2)
        self.assertIn("DEADHOURS_TEST_USER_DATA", runner)


if __name__ == "__main__":
    unittest.main()
