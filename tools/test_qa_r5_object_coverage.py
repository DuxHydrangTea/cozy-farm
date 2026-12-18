"""Expanded reporting lists only native evidence and never claims licensed-pack coverage."""

import copy
import unittest

import qa
import qa_r5_object_cases as cases
import qa_r5_object_coverage as report


class ExtendedScope(unittest.TestCase):
    def setUp(self):
        self.base={
            "scope":"synthetic_object_art","licensed_pack_used_for_rendering":False,"release_eligible":False,
            "coverage":[{"group":group,"status":"fallback_and_synthetic_sprite_tested" if group in report.STABLE_R4_SCOPE else "not_tested",
                         "fixture_sources":[],"edge_culling":[]}
                        for group in report.PROVEN_GROUPS],
        }
        self.extra={name:copy.deepcopy(shape | {"synthetic_only":True}) for name,shape in report.EXACT_PROOF.items()}

    def coverage(self):
        return report.extend_native_coverage(self.base,self.extra["buildings"],self.extra["crops"],self.extra["ui"])

    def test_scope_names_crops_structures_ui_exactly(self):
        actual=self.coverage()
        rows={row["group"]:row for row in actual["coverage"]}
        self.assertFalse(actual["licensed_pack_used_for_rendering"] or actual["covers_unlisted_objects"])
        self.assertEqual(rows["buildings"]["scope_objects"],["farmhouse","workshop"])
        self.assertEqual(rows["furnishings"]["scope_objects"],["plaza_bench","farm_chest"])
        self.assertEqual(rows["furnishings"]["edge_scope"],["plaza_bench"])
        self.assertEqual(len(rows["icons"]["scope_objects"]),11)
        self.assertEqual(rows["props"]["scope_objects"],["plaza_planter_west","plaza_planter_east"])
        self.assertEqual(rows["crops"]["intentional_geometry_only"],["melon"])
        self.assertNotIn("melon",rows["crops"]["scope_objects"])
        self.assertEqual((rows["crops"]["berry_source_y"],rows["crops"]["red_root_decoy_rejected_y"]),(96,128))
        self.assertEqual(self.base["coverage"][3]["status"],"not_tested")

    def test_duplicate_missing_and_melon_sprite_claim_are_rejected(self):
        self.extra["crops"]["verified_crops"].append("melon")
        with self.assertRaisesRegex(qa.QAFailure,"crops"):
            self.coverage()
        self.extra["crops"]["verified_crops"].pop()
        self.extra["crops"]["berry_source_y"]=128
        with self.assertRaisesRegex(qa.QAFailure,"crops"):
            self.coverage()
        self.extra["crops"]["berry_source_y"]=96
        self.extra["ui"]["icons"].append("wheat")
        with self.assertRaisesRegex(qa.QAFailure,"ui"):
            self.coverage()
        self.extra["ui"]["icons"].pop()
        self.base["coverage"].append(self.base["coverage"][0])
        with self.assertRaisesRegex(qa.QAFailure,"legacy"):
            self.coverage()

    def test_tight_caption_cannot_move_even_with_all_expected_icon_colors(self):
        w,h=cases.VIEW
        before=bytes(w*h*4)
        coded=bytearray(before)
        for i,_ in enumerate(cases.ICON_CELLS):
            x,y=70+(i%6)*140,82+(i//6)*88
            at=4*(y*w+x)
            coded[at:at+4]=bytes(cases.ui_icon_color(i))
        used=frozenset({cases.ICON_SHEET})
        cases.compare_ui_objects(coded,before,used,False)
        at=4*(251*w+450)
        coded[at]=11
        with self.assertRaisesRegex(qa.QAFailure,"Vietnamese caption"):
            cases.compare_ui_objects(coded,before,used,False)


if __name__=="__main__":
    unittest.main()
