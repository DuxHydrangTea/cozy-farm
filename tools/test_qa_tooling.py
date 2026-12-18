"""Headless compatibility and failure tests for the QA and packaging CLIs."""
import contextlib
import io
import json
import struct
import sys
import tempfile
import unittest
import zlib
from pathlib import Path
from unittest.mock import patch

import package as release
import qa
from qa_json import load_json_object


class QAToolsTest(unittest.TestCase):
    def test_legacy_profiles_keep_all_round_flags_and_evidence(self):
        parser = qa.build_parser()
        for n in [0, *range(4, 51)]:
            with self.subTest(round=n):
                args = parser.parse_args([f"--round{n}"] if n else [])
                self.assertEqual(qa.apply_rounds(args), n)
                self.assertEqual(args.extended, n >= 4)
                self.assertEqual(qa.round_evidence(n),
                                 {f"round{i}": i <= n for i in range(4, 51)})
        args = parser.parse_args(["--round50", "--round4", "--round50"])
        self.assertEqual(qa.apply_rounds(args), 50)

    def test_visual_profile_selection_from_threshold(self):
        def case_at(number):
            summary = {"cases": {}}
            def record(summary, name, _work, _case):
                summary["cases"][name] = {}
                return True
            with patch.object(qa, "output_case", side_effect=record):
                self.assertTrue(qa.render_suite(summary, Path("test-run"), Path("fake-game"),
                                               timeout=9, min_fps=None, max_p95=None,
                                               extended=number >= 4, required_round=number))
            return set(summary["cases"])
        c4, c25, c50 = [case_at(n) for n in (4, 25, 50)]
        self.assertTrue(c4 < c25 < c50)
        self.assertIn("rare-bag-960x600", c4)
        self.assertNotIn("practice-scenes-960x600", c4)
        self.assertIn("practice-scenes-960x600", c25)
        self.assertIn("practice-scenes-1280x720", c25)
        self.assertTrue(any(name.startswith("render-frame-parity") for name in c50))
        self.assertFalse(any(name.startswith("render-frame-parity") for name in c25))

    def test_runtime_failure_keeps_green_build_and_links_own_artifacts(self):
        with tempfile.TemporaryDirectory() as tmp:
            work = Path(tmp) / "failed-case"
            def fail(work):
                (work / "stdout.log").write_text("diagnostic", encoding="utf-8")
                (work / "last-frame.png").write_bytes(b"fixture")
                raise qa.QAFailure("verification failed")
            summary = {"cases": {"build": {"status": "pass", "executable_sha256": "digest"}}}
            with contextlib.redirect_stdout(io.StringIO()):
                self.assertFalse(qa.output_case(summary, "graphics", work, fail))
            runner = qa.record_suite_failure(summary, OSError("unexpected shutdown"), "now", 1.0)
            self.assertEqual(runner, "runner")
            self.assertEqual(summary["cases"]["build"]["executable_sha256"], "digest")
            self.assertEqual(summary["cases"]["graphics"]["error_type"], "QAFailure")
            self.assertEqual(summary["cases"]["graphics"]["logs"], ["failed-case/stdout.log"])
            self.assertEqual(summary["cases"]["graphics"]["screenshots"], ["failed-case/last-frame.png"])
            summary = {"cases": {}}
            self.assertEqual(qa.record_suite_failure(summary, OSError("missing compiler"), "now", 1), "build")
            self.assertEqual(summary["cases"]["build"]["build_log"], "build.log")

    def test_png_accepts_contiguous_idat_and_rejects_misordered_or_unknown(self):
        def chunk(kind, data):
            value = kind + data
            return struct.pack(">I", len(data)) + value + struct.pack(">I", zlib.crc32(value))
        signature = qa.PNG_SIGNATURE
        hdr = chunk(b"IHDR", struct.pack(">IIBBBBB", 2, 1, 8, 2, 0, 0, 0))
        raw = bytes((0, 1, 2, 3, 4, 5, 6))
        comp = zlib.compress(raw)
        ids = (chunk(b"IDAT", comp[:5]), chunk(b"IDAT", comp[5:]))
        end = chunk(b"IEND", b"")
        self.assertEqual(qa.read_png(signature + hdr + b"".join(ids) + end, (2, 1)), (2, 1, 3, raw))
        with self.assertRaisesRegex(qa.QAFailure, "consecutive"):
            qa.read_png(signature + hdr + ids[0] + chunk(b"tEXt", b"Key\x00Value") + ids[1] + end, (2, 1))
        with self.assertRaisesRegex(qa.QAFailure, "critical PNG"):
            qa.read_png(signature + hdr + chunk(b"FANC", b"unused") + b"".join(ids) + end, (2, 1))
        with self.assertRaisesRegex(qa.QAFailure, "palette"):
            qa.read_png(signature + hdr + chunk(b"PLTE", b"\0\0\0") * 2 + b"".join(ids) + end, (2, 1))

    def test_bounded_json_rejects_ambiguous_inputs(self):
        with tempfile.TemporaryDirectory() as tmp:
            report = Path(tmp) / "report.json"
            for body, message in [(b'{"a":1,"a":2}', "duplicate key"), (b'{"a":NaN}', "non-finite"),
                                  (b'{"a":1e999}', "non-finite"), (b"[]", "top-level"), (bytes([255]), "Invalid JSON")]:
                with self.subTest(message=message):
                    report.write_bytes(body)
                    with self.assertRaisesRegex(ValueError, message):
                        load_json_object(report)
            report.write_bytes(b'{"ok":true}')
            self.assertEqual(load_json_object(report), {"ok": True})
            with self.assertRaisesRegex(ValueError, "exceeds"):
                load_json_object(report, limit=3)

    def test_focused_result_is_diagnostic_not_packageable(self):
        with tempfile.TemporaryDirectory() as tmp, contextlib.redirect_stdout(io.StringIO()):
            root = Path(tmp)
            with patch.object(qa, "ROOT", root), patch.object(qa, "negative_case", return_value={}), patch.object(sys, "argv", ["qa", "--focused", "validators"]):
                self.assertEqual(qa.main(), 0)
            diag, = root.glob("qa-results/*/diagnostic.json")
            data = load_json_object(diag)
            self.assertFalse(data["release_eligible"])
            self.assertEqual(data["scope"], "diagnostic")
            self.assertFalse(diag.with_name("report.json").exists())
            with patch.object(release, "ROOT", root):
                with self.assertRaisesRegex(release.PackagingError, "report.json"):
                    release.load_inputs(diag, require_extended=False, required_round=0)
                renamed = diag.with_name("report.json")
                diag.rename(renamed)
                with self.assertRaisesRegex(release.PackagingError, "diagnostic"):
                    release.load_inputs(renamed, require_extended=False, required_round=0)

    def test_verify_only_reads_inputs_without_calling_package_or_writing_files(self):
        with tempfile.TemporaryDirectory() as tmp, contextlib.redirect_stdout(io.StringIO()) as shown:
            root = Path(tmp)
            with patch.object(release, "ROOT", root), patch.object(release, "load_inputs", return_value=({}, b"exe", b"doc", "dummy")) as load, patch.object(release, "package") as package, patch.object(sys, "argv", ["package", "report.json", "--verify-only", "--require-r25"]):
                self.assertEqual(release.main(), 0)
            package.assert_not_called()
            load.assert_called_once_with(Path("report.json"), require_extended=False, required_round=25)
            self.assertEqual(list(root.iterdir()), [])
            self.assertIn("clean-room smoke not run", shown.getvalue())

    def test_zip_reproducibility_and_manifest_failure_rollback(self):
        with tempfile.TemporaryDirectory() as tmp, contextlib.redirect_stdout(io.StringIO()):
            top = Path(tmp)
            stamp = "20260101T123456000000Z"
            report = {"timestamp_utc": stamp, "cases": {"geometry-source": {"status": "pass"}}}
            payload = b"exe fixture"
            doc = b"guide snapshot"
            verified = (report, payload, doc, release.sha256(payload))
            archives = []
            for suffix in ("a", "b"):
                root = top / suffix
                run = root / "qa-results" / stamp
                run.mkdir(parents=True)
                report_path = run / "report.json"
                report_path.write_text(json.dumps(report), encoding="utf-8")
                with patch.object(release, "ROOT", root), patch.object(release, "load_inputs", return_value=verified):
                    if suffix == "a":
                        with patch.object(release.json, "dumps", side_effect=OSError("manifest write failed")):
                            with self.assertRaisesRegex(OSError, "manifest write failed"):
                                release.package(report_path, require_extended=False, save_manifest=True, required_round=0)
                        self.assertEqual(list((root / "dist").iterdir()), [])
                        publish = release.publish_new
                        def fail_zip(source, destination):
                            if destination.suffix == ".zip":
                                raise OSError("ZIP not published")
                            publish(source, destination)
                        with patch.object(release, "publish_new", side_effect=fail_zip):
                            with self.assertRaisesRegex(OSError, "ZIP not published"):
                                release.package(report_path, require_extended=False, save_manifest=True, required_round=0)
                        self.assertEqual(list((root / "dist").iterdir()), [])
                    archive, _, digest = release.package(report_path, require_extended=False,
                                                         save_manifest=True, required_round=0)
                    archives.append((archive.read_bytes(), digest))
                    prev_manifest = archive.with_suffix(".manifest.json").read_bytes()
                    with self.assertRaisesRegex(release.PackagingError, "already exists"):
                        release.package(report_path, require_extended=False, save_manifest=True, required_round=0)
                    self.assertEqual(archive.with_suffix(".manifest.json").read_bytes(), prev_manifest)
            self.assertEqual(archives[0], archives[1])


if __name__ == "__main__":
    unittest.main()
