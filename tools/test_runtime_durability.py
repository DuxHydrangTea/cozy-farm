"""Synthetic host, replay provenance and frame-stat regressions."""
import contextlib
import io
import json
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch

import playtest_report as report
import qa
import qa_guard


def benchmark(**replacements):
    rows = dict(FPS="59.70", MEDIAN_MS="16.500", P95_MS="17.000", P99_MS="20.000",
                MAX_MS="22.000", MEASURED_FRAMES="240", MEASURED_ELAPSED_S="4.020000")
    return "".join(f"QA_{tag}={value}\n" for tag, value in (rows | replacements).items())


class RuntimeDurability(unittest.TestCase):
    def test_benchmark_rejects_ambiguous_clock_or_corrupt_evidence(self):
        self.assertEqual(qa.benchmark_metrics(benchmark(), 240)["MEDIAN_MS"], 16.5)
        for bad in (benchmark(FPS="0"), benchmark(FPS="NaN"), benchmark(MEDIAN_MS="18"),
                    benchmark(MEASURED_FRAMES="240.0"), benchmark(MEASURED_FRAMES="241"),
                    benchmark(MEASURED_ELAPSED_S="4.150"), benchmark() + "QA_FPS=60.00\n",
                    benchmark().replace("QA_MAX_MS=22.000\n", "")):
            with self.subTest(bad=bad), self.assertRaises(qa.QAFailure):
                qa.benchmark_metrics(bad, 240)

    def test_legacy_benchmark_never_satisfies_release_contract(self):
        base = benchmark()
        legacy = "\n".join(line for line in base.splitlines() if not line.startswith("QA_MEASURED_")) + "\n"
        self.assertEqual(qa.benchmark_metrics(legacy, 240, legacy_diagnostic=True)["FPS"], 59.7)
        with self.assertRaises(qa.QAFailure):
            qa.benchmark_metrics(legacy, 240)
        with self.assertRaises(qa.QAFailure):
            qa.benchmark_metrics(legacy + "QA_MEASURED_FRAMES=240\n", 240, legacy_diagnostic=True)

    def test_exact_native_checkpoint_semantics(self):
        text = (
            "PLAYTEST_STAGE id=profile-picker mode=keyboard area=Farm day=1 elapsed=0.00 viewport=960x600\n"
            "PLAYTEST_STAGE id=profile-walk-save mode=keyboard area=Farm day=1 elapsed=2.03 viewport=960x600\n"
            "PLAYTEST_STAGE id=profile-reopen mode=headless-reload area=Farm day=1 elapsed=0.00 viewport=0x0\n"
        )
        report.validate_stages("profiles", report.stages_from_log(text), reopened=True)
        for bad in (text.replace("headless-reload", "keyboard"), text.replace("0x0", "960x600"),
                    text.replace("Farm day=1", "Town day=1", 1), text.replace("Farm day=1", "Farm day=2", 1),
                    text.replace("elapsed=2.03", "elapsed=0.01").replace("elapsed=0.00 viewport=960", "elapsed=0.02 viewport=960")):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                report.validate_stages("profiles", report.stages_from_log(bad), reopened=True)

    def test_nested_report_never_passes_if_binary_changes_or_budget_expires(self):
        for change, budget_overrun in ((True, False), (False, True)):
            with self.subTest(change=change), tempfile.TemporaryDirectory() as directory:
                root = Path(directory)
                exe = root / "fixture.exe"
                exe.write_bytes(b"original")
                work = root / "evidence"
                work.mkdir()
                def fake_route(e, _folder, route, *_args):
                    if change and route == "keyboard":
                        e.write_bytes(b"generated replacement")
                    return {"reported_passes": 2, "stages": []}
                clock = [0, 1, 2, 3, 13 if budget_overrun else 4]
                with patch.object(qa.time, "monotonic", side_effect=clock), patch.object(
                       qa, "playtest_route", side_effect=fake_route), contextlib.redirect_stdout(io.StringIO()):
                    with self.assertRaises(qa.QAFailure):
                        qa.playtest_bundle(exe, work, 15, 12)
                evidence = json.loads((work / "playtest-report.json").read_text())
                self.assertEqual(evidence["status"], "fail")
                self.assertEqual(evidence["nested_artifact_integrity"], "fail" if change else "pass")
                self.assertEqual(evidence["budget_exhausted"], budget_overrun)
                self.assertFalse(evidence["release_eligible"])

    def test_output_log_is_bounded_and_retains_live_prefix(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            log = root / "runner.log"
            payload = "import sys;print('started',flush=True);sys.stdout.buffer.write(b'a'*32768)"
            with self.assertRaises(qa_guard.LogBudgetExceeded):
                qa_guard.run_tracked_to_log([sys.executable, "-c", payload],
                                            cwd=root, log=log, timeout=3, byte_limit=512)
            qa_guard.cap_log_evidence(log, "synthetic fixture exceeded", 512)
            self.assertLessEqual(log.stat().st_size, 512)
            self.assertTrue(log.read_bytes().startswith(b"started"))
            self.assertTrue(log.read_bytes().endswith(b"synthetic fixture exceeded\n"))

    def test_timeout_does_not_wait_for_inherited_output_handle(self):
        with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as directory:
            root = Path(directory)
            log = root / "runner.log"
            # The generated grandchild retains stdout but exits independently;
            # runner owns only the direct test child and does not touch the helper.
            helper = "import time; time.sleep(2.4)"
            child = ("import sys,subprocess,time;"
                     f"subprocess.Popen([sys.executable,'-c',{helper!r}]);"
                     "print('child-started',flush=True);time.sleep(8)")
            start = time.perf_counter()
            with self.assertRaises(qa.QAFailure) as raised:
                qa.run_logged([sys.executable, "-c", child], root, log, 0.65)
            self.assertIn("Timed out", str(raised.exception))
            self.assertLess(time.perf_counter() - start, 2.0)
            self.assertIn(b"child-started", log.read_bytes())
            self.assertIn(b"timed out", log.read_bytes())

    def test_retry_only_regular_active_child_share_violation(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "active-child.json"
            path.write_text('{"pid": 42}', encoding="utf-8")
            lock = OSError("synthetic share violation")
            lock.winerror = 32
            wrapped = ValueError("wrapped by strict parser")
            wrapped.__cause__ = lock
            with patch.object(qa_guard, "load_json_object", side_effect=[wrapped, {"pid": 42}]) as read, \
                    patch.object(qa_guard.time, "sleep") as delay:
                self.assertEqual(qa_guard.read_active_children(path), [{"pid": 42}])
                self.assertEqual(read.call_count, 2)
                delay.assert_called_once()
            with patch.object(qa_guard, "load_json_object", side_effect=ValueError("malformed")) as read:
                with self.assertRaises(qa_guard.ScopeError):
                    qa_guard.read_active_children(path)
                self.assertEqual(read.call_count, 1)

    def test_graphics_probe_classification_never_hides_engine_assertion(self):
        for message, recognized in (("WARNING: Failed to initialize GLFW\n", True),
                                    ("WARNING: Failed to initialize GLFW\nFAIL unrelated rule\n", False),
                                    ("ERROR: unrelated asset assertion\n", False)):
            with self.subTest(message=message), tempfile.TemporaryDirectory() as directory:
                root = Path(directory)
                def fail(_command, _work, log, _deadline, **_opts):
                    log.write_text(message)
                    raise qa.QAFailure("native exited")
                with patch.object(qa, "run_logged", side_effect=fail):
                    with self.assertRaises(qa.GraphicsHostUnavailable if recognized else qa.QAFailure) as result:
                        qa.graphics_probe(root / "fixture.exe", root, 5)
                self.assertEqual(isinstance(result.exception, qa.GraphicsHostUnavailable), recognized)


if __name__ == "__main__":
    unittest.main()
