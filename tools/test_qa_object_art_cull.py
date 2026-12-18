"""Validate edge-culling evidence before marking any actual sprite as tested."""

from pathlib import Path
import unittest
from unittest.mock import patch

import qa
import qa_object_art_cull as parity
from qa_object_art_fixture import TOP


class ObjectCullParity(unittest.TestCase):
    def setUp(self):
        self.viewport = (80, 50)
        self.work = Path("synthetic-check")
        self.out = (
            "QA_HIDDEN_WINDOW_CONFIRMED\n" + "QA_VIEWPORT=80x50\n" * 4 +
            "QA_OBJECT_CULL=normal,5,40,39,56\nQA_OBJECT_CULL=studio,6,58,38,62\n"
            "QA_OBJECT_CULL_PASS\n"
        )
        self.normal = self.pixels(40,39)
        self.studio = self.pixels(58,38)

    def pixels(self, x, y):
        raster = bytearray(80*50*4)
        for row in range(y, y+2):
            start = (row*80+x-3)*4
            raster[start:start+6*4] = bytes(TOP) * 6
        return bytes(raster)

    def test_exact_valid_rgba_does_not_hide_offscreen_and_silhouette_evidence(self):
        with patch.object(parity, "read_raster", side_effect=[self.normal,self.normal,self.studio,self.studio]):
            result = parity.compare_culling(self.work,self.viewport,self.out)
        self.assertEqual(set(result), {"normal", "studio"})
        self.assertTrue(result["normal"]["object_foot_below_view"])
        self.assertEqual(result["studio"]["visible_marker_pixels"], 12)

    def test_equal_blank_rasters_are_not_synthetic_sprite_evidence(self):
        empty = bytes(80*50*4)
        with patch.object(parity, "read_raster", return_value=empty), self.assertRaisesRegex(qa.QAFailure,"did not paint"):
            parity.compare_culling(self.work,self.viewport,self.out)

    def test_byte_change_fails_even_though_synthetic_pixels_are_visible(self):
        mismatched = bytearray(self.normal)
        mismatched[3] = 1
        with patch.object(parity, "read_raster", side_effect=[self.normal,mismatched]), self.assertRaisesRegex(qa.QAFailure,"changed"):
            parity.compare_culling(self.work,self.viewport,self.out)

    def test_in_view_foot_no_culling_and_duplicate_matrices_cannot_pass(self):
        for out in (self.out.replace(",39,56", ",39,45"), self.out.replace("normal,5", "normal,1"),
                    self.out + "QA_OBJECT_CULL=normal,6,20,39,56\n"):
            with self.subTest(out=out), self.assertRaises(qa.QAFailure):
                parity.compare_culling(self.work,self.viewport,out)


if __name__ == "__main__":
    unittest.main()
