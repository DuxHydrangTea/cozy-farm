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


class ProgressSchemaCompatibility(unittest.TestCase):
    """Exercise the real verifier, without making a ZIP or launching an exe."""

    def setUp(self):
        scope = tempfile.TemporaryDirectory()
        self.addCleanup(scope.cleanup)
        self.root = Path(scope.name).resolve()
        scope = patch.object(release, "ROOT", self.root)
        scope.start()
        self.addCleanup(scope.stop)
        stamp = "20260101T123456000000Z"
        run = self.root / "qa-results" / stamp
        run.mkdir(parents=True)
        self.report_path = run / "report.json"

        binary = bytearray(70)
        binary[:2] = b"MZ"
        binary[60] = 64
        binary[64:] = b"PE\0\0\x64\x86"
        (run / release.NAME).write_bytes(binary)
        readme = b"synthetic verified README"
        (run / "tested-readme.md").write_bytes(readme)

        # All non-schema R24 gates must still pass (including R20 and R22+).
        cases = {name: {"status": "pass"} for name in release.CORE_CASES + release.EXTENDED_CASES}
        for n in range(4, 25):
            for name in getattr(release, f"R{n}_CASES"):
                if not name.startswith("save-migration-"):
                    cases[name] = {"status": "pass"}
        cases["build"].update(built_now=True, executable_sha256=release.sha256(binary))
        cases["gameplay"].update(
            courier_rules_checks=12, farm_chest_checks=19,
            walking_route_checks={"solver": 8, "market": 5, "transient_save": 18},
            focus_assist_checks={"farm": 7, "town": 6, "labels": 26, "v5_transience": 12},
            scenery_view_checks={"bounds_and_fallback": 26, "farm": 6, "town": 4, "quest_independence": 7},
            animal_care_checks={"status": 8, "trade_stock": 10, "guide": 9, "v5_transience": 13},
        )
        for name in ("paced-1920x1080", "paced-long-1920x1080"):
            cases[name]["paced_backend"] = "raylib-cap"
        for name in release.R22_CASES:
            cases[name]["same_decoded_pixels_per_pair"] = True
        cases["localized-ui-replay"]["options_version"] = 3
        self.report = dict(
            timestamp_utc=stamp, status="pass", extended=True, graphics_requested=True,
            expected_options_schema=3, readme_sha256=release.sha256(readme),
            cases=cases, **{f"round{n}": True for n in range(4, 25)},
        )

    def set_version(self, version):
        self.report["expected_progress_schema"] = version
        for source in range(1, 5):
            self.report["cases"][f"save-migration-v{source}-v{version}"] = {
                "status": "pass", "target_schema": version, f"v{source}_backup_byte_identical": True,
            }

    def verify(self):
        self.report_path.write_text(json.dumps(self.report), encoding="utf-8")
        report, _, _, _ = release.load_inputs(self.report_path, require_extended=False, required_round=24)
        self.assertFalse((self.root / "dist").exists())
        return report

    def test_historical_v5_and_current_v6_evidence(self):
        for schema in (5, 6):
            with self.subTest(schema=schema):
                self.set_version(schema)
                self.assertEqual(self.verify()["expected_progress_schema"], schema)
                for source in range(1, 5):
                    self.report["cases"].pop(f"save-migration-v{source}-v{schema}")

    def test_vietnamese_start_requires_one_extra_status_check_for_v6(self):
        cases = {"start-vietnamese-headless": {
            "label_multiset_matches": True, "native_window": False, "unexpected_files_created": 0,
        }}
        for key in ("start-vietnamese-panels-1280x720", "start-vietnamese-panels-960x600"):
            cases[key] = {"images": ["qa-vi-lesson.png", "qa-vi-order.png", "qa-vi-festival.png",
                                      "qa-vi-health.png", "qa-vi-picker.png"]}
        headless = cases["start-vietnamese-headless"]
        for schema, pass_count in ((5, 27), (6, 28)):
            with self.subTest(schema=schema):
                headless["reported_passes"] = pass_count
                release.verify_start_locale_evidence({"round42": True}, cases, schema)
                headless["reported_passes"] = 55 - pass_count
                with self.assertRaisesRegex(release.PackagingError, "R42 requires"):
                    release.verify_start_locale_evidence({"round42": True}, cases, schema)
        headless["reported_passes"] = 28
        cases["start-vietnamese-panels-960x600"]["images"].pop()
        with self.assertRaisesRegex(release.PackagingError, "R42 requires"):
            release.verify_start_locale_evidence({"round42": True}, cases, 6)

    def test_unsupported_and_malformed_report_schema(self):
        self.set_version(6)
        for invalid in (4, 7, "6", 6.0, True, None):
            with self.subTest(schema=invalid):
                self.report["expected_progress_schema"] = invalid
                with self.assertRaisesRegex(release.PackagingError, "Expected progress schema V5 or V6"):
                    self.verify()

    def test_v6_cannot_reuse_or_mislabel_migration_evidence(self):
        self.set_version(6)
        cases = self.report["cases"]
        key = "save-migration-v4-v6"
        original = cases.pop(key)
        cases["save-migration-v4-v5"] = {"status": "pass", "target_schema": 5, "v4_backup_byte_identical": True}
        with self.assertRaisesRegex(release.PackagingError, "save-migration-v4-v6"):
            self.verify()
        for wrong in ({"target_schema": 5}, {"target_schema": 6.0},
                      {"v4_backup_byte_identical": False}, {"status": "fail"}):
            with self.subTest(evidence=wrong):
                cases[key] = {**original, **wrong}
                with self.assertRaisesRegex(release.PackagingError, "save-migration-v4-v6"):
                    self.verify()
        cases[key] = original
        self.assertEqual(self.verify()["expected_progress_schema"], 6)


if __name__ == "__main__":
    unittest.main()
