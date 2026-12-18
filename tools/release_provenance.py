"""Read-only source provenance and source-only export; never open game progress."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

from git_scope import DEVELOPER_GUIDE_PATHS
from qa_json import load_json_object
from source_layout import (LOCAL_ASSET_IGNORE_PATH, SourceLayoutError, discover_odin_paths, is_odin_source,
                           odin_manifest_paths, odin_source_digest, read_regular_project_file)

ROOT = Path(__file__).resolve().parents[1]
EXPORT_RECEIPT = ".candidate-origin.json"
OID = re.compile(r"([0-9a-f]{40}|[0-9a-f]{64})")
SHA256 = re.compile(r"[0-9a-f]{64}")
SOURCE_ROOT_NAMES = {".gitattributes", ".gitignore", "LICENSE", "README.md", "DEVELOPMENT.md"}
SOURCE_METADATA = SOURCE_ROOT_NAMES | {LOCAL_ASSET_IGNORE_PATH}
FROZEN_FIXTURES = {f"tools/fixtures/qa-migration-v{v}.json" for v in range(1, 5)}
PYTHON_PATH = re.compile(r"tools/[A-Za-z0-9_][A-Za-z0-9_-]{0,95}\.py")


class ProvenanceError(ValueError):
    pass


def source_allowed(name: str) -> bool:
    return (name in SOURCE_METADATA or name in FROZEN_FIXTURES or name in DEVELOPER_GUIDE_PATHS
            or is_odin_source(name) or bool(PYTHON_PATH.fullmatch(name)))


def object_id(value: str, label: str = "Commit") -> str:
    if not isinstance(value, str) or OID.fullmatch(value) is None or not value.strip("0"):
        raise ProvenanceError(f"{label} must be a full local Git object ID")
    return value


def _git(root: Path, *args: str) -> bytes:
    git = shutil.which("git")
    if not git:
        raise ProvenanceError("Git is not available")
    env = {name: value for name, value in os.environ.items() if name.upper() not in {
        "GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_COMMON_DIR",
        "GIT_OBJECT_DIRECTORY", "GIT_ALTERNATE_OBJECT_DIRECTORIES", "GIT_PREFIX",
    }}
    env.update(GIT_OPTIONAL_LOCKS="0", GIT_TERMINAL_PROMPT="0", GIT_NO_REPLACE_OBJECTS="1")
    try:
        result = subprocess.run([git, "-C", str(root), *args], env=env, capture_output=True, timeout=30, check=False)
    except (OSError, subprocess.TimeoutExpired) as exc:
        raise ProvenanceError(f"Git metadata lookup failed: {args[0]}") from exc
    if result.returncode:
        raise ProvenanceError(f"Git metadata lookup failed: {args[0]}")
    return result.stdout


def _paths(raw: bytes) -> list[str]:
    return [name.decode("utf-8", errors="surrogateescape") for name in raw.split(b"\0") if name]


def commit_entries(root: Path, commit: str) -> tuple[str, dict[str, tuple[str, str]], list[str]]:
    commit = object_id(commit)
    # Only path/mode/OID metadata is read for excluded entries, never their blob.
    tree = object_id(_git(root, "rev-parse", f"{commit}^{{tree}}").decode().strip(), "Tree")
    entries = {}
    excluded = []
    tree_paths = []
    for row in _git(root, "ls-tree", "-rz", "--full-tree", commit).split(b"\0"):
        if not row:
            continue
        metadata, name = row.split(b"\t", 1)
        path = name.decode("utf-8", errors="surrogateescape")
        tree_paths.append(path)
        mode, kind, blob = metadata.decode("ascii").split()
        if not source_allowed(path):
            excluded.append(path)
            continue
        if kind != "blob" or mode not in {"100644", "100755"}:
            raise ProvenanceError(f"Candidate source is not a regular tracked file: {path}")
        entries[path] = (mode, object_id(blob, "Blob"))
    if "README.md" not in entries:
        raise ProvenanceError("Expected a committed Cozy Farm source tree and README")
    _odin_manifest(tree_paths)
    return tree, entries, sorted(excluded)


def blob_id(raw: bytes, commit: str) -> str:
    digest = hashlib.sha1(usedforsecurity=False) if len(commit) == 40 else hashlib.sha256()
    digest.update(f"blob {len(raw)}\0".encode("ascii"))
    digest.update(raw)
    return digest.hexdigest()


def _odin_manifest(names) -> list[str]:
    try:
        return odin_manifest_paths(names)
    except SourceLayoutError as exc:
        raise ProvenanceError(str(exc)) from exc


def _source_bytes(root: Path, name: str) -> bytes:
    try:
        return read_regular_project_file(root, name)
    except SourceLayoutError as exc:
        raise ProvenanceError(str(exc)) from exc


def selected_source_names(root: Path) -> tuple[list[str], list[str]]:
    try:
        names = set(discover_odin_paths(root))
    except SourceLayoutError as exc:
        raise ProvenanceError(str(exc)) from exc
    names.update(p.relative_to(root).as_posix() for p in (root / "tools").glob("*.py"))
    names.update(name for name in SOURCE_METADATA | FROZEN_FIXTURES | DEVELOPER_GUIDE_PATHS
                 if (root / name).exists())
    return sorted(name for name in names if source_allowed(name)), sorted(name for name in names if not source_allowed(name))


def candidate_snapshot(root: Path) -> dict:
    root = root.resolve()
    names, noncanonical = selected_source_names(root)
    records = {name: _source_bytes(root, name) for name in names}
    digest = hashlib.sha256()
    for name, data in records.items():
        digest.update(name.encode("ascii") + b"\0" + hashlib.sha256(data).digest())
    report = {"schema": 1, "origin": "unverified-source", "git_commit": None, "git_tree": None,
              "candidate_sha256": digest.hexdigest(), "file_count": len(names), "git_blobs": {},
              "noncanonical_build_paths": noncanonical, "changed_source_paths": [],
              "staged_paths": [], "excluded_tree_entries": 0}
    commit = None
    entries = None
    receipt = root / EXPORT_RECEIPT
    try:
        commit = object_id(_git(root, "rev-parse", "HEAD").decode().strip())
        top = Path(_git(root, "rev-parse", "--show-toplevel").decode("utf-8").strip()).resolve()
        if top != root:
            raise ProvenanceError("Candidate is within a different Git working tree")
    except (OSError, UnicodeError, ProvenanceError):
        commit = None

    if receipt.is_file():
        if receipt.is_symlink() or receipt.resolve() != receipt:
            raise ProvenanceError("Candidate export receipt is redirected")
        found = load_json_object(receipt)
        if found.get("schema") != 1:
            raise ProvenanceError("Unrecognized candidate export receipt")
        receipt_commit = object_id(found.get("git_commit"), "Candidate commit")
        receipt_tree = object_id(found.get("git_tree"), "Candidate tree")
        refs = found.get("git_blobs")
        if not isinstance(refs, dict) or any(not source_allowed(name) or not isinstance(ref, str)
                                             or len(ref) != len(receipt_commit) or OID.fullmatch(ref) is None
                                             for name, ref in refs.items()):
            raise ProvenanceError("Candidate export receipt lists invalid source blobs")
        _odin_manifest(refs)
        if commit is None:
            commit = receipt_commit
            report.update(git_commit=commit, git_tree=receipt_tree, origin="source-export-diagnostic")
            entries = refs

    if commit is not None and entries is None:
        tree, tree_entries, excluded = commit_entries(root, commit)
        entries = {name: blob for name, (_mode, blob) in tree_entries.items()}
        staged = _paths(_git(root, "diff", "--cached", "--no-renames", "--name-only", "-z", "HEAD", "--"))
        report.update(git_commit=commit, git_tree=tree, staged_paths=sorted(staged),
                      excluded_tree_entries=len(excluded), origin="working-tree-diagnostic")

    if entries is not None:
        assert commit is not None
        blobs = {name: blob_id(raw, commit) for name, raw in records.items()}
        changed = sorted(name for name in set(blobs) | set(entries) if blobs.get(name) != entries.get(name))
        report.update(git_blobs=blobs, changed_source_paths=changed)
        if not changed and not noncanonical and not report["staged_paths"]:
            report["origin"] = "export-exact" if report["origin"] == "source-export-diagnostic" else "commit-exact"
    return report


def audit_scope(root: Path, commit: str, against: str | None = None,
                expected_paths: list[str] | None = None) -> dict:
    commit = object_id(commit)
    _tree, _entries, excluded = commit_entries(root, commit)
    if against is None:
        parents = _git(root, "rev-list", "--parents", "-n", "1", commit).decode("ascii").split()[1:]
        if len(parents) > 1:
            raise ProvenanceError("A merge commit requires an explicit --against commit")
        against = parents[0] if parents else None
    if against:
        changed = _paths(_git(root, "diff", "--no-renames", "--name-only", "-z", object_id(against), commit, "--"))
    else:
        changed = _paths(_git(root, "ls-tree", "-rz", "--name-only", commit))
    staged = _paths(_git(root, "diff", "--cached", "--no-renames", "--name-only", "-z", "HEAD", "--"))
    excluded_changed = sorted(name for name in changed if not source_allowed(name))
    stage_exclusions = sorted(name for name in staged if not source_allowed(name))
    expected = None
    if expected_paths is not None:
        if len(expected_paths) != len(set(expected_paths)) or any(not source_allowed(name) for name in expected_paths):
            raise ProvenanceError("Expected commit paths must be unique allowlisted source names")
        wanted, seen = set(expected_paths), set(changed)
        expected = {"missing": sorted(wanted - seen), "extra": sorted(seen - wanted)}
    matches = expected is None or not any(expected.values())
    return {"git_commit": commit, "against": against, "changed": sorted(changed), "staged": sorted(staged),
            "excluded_changes": excluded_changed, "excluded_staged": stage_exclusions,
            "historical_excluded_count": len(excluded), "historical_game_files_tracked": any(
                name.casefold().startswith(("cozy-save.", "cozy-options.", "profiles/")) for name in excluded),
            "expected_scope_difference": expected,
            "scope_pass": not excluded_changed and not stage_exclusions and matches}


def export_candidate(root: Path, commit: str, destination: Path) -> dict:
    commit = object_id(commit)
    root = root.resolve()
    dest = Path(os.path.abspath(destination))
    if dest.resolve() != dest or dest.is_relative_to(root) or not dest.parent.is_dir():
        raise ProvenanceError("Use a new canonical export directory outside the checkout")
    tree, entries, excluded = commit_entries(root, commit)
    dest.mkdir()  # Never clobber an existing candidate.
    refs = {}
    for name, (_mode, ref) in sorted(entries.items()):
        raw = _git(root, "cat-file", "blob", ref)
        if blob_id(raw, commit) != ref:
            raise ProvenanceError(f"Git blob identity mismatch: {name}")
        target = dest / name
        target.parent.mkdir(parents=True, exist_ok=True)
        with target.open("xb") as handle:
            handle.write(raw)
        refs[name] = ref
    receipt = {"schema": 1, "git_commit": commit, "git_tree": tree, "git_blobs": refs,
               "excluded_tree_entries": len(excluded)}
    with (dest / EXPORT_RECEIPT).open("x", encoding="utf-8", newline="\n") as handle:
        handle.write(json.dumps(receipt, indent=2, sort_keys=True) + "\n")
    verified = candidate_snapshot(dest)
    if verified["origin"] != "export-exact" or verified["git_blobs"] != refs:
        raise ProvenanceError("Exported bytes did not verify against the selected commit")
    return receipt


def committed_input_hashes(root: Path, commit: str, entries: dict[str, tuple[str, str]]) -> dict:
    source = []
    total = hashlib.sha256()
    readme = None
    for name, (_mode, ref) in sorted(entries.items()):
        data = _git(root, "cat-file", "blob", ref)
        if blob_id(data, commit) != ref:
            raise ProvenanceError(f"Committed source blob did not verify: {name}")
        digest = hashlib.sha256(data).digest()
        path = name.encode("ascii") + b"\0"
        total.update(path + digest)
        if is_odin_source(name):
            source.append((name, data))
        if name == "README.md":
            readme = digest.hex()
    return {"odin_source_sha256": odin_source_digest(source), "candidate_sha256": total.hexdigest(), "readme_sha256": readme}


def require_expected_candidate(root: Path, report: dict, expected: str) -> dict:
    expected = object_id(expected)
    captured = report.get("provenance")
    if not isinstance(captured, dict) or captured.get("git_commit") != expected or captured.get("origin") not in {
        "commit-exact", "export-exact",
    }:
        raise ProvenanceError("QA must verify exact clean source from the expected integrated commit or its source export")
    tree, entries, _excluded = commit_entries(root, expected)
    refs = {name: ref for name, (_mode, ref) in entries.items()}
    if (captured.get("git_tree") != tree or captured.get("git_blobs") != refs
            or captured.get("changed_source_paths") != [] or captured.get("staged_paths") != []
            or captured.get("noncanonical_build_paths") != []):
        raise ProvenanceError("QA source provenance does not match the expected Git tree")
    if report.get("provenance_end") != captured:
        raise ProvenanceError("Candidate changed during QA or has no end-of-run source witness")
    expected_hashes = committed_input_hashes(root, expected, entries)
    if captured.get("candidate_sha256") != expected_hashes["candidate_sha256"]:
        raise ProvenanceError("QA candidate digest differs from the expected Git commit's source bytes")
    return {**captured, **expected_hashes}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    actions = parser.add_subparsers(dest="action", required=True)
    check = actions.add_parser("audit", help="Read local commit/index path metadata only")
    check.add_argument("--commit", required=True)
    check.add_argument("--against")
    check.add_argument("--expect-path", action="append", help="Expected source change; repeat to verify the exact commit scope")
    export = actions.add_parser("export", help="Copy only verified committed source and frozen fixture blobs")
    export.add_argument("--commit", required=True)
    export.add_argument("--to", type=Path, required=True)
    args = parser.parse_args()
    try:
        if args.action == "audit":
            report = audit_scope(ROOT, args.commit, args.against, args.expect_path)
            print(json.dumps(report, indent=2))
            return 0 if report["scope_pass"] else 1
        report = export_candidate(ROOT, args.commit, args.to)
        print(f"SOURCE_EXPORT exact {report['git_commit']} ({len(report['git_blobs'])} source files; no user save)")
        return 0
    except (OSError, ValueError) as exc:
        print(f"FAIL candidate provenance: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
