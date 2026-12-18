"""Synthetic matrix probes enforce strict placement, never adjacent sprite substitutions."""
from pathlib import Path
import tempfile
import unittest

import qa
import qa_r5_object_cases as cases
from qa_object_art_fixture import read_raster


class StructureFixtures(unittest.TestCase):
    def test_pattern_is_generated_and_rejects_out_of_range_pixels(self):
        with tempfile.TemporaryDirectory() as td:
            out=Path(td)/"pattern.png"
            out.write_bytes(cases.rgba_sheet((7,8),[((1,1,2,2),(220,15,29,255))]))
            data=read_raster(out,(7,8))
            self.assertEqual(data[4*8:4*9],bytes((220,15,29,255)))
            self.assertEqual(data[:4],bytes(4))
        with self.assertRaises(ValueError):
            cases.rgba_sheet((7,8),[((-1,0,3,4),(220,15,29,255))])

    def test_real_sheets_are_exact_and_different_from_corrupt_or_size_wrong(self):
        with tempfile.TemporaryDirectory() as td:
            path=Path(td)/"fixture.png"
            workshop=cases.STRUCTURES["workshop"]
            variants={k:cases.structure_sheets(k) for k in cases.STRUCTURE_STATES}
            self.assertFalse(variants["missing"])
            for which in ("corrupt","wrong_size","all_valid","one_workshop"):
                self.assertEqual(set(variants[which]),{p.path for p in cases.STRUCTURES.values()})
                path.write_bytes(variants[which][workshop.path])
                if which in {"all_valid","one_workshop"}:
                    self.assertEqual(len(read_raster(path,workshop.size)),workshop.size[0]*workshop.size[1]*4)
                else:
                    with self.assertRaises(qa.QAFailure):
                        read_raster(path,workshop.size)

    def test_exact_structure_colors_cannot_move_to_the_wrong_anchor(self):
        probe=cases.STRUCTURES["workshop"]
        ax,ay=probe.anchor
        w,h=cases.VIEW
        raster=bytearray(w*h*4)
        at=lambda x,y:4*(y*w+x)
        leaf=at(ax,ay-25)
        raster[leaf:leaf+4]=bytes(probe.top_ink)
        distant=at(ax-20,ay-1)
        raster[distant:distant+4]=bytes(probe.foot_ink)
        with self.assertRaisesRegex(qa.QAFailure,"original anchor"):
            cases.check_structure_marks(raster,frozenset({"workshop"}))
        foot=at(ax,ay-1)
        raster[foot:foot+4]=bytes(probe.foot_ink)
        cases.check_structure_marks(raster,frozenset({"workshop"}))


class CropSheetFixtures(unittest.TestCase):
    def test_available_rows_and_fallback_decoy_stay_distinct(self):
        variants={key:cases.crop_fixture_sheets(key) for key in cases.CROP_VARIANTS}
        self.assertFalse(variants["missing"])
        self.assertEqual(set(variants["main_only"]),{cases.MAIN_CROPS})
        self.assertEqual(set(variants["lower_only"]),{cases.LOWER_CROPS})
        self.assertEqual(variants["main_only"][cases.MAIN_CROPS],variants["both_valid"][cases.MAIN_CROPS])
        self.assertEqual(variants["lower_only"][cases.LOWER_CROPS],variants["both_valid"][cases.LOWER_CROPS])
        self.assertNotEqual(variants["corrupt_main"][cases.MAIN_CROPS],variants["both_valid"][cases.MAIN_CROPS])

    def test_four_berry_stages_and_decoys_occupy_different_lower_sheet_rows(self):
        with tempfile.TemporaryDirectory() as td:
            path=Path(td)/"lower.png"
            path.write_bytes(cases.crop_fixture_sheets("both_valid")[cases.LOWER_CROPS])
            sheet=read_raster(path,(112,256))
            for j in range(4):
                x=32+16*j
                def pixel(px,py):
                    at=4*(py*112+px)
                    return tuple(sheet[at:at+4])
                crown,foot=cases.crop_stage_colors(1,j)
                red_top,red_foot=cases.rejected_red_root_colors(j)
                self.assertNotEqual((crown,foot),(red_top,red_foot))
                self.assertEqual(pixel(x+4,109),crown)
                self.assertEqual(pixel(x+6,120),foot)
                self.assertEqual(pixel(x+4,141),red_top)
                self.assertEqual(pixel(x+6,152),red_foot)

    def test_already_valid_berry_marker_cannot_hide_the_old_row(self):
        w,h=cases.VIEW
        before=bytes(w*h*4)
        raster=bytearray(before)
        def put(x,y,rgba):
            at=4*(y*w+x)
            raster[at:at+4]=bytes(rgba)
        for i in range(4):
            for j in range(4):
                x,y=int(110+64*1.6*i),int(92+64*1.6*j)
                crown,foot=cases.crop_stage_colors(i,j)
                put(x,y-25,crown)
                put(x,y+9,foot)
        sheets=frozenset({cases.MAIN_CROPS,cases.LOWER_CROPS})
        cases.compare_crop_regions(raster,before,sheets)
        j=2
        x,y=int(110+64*1.6),int(92+64*1.6*j)
        put(x-4,y-25,cases.rejected_red_root_colors(j)[0])
        with self.assertRaisesRegex(qa.QAFailure,"rejected red-root row y128"):
            cases.compare_crop_regions(raster,before,sheets)

    def test_tomato_row_marker_is_rejected_as_melon_even_if_both_sheets_open(self):
        w,h=cases.VIEW
        baseline=bytes(w*h*4)
        current=bytearray(baseline)
        marked=lambda x,y,c:current.__setitem__(slice(4*(y*w+x),4*(y*w+x)+4),bytes(c))
        for i in range(5):
            for j in range(4):
                x,y=int(110+64*1.6*i),int(92+64*1.6*j)
                crown,foot=cases.crop_stage_colors(i,j)
                if i<4:
                    marked(x,y-25,crown)
                    marked(x,y+9,foot)
        both=frozenset({cases.MAIN_CROPS,cases.LOWER_CROPS})
        cases.compare_crop_regions(current,baseline,both)
        crown,foot=cases.crop_stage_colors(4,0)
        marked(int(110+64*1.6*4),67,crown)
        marked(int(110+64*1.6*4),101,foot)
        with self.assertRaisesRegex(qa.QAFailure,"melon"):
            cases.compare_crop_regions(current,baseline,both)


if __name__ == "__main__":
    unittest.main()
