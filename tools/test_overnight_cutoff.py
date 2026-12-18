from datetime import datetime, timedelta, timezone
from pathlib import Path
import os
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

import overnight
import qa_guard


class OvernightCutoffTest(unittest.TestCase):
    def test_budget_is_finite_with_or_without_requested_deadline(self):
        now = datetime(2026, 12, 18, tzinfo=timezone.utc)
        soon = now + timedelta(seconds=150)
        self.assertEqual(overnight.worker_cutoff({"deadline": soon.isoformat()}, "graphics", now), soon)
        limit = now + timedelta(seconds=overnight.MAX_OBSERVE_SECONDS["graphics"])
        self.assertEqual(overnight.worker_cutoff({}, "graphics", now), limit)
        self.assertEqual(overnight.worker_cutoff(
            {"deadline": (now + timedelta(days=1)).isoformat()}, "graphics", now), limit)

    def test_pending_owned_worker_finishes_normally_without_a_kill(self):
        with tempfile.TemporaryDirectory() as path:
            receipt = Path(path) / "owned.txt"
            command = [sys.executable, "-B", "-c",
                       f"import time; from pathlib import Path; time.sleep(.18); "
                       f"Path({str(receipt)!r}).write_text('finished', encoding='utf-8')"]
            worker = subprocess.Popen(command, cwd=path)
            try:
                live, creation = qa_guard.process_identity(worker.pid)
                self.assertIsNot(live, False)
                self.assertIsNone(overnight.wait_owned_worker(worker, .01))
                attempt = {"worker": {"pid": worker.pid, "creation": creation}}
                self.assertTrue(overnight.recorded_worker_active(attempt))
                self.assertFalse(receipt.exists())
            finally:
                self.assertEqual(overnight.wait_owned_worker(worker, 5), 0)
            self.assertFalse(overnight.recorded_worker_active(attempt))
            self.assertEqual(receipt.read_text(encoding="utf-8"), "finished")

    def test_a_new_cwd_safe_child_cannot_start_after_cutoff(self):
        with tempfile.TemporaryDirectory() as name:
            root = Path(name)
            work = root / "qa-results" / "synthetic"
            work.mkdir(parents=True)
            command = [sys.executable, "-B", "-c", "raise SystemExit(22)"]
            with qa_guard.lease(root, "engine", test_directory=root / "lease"), \
                    mock.patch.dict(os.environ, {qa_guard.WORKER_CUTOFF_ENV: "1"}), \
                    mock.patch.object(qa_guard.subprocess, "Popen") as spawn:
                with self.assertRaisesRegex(qa_guard.Worker_Cutoff, "cutoff"):
                    with qa_guard.tracked_child(command, cwd=work):
                        pass
                spawn.assert_not_called()
            with mock.patch.dict(os.environ, {qa_guard.WORKER_CUTOFF_ENV: "nan"}):
                with self.assertRaises(qa_guard.Worker_Cutoff):
                    qa_guard.check_worker_cutoff()


if __name__ == "__main__":
    unittest.main()
