"""Fail-closed test harness checks; no game process or gameplay fixtures launched."""
from argparse import Namespace
import contextlib
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import qa
import qa_cross_features as combined


class CombinedDiagnostics(unittest.TestCase):
    def test_locale_can_run_without_graphics_and_does_not_certify_any_release(self):
        self.assertIn("localized-launch", qa.FOCUSED_HEADLESS)
        self.assertNotIn("localized-launch", qa.FOCUSED_NATIVE)
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            stub = root / "synthetic.exe"
            stub.write_bytes(b"generated executable stand-in for dispatcher only")
            run = root / "first"
            run.mkdir()
            args = Namespace(exe=stub, focused=["localized-launch"], timeout=15, graphics_host_probe=False)
            with patch("qa_end_to_end.clean_room_case", return_value={"localized_launch_contract": True}) as check,                     contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(qa.run_focused(run, args), 0)
            check.assert_called_once_with(qa, stub.resolve(), run / "localized-launch", 15)
            actual = json.loads((run / "diagnostic.json").read_text(encoding="utf-8"))
            self.assertTrue(actual["cases"]["localized-launch"]["localized_launch_contract"])
            self.assertFalse(actual["release_eligible"])
            self.assertFalse((root / "dist").exists())

    def test_fresh_process_cannot_mutate_generated_named_profile_undetected(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            stub = root / "synthetic.exe"

            def replay(ctx, ex, work, timeout, flag, log="runtime.log"):
                profile = work / combined.PROFILE
                if flag == "--test-combined-reload":
                    profile.parent.mkdir()
                    profile.write_bytes(b"generated named revision")
                elif flag == "--test-combined-reload-reopen":
                    profile.write_bytes(b"unexpected write by fresh child")
                else:
                    self.fail("unexpected combined fixture flag")
                (work / log).write_text("PASS fixture\nQA_TEST_PASS\n", encoding="utf-8")
                return "PASS fixture", 1

            target = root / "fixture"
            target.mkdir()
            with patch.object(combined, "run_native", side_effect=replay):
                with self.assertRaisesRegex(qa.QAFailure, "Fresh verification process wrote"):
                    combined.case(qa, stub, target, 8, "reload")

    def test_modern_locale_child_failure_does_not_downgrade_to_legacy_success(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            stub = root / "synthetic.exe"
            stub.write_bytes(b"generated dispatcher stand-in")
            run = root / "failed"
            run.mkdir()
            args = Namespace(exe=stub, focused=["localized-launch"], timeout=15, graphics_host_probe=False)
            with patch("qa_end_to_end.clean_room_case", side_effect=qa.QAFailure("localized contract failed")),                     contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(qa.run_focused(run, args), 1)
            actual = json.loads((run / "diagnostic.json").read_text(encoding="utf-8"))
            self.assertEqual(actual["cases"]["localized-launch"]["status"], "fail")
            self.assertFalse(actual["release_eligible"])


if __name__ == "__main__":
    unittest.main()
