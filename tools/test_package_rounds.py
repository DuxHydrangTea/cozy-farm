"""Regression tests for the historical --require-rN flags and manifest schema."""
import contextlib
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import package as release


class RoundCompatibility(unittest.TestCase):
    def test_each_historical_cli_flag_reaches_matching_gate(self):
        self.assertEqual(list(release.ROUND_HELP), list(range(4, 51)))
        with patch.object(release, "package", return_value=(release.ROOT / "dry.zip", "exe", "zip")) as stage:
            for n in range(4, 51):
                with self.subTest(round=n), patch.object(sys, "argv", ["package", "report.json", f"--require-r{n}"]), contextlib.redirect_stdout(io.StringIO()):
                    self.assertEqual(release.main(), 0)
                    stage.assert_called_with(Path("report.json"), require_extended=False,
                                             save_manifest=False, required_round=n)

    def test_combined_flags_use_strongest_gate_in_any_order(self):
        for flags, expected in [([], 0), (["--require-r50", "--require-r4"], 50),
                                (["--require-r4", "--require-r50", "--require-r50"], 50)]:
            with self.subTest(flags=flags), patch.object(release, "package", return_value=(release.ROOT / "dry.zip", "x", "y")) as stage, patch.object(sys, "argv", ["package", "report.json", "--manifest", "--require-extended", *flags]), contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(release.main(), 0)
                stage.assert_called_once_with(Path("report.json"), require_extended=True,
                                              save_manifest=True, required_round=expected)

    def test_release_manifest_uses_evidence_not_requested_flags(self):
        # The artifact-writing code is real; mock only verification of the binary and launching it.
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            stamp = "20260101T123456000000Z"
            run = root / "qa-results" / stamp
            run.mkdir(parents=True)
            report = {"timestamp_utc": stamp, "cases": {"geometry-source": {"status": "pass"}},
                      "round4": True, "round9": False, "round24": True, "round50": True}
            report_path = run / "report.json"
            report_path.write_text(json.dumps(report), encoding="utf-8")
            exe, readme = b"test binary", b"test readme"
            with patch.object(release, "ROOT", root), patch.object(release, "load_inputs", return_value=(report, exe, readme, release.sha256(exe))) as verify, patch.object(release, "clean_room_smoke", return_value={"version": "0.24.0"}) as smoke, contextlib.redirect_stdout(io.StringIO()):
                archive, _, _ = release.package(report_path, require_extended=False,
                                                save_manifest=True, required_round=24)
            verify.assert_called_once_with(report_path, require_extended=False, required_round=24)
            self.assertEqual(smoke.call_args.args[-1], "0.24.0")
            manifest = json.loads(archive.with_suffix(".manifest.json").read_text(encoding="utf-8"))
            self.assertEqual(manifest["schema"], 1)
            self.assertEqual(manifest["release_version"], "0.24.0")
            keys = [key for key in manifest if key.startswith("qa_round")]
            self.assertEqual(keys, [f"qa_round{n}" for n in range(4, 51)])
            self.assertEqual([k for k in keys if manifest[k]], ["qa_round4", "qa_round24", "qa_round50"])
            self.assertTrue(all(type(manifest[k]) is bool for k in keys))


if __name__ == "__main__":
    unittest.main()
