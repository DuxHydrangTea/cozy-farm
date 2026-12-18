"""Source layout, byte parity, and fail-closed export tests using generated files."""
from __future__ import annotations

import hashlib
import shutil
import subprocess
import tempfile
import unittest
import sys
from types import SimpleNamespace
from pathlib import Path
from unittest.mock import patch

import git_scope
import overnight
import qa
import release_provenance as provenance
import source_layout as layout

LEGACY = {"main.odin": b"package cozy_farm\n", "world.odin": b"package cozy_farm\n// original\r\n"}
NESTED = {
    "main.odin": b"package cozy_farm\n",
    "odin_test_forwarders.odin": b"package cozy_farm\n",
    "src/cozy_farm/main.odin": b"package cozy_farm_runtime\n",
    "src/cozy_farm/world.odin": b"package cozy_farm_runtime\n// nested\r\n",
}


def populate(root: Path, files: dict[str, bytes]) -> None:
    for name, raw in files.items():
        dest = root / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes(raw)


def old_digest(rows: dict[str, bytes]) -> str:
    digest = hashlib.sha256()
    for name, data in sorted(rows.items()):
        digest.update(name.encode("utf-8") + b"\0" + data + b"\0")
    return digest.hexdigest()


class SourcePaths(unittest.TestCase):
    def test_flat_hash_is_identical_and_no_unrelated_tree_is_traversed(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            populate(root, {**LEGACY, "screenshots/hidden.odin": b"outside",
                            "qa-results/x/duplicate.odin": b"outside",
                            "profiles/cozy-example.json": b"never read"})
            rows, sha = layout.read_odin_sources(root)
            self.assertEqual(rows, sorted(LEGACY.items()))
            self.assertEqual(sha, old_digest(LEGACY))

    def test_nested_digest_distinguishes_both_main_files_by_relative_name(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            populate(root, NESTED)
            rows, sha = layout.read_odin_sources(root)
            self.assertEqual(rows, sorted(NESTED.items()))
            self.assertEqual(sha, old_digest(NESTED))
            self.assertEqual(sha, layout.odin_source_digest(reversed(rows)))
            self.assertEqual(2, sum(Path(name).name == "main.odin" for name, _ in rows))
            (root / "src/cozy_farm/main.odin").write_bytes(b"package different")
            self.assertNotEqual(layout.read_odin_sources(root)[1], sha)

    def test_metadata_rejects_mixed_or_incomplete_source_without_reading(self):
        for names in (
            list(NESTED) + ["stale.odin"],
            list(NESTED) + ["World.ODIN"],
            list(NESTED) + ["src/cozy_farm/WORLD.odin"],
            list(NESTED) + ["src/other/main.odin"],
            list(NESTED) + ["src/cozy_farm/extra/main.odin"],
            list(NESTED) + ["Src/cozy_farm/mixed.odin"],
            list(NESTED) + ["src/cozy_farm/cozy-save.json"],
            list(NESTED) + ["src/cozy_farm/NUL.odin"],
            ["main.odin", "odin_test_forwarders.odin"],
            [p for p in NESTED if p != "src/cozy_farm/main.odin"],
            [p for p in NESTED if p != "odin_test_forwarders.odin"],
        ):
            with self.subTest(paths=names), self.assertRaises(layout.SourceLayoutError):
                layout.odin_manifest_paths(names)

    def test_bad_layout_cannot_open_even_an_approved_source(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            populate(root, {**NESTED, "forgot-ten.odin": b"stale code"})
            with patch.object(Path, "read_bytes", side_effect=AssertionError("a source was opened")),                     patch.object(qa, "ROOT", root):
                with self.assertRaisesRegex(qa.QAFailure, "only root main"):
                    qa.source_inputs()
                with self.assertRaisesRegex(provenance.ProvenanceError, "only root main"):
                    provenance.candidate_snapshot(root)

    def test_noncanonical_type_and_reserved_directory_are_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            populate(root, NESTED)
            (root / "src/cozy_farm/fake.odin").mkdir()
            with self.assertRaisesRegex(layout.SourceLayoutError, "regular file"):
                layout.discover_odin_paths(root)
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            populate(root, LEGACY)
            (root / "src").write_bytes(b"not a directory")
            with self.assertRaisesRegex(layout.SourceLayoutError, "regular directory"):
                layout.discover_odin_paths(root)

    def test_redirected_source_and_windows_junction_are_never_opened(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            populate(root, NESTED)
            nested = root / "src/cozy_farm"
            original = getattr(Path, "is_junction", None)

            def junction(path):
                return path == nested or (original is not None and original(path))

            with patch.object(Path, "is_junction", junction, create=True),                     patch.object(Path, "read_bytes", side_effect=AssertionError("redirect target was opened")):
                with self.assertRaisesRegex(layout.SourceLayoutError, "canonical cozy_farm package"):
                    layout.discover_odin_paths(root)
            # Real name redirection where the OS grants symlink creation.
            alias = nested / "alias.odin"
            try:
                alias.symlink_to(root / "main.odin")
            except OSError:
                return  # Mocked Windows-junction path above still ran.
            with self.assertRaisesRegex(layout.SourceLayoutError, "regular file"):
                layout.discover_odin_paths(root)

    def test_staging_only_adds_the_exact_new_directory(self):
        paths = ["main.odin", "odin_test_forwarders.odin", "src/cozy_farm/world.odin", "tools/qa.py"]
        self.assertEqual(paths, git_scope.release_stage_paths(paths, include_exe=False))
        for bad in ("src/other/main.odin", "src/cozy_farm/sub/world.odin", "src/cozy_farm/cozy-save.json",
                    "src/cozy_farm/../../cozy-save.json", "src/cozy_farm/COM1.odin"):
            with self.subTest(path=bad), self.assertRaises(ValueError):
                git_scope.release_stage_paths(paths + [bad], include_exe=False)

    def test_geometry_readback_is_narrow_in_both_layouts(self):
        for nested in (False, True):
            with tempfile.TemporaryDirectory() as tmp:
                root = Path(tmp)
                prefix = "src/cozy_farm/" if nested else ""
                populate(root, NESTED if nested else LEGACY)
                code = b'package cozy_farm\ncheck :: proc(){ rl.DrawText(nil,0,0,20,{}); rl.LoadImageFromScreen() }\n'
                populate(root, {prefix + "photo.odin": code, prefix + "test_game.odin": code})
                out = root / "qa-results"
                out.mkdir()
                checker = SimpleNamespace(verify_sources=lambda _source: ["fixture"])
                with patch.object(qa, "ROOT", root), patch.dict(sys.modules, {"check_odin_test_forwarders": checker}):
                    audited = qa.audit_source(out)
                    self.assertEqual(audited.get("root_test_forwarders"), 1 if nested else None)
                    self.assertEqual(audited["source_sha256"], layout.read_odin_sources(root)[1])
                    populate(root, {prefix + "unapproved_photo.odin": code})
                    with self.assertRaisesRegex(qa.QAFailure, "unapproved_photo.odin: LoadImageFromScreen"):
                        qa.audit_source(out)

    def test_character_texture_waiver_is_exact_by_module_and_call(self):
        names = ("DrawTexturePro", "ImageColorReplace", "LoadImageFromMemory", "LoadTextureFromImage",
                 "SetTextureFilter", "UnloadImage", "UnloadTexture")
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            populate(root, NESTED)
            out = root / "qa-results"
            out.mkdir()
            art = "src/cozy_farm/character_sprite.odin"
            world = "src/cozy_farm/world.odin"
            geometry = NESTED[world] + b"\nrl.DrawText()\n"
            allowed = (Path(__file__).resolve().parents[1] / art).read_bytes()
            populate(root, {world: geometry, art: allowed})
            checker = SimpleNamespace(verify_sources=lambda _source: ["fixture"])
            with patch.object(qa, "ROOT", root), patch.dict(sys.modules, {"check_odin_test_forwarders": checker}):
                audited = qa.audit_source(out)
                self.assertEqual(audited["draw_calls"], ["DrawText"])
                self.assertEqual(audited["character_texture_refs"], sorted(names))
                for name in (*names, "LoadImageFromScreen", "DrawTextureEx", "LoadTexture", "UpdateTexture"):
                    with self.subTest(filename=world, name=name):
                        populate(root, {world: geometry + f"rl.{name}()\n".encode()})
                        with self.assertRaisesRegex(qa.QAFailure, "world.odin"):
                            qa.audit_source(out)
                populate(root, {world: geometry})
                for name in ("LoadImageFromScreen", "DrawTextureEx", "LoadTexture", "LoadImage", "LoadImageFromMemory", "UpdateTexture"):
                    with self.subTest(filename=art, name=name):
                        populate(root, {art: allowed + f"rl.{name}()\n".encode()})
                        with self.assertRaisesRegex(qa.QAFailure, "character_sprite.odin"):
                            qa.audit_source(out)
            with patch.object(qa, "source_inputs", return_value=([("character_sprite.odin", b"rl.DrawTexturePro()")], "ignored")):
                with self.assertRaisesRegex(qa.QAFailure, "reviewed"):
                    qa.audit_source(out)

    def test_nested_forwarders_verify_exact_audited_bytes_and_flat_stays_compatible(self):
        seen = []

        def verify(rows):
            seen.append(rows)
            if rows.get("odin_test_forwarders.odin") != NESTED["odin_test_forwarders.odin"]:
                raise ValueError("unexpected registry")
            return ["alpha", "beta"]

        checker = SimpleNamespace(verify_sources=verify)
        with patch.dict(sys.modules, {"check_odin_test_forwarders": checker}):
            self.assertIsNone(qa.source_forwarder_count(sorted(LEGACY.items())))
            self.assertEqual(qa.source_forwarder_count(sorted(NESTED.items())), 2)
            self.assertEqual(seen, [NESTED])
            with self.assertRaisesRegex(qa.QAFailure, "unexpected registry"):
                qa.source_forwarder_count(sorted((NESTED | {"odin_test_forwarders.odin": b"changed"}).items()))

    def test_overnight_and_qa_see_same_sources_and_ignore_unapproved_fixture_data(self):
        for files in (LEGACY, NESTED):
            with tempfile.TemporaryDirectory() as tmp:
                root = Path(tmp)
                fixed = "tools/fixtures/qa-migration-v1.json"
                unrelated = "tools/fixtures/cozy-save.json"
                populate(root, {**files, "README.md": b"guide", "tools/qa.py": b"tool",
                                fixed: b"synthetic frozen fixture\n", unrelated: b"generated nonfixture"})
                expected = old_digest(files)
                with patch.object(qa, "ROOT", root):
                    self.assertEqual(qa.source_inputs()[1], expected)
                before = overnight.source_snapshot(root)
                self.assertEqual(before["odin_source_sha256"], expected)
                populate(root, {unrelated: b"changed nonfixture"})
                self.assertEqual(overnight.source_snapshot(root), before)
                populate(root, {fixed: b"synthetic frozen fixture\r\n"})
                self.assertNotEqual(overnight.source_snapshot(root)["snapshot_sha256"], before["snapshot_sha256"])


@unittest.skipUnless(shutil.which("git"), "Git is needed for the source-manifest fixture")
class CommittedLayout(unittest.TestCase):
    def test_gitignore_ignores_only_named_generated_paths_and_keeps_fixtures(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            ignore = (Path(__file__).resolve().parents[1] / ".gitignore").read_bytes()
            populate(root, {".gitignore": ignore})
            subprocess.run(["git", "-C", str(root), "init", "-q"], check=True)
            generated = ["cozy-save.json", "cozy-save.json.bak", "cozy-save.json.corrupt-fixture.json",
                         "cozy-save.snapshot-fixture.json", "cozy-options.json", "cozy-options.json.bak",
                         ".cozy-farm-fixture.tmp", "profiles/cozy-qa.json", "saves/manual.json",
                         "screenshots/player-photo.png", "cozy_farm.exe", "qa-local.exe",
                         "dist/local.zip", "qa-results/run/report.json", "tools/__pycache__/qa.pyc"]
            kept = [".gitignore", "README.md", "main.odin", "odin_test_forwarders.odin",
                    "src/cozy_farm/main.odin", "tools/qa.py", "docs/diagram.png",
                    "docs/schema.json", "tools/fixtures/qa-fixture-synthetic.json",
                    *sorted(provenance.FROZEN_FIXTURES)]
            names = "\0".join(generated + kept).encode("ascii") + b"\0"
            actual = subprocess.check_output(
                ["git", "-C", str(root), "check-ignore", "--no-index", "-z", "--stdin"], input=names)
            self.assertEqual([p.decode("ascii") for p in actual.split(b"\0") if p], generated)
            self.assertEqual(git_scope.release_stage_paths([".gitignore", *sorted(provenance.FROZEN_FIXTURES)],
                                                          include_exe=False),
                             [".gitignore", *sorted(provenance.FROZEN_FIXTURES)])
            self.assertTrue(provenance.source_allowed(".gitignore"))

    def test_only_asset_ignore_metadata_is_visible_to_staging_and_source_export(self):
        with tempfile.TemporaryDirectory() as tmp:
            parent = Path(tmp)
            root, exported = parent / "repo", parent / "export"
            root.mkdir()
            ignore = layout.LOCAL_ASSET_IGNORE_PATH
            raw_paths = ("assets/synthetic.png", "assets/Player/fake.png", "assets/NPCs (Premade)/fake.png",
                         "assets/read_me.txt", "assets/Player/.gitignore", "assets/local.zip")
            marker = (Path(__file__).resolve().parents[1] / ignore).read_bytes()
            visible = {**NESTED, "README.md": b"synthetic", "tools/qa.py": b"tool"}
            populate(root, visible)
            git = lambda *args: subprocess.check_output(["git", "-C", str(root), *args], stderr=subprocess.STDOUT)
            git("init", "-q")
            # A deliberately generated historical placeholder proves even an
            # already tracked raw path is outside the exported source inventory.
            legacy = raw_paths[0]
            populate(root, {legacy: b"generated sentinel, not artist data"})
            git("add", "--", *visible, legacy)
            populate(root, {ignore: marker})
            self.assertEqual(git("check-ignore", "--no-index", "--", *raw_paths).decode().splitlines(),
                             list(raw_paths))
            self.assertEqual(git_scope.release_stage_paths([ignore], include_exe=False), [ignore])
            self.assertTrue(provenance.source_allowed(ignore))
            # Windows Git may fold the basename during check-ignore.
            # Release paths still admit only the exact case.
            for bad in (*raw_paths, "Assets/.gitignore", "assets/.GITIGNORE", "assets/../.gitignore"):
                self.assertFalse(provenance.source_allowed(bad))
                with self.assertRaises(ValueError):
                    git_scope.release_stage_paths([bad], include_exe=False)
            git("add", "--", ignore)
            git("-c", "user.name=test", "-c", "user.email=test@example.invalid", "-c", "commit.gpgsign=false",
                "commit", "-qm", "synthetic asset scoping")
            commit = git("rev-parse", "HEAD").decode().strip()
            _, approved, excluded = provenance.commit_entries(root, commit)
            self.assertIn(ignore, approved)
            self.assertEqual(excluded, [legacy])
            provenance.export_candidate(root, commit, exported)
            self.assertEqual(list((exported / "assets").iterdir()), [exported / ignore])
            self.assertEqual(provenance.candidate_snapshot(exported)["origin"], "export-exact")

    def test_exact_nested_export_includes_sources_excludes_personal_paths_and_tracks_drift(self):
        with tempfile.TemporaryDirectory() as tmp:
            parent = Path(tmp)
            root, exported = parent / "repo", parent / "export"
            root.mkdir()
            safe = {**NESTED, ".gitignore": b"/cozy-save.json\n", "README.md": b"guide", "tools/qa.py": b"tool",
                    "tools/fixtures/qa-migration-v1.json": b"explicit fixture\r\n"}
            excluded = {"cozy-save.json": b"synthetic private sentinel",
                        "profiles/cozy-qa.json": b"synthetic profile",
                        "screenshots/qa.png": b"synthetic capture", "cozy_farm.exe": b"synthetic past build"}
            # Mock old tracked artifacts by first recording them before the
            # new ignore file exists. Do not force-add ignored names.
            earlier = {name: raw for name, raw in safe.items() if name != ".gitignore"}
            populate(root, earlier | excluded)
            git = lambda *args: subprocess.check_output(["git", "-C", str(root), *args], stderr=subprocess.STDOUT)
            git("init", "-q")
            git("-c", "core.autocrlf=false", "add", "--", *earlier, *excluded)
            author = ("-c", "user.name=test", "-c", "user.email=test@example.invalid", "-c", "commit.gpgsign=false")
            git(*author, "commit", "-qm", "synthetic previously tracked paths")
            old = git("rev-parse", "HEAD").decode().strip()
            populate(root, {".gitignore": safe[".gitignore"]})
            git("add", "--", ".gitignore")
            git(*author, "commit", "-qm", "ignore local outputs without untracking")
            commit = git("rev-parse", "HEAD").decode().strip()
            self.assertEqual(git("diff", "--name-only", old, commit, "--", *excluded), b"")
            tree, entries, rejected = provenance.commit_entries(root, commit)
            self.assertEqual(sorted(rejected), sorted(excluded))
            self.assertEqual(entries.keys(), safe.keys())
            expected = provenance.committed_input_hashes(root, commit, entries)
            received = provenance.export_candidate(root, commit, exported)
            self.assertEqual(received["git_tree"], tree)
            self.assertEqual(received["git_blobs"].keys(), safe.keys())
            self.assertEqual(layout.read_odin_sources(exported)[1], expected["odin_source_sha256"])
            self.assertEqual(overnight.source_snapshot(exported)["odin_source_sha256"], expected["odin_source_sha256"])
            self.assertEqual(provenance.candidate_snapshot(exported)["origin"], "export-exact")
            self.assertTrue(all(not (exported / filename).exists() for filename in excluded))
            populate(exported, {"src/cozy_farm/world.odin": b"changed nested source"})
            modified = provenance.candidate_snapshot(exported)
            self.assertEqual(modified["origin"], "source-export-diagnostic")
            self.assertEqual(modified["changed_source_paths"], ["src/cozy_farm/world.odin"])


if __name__ == "__main__":
    unittest.main()
