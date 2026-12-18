"""Headless checks for playtest budgeting, provenance, and manual-check scope."""
import contextlib
import io
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import package as release
import playtest_report as report
import qa
from qa_json import load_json_object


class PlaytestReportTest(unittest.TestCase):
    def test_breadcrumbs_keep_synthetic_state_and_missing_checkpoints(self):
        log = (
            "PLAYTEST_STAGE id=profile-picker mode=keyboard area=Farm day=1 elapsed=2.03 viewport=960x600\r\n"
            "PLAYTEST_STAGE id=profile-reopen mode=headless-reload area=Farm day=1 elapsed=0.00 viewport=0x0\n"
        )
        stages = report.stages_from_log(log)
        self.assertEqual(stages[0]["viewport"], [960, 600])
        self.assertEqual(stages[1]["mode"], "headless-reload")
        self.assertEqual(report.missing_stages("profiles", stages), ["profile-walk-save"])
        self.assertFalse(report.stages_from_log("PLAYTEST_STAGE id=broken mode=manual path=real-save"))

    def test_unauthorized_graphics_and_invalid_budgets_start_no_process(self):
        with tempfile.TemporaryDirectory() as tmp:
            exe = Path(tmp) / "game.exe"
            exe.write_bytes(b"fixture only")
            for arguments in (
                ["--focused", "playtest-smoke", "--exe", str(exe)],
                ["--focused", "playtest-smoke", "--focused-graphics", "--exe", str(exe), "--playtest-budget", "181"],
                ["--focused", "playtest-smoke", "--focused-graphics", "--exe", str(exe), "--playtest-budget", "nan"],
                ["--focused", "practice-safety", "--exe", str(exe), "--playtest-budget", "30"],
            ):
                with self.subTest(arguments=arguments), patch.object(sys, "argv", ["qa", *arguments]), patch.object(qa, "run_logged") as launch, contextlib.redirect_stderr(io.StringIO()):
                    with self.assertRaises(SystemExit) as exit_:
                        qa.main()
                    self.assertEqual(exit_.exception.code, 2)
                    launch.assert_not_called()

    def test_exhausted_budget_records_unrun_without_native_launch(self):
        with tempfile.TemporaryDirectory() as tmp:
            work = Path(tmp) / "playtest-smoke"
            work.mkdir()
            exe = Path(tmp) / "game.exe"
            exe.write_bytes(b"fixture only")
            with patch.object(qa.time, "monotonic", side_effect=[0, 13, 14, 15, 16]), patch.object(qa, "run_logged") as launch:
                with self.assertRaisesRegex(qa.QAFailure, "incomplete"):
                    qa.playtest_bundle(exe, work, timeout=45, budget=12)
                launch.assert_not_called()
            data = load_json_object(work / "playtest-report.json")
            self.assertFalse(data["release_eligible"])
            self.assertFalse(data["evidence"]["human_hands_on_verified"])
            self.assertFalse(data["evidence"]["physical_controller_verified"])
            self.assertTrue(all(check["status"] == "not-run" for check in data["evidence"]["manual_checklist"]))
            self.assertEqual({row["status"] for row in data["cases"].values()}, {"not-run"})
            self.assertTrue(data["cases"]["profiles"]["missing_stages"])

    def test_failed_stage_is_saved_as_diagnostic_evidence(self):
        with tempfile.TemporaryDirectory() as tmp, contextlib.redirect_stdout(io.StringIO()):
            root = Path(tmp)
            run = root / "qa-results" / "20260101T000000000000Z"
            work = run / "playtest-smoke"
            work.mkdir(parents=True)
            exe = root / "game.exe"
            exe.write_bytes(b"fixture only")
            def fail(_exe, case, route, *_):
                (case / "runtime.log").write_text(
                    "PLAYTEST_STAGE id=keyboard-plant mode=keyboard area=Farm day=1 elapsed=3.07 viewport=960x600\n", encoding="utf-8")
                raise qa.QAFailure("synthetic replay failure")
            with patch.object(qa, "playtest_route", side_effect=fail):
                with self.assertRaises(qa.QAFailure):
                    qa.playtest_bundle(exe, work, timeout=45, budget=20)
            evidence = work / "playtest-report.json"
            data = load_json_object(evidence)
            self.assertEqual(data["cases"]["keyboard"]["last_stage"]["id"], "keyboard-plant")
            self.assertEqual(data["cases"]["keyboard"]["logs"], ["keyboard/runtime.log"])
            self.assertIn("keyboard-market", data["cases"]["keyboard"]["missing_stages"])
            self.assertFalse(data["evidence"]["human_hands_on_verified"])
            with patch.object(release, "ROOT", root):
                renamed = run / "report.json"
                renamed.write_bytes(evidence.read_bytes())
                with self.assertRaisesRegex(release.PackagingError, "diagnostic"):
                    release.load_inputs(renamed, require_extended=False, required_round=0)


if __name__ == "__main__":
    unittest.main()
