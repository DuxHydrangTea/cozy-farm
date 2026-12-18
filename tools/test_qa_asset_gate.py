"""Focused tests of the optional-local-art boundary in the QA runner."""
from __future__ import annotations

from pathlib import Path
import struct
import shutil
import subprocess
import tempfile
import unittest

import qa
import qa_asset_gate as gate

PROJECT = Path(__file__).resolve().parents[1]
ATLAS = "src/cozy_farm/character_sprite.odin"
SYNTHETIC_PNG = qa.png_fixture(2, 2, lambda x, y: (30 + x, 60 + y, 120))


def pe_with(payload: bytes) -> bytes:
    header = bytearray(256)
    header[0:2] = b"MZ"
    struct.pack_into("<I", header, 0x3C, 0x80)
    header[0x80:0x84] = b"PE\0\0"
    struct.pack_into("<H", header, 0x84, 0x8664)
    return bytes(header) + payload


class SourceGate(unittest.TestCase):
    def test_exact_reviewed_decoder_is_local_not_a_new_permission(self):
        raw = (PROJECT / ATLAS).read_bytes()
        checked = gate.check_source(ATLAS, raw)
        self.assertIn("LoadImageFromMemory", checked.reviewed_refs)
        self.assertIn("LoadTextureFromImage", checked.reviewed_refs)
        self.assertNotIn("LoadTexture", checked.reviewed_refs)
        self.assertIn("character_atlas_read", checked.code)
        layout_only = raw + b"\nordinary_layout_helper :: proc()->int {return 42}\n"
        self.assertEqual(gate.check_source(ATLAS, layout_only).reviewed_refs, checked.reviewed_refs)
        with self.assertRaises(gate.AssetGateError):
            gate.check_source("src/cozy_farm/clone.odin", raw)
        with self.assertRaises(gate.AssetGateError):
            gate.check_source(ATLAS, raw.replace(b"character_atlas_read(string(path))", b"other_source()"))
        with self.assertRaises(gate.AssetGateError):
            gate.check_source(ATLAS, raw + b"\nrl.LoadTexture(\"evil.png\")\n")

    def test_item_atlas_review_allows_only_its_shape_and_one_local_sheet(self):
        path = "src/cozy_farm/item_icon_atlas.odin"
        raw = (PROJECT / path).read_bytes()
        checked = gate.check_source(path, raw)
        self.assertEqual(checked.local_pngs, ("assets/Icons/Outline/Food_Icons_Outline.png",))
        self.assertFalse(checked.reviewed_refs)
        for other in (raw.replace(b"128,192", b"256,192"),
                      raw.replace(b"Food_Icons_Outline.png", b"Tool_Icons_Outline.png"),
                      raw.replace(b"character_atlas_draw", b"character_atlas_read")):
            self.assertNotEqual(raw, other)
            with self.assertRaises(gate.AssetGateError):
                gate.check_source(path, other)
        with self.assertRaises(gate.AssetGateError):
            gate.check_source("src/cozy_farm/item_atlas_copy.odin", raw)

    def test_embed_and_alias_fail_comments_remain_inert(self):
        for form in (b'#load("atlas.png")', b'#load_directory("assets")', b'# /* gap */ embed("atlas.png")',
                     b'import sneak "vendor:raylib"', b'using import "vendor:raylib"',
                     b'import gl "vendor:raylib/rlgl"', b'foreign import sneak "system:OpenGL32.lib"'):
            with self.subTest(form=form), self.assertRaises(gate.AssetGateError):
                gate.check_source("main.odin", b"package a\n" + form)
        clean = gate.check_source("main.odin", b'package a\n// #load("inert")\n/* #embed /* nested */ text */\n'
                                  b'copy := `#load("literal")`\nrl.DrawText()')
        self.assertIn("rl.DrawText()", clean.code)
        self.assertNotIn("#load", clean.code)
        self.assertFalse(clean.reviewed_refs)

    def test_unreviewed_local_loader_call_is_not_a_back_door(self):
        raw = b'package a\ncharacter_atlas_open(ptr,"assets/Tiles/New.png",16,16)\n'
        with self.assertRaises(gate.AssetGateError):
            gate.check_source("src/cozy_farm/new_tile.odin", raw)

    def test_asset_inventory_rejects_tracks_even_outside_pack_folder(self):
        self.assertEqual(gate.require_asset_free_names(["README.md", "assets/.gitignore", "main.odin"]), 3)
        for bad in ("assets/avatar.dat", "tools/fixture.PNG", "payload/art.webp", "fallback/theme.zip"):
            with self.subTest(bad=bad), self.assertRaises(gate.AssetGateError):
                gate.require_asset_free_names(["main.odin", bad])

    @unittest.skipUnless(shutil.which("git"), "Git is required for the tracked-source gate probe")
    def test_git_head_and_index_are_both_checked(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            def git(*args):
                return subprocess.run(["git","-C",str(root),"-c","commit.gpgsign=false",*args],
                                      check=True,capture_output=True).stdout
            git("init","-q")
            (root/"main.odin").write_text("package fixture\n",encoding="utf-8")
            git("add","--","main.odin")
            git("-c","user.name=QA fixture","-c","user.email=qa@example.invalid","commit","-qm","source")
            self.assertTrue(gate.tracked_source_inventory(root)["git_asset_inventory_checked"])
            (root/"late.png").write_bytes(SYNTHETIC_PNG)
            git("add","--","late.png")
            with self.assertRaisesRegex(gate.AssetGateError, "late.png"):
                gate.tracked_source_inventory(root)
            git("-c","user.name=QA fixture","-c","user.email=qa@example.invalid","commit","-qm","asset")
            git("rm","--cached","--","late.png")
            with self.assertRaisesRegex(gate.AssetGateError, "late.png"):
                gate.tracked_source_inventory(root)

    def test_staged_compiler_tree_copies_only_exact_odin_source(self):
        with tempfile.TemporaryDirectory() as tmp:
            stage = Path(tmp)/"compile"
            files = [("main.odin", b"package a\nrl.DrawText()\n")]
            gate.stage_odin_source(stage, files)
            self.assertEqual(list(stage.rglob("*")), [stage/"main.odin"])
            self.assertEqual((stage/"main.odin").read_bytes(), files[0][1])
            with self.assertRaises(gate.AssetGateError):
                gate.stage_odin_source(stage, files)
            with self.assertRaises(gate.AssetGateError):
                gate.stage_odin_source(Path(tmp)/"bad", files+[("assets/tile.png", SYNTHETIC_PNG)])
            with self.assertRaises(gate.AssetGateError):
                gate.stage_odin_source(Path(tmp)/"arbitrary", files+[("unreviewed.dat", b"bad")])
            gate.verify_exact_source_stage(stage, files)
            (stage/"assets").mkdir()
            with self.assertRaisesRegex(gate.AssetGateError, "unexpected file or directory"):
                gate.verify_exact_source_stage(stage, files)


    def test_known_ellipse_and_readback_do_not_approve_global_api(self):
        known = "src/cozy_farm/world_ambience_clouds.odin"
        self.assertIn("DrawEllipse", gate.check_source(known,(PROJECT/known).read_bytes()).reviewed_refs)
        with self.assertRaisesRegex(gate.AssetGateError, "restricted"):
            gate.check_source("src/cozy_farm/arbitrary.odin", b"world :: proc() { rl.DrawEllipse() }")
        photo = "src/cozy_farm/photo.odin"
        with self.assertRaisesRegex(gate.AssetGateError, "low-level"):
            gate.check_source(photo,(PROJECT/photo).read_bytes()+b"\nother :: proc() { rgl.LoadTexture() }")


class PayloadGate(unittest.TestCase):
    def test_complete_png_inside_pe_rejected_even_when_sheet_unavailable(self):
        with self.assertRaisesRegex(gate.AssetGateError, "complete PNG"):
            gate.scan_executable_bytes(pe_with(b"overlay" + SYNTHETIC_PNG), require_pe=True)

    def test_naked_signature_or_bad_crc_is_not_a_png_payload(self):
        false = SYNTHETIC_PNG[:-1] + bytes([SYNTHETIC_PNG[-1] ^ 1])
        proof = gate.scan_executable_bytes(pe_with(gate.PNG_SIGNATURE+b"library" + false), require_pe=True)
        self.assertEqual(proof["png_signatures"], 2)
        self.assertEqual(proof["complete_png_streams"], 0)
        self.assertTrue(proof["windows_pe"])

    def test_exact_known_local_payload_rejected_even_without_png_framing(self):
        sheet_fixture = b"masked-synthetic-known-payload"
        with self.assertRaisesRegex(gate.AssetGateError, "known local"):
            gate.scan_executable_bytes(pe_with(sheet_fixture), known_sheets=[sheet_fixture], require_pe=True)

    def test_non_pe_is_not_reported_as_verified_windows(self):
        proof = gate.scan_executable_bytes(b"\x7fELFdummy")
        self.assertFalse(proof["windows_pe"])
        with self.assertRaisesRegex(gate.AssetGateError, "Windows PE"):
            gate.scan_executable_bytes(b"not a PE", require_pe=True)


if __name__ == "__main__":
    unittest.main()
