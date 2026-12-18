"""QA coordination and diagnostic-only build regression tests."""
import contextlib
import errno
import io
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import package as release
import qa
import qa_guard
from qa_json import load_json_object


def sharing_error():
    exc = OSError(errno.EACCES, "transient test share violation")
    exc.winerror = 32
    return exc


class SaveQAModeTest(unittest.TestCase):
    def test_bounded_sharing_retry_does_not_swallow_real_denial(self):
        attempts = []
        def temporary():
            attempts.append(True)
            if len(attempts) < 3:
                raise sharing_error()
            return "ok"
        with patch.object(qa_guard.time, "sleep") as wait:
            self.assertEqual(qa_guard.retry_windows_metadata(temporary), "ok")
            self.assertEqual(wait.call_count, 2)
        with patch.object(qa_guard.time, "sleep") as wait, self.assertRaises(PermissionError):
            qa_guard.retry_windows_metadata(lambda: (_ for _ in ()).throw(PermissionError("real denial")))
        wait.assert_not_called()
        with patch.object(qa_guard.time, "sleep") as wait, self.assertRaises(OSError):
            qa_guard.retry_windows_metadata(lambda: (_ for _ in ()).throw(sharing_error()))
        self.assertEqual(wait.call_count, len(qa_guard.METADATA_RETRY_SECONDS))

    @unittest.skipUnless(os.name == "nt", "Windows sharing semantics")
    def test_read_handle_on_atomic_state_waits_for_actual_sharing_release(self):
        with tempfile.TemporaryDirectory() as tmp:
            target = Path(tmp) / "active-child.json"
            target.write_text('{"pid":101}', encoding="utf-8")
            held = target.open("rb")  # a normal CRT reader does not share delete
            try:
                with patch.object(qa_guard.time, "sleep", side_effect=lambda _: held.close()) as wait:
                    qa_guard.atomic_json(target, {"pid": 202})
                self.assertGreaterEqual(wait.call_count, 1)
                self.assertEqual(qa_guard.read_active_children(target), [{"pid": 202}])
                self.assertEqual(list(Path(tmp).glob("*.tmp")), [])
            finally:
                held.close()

    def test_lease_refuses_to_destroy_corrupt_active_evidence_or_start(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            active = root / "active-child.json"
            for raw in [b'{"pid":', b'{}', b'{"children":[]}', b'{"pid":false}', b'{"pid":1,"pid":2}']:
                with self.subTest(raw=raw):
                    active.write_bytes(raw)
                    with self.assertRaisesRegex(qa_guard.ScopeError, "active-child evidence"):
                        with qa_guard.lease(root, "engine", test_directory=root):
                            self.fail("corrupt evidence allowed engine start")
                    self.assertEqual(active.read_bytes(), raw)
            with patch.object(qa_guard, "load_json_object", side_effect=OSError("cannot read fixture")):
                with self.assertRaisesRegex(qa_guard.ScopeError, "unreadable"):
                    qa_guard.read_active_children(active)
            self.assertEqual(active.read_bytes(), raw)

    def test_build_only_does_not_run_game_or_create_release_evidence(self):
        with tempfile.TemporaryDirectory() as tmp, contextlib.redirect_stdout(io.StringIO()):
            root = Path(tmp).resolve()
            (root / "main.odin").write_text("package fixture", encoding="utf-8")
            def fake_candidate(run, override, timeout):
                exe = run / "fake-bin"
                exe.write_bytes(b"test candidate")
                return exe, {"compiler_version": "deterministic test build"}
            with patch.object(qa, "ROOT", root), patch.object(qa, "compile_candidate", side_effect=fake_candidate), patch.object(qa, "run_logged") as launch, patch.object(sys, "argv", ["qa", "--build-only"]):
                self.assertEqual(qa.main(), 0)
            launch.assert_not_called()
            path, = root.glob("qa-results/*/diagnostic.json")
            diag = load_json_object(path)
            self.assertEqual(diag["scope"], "build-only")
            self.assertFalse(diag["release_eligible"])
            self.assertEqual(set(diag["cases"]), {"build"})
            self.assertTrue(diag["cases"]["build"]["executable_sha256"])
            self.assertFalse(path.with_name("report.json").exists())
            with patch.object(release, "ROOT", root):
                renamed = path.with_name("report.json")
                path.rename(renamed)
                with self.assertRaisesRegex(release.PackagingError, "diagnostic"):
                    release.load_inputs(renamed, require_extended=False, required_round=0)

    def test_named_save_modes_enabled_but_graphics_remains_opt_in(self):
        modes = ["save-recovery", "save-backup", "save-export", "save-settings", "save-lease", "profile-paths"]
        args = qa.build_parser().parse_args([arg for mode in modes for arg in ("--focused", mode)])
        self.assertEqual(args.focused, modes)
        with tempfile.TemporaryDirectory() as tmp, contextlib.redirect_stderr(io.StringIO()) as err:
            root = Path(tmp)
            fake = root / "fake-game.exe"
            fake.write_bytes(b"test")
            with patch.object(sys, "argv", ["qa", "--focused", "save-recovery-ui", "--exe", str(fake)]):
                with self.assertRaises(SystemExit) as reject:
                    qa.main()
            self.assertEqual(reject.exception.code, 2)
            self.assertIn("--focused-graphics", err.getvalue())


if __name__ == "__main__":
    unittest.main()
