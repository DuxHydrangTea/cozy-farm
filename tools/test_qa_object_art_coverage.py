"""Coverage is explicit about what real results can and cannot establish."""

import copy
import unittest

import qa
import qa_object_art_coverage as report


class ObjectArtCoverage(unittest.TestCase):
    def setUp(self):
        self.atlas = {
            name: {"painted": sorted(ready), "default_art": sorted(report.OBJECTS - ready),
                   "pixel_sha256": "a"*64 if not ready else ("b"*64 if name == "mixed" else "c"*64)}
            for name, ready in report.CASE_READY.items()
        }
        self.edges = {
            f"{w}x{h}": {
                state: {"rgba_equal": True, "offscreen_perimeter_samples": 5, "visible_marker_pixels": 16,
                        "object_foot_below_view": True, "rgba_sha256": ("d" if state == "normal" else "e")*64}
                for state in report.STATES
            }
            for w, h in report.VIEWS
        }

    def test_coverage_states_do_not_confuse_fallback_and_sprite_runs(self):
        self.assertEqual(
            {report.coverage_label(fallback, sprite) for fallback in (False, True) for sprite in (False, True)},
            {"not_tested", "fallback_tested_sprite_not_tested", "synthetic_sprite_tested_fallback_not_tested",
             "fallback_and_synthetic_sprite_tested"})
        full = report.coverage_report(self.atlas,self.edges)
        groups = {row["group"]:row for row in full["coverage"]}
        self.assertFalse(full["licensed_pack_used_for_rendering"])
        self.assertEqual(groups["buildings"]["status"], "not_tested")
        self.assertEqual(groups["trees"]["status"], "fallback_and_synthetic_sprite_tested")
        self.assertEqual(groups["trees"]["edge_culling"], ["normal:1280x720","normal:960x600"])
        self.assertEqual(groups["livestock"]["edge_culling"], [])
        self.assertIn("generated_valid_rgba",groups["furnishings"]["fixture_sources"])

    def test_fallback_only_is_useful_without_synthetic_sprite_claim(self):
        subset = {k:v for k,v in self.atlas.items() if k in report.NO_USABLE_ART}
        data = report.coverage_report(subset,{},fallback_only=True)
        rows = {row["group"]:row for row in data["coverage"]}
        self.assertEqual(rows["furnishings"]["status"], "fallback_tested_sprite_not_tested")
        self.assertEqual(rows["icons"]["status"], "not_tested")
        self.assertNotIn("generated_valid_rgba",rows["livestock"]["fixture_sources"])
        self.assertTrue(all(not row["edge_culling"] for row in rows.values()))

    def test_missing_unknown_duplicate_and_contradictory_atlas_rows_fail(self):
        mutations = (
            lambda d: d.pop("corrupt"),
            lambda d: d.update(outside_scope=d["valid_anchor"]),
            lambda d: d["valid_anchor"]["painted"].append("oak"),
            lambda d: d["valid_anchor"]["default_art"].append("oak"),
            lambda d: d["valid_anchor"].update(pixel_sha256=d["missing"]["pixel_sha256"]),
        )
        for mutate in mutations:
            rows = copy.deepcopy(self.atlas)
            mutate(rows)
            with self.subTest(mutate=mutate), self.assertRaises(qa.QAFailure):
                report.coverage_report(rows,self.edges)

    def test_culling_cannot_report_true_without_both_viewports_and_real_evidence(self):
        for damage in ("missing", "unchanged-object-anchor", "two-identical-images", "invalid-pixel-count"):
            rows = copy.deepcopy(self.edges)
            if damage == "missing":
                rows.pop("960x600")
            if damage == "unchanged-object-anchor":
                rows["960x600"]["studio"]["object_foot_below_view"] = False
            if damage == "two-identical-images":
                rows["960x600"]["studio"]["rgba_sha256"] = rows["960x600"]["normal"]["rgba_sha256"]
            if damage == "invalid-pixel-count":
                rows["960x600"]["studio"]["visible_marker_pixels"] = True
            with self.subTest(damage=damage), self.assertRaises(qa.QAFailure):
                report.coverage_report(self.atlas,rows)


if __name__ == "__main__":
    unittest.main()
