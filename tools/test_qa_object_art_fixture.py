"""Synthetic fixture proofs never rely on the contents of a local art pack."""

from dataclasses import replace
from pathlib import Path
import tempfile
import unittest

import qa
import qa_object_art_fixture as fixture


class ObjectFixture(unittest.TestCase):
    def test_rgba_image_has_only_two_invented_colors_and_transparency(self):
        with tempfile.TemporaryDirectory() as scratch:
            file = Path(scratch) / "render.png"
            sample = replace(fixture.PROBES["bench"], size=(4, 3), crown=(1, 0, 2, 1), foot=(2, 2, 3, 3))
            file.write_bytes(fixture.synthesize(sample))
            decoded = fixture.read_raster(file, sample.size)
            self.assertEqual(set(zip(*[iter(decoded)] * 4)), {(0, 0, 0, 0), fixture.TOP, fixture.FOOT})
            self.assertEqual(decoded[4:8], bytes(fixture.TOP))

    def test_missing_case_contains_only_guard_and_cannot_reuse_a_directory(self):
        with tempfile.TemporaryDirectory() as scratch:
            case = Path(scratch) / "absent"
            names = fixture.make_case(case, "missing")
            self.assertEqual({p.name for p in case.iterdir()}, {fixture.GUARD})
            self.assertEqual(names - {fixture.IMAGE, "runtime.log"}, {fixture.GUARD})
            with self.assertRaises(FileExistsError):
                fixture.make_case(case, "valid_anchor")

    def test_inventory_rejects_surprising_file_or_directory_even_if_empty(self):
        with tempfile.TemporaryDirectory() as scratch:
            case = Path(scratch) / "absent"
            expected = fixture.make_case(case, "missing")
            (case / fixture.IMAGE).write_bytes(b"not inspected by the inventory")
            (case / "runtime.log").touch()
            fixture.require_case_inventory(case, expected)
            (case / "untouched-saves").mkdir()
            with self.assertRaisesRegex(qa.QAFailure, "unexpected/missing"):
                fixture.require_case_inventory(case, expected)

    def test_wrong_size_and_corrupt_inputs_are_genuinely_different(self):
        with tempfile.TemporaryDirectory() as scratch:
            scratch = Path(scratch)
            for name in ("wrong_size", "corrupt", "valid_anchor", "mixed"):
                folder = scratch / name
                fixture.make_case(folder, name)
            probe = fixture.PROBES["bench"]
            with self.assertRaises(qa.QAFailure):
                fixture.read_raster(scratch / "corrupt" / probe.path, probe.size)
            with self.assertRaises(qa.QAFailure):
                fixture.read_raster(scratch / "wrong_size" / probe.path, probe.size)
            self.assertEqual(len(fixture.read_raster(scratch / "valid_anchor" / probe.path, probe.size)), 64*32*4)
            self.assertEqual((scratch / "valid_anchor" / probe.path).read_bytes(),
                             (scratch / "mixed" / probe.path).read_bytes())

    def test_changed_pixels_cannot_substitute_for_a_sprite_or_anchor_proof(self):
        w, h = fixture.VIEWPORT
        background = bytes([24, 33, 40, 255]) * (w*h)
        with self.assertRaisesRegex(qa.QAFailure, "fallback geometry is absent"):
            fixture.check_capture(background, frozenset(), None)
        baseline = bytearray(background)
        for probe in fixture.PROBES.values():
            x, y = probe.view_anchor
            at = (w*(y-20)+x-6)*4
            baseline[at:at+12*4] = bytes([150, 150, 150, 255]) * 12
        original = bytes(baseline)
        img = bytearray(original)
        anchor = fixture.PROBES["oak"].view_anchor
        x, y = anchor
        at = (w*(y-33)+x)*4
        img[at:at+4] = bytes(fixture.TOP)
        with self.assertRaisesRegex(qa.QAFailure, "existing anchor"):
            fixture.check_capture(img, frozenset({"oak"}), original)
        at = (w*(y-1)+x)*4
        img[at:at+4] = bytes(fixture.FOOT)
        fixture.check_capture(img, frozenset({"oak"}), original)
        with self.assertRaisesRegex(qa.QAFailure, "unexpected synthetic"):
            fixture.check_capture(img, frozenset(), original)


if __name__ == "__main__":
    unittest.main()
