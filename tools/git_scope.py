"""Pure allowlist for explicit Cozy Hollow Farm release staging paths."""
from __future__ import annotations

import re

from source_layout import LOCAL_ASSET_IGNORE_PATH, is_odin_source


_RELEASE_BINARY = "cozy_farm.exe"
_RELEASE_DOCS = frozenset({"README.md", "DEVELOPMENT.md"})
_RELEASE_METADATA = frozenset({".gitignore", LOCAL_ASSET_IGNORE_PATH})
# Approved development documentation is selected exactly, never by folder recursion.
DEVELOPER_GUIDE_PATHS = frozenset({
    "AGENTS.md", "docs/agent-skills/README.md", "docs/agent-skills/LICENSE", "docs/agent-skills/NOTICE",
})
# Existing vetted fixtures are deliberately named. Future dedicated synthetic
# fixtures must use the qa-fixture- prefix; mere placement in fixtures is not enough.
_MIGRATION_FIXTURES = frozenset(f"qa-migration-v{n}.json" for n in range(1, 5))
_SYNTHETIC_FIXTURE = re.compile(r"qa-fixture-[a-z0-9][a-z0-9_-]{0,79}\.(?:json|marker|txt)")
_COMPONENT = re.compile(r"[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}")
_TOOL = re.compile(r"[A-Za-z0-9_][A-Za-z0-9_-]{0,95}\.py")
_WINDOWS_DEVICE = re.compile(r"(?:CON|PRN|AUX|NUL|COM[0-9]|LPT[0-9])", re.IGNORECASE)


def _components(path: str) -> list[str]:
    if path in _RELEASE_METADATA:
        return [path]
    parts = path.split("/")
    for part in parts:
        if (
            not _COMPONENT.fullmatch(part)
            or part.endswith(".")
            or _WINDOWS_DEVICE.fullmatch(part.split(".", 1)[0])
        ):
            raise ValueError(f"non-canonical release path: {path!r}")
    return parts


def _allowed(parts: list[str], include_exe: bool) -> bool:
    path = "/".join(parts)
    if path in DEVELOPER_GUIDE_PATHS or is_odin_source(path):
        return True
    if len(parts) == 1:
        name = parts[0]
        return name in _RELEASE_DOCS or name in _RELEASE_METADATA or (include_exe and name == _RELEASE_BINARY)
    if len(parts) == 2:
        return parts[0] == "tools" and _TOOL.fullmatch(parts[1]) is not None
    if len(parts) == 3:
        name = parts[2]
        return parts[:2] == ["tools", "fixtures"] and (
            name in _MIGRATION_FIXTURES or _SYNTHETIC_FIXTURE.fullmatch(name) is not None
        )
    return False


def release_stage_paths(paths: list[str], *, include_exe: bool) -> list[str]:
    """Return approved paths in caller order, or reject the whole request.

    No files, Git metadata, or executable hashes are read here, and nothing is
    staged. The caller must supply explicit intended files (never git add . or
    git add -A) and run any release staging from the verified repository root.
    This function enforces path scope, not file provenance or user approval.
    """
    if not isinstance(paths, list) or type(include_exe) is not bool:
        raise ValueError("release staging requires a list of explicit paths and a boolean include_exe")
    result: list[str] = []
    seen: set[str] = set()
    for path in paths:
        if not isinstance(path, str):
            raise ValueError("release staging paths must be strings")
        parts = _components(path)
        key = path.casefold()
        if key in seen:
            raise ValueError(f"duplicate release path (case-insensitive): {path!r}")
        if not _allowed(parts, include_exe):
            raise ValueError(f"path outside the release staging allowlist: {path!r}")
        seen.add(key)
        result.append(path)
    return result


def self_test() -> int:
    """Exercise the allowlist only; returns the number of assertions."""
    assertions = 0

    def check(condition: bool, label: str) -> None:
        nonlocal assertions
        if not condition:
            raise AssertionError(label)
        assertions += 1

    def rejected(paths: list[str], include_exe: bool = True) -> None:
        try:
            release_stage_paths(paths, include_exe=include_exe)
        except ValueError:
            check(True, "invalid paths rejected")
        else:
            raise AssertionError(f"unsafe release paths accepted: {paths!r}")

    good = [
        "save.odin", "frame_native_timer.odin", "README.md", "DEVELOPMENT.md",
        "src/cozy_farm/save.odin", "src/cozy_farm/main.odin", "odin_test_forwarders.odin", ".gitignore",
        "tools/qa.py", "tools/fixtures/qa-migration-v4.json",
        "tools/fixtures/qa-fixture-restore.marker", "tools/fixtures/qa-fixture-bounds.json",
        "tools/fixtures/qa-fixture-probe-notes.txt", *sorted(DEVELOPER_GUIDE_PATHS),
    ]
    result = release_stage_paths(good, include_exe=False)
    check(result == good and result is not good, "preserve caller order without returning its list")
    check(release_stage_paths([], include_exe=False) == [], "empty request stages nothing")
    with_exe = [*good, _RELEASE_BINARY]
    check(release_stage_paths(with_exe, include_exe=True) == with_exe, "opt-in permits the exact release exe")
    check(release_stage_paths(good, include_exe=True) == good, "binary opt-in does not append it silently")
    rejected([_RELEASE_BINARY], include_exe=False)
    rejected(["farm.odin", "Farm.odin"])
    rejected(["tools/qa.py", "tools/QA.py"])
    rejected(["main.odin", "main.odin"])
    for path in (
        "", ".", "..", "./main.odin", "sub/../main.odin", "/main.odin", "C:/main.odin",
        "//host/share/main.odin", r"C:\main.odin", r"tools\qa.py", "main.odin:",
        "tools/qa.py:secret", "main.odin\x00", "-file.odin", "main\na.odin", "main.odin ",
        "tools//qa.py", "tools/./qa.py", "tools/../qa.py", "tools/qa.py/", "tools /qa.py",
        "tools/qa*.py", "tools/qa?.py", "tools/[qa].py", "tools/qa.py.", "é.odin",
        "NUL.odin", "com1.odin", "tools/AUX.py", "tools/Lpt9.py", ".git/config",
        ".GITIGNORE", "tools/.gitignore", ".gitattributes", "license.md", "scratch/qa.py", "tools/private/qa.py",
        "cozy-save.json", "cozy-options.json", "cozy-save.json.bak", "cozy-save.snapshot-a.json",
        "tools/fixtures/cozy-save.json", "tools/fixtures/qa-backup-save.json",
        "tools/fixtures/report.json", "tools/fixtures/qa-fixture-view.png",
        "tools/fixtures/qa-fixture-lock.marker.bak", "tools/fixtures/sub/qa-fixture-lock.marker",
        "profiles/cozy-field.json", "qa-results/run/main.odin", "dist/cozy_farm.exe",
        "screenshots/portrait.odin", "COZY_FARM.exe", "cozy_farm.exe.bak", "cozy_farm",
        "src/other/main.odin", "src/cozy_farm/extra/main.odin", "Src/cozy_farm/main.odin",
        "src/Cozy_Farm/main.odin", "src/cozy_farm/NUL.odin", "src/cozy_farm/cozy-save.json",
        "docs/agent-skills/private-notes.md", "docs/agent-skills/install.ps1",
        "docs/agent-skills/sub/README.md", "docs/AGENTS.md", "agents.md",
    ):
        rejected(["main.odin", path])
    return assertions
