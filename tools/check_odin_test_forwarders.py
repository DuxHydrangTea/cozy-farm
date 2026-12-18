"""Check that the root Odin test entry point exactly forwards every moved test."""
from __future__ import annotations

import argparse
from collections.abc import Mapping
from pathlib import Path
import re


ROOT_SHIM = "odin_test_forwarders.odin"
APP_DIR = Path("src/cozy_farm")
BASE_NAME = re.compile(r"[A-Za-z0-9_][A-Za-z0-9_-]{0,95}\.odin")
NAME = rb"([A-Za-z_][A-Za-z0-9_]*)"
MARKER = re.compile(rb"^// root-odin-test: " + NAME + rb"[ \t]*\n[ \t]*" + NAME
                    + rb"[ \t]*::[ \t]*proc\([ \t]*t[ \t]*:[ \t]*\^testing\.T[ \t]*\)", re.M)
ANY_MARKER = re.compile(rb"^// root-odin-test:", re.M)
ANNOTATION = re.compile(rb"^[ \t]*@\(test\b", re.M)
FORWARDER = re.compile(rb"^@\(test\)\n" + NAME + rb" :: proc\(t:\^testing\.T\) \{game\." + NAME + rb"\(t\)\}$", re.M)
ROOT_HEADER = b'package cozy_farm\n\nimport "core:testing"\nimport game "src/cozy_farm"\n'


def canonical_bytes(path: Path) -> bytes:
    if not path.is_file() or path.is_symlink() or path.resolve() != path:
        raise ValueError(f"Not a canonical test source: {path.name}")
    # Normalize checkout line endings for analysis only, never write files.
    return path.read_bytes().replace(b"\r\n", b"\n")


def verify_sources(sources: Mapping[str, bytes]) -> list[str]:
    """Check a canonical source inventory without opening files; raise ValueError on mismatch."""
    wanted: dict[bytes, str] = {}
    prefix = APP_DIR.as_posix() + "/"
    for path, content in sorted(sources.items()):
        if not path.startswith(prefix):
            continue
        name = path.removeprefix(prefix)
        if BASE_NAME.fullmatch(name) is None:
            raise ValueError(f"Unexpected test-source filename: {name}")
        raw = content.replace(b"\r\n", b"\n")
        if ANNOTATION.search(raw):
            raise ValueError(f"Imported module must not register duplicate Odin tests: {name}")
        if len(ANY_MARKER.findall(raw)) != len(MARKER.findall(raw)):
            raise ValueError(f"Malformed root-odin-test marker in {name}")
        for key, test in MARKER.findall(raw):
            if key != test or test in wanted:
                raise ValueError(f"Mismatched or duplicate runtime test: {test.decode('ascii')}")
            wanted[test] = name

    shims = sources.get(ROOT_SHIM, b"").replace(b"\r\n", b"\n")
    if ROOT_HEADER not in shims:
        raise ValueError("Root test file no longer establishes the legacy qualified namespace")
    forwarding = FORWARDER.findall(shims)
    if len(ANNOTATION.findall(shims)) != len(forwarding):
        raise ValueError("Malformed root Odin test forwarding procedure")
    registered = []
    for name, actual in forwarding:
        if name != actual:
            raise ValueError(f"Root test delegates to another test: {name.decode('ascii')}")
        registered.append(name)
    if not wanted or registered != sorted(wanted):
        missing = sorted(set(wanted) - set(registered))
        extra = sorted(set(registered) - set(wanted))
        summary = f"missing={missing!r}, extra={extra!r}"
        if not missing and not extra:
            summary = "duplicates, order mismatch, or an empty inventory"
        raise ValueError(f"Root Odin test inventory parity failed: {summary}")
    return [test.decode("ascii") for test in registered]


def verify(root: Path) -> list[str]:
    root = root.resolve()
    runtime = root / APP_DIR
    if not runtime.is_dir() or runtime.is_symlink() or runtime.resolve() != runtime:
        raise ValueError("No canonical src/cozy_farm package to inspect")
    sources = {ROOT_SHIM: canonical_bytes(root / ROOT_SHIM)}
    for path in sorted(runtime.glob("*.odin")):
        sources[path.relative_to(root).as_posix()] = canonical_bytes(path)
    return verify_sources(sources)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--list", action="store_true", help="Print each qualified legacy Odin test name")
    args = parser.parse_args()
    try:
        tests = verify(Path(__file__).resolve().parents[1])
    except (OSError, ValueError) as exc:
        parser.exit(1, f"{exc}\n")
    if args.list:
        print("\n".join(f"cozy_farm.{test}" for test in tests))
    print(f"Root Odin test inventory: {len(tests)} exact, ordered forwarders.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
