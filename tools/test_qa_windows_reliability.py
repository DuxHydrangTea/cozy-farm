"""Regression tests for frozen fixtures and Windows QA/release path handling."""
import contextlib
import hashlib
import io
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import overnight
import package as release
import qa
import qa_guard


ROOT = Path(__file__).resolve().parents[1]


def create_directory_alias(target: Path, alias: Path) -> None:
    if os.name != "nt":
        alias.symlink_to(target, target_is_directory=True)
        return
    subprocess.run(
        ["powershell.exe", "-NoProfile", "-NonInteractive", "-Command",
         "$ErrorActionPreference = 'Stop'; "
         "New-Item -ItemType Junction -Path $env:COZY_TEST_ALIAS -Target $env:COZY_TEST_TARGET | Out-Null"],
        env=dict(os.environ, COZY_TEST_ALIAS=str(alias), COZY_TEST_TARGET=str(target)),
        check=True, capture_output=True,
    )


class QAReliabilityTest(unittest.TestCase):
    @unittest.skipUnless(shutil.which("git"), "Git is needed for the autocrlf regression")
    def test_migration_bytes_survive_real_autocrlf_checkout(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            fixtures = root / "tools" / "fixtures"
            fixtures.mkdir(parents=True)
            attrs = (ROOT / ".gitattributes").read_bytes()
            (root / ".gitattributes").write_bytes(attrs)
            for version in qa.MIGRATION_FIXTURE_SHA:
                (fixtures / f"qa-migration-v{version}.json").write_bytes(qa.migration_fixture(ROOT, version))
            control = fixtures / "ordinary-note.txt"
            control.write_bytes(b"a normal text file\n")
            def git(*args):
                return subprocess.check_output(["git", *args], cwd=root, stderr=subprocess.PIPE)
            git("init", "--quiet")
            git("config", "--local", "core.autocrlf", "true")
            git("add", "--", ".gitattributes", "tools/fixtures")
            for f in fixtures.iterdir():
                f.write_bytes(b"intentionally replaced by checkout")
            git("checkout-index", "--force", "--all")
            self.assertEqual(control.read_bytes(), b"a normal text file\r\n")
            for version, expected in qa.MIGRATION_FIXTURE_SHA.items():
                with self.subTest(version=version):
                    path = f"tools/fixtures/qa-migration-v{version}.json"
                    self.assertIn(b"text: unset", git("check-attr", "text", "--", path))
                    self.assertEqual(hashlib.sha256(qa.migration_fixture(root, version)).hexdigest(), expected)

    def test_preflight_detects_crlf_before_any_build(self):
        with tempfile.TemporaryDirectory() as tmp, contextlib.redirect_stdout(io.StringIO()):
            root = Path(tmp)
            (root / "README.md").write_text("temporary", encoding="utf-8")
            (root / "main.odin").write_text('package cozy_farm\nimport rl "vendor:raylib"\ncheck :: proc(){ rl.DrawText(nil,0,0,20,{}) }\n', encoding="utf-8")
            for version in qa.MIGRATION_FIXTURE_SHA:
                path = root / "tools" / "fixtures" / f"qa-migration-v{version}.json"
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(qa.migration_fixture(ROOT, version))
            bad = root / "tools" / "fixtures" / "qa-migration-v2.json"
            bad.write_bytes(bad.read_bytes().replace(b"\n", b"\r\n"))
            with patch.object(qa, "ROOT", root), patch.object(qa, "run_logged") as launch, patch.object(sys, "argv", ["qa", "--round4", "--skip-visual"]):
                self.assertEqual(qa.main(), 1)
            launch.assert_not_called()
            report, = root.glob("qa-results/*/report.json")
            data = json.loads(report.read_text(encoding="utf-8"))
            failure = data["cases"]["migration-fixtures"]
            self.assertEqual(failure["status"], "fail")
            self.assertIn("qa-migration-v2.json: Windows CRLF", failure["error"])
            self.assertNotIn("build", data["cases"])

    def test_compiler_path_and_game_digest(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            odin = root / "odin.exe"
            odin.write_bytes(b"fixture")
            with patch.object(qa.shutil, "which", return_value=str(odin)):
                self.assertEqual(qa.compiler_for(None), odin.resolve())
            self.assertEqual(qa.compiler_for(odin), odin.resolve())
            game = root / "cozy.exe"
            game.write_bytes(b"initial executable")
            with self.assertRaisesRegex(qa.QAFailure, "compiler called"):
                qa.compiler_for(game)
            sha = qa.executable_digest(game)
            self.assertTrue(qa.verify_executable_digest(game, sha)["unchanged_through_last_case"])
            game.write_bytes(b"substituted test executable")
            with self.assertRaisesRegex(qa.QAFailure, "changed during QA"):
                qa.verify_executable_digest(game, sha)

    def test_results_root_and_child_cannot_redirect(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            target = root / "unrelated"
            target.mkdir()
            create_directory_alias(target, root / "qa-results")
            with self.assertRaisesRegex(qa_guard.ScopeError, "real qa-results"):
                qa_guard.check_child_scope(root, ["game.exe"], root / "qa-results" / "run")
            with self.assertRaisesRegex(qa_guard.ScopeError, "real qa-results"):
                qa_guard.coordination_path(root)
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            results = root / "qa-results"
            real_case = results / "legitimate"
            real_case.mkdir(parents=True)
            qa_guard.check_child_scope(root, ["game.exe"], real_case)
            qa_guard.check_child_scope(root, ["odin.exe", "build"], root)
            alias = results / "case-alias"
            create_directory_alias(real_case, alias)
            with self.assertRaisesRegex(qa_guard.ScopeError, "working directory"):
                qa_guard.check_child_scope(root, ["game.exe"], alias)

    def test_nightly_report_uses_per_case_logs_and_bounded_tail(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            run = root / "qa-results" / "run"
            case = run / "native"
            case.mkdir(parents=True)
            logged = case / "alpha-close.log"
            logged.write_bytes(("prefix\n" + ("ế" * 5050) + "\r\nfailed to initialize window\r\n").encode())
            default_log = case / "runtime.log"
            default_log.write_bytes(b"old default irrelevant\n")
            outside = root / "outside.log"
            outside.write_bytes(b"must not read this")
            report = run / "report.json"
            report.write_text(json.dumps({"cases": {"native": {"status": "fail", "error": "native failure",
                              "directory": "native", "logs": ["native/alpha-close.log", "../../outside.log"]}}}),
                              encoding="utf-8")
            tail = overnight.read_log_tail(logged)
            self.assertLessEqual(len(tail.encode()), 5120)
            self.assertNotIn("prefix", tail)
            self.assertNotIn("\r", tail)
            self.assertNotIn("\ufffd", tail)
            with patch.object(overnight, "ROOT", root):
                state, notes = overnight.diagnose_report(report, "graphics")
            self.assertEqual(state, "blocked")
            self.assertEqual(notes[0]["log"], "qa-results/run/native/alpha-close.log")
            self.assertEqual(notes[0]["logs"], ["qa-results/run/native/alpha-close.log", "qa-results/run/native/runtime.log"])

    def test_release_only_accepts_regular_files_at_exact_names(self):
        with tempfile.TemporaryDirectory() as tmp:
            run = Path(tmp).resolve()
            original = run / "tested-readme.md"
            original.write_bytes(b"verified notes")
            self.assertEqual(release.canonical_run_file(run, "tested-readme.md"), original)
            for name in ("missing.exe", "cozy_farm.exe"):
                if name == "cozy_farm.exe":
                    (run / name).mkdir()
                with self.assertRaisesRegex(release.PackagingError, "exact name"):
                    release.canonical_run_file(run, name)
            if os.name != "nt":
                alias = run / "link.md"
                alias.symlink_to(original)
                with self.assertRaisesRegex(release.PackagingError, "redirects"):
                    release.canonical_run_file(run, "link.md")


if __name__ == "__main__":
    unittest.main()
