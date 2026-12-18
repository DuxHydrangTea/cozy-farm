"""Exercise clean manufacturing and source witnesses only in synthetic Git repositories."""
import contextlib
from copy import deepcopy
import io
import json
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import zipfile

import package as release
import release_provenance as provenance


STAMP = "20261218T125500999999Z"


@unittest.skipUnless(shutil.which("git"), "local Git is required for commit fixture tests")
class ReleaseProvenanceTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.base = Path(self.temp.name).resolve()
        self.root = self.base / "repo"
        self.root.mkdir()
        self.git("init", "-q")
        self.git("config", "--local", "user.name", "Fixture Author")
        self.git("config", "--local", "user.email", "fixture@example.invalid")
        self.git("config", "--local", "core.autocrlf", "false")
        (self.root / "README.md").write_bytes(b"generated QA guide\n")
        (self.root / "main.odin").write_bytes(b"package synthetic_fixture\n")
        (self.root / "cozy-save.json").write_bytes(b"synthetic sentinel excluded by filename")
        self.git("add", "--", "README.md", "main.odin", "cozy-save.json")
        self.git("commit", "-q", "-m", "legacy synthetic input")
        self.before = self.git("rev-parse", "HEAD").decode().strip()
        (self.root / "main.odin").write_bytes(b"package integrated_fixture\n")
        self.git("add", "--", "main.odin")
        self.git("commit", "-q", "-m", "integrated source fixture")
        self.commit = self.git("rev-parse", "HEAD").decode().strip()

    def git(self, *args):
        return subprocess.check_output(["git", "-C", str(self.root), *args])

    def fake_executable(self):
        # Not executed: only enough of an AMD64 PE envelope for the portable byte gate.
        body = bytearray(160)
        body[:2] = b"MZ"
        struct.pack_into("<I", body, 60, 72)
        body[72:76] = b"PE\x00\x00"
        struct.pack_into("<H", body, 76, 0x8664)
        return bytes(body)

    def qa_report(self):
        run = self.root / "qa-results" / STAMP
        run.mkdir(parents=True)
        exe = self.fake_executable()
        readme = (self.root / "README.md").read_bytes()
        (run / release.NAME).write_bytes(exe)
        (run / "tested-readme.md").write_bytes(readme)
        cases = {k: {"status": "pass"} for k in release.CORE_CASES}
        snapshot = provenance.candidate_snapshot(self.root)
        _, refs, _ = provenance.commit_entries(self.root, self.commit)
        sha = provenance.committed_input_hashes(self.root, self.commit, refs)["odin_source_sha256"]
        cases["geometry-source"]["source_sha256"] = sha
        cases["build"].update(built_now=True, executable_sha256=release.sha256(exe), compiled_source_sha256=sha)
        cases["artifact-integrity"] = {"status": "pass", "executable_sha256": release.sha256(exe),
                                       "unchanged_through_last_case": True}
        value = {"status": "pass", "timestamp_utc": STAMP, "graphics_requested": True, "cases": cases,
                 "readme_sha256": release.sha256(readme), "provenance": snapshot, "provenance_end": snapshot}
        path = run / "report.json"
        path.write_text(json.dumps(value), encoding="utf-8")
        return path, value

    def test_scope_reports_tracked_exclusions_without_reading_them(self):
        with patch.object(provenance, "_source_bytes", wraps=provenance._source_bytes) as reader:
            witness = provenance.candidate_snapshot(self.root)
        self.assertEqual(witness["origin"], "commit-exact")
        self.assertTrue(all(call.args[1] != "cozy-save.json" for call in reader.call_args_list))
        observed = provenance.audit_scope(self.root, self.commit, self.before)
        self.assertTrue(observed["historical_game_files_tracked"])
        self.assertTrue(observed["scope_pass"])
        self.assertEqual(observed["changed"], ["main.odin"])
        exact = provenance.audit_scope(self.root, self.commit, self.before, ["main.odin"])
        self.assertTrue(exact["scope_pass"])
        wrong = provenance.audit_scope(self.root, self.commit, self.before, ["README.md"])
        self.assertEqual(wrong["expected_scope_difference"], {"missing": ["README.md"], "extra": ["main.odin"]})
        self.assertFalse(wrong["scope_pass"])
        (self.root / "cozy-save.json").write_bytes(b"different synthetic sentinel")
        self.git("add", "--", "cozy-save.json")
        blocked = provenance.audit_scope(self.root, self.commit, self.before)
        self.assertEqual(blocked["excluded_staged"], ["cozy-save.json"])
        self.assertFalse(blocked["scope_pass"])

    def test_export_contains_only_commit_source_and_detects_harness_edits(self):
        dest = self.base / "export"
        original = provenance.export_candidate(self.root, self.commit, dest)
        self.assertNotIn("cozy-save.json", original["git_blobs"])
        self.assertFalse((dest / "cozy-save.json").exists())
        self.assertEqual(provenance.candidate_snapshot(dest)["origin"], "export-exact")
        self.assertEqual(set(path.name for path in dest.iterdir()),
                         {"README.md", "main.odin", provenance.EXPORT_RECEIPT})
        with self.assertRaises(FileExistsError):
            provenance.export_candidate(self.root, self.commit, dest)
        (dest / "main.odin").write_bytes(b"package harness_override\n")
        diagnostic = provenance.candidate_snapshot(dest)
        self.assertEqual(diagnostic["origin"], "source-export-diagnostic")
        self.assertIn("main.odin", diagnostic["changed_source_paths"])

    def test_strict_manufacturing_and_read_only_stage_inspection(self):
        report, data = self.qa_report()
        with patch.object(release, "ROOT", self.root), contextlib.redirect_stdout(io.StringIO()):
            archive, exe_sha, _ = release.package(report, require_extended=False, save_manifest=True,
                                                   required_round=0, expect_commit=self.commit)
            verified = release.inspect_stage(archive)
            side = archive.with_suffix(".manifest.json")
            pair = (archive.read_bytes(), side.read_bytes())
            self.assertEqual(verified["status"], "verified")
            self.assertEqual(verified["members"], [release.NAME, release.DOC_NAME])
            manifest = json.loads(pair[1])
            self.assertEqual(manifest["strict_candidate"]["git_commit"], self.commit)
            self.assertEqual(exe_sha, manifest["executable_sha256"])
            with self.assertRaisesRegex(release.PackagingError, "already exists"):
                release.package(report, require_extended=False, save_manifest=True, required_round=0)
            self.assertEqual(pair, (archive.read_bytes(), side.read_bytes()))
            orphan = archive.with_suffix(".held")
            archive.rename(orphan)
            with self.assertRaisesRegex(release.PackagingError, "Orphan"):
                release.inspect_stage(archive)
            orphan.rename(archive)
            original = archive.read_bytes()
            archive.write_bytes(original + b"broken synthetic bytes")
            with self.assertRaisesRegex(release.PackagingError, "ZIP SHA"):
                release.inspect_stage(archive)
            self.assertTrue(side.is_file())
            archive.write_bytes(original)
            data["elapsed_seconds"] = 12
            report.write_text(json.dumps(data), encoding="utf-8")
            with self.assertRaisesRegex(release.PackagingError, "report SHA"):
                release.inspect_stage(archive)

    def test_report_rewrite_during_manufacture_never_publishes(self):
        report, _ = self.qa_report()
        target_zip = zipfile.ZipFile
        written = False

        def mutate(path, mode="r", *args, **kwargs):
            nonlocal written
            if not written and mode == "w":
                with report.open("ab") as handle:
                    handle.write(b"\n")
                written = True
            return target_zip(path, mode, *args, **kwargs)

        with patch.object(release, "ROOT", self.root), patch.object(release.zipfile, "ZipFile", side_effect=mutate):
            with self.assertRaisesRegex(release.PackagingError, "report changed"):
                release.package(report, require_extended=False, save_manifest=True, required_round=0)
        self.assertTrue(written)
        self.assertEqual(list((self.root / "dist").iterdir()), [])

    def test_strict_mode_rejects_a_different_head_or_self_consistent_fake_source_sha(self):
        report_path, original = self.qa_report()
        with patch.object(release, "ROOT", self.root):
            for data, expected, description in (
                (original, self.before, "expected integrated commit"),
                ({**original, "provenance_end": {"bad": "changed"}}, self.commit, "changed during QA"),
            ):
                report_path.write_text(json.dumps(data), encoding="utf-8")
                report, _, _, binary = release.load_inputs(report_path, require_extended=False, required_round=0)
                with self.assertRaisesRegex(release.PackagingError, description):
                    release.strict_release_candidate(report, expected, binary)
            edited = deepcopy(original)
            edited["cases"]["geometry-source"]["source_sha256"] = "a" * 64
            edited["cases"]["build"]["compiled_source_sha256"] = "a" * 64
            with self.assertRaisesRegex(release.PackagingError, "source SHA"):
                release.strict_release_candidate(edited, self.commit, release.sha256(self.fake_executable()))

    def test_missing_required_gate_is_a_real_validator_failure_not_a_fake_launcher(self):
        report_path, original = self.qa_report()
        original["cases"].pop("gameplay")
        report_path.write_text(json.dumps(original), encoding="utf-8")
        with patch.object(release, "ROOT", self.root):
            with self.assertRaisesRegex(release.PackagingError, "gameplay"):
                release.package(report_path, require_extended=False, save_manifest=True, required_round=0)
            self.assertFalse((self.root / "dist").exists())

    def test_clean_room_has_synthetic_home_and_help_conflict_contract(self):
        root = self.root
        run = root / "qa-results" / STAMP
        run.mkdir(parents=True)
        exe, doc = self.fake_executable(), b"generated clean-room guide"
        archive = root / "synthetic.zip"
        with zipfile.ZipFile(archive, "w") as bundle:
            bundle.writestr(release.NAME, exe)
            bundle.writestr(release.DOC_NAME, doc)
        def fake_child(args, **kwargs):
            env = kwargs["env"]
            for key in ("HOME", "USERPROFILE", "APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
                self.assertTrue(Path(env[key]).is_relative_to(run))
            self.assertNotIn("COZY_REAL_PROFILE_TEST", env)
            flag = args[1]
            code = 2 if flag == "--choose-farm" else 0
            stdout = {
                "--version": "Cozy Hollow Farm 0.50.0\n",
                "--help": " ".join(release.CLEAN_ROOM_HELP),
                "--test": "PASS synthetic\nQA_TEST_PASS\n",
                "--choose-farm": "--choose-farm cannot combine with --profile, --demo or --practice\n",
            }[flag]
            return subprocess.CompletedProcess(args, code, stdout, "")
        with patch.object(release, "ROOT", root), patch.dict(release.os.environ, {"COZY_REAL_PROFILE_TEST": "withheld"}), patch.object(release, "run_tracked", side_effect=fake_child), contextlib.redirect_stdout(io.StringIO()):
            result = release.clean_room_smoke(archive, run, release.sha256(exe), release.sha256(doc), "0.50.0")
        self.assertTrue(result["synthetic_profile_environment"])
        self.assertEqual(result["invalid_profile_flags_exit_code"], 2)
        self.assertIn("--choose-farm --demo", result["commands"])

    def test_new_locale_contract_checks_both_help_languages_and_redacts_bad_name(self):
        root = self.root
        run = root / "qa-results" / STAMP
        run.mkdir(parents=True)
        exe, doc = self.fake_executable(), b"localized fixture"
        archive = root / "synthetic-localized.zip"
        with zipfile.ZipFile(archive, "w") as bundle:
            bundle.writestr(release.NAME, exe)
            bundle.writestr(release.DOC_NAME, doc)
        variant = {"announce": True, "leak": False, "vi_exit": 2, "vi_help": True}
        seen = []

        def fake_child(args, **kwargs):
            flags = tuple(args[1:])
            seen.append(flags)
            regular = {
                ("--version",): (0, "Cozy Hollow Farm 0.50.0\n"),
                ("--help",): (0, " ".join(release.CLEAN_ROOM_HELP) + (" --lang=en" if variant["announce"] else "")),
                ("--test",): (0, "PASS synthetic\nQA_TEST_PASS\n"),
                ("--choose-farm", "--demo"): (2, "--choose-farm cannot combine with --profile, --demo or --practice"),
                ("--help", "--lang=en"): (0, "--lang=en --lang=vi for this launch only"),
                ("--help", "--lang=vi"): (0, "--lang=en --lang=vi Ngôn ngữ của lượt này" if variant["vi_help"] else "--lang=vi only"),
            }
            if flags in regular:
                code, stdout = regular[flags]
            else:
                self.assertEqual(flags, release.CLEAN_ROOM_LOCALE_COMMANDS[-1][1])
                code = variant["vi_exit"]
                stdout = "--choose-farm không dùng cùng --profile, --demo hoặc --practice"
                if variant["leak"]:
                    stdout += " " + release.CLEAN_ROOM_PRIVATE_SLUG
            return subprocess.CompletedProcess(args, code, stdout, "")

        def check(**kwargs):
            return release.clean_room_smoke(archive, run, release.sha256(exe),
                                            release.sha256(doc), "0.50.0", **kwargs)

        with patch.object(release, "ROOT", root), patch.object(release, "run_tracked", side_effect=fake_child), contextlib.redirect_stdout(io.StringIO()):
            localized = check()
            self.assertTrue(localized["localized_launch_contract"])
            self.assertNotIn(release.CLEAN_ROOM_PRIVATE_SLUG, " ".join(localized["commands"]))
            self.assertIn(("--help", "--lang=vi"), seen)
            variant["announce"] = False
            self.assertNotIn("localized_launch_contract", check())
            self.assertTrue(check(require_locale=True)["localized_launch_contract"])
            variant["leak"] = True
            with self.assertRaisesRegex(release.PackagingError, "disclosed"):
                check(require_locale=True)
            variant.update(leak=False, vi_exit=0)
            with self.assertRaisesRegex(release.PackagingError, "unexpected exit"):
                check(require_locale=True)
            variant.update(vi_exit=2, vi_help=False)
            with self.assertRaisesRegex(release.PackagingError, "Vietnamese help"):
                check(require_locale=True)


if __name__ == "__main__":
    unittest.main()
