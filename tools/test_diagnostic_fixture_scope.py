"""Strict synthetic inputs and outputs for the four native diagnostics."""
import hashlib
import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import qa


class DiagnosticFixtureTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="cozy-diagnostic-synthetic-")
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()
        self.work = self.root / "case"
        self.work.mkdir()

    def marker(self, kind):
        name, raw = qa.DIAGNOSTIC_FIXTURES[kind]
        self.assertEqual((self.work / name).read_bytes(), raw)
        self.assertNotIn(b"\n", raw)
        return self.work / name

    def test_marker_is_exact_and_detects_reuse_changed_bytes_and_extra_tree(self):
        qa.start_diagnostic_fixture(self.work, "photo")
        marker = self.marker("photo")
        qa.check_diagnostic_fixture(self.work, "photo", set())
        with self.assertRaisesRegex(qa.QAFailure, "fresh"):
            qa.start_diagnostic_fixture(self.work, "photo")
        (self.work / "profiles").mkdir()
        with self.assertRaisesRegex(qa.QAFailure, "unexpected file tree"):
            qa.check_diagnostic_fixture(self.work, "photo", set())
        (self.work / "profiles").rmdir()
        marker.write_bytes(marker.read_bytes() + b"\n")
        with self.assertRaisesRegex(qa.QAFailure, "changed its synthetic marker"):
            qa.check_diagnostic_fixture(self.work, "photo", set())

    def test_occupied_capture_workspace_never_launches(self):
        fake = self.work / "cozy-save.json"
        fake.write_bytes(b"synthetic already present")
        with patch.object(qa, "run_logged", side_effect=AssertionError("launched child")):
            with self.assertRaisesRegex(qa.QAFailure, "fresh"):
                qa.round6_case(Path("candidate.exe"), self.work, "f2-photo", 1)
        self.assertEqual(fake.read_bytes(), b"synthetic already present")
        self.assertEqual(list(self.work.iterdir()), [fake])

    def mock_persistence(self, unexpected=None):
        seen = []
        fixture = b'{"version":6,"farm":{"day":3,"clock":512,"coins":303,"market_supply_day":0}}'

        def run(argv, work, log, _timeout):
            self.marker("persistence")
            flag = argv[1]
            seen.append(flag)
            log.write_bytes(b"QA_TEST_PASS\n")
            target = work / "qa-persistence-save.json"
            if flag.endswith("-write"):
                target.write_bytes(fixture)
                if unexpected == "backup":
                    target.with_suffix(".json.bak").write_bytes(b"synthetic backup")
            elif unexpected == "rewrite":
                target.write_bytes(fixture + b"\n")
            return "PASS synthetic step\nQA_TEST_PASS\n", .01
        return run, seen, fixture

    def test_persistence_checks_generated_v6_and_unchanged_fresh_read(self):
        run, seen, fixture = self.mock_persistence()
        with patch.object(qa, "run_logged", side_effect=run):
            result = qa.persistence_case(Path("candidate.exe"), self.work, 1)
        self.assertEqual(seen, ["--test-save-write", "--test-save-read"])
        self.assertEqual(result["fixture_sha256"], hashlib.sha256(fixture).hexdigest())
        self.assertTrue(result["fresh_read_unchanged"])

    def test_persistence_refuses_backup_before_chaining_reader(self):
        run, seen, _ = self.mock_persistence("backup")
        with patch.object(qa, "run_logged", side_effect=run):
            with self.assertRaisesRegex(qa.QAFailure, "unexpected file tree"):
                qa.persistence_case(Path("candidate.exe"), self.work, 1)
        self.assertEqual(seen, ["--test-save-write"])

    def test_persistence_refuses_semantically_equal_rewrite(self):
        run, _, _ = self.mock_persistence("rewrite")
        with patch.object(qa, "run_logged", side_effect=run):
            with self.assertRaisesRegex(qa.QAFailure, "reader changed"):
                qa.persistence_case(Path("candidate.exe"), self.work, 1)

    def test_photo_requires_one_file_with_exact_nesting(self):
        qa.start_diagnostic_fixture(self.work, "photo")
        self.marker("photo")
        (self.work / "runtime.log").write_bytes(b"log")
        pictures = self.work / "screenshots"
        pictures.mkdir()
        photo = pictures / "cozy-photo-day000001-farm-studio-synthetic.png"
        photo.write_bytes(b"not decoded by the name/tree gate")
        pattern = r"cozy-photo-day000001-farm-studio-[A-Za-z0-9_-]+[.]png"
        self.assertEqual(qa.one_diagnostic_photo(self.work, pattern), photo)
        (pictures / "unexpected").mkdir()
        with self.assertRaisesRegex(qa.QAFailure, "exactly one"):
            qa.one_diagnostic_photo(self.work, pattern)

    def test_localized_requires_marker_and_exact_options_tree(self):
        required = ("English remains the default", "language is distinct from the save row",
                    "applies immediately without saving", "preview creates no settings file",
                    "explicit Save Options writes independent preferences", "fresh session loads language",
                    "previews English without rewriting", "saved Vietnamese preference stays")

        def run(argv, work, log, _timeout):
            self.assertEqual(argv[1], "--test-localized-ui")
            self.marker("localized-ui")
            (work / "cozy-options.json").write_text(json.dumps({"version": 3, "preferences": {
                "reduced_motion": False, "overview": False, "high_contrast": False,
                "diagnostics": False, "bar_custom": False, "bar_layout": [0] * 9,
                "vietnamese_ui": True,
            }}), encoding="utf-8")
            log.write_bytes(b"log")
            return "\n".join(f"PASS {line}" for line in required) + "\nQA_TEST_PASS\n", .01

        with patch.object(qa, "run_logged", side_effect=run):
            result = qa.localized_ui_replay(Path("candidate.exe"), self.work, 1)
        self.assertEqual(result["settings_files_created"], 1)
        self.assertEqual(result["save_files_created"], 0)
