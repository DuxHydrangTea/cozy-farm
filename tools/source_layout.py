"""Canonical source inputs for the legacy flat and single-package layouts."""
from __future__ import annotations

import hashlib
import re
import stat
from collections.abc import Iterable
from pathlib import Path

NESTED_ODIN = ("src", "cozy_farm")
LOCAL_ASSET_IGNORE_PATH = "assets/.gitignore"
ROOT_COMPAT_ODIN = frozenset({"main.odin", "odin_test_forwarders.odin"})
NESTED_ENTRY = "/".join((*NESTED_ODIN, "main.odin"))
_ODIN_NAME = re.compile(r"[A-Za-z0-9_][A-Za-z0-9_-]{0,95}\.odin")
_DEVICE = re.compile(r"(?:CON|PRN|AUX|NUL|COM[0-9]|LPT[0-9])", re.IGNORECASE)


class SourceLayoutError(ValueError):
    """A compiler input would be ambiguous or escape the approved source layout."""


def is_odin_source(name: str) -> bool:
    """Recognize a syntactically approved repo-relative path, not a tree shape."""
    parts = name.split("/")
    leaf = parts[-1]
    return bool((len(parts) == 1 or tuple(parts[:-1]) == NESTED_ODIN)
                and _ODIN_NAME.fullmatch(leaf) and not _DEVICE.fullmatch(leaf[:-5]))


def odin_manifest_paths(paths: Iterable[str]) -> list[str]:
    """Validate path metadata without opening any file. Do not hash partial trees."""
    flat, nested, folded = [], [], set()
    for path in paths:
        parts = path.split("/")
        reserved_source_root = parts[0].casefold() == NESTED_ODIN[0]
        root_odin = len(parts) == 1 and path.casefold().endswith(".odin")
        if not reserved_source_root and not root_odin:
            continue
        if not is_odin_source(path):
            raise SourceLayoutError(f"Unexpected or noncanonical Odin source path: {path!r}")
        key = path.casefold()
        if key in folded:
            raise SourceLayoutError(f"Duplicate Odin source path (case-insensitive): {path!r}")
        folded.add(key)
        (nested if reserved_source_root else flat).append(path)
    if nested:
        if set(flat) != ROOT_COMPAT_ODIN or NESTED_ENTRY not in nested:
            raise SourceLayoutError(
                "Nested source needs only root main.odin and odin_test_forwarders.odin, "
                "plus the single src/cozy_farm package with main.odin")
    elif "odin_test_forwarders.odin" in flat:
        raise SourceLayoutError("Root Odin test forwarders require src/cozy_farm")
    if not flat and not nested:
        raise SourceLayoutError("No canonical Odin sources available")
    return sorted(flat + nested)


def _regular(path: Path, mode: int) -> bool:
    # Reject directory junctions and other name redirects as well as file symlinks.
    # Regular OneDrive placeholders are not inherently redirects.
    try:
        return (stat.S_IFMT(path.lstat().st_mode) == mode
                and not path.is_symlink() and not getattr(path, "is_junction", lambda: False)()
                and path.resolve(strict=True) == path)
    except (OSError, RuntimeError):
        return False


def discover_odin_paths(root: Path) -> list[str]:
    """List exactly the approved source locations, without opening file contents."""
    root = root.resolve()
    entries = list(root.iterdir())
    paths = [p.name for p in entries if p.name.casefold().endswith(".odin")]
    src = [p for p in entries if p.name.casefold() == NESTED_ODIN[0]]
    if src:
        if len(src) != 1 or src[0].name != NESTED_ODIN[0] or not _regular(src[0], stat.S_IFDIR):
            raise SourceLayoutError("src must be a canonical regular directory")
        children = list(src[0].iterdir())
        if len(children) != 1 or children[0].name != NESTED_ODIN[1] or not _regular(children[0], stat.S_IFDIR):
            raise SourceLayoutError("src must contain exactly the canonical cozy_farm package directory")
        nested = list(children[0].iterdir())
        if not nested:
            raise SourceLayoutError("The src/cozy_farm package has no Odin sources")
        paths.extend(p.relative_to(root).as_posix() for p in nested)
    approved = odin_manifest_paths(paths)
    for name in approved:
        if not _regular(root / name, stat.S_IFREG):
            raise SourceLayoutError(f"Odin source is not a canonical regular file: {name!r}")
    return approved


def read_regular_project_file(root: Path, name: str) -> bytes:
    """Read an already selected repo-relative input, never a redirected path."""
    parts = name.split("/")
    if any(part in ("", ".", "..") for part in parts) or any(mark in name for mark in "\\:\x00"):
        raise SourceLayoutError(f"Invalid project input path: {name!r}")
    root = root.resolve()
    path = root.joinpath(*parts)
    if not _regular(path, stat.S_IFREG):
        raise SourceLayoutError(f"Project input is not a canonical regular file: {name!r}")
    return path.read_bytes()


def odin_source_digest(records: Iterable[tuple[str, bytes]]) -> str:
    """Hash ordered relative paths and exact bytes (flat SHA contract unchanged)."""
    digest = hashlib.sha256()
    for name, raw in sorted(records, key=lambda row: row[0]):
        digest.update(name.encode("ascii") + b"\0" + raw + b"\0")
    return digest.hexdigest()


def read_odin_sources(root: Path) -> tuple[list[tuple[str, bytes]], str]:
    rows = [(name, read_regular_project_file(root, name)) for name in discover_odin_paths(root)]
    return rows, odin_source_digest(rows)
