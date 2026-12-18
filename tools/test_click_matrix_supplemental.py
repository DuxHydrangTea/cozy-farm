"""Validate exact supplemental counts for the Click Matrix runtime replay."""
from __future__ import annotations

from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

import qa


QUEST = [
    "Courier logs one Quest marker and one pair of actual deltas",
    "NPC Enter and mouse in one real frame accept but cannot immediately deliver",
    "NPC pad Confirm and mouse in one real frame deliver one slot only",
]
SOW = "aligned plot receives its selected seed by click or E"
HARVEST = "aligned plot clears after harvesting by click or E"
AGGREGATE = "first, adjacent and last plots consume and produce exactly one each"
GRID = [SOW] * 3 + [HARVEST] * 3 + [AGGREGATE]


class ClickMatrixSupplementalTests(unittest.TestCase):
    def replay(self, supplemental, rows=None):
        if rows is None:
            rows = sorted(qa.CLICK_MATRIX_EXPECTED)
        output = "\n".join(
            ["INFO: Initializing raylib 5.5"]
            + ["PASS click-matrix/" + row for row in rows]
            + ["PASS " + label for label in supplemental]
            + ["QA_TEST_PASS", ""]
        )
        with TemporaryDirectory() as name:
            work = Path(name)
            (work / "runtime.log").write_text(output, encoding="utf-8")
            with patch.object(qa, "run_logged", return_value=(output, 0.01)):
                return qa.click_matrix_replay(Path("fixture.exe"), work, 1.0)

    def test_exact_known_transitions_and_quest_checks(self):
        result = self.replay(GRID + QUEST)
        self.assertEqual(result["reported_passes"], 20)
        self.assertEqual(result["npc_single_action_checks"], QUEST)
        self.assertEqual(result["aligned_plot_transition_checks"], {SOW: 3, HARVEST: 3, AGGREGATE: 1})
        self.assertEqual(result["unexpected_files_created"], 0)

    def test_same_label_set_with_missing_or_extra_duplicate_is_rejected(self):
        for changed, difference in ((GRID[1:], "missing="), (GRID + [HARVEST], "extra=")):
            with self.subTest(changed=changed):
                with self.assertRaisesRegex(qa.QAFailure, difference + r".*" + "aligned plot"):
                    self.replay(changed + QUEST)

    def test_unknown_extra_or_missing_quest_check_is_rejected(self):
        with self.assertRaisesRegex(qa.QAFailure, r"extra=.*unrelated success"):
            self.replay(GRID + QUEST + ["unrelated success"])
        with self.assertRaisesRegex(qa.QAFailure, r"missing=.*Courier logs"):
            self.replay(GRID + QUEST[1:])

    def test_core_named_rows_still_need_exact_coverage(self):
        rows = sorted(qa.CLICK_MATRIX_EXPECTED)
        with self.assertRaisesRegex(qa.QAFailure, r"20 exact matrix checks"):
            self.replay(GRID + QUEST, rows[1:] + [rows[-1]])


if __name__ == "__main__":
    unittest.main()
