"""Receipts never grant permission to a file, procedure, path, or API."""

from pathlib import Path
import unittest

import qa_asset_gate as gate
import qa_object_art_review as review

ROOT = Path(__file__).resolve().parents[1]
BENCH = "src/cozy_farm/town_bench.odin"
FROZEN = "src/cozy_farm/terrain_ground_art.odin"


class ObjectArtReview(unittest.TestCase):
    def setUp(self):
        self.bench = dict(
            category="furnishings", module=BENCH,
            purpose="Seat art with the geometric bench as its always-playable fallback.",
            procedures=["town_bench_assets_open", "town_bench_assets_close", "town_bench_post_draw"],
            sheets=["assets/Outdoor decoration/Benches.png"],
            fixtures=["missing", "corrupt", "wrong_size", "valid_anchor"],
        )
        self.raw = (ROOT / BENCH).read_bytes()

    def check(self, **changes):
        return review.validate_receipt(self.bench | changes, {BENCH: self.raw})

    def test_exact_existing_receipt_is_not_a_fixture_run_or_new_permission(self):
        result = self.check()
        self.assertEqual(result, {"category": "furnishings", "procedures": 3, "local_sheets": 1,
                                  "fixture_execution_verified": False, "source_gate_changed": False})

    def test_cannot_declare_unapproved_procedure_or_wildcard_sheet(self):
        for changes in (
            {"procedures": ["town_bench_assets_open"]},
            {"procedures": self.bench["procedures"] + ["fake_loader"]},
            {"sheets": ["assets/Outdoor decoration/*.png"]},
            {"sheets": ["assets/Outdoor decoration/Benche.png"]},
            {"sheets": ["assets/Outdoor decoration/Benches.png"] * 2},
            {"fixtures": ["missing", "corrupt", "valid_anchor"]},
        ):
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                self.check(**changes)

    def test_correct_metadata_cannot_admit_a_new_loader_or_copied_module(self):
        self.raw += b'\nforeign_texture :: proc() { rl.LoadTexture("assets/other/Hi.png") }\n'
        with self.assertRaisesRegex(gate.AssetGateError, "restricted"):
            self.check()
        clone = "src/cozy_farm/cloned_prop.odin"
        with self.assertRaises(gate.AssetGateError):
            review.validate_receipt(self.bench | {"module": clone}, {clone: (ROOT / BENCH).read_bytes()})

    def test_frozen_terrain_can_pass_legacy_source_gate_but_not_object_receipts(self):
        raw = (ROOT / FROZEN).read_bytes()
        self.assertTrue(gate.check_source(FROZEN, raw).local_pngs)
        with self.assertRaisesRegex(ValueError, "cannot register"):
            review.validate_receipt(self.bench | {"module": FROZEN, "category": "props"}, {FROZEN: raw})

    def test_traversal_and_duplicate_fields_are_rejected(self):
        with self.assertRaises(ValueError):
            self.check(module="src/cozy_farm/../cozy_farm/town_bench.odin")
        with self.assertRaises(ValueError):
            review._unique_json([("sheets", []), ("sheets", ["later"])])


if __name__ == "__main__":
    unittest.main()
