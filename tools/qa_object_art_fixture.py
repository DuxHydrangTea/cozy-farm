"""Isolated native checks for optional object art, with no pack bytes in the render fixtures."""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import hashlib
import json
from pathlib import Path
import shutil
import struct
import tempfile
import zlib

import qa

VIEWPORT = (960, 600)
GUARD = "cozy-object-art-fixture.guard"
GUARD_VALUE = b"COZY_SYNTHETIC_OBJECT_ART_V1"
IMAGE = "qa-object-atlas.png"
TOP = (241, 37, 203, 255)
FOOT = (29, 215, 218, 255)


@dataclass(frozen=True)
class Probe:
    path: str
    size: tuple[int, int]
    crown: tuple[int, int, int, int]
    foot: tuple[int, int, int, int]
    view_anchor: tuple[int, int]


# These hand-written geometric rectangles are invented, not taken from any pack.
PROBES = {
    "oak": Probe("assets/Trees/Big_Oak_Tree.png", (192, 80), (92, 15, 100, 26), (94, 60, 99, 64), (150, 209)),
    "birch": Probe("assets/Trees/Big_Birch_Tree.png", (96, 80), (44, 7, 53, 18), (47, 60, 52, 64), (340, 209)),
    "spruce": Probe("assets/Trees/Big_Spruce_tree.png", (192, 80), (92, 11, 101, 24), (94, 60, 99, 64), (530, 209)),
    "fruit": Probe("assets/Trees/Big_Fruit_Tree.png", (96, 64), (43, 13, 52, 24), (46, 44, 51, 48), (720, 209)),
    "bench": Probe("assets/Outdoor decoration/Benches.png", (64, 32), (45, 8, 53, 14), (46, 23, 51, 27), (320, 430)),
    "chicken": Probe("assets/Animals/Chicken/Chicken_01.png", (256, 512), (13, 10, 19, 16), (14, 21, 18, 24), (620, 430)),
}
OBJECTS = frozenset(PROBES)
FALLBACK_CASES = ("missing", "corrupt", "wrong_size")
CASE_READY = {
    "missing": frozenset(),
    "corrupt": frozenset(),
    "wrong_size": frozenset(),
    "valid_anchor": OBJECTS,
    # Verify the scope of the status when only one adapter is usable.
    "mixed": frozenset({"bench"}),
}


def synthesize(probe: Probe) -> bytes:
    def chunk(tag: bytes, data: bytes) -> bytes:
        body = tag + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body))

    def inside(x: int, y: int, rect: tuple[int, int, int, int]) -> bool:
        return rect[0] <= x < rect[2] and rect[1] <= y < rect[3]

    w, h = probe.size
    raster = b"".join(
        b"\0" + b"".join(bytes(TOP if inside(x, y, probe.crown) else
                              FOOT if inside(x, y, probe.foot) else (0, 0, 0, 0))
                         for x in range(w))
        for y in range(h))
    header = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    return qa.PNG_SIGNATURE + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(raster)) + chunk(b"IEND", b"")


def make_case(work: Path, case: str) -> set[str]:
    if case not in CASE_READY:
        raise ValueError("unknown synthetic object fixture")
    work.mkdir(exist_ok=False)
    (work / GUARD).write_bytes(GUARD_VALUE)
    expected = {GUARD, IMAGE, "runtime.log"}
    if case == "missing":
        return expected
    wrong_size = qa.png_fixture(3, 3, lambda x, y: (120, 62, x + y))
    corrupt = qa.PNG_SIGNATURE + b"intentionally truncated synthetic object fixture"
    for name, probe in PROBES.items():
        path = work / probe.path
        path.parent.mkdir(exist_ok=True, parents=True)
        contents = (synthesize(probe) if name in CASE_READY[case]
                    else corrupt if case == "corrupt" else wrong_size)
        path.write_bytes(contents)
        expected.add(probe.path)
    return expected


def read_raster(path: Path, viewport: tuple[int, int]) -> bytes:
    w, h, channels, raw = qa.read_png(qa.png_payload(path, viewport), viewport)
    if channels != 4:
        raise qa.QAFailure("synthetic object proof must be RGBA")
    stride = w * channels
    prior = bytearray(stride)
    raster = bytearray()
    for y in range(h):
        at = y * (stride + 1)
        row = bytearray(raw[at + 1:at + 1 + stride])
        qa.unfilter(raw[at], row, prior, channels)
        raster.extend(row)
        prior = row
    return bytes(raster)


def local_crop(raster: bytes, viewport: tuple[int, int], anchor: tuple[int, int]) -> bytes:
    w, h = viewport
    x, y = anchor
    if x < 49 or x+50 >= w or y < 110 or y+40 >= h:
        raise qa.QAFailure("invalid synthetic probe crop anchor")
    return b"".join(raster[(yy*w+x-49)*4:(yy*w+x+50)*4] for yy in range(y-110, y+40))


def contains_color(region: bytes, color: tuple[int, int, int, int]) -> bool:
    needle = bytes(color)
    return any(region[i:i+4] == needle for i in range(0, len(region), 4))


def check_capture(raster: bytes, ready: frozenset[str], fallback: bytes | None) -> None:
    if any(n not in OBJECTS for n in ready):
        raise qa.QAFailure("unknown synthesized probe")
    for name, probe in PROBES.items():
        crop = local_crop(raster, VIEWPORT, probe.view_anchor)
        if name in ready:
            if not contains_color(crop, TOP):
                raise qa.QAFailure(f"approved {name} adapter did not paint the synthetic sprite")
            ax, ay = probe.view_anchor
            # The bottom of our foot glyph ends exactly above the existing world
            # contact point, with two extra pixels for nearest-neighbor rounding.
            if not any(raster[(y*VIEWPORT[0]+x)*4:(y*VIEWPORT[0]+x)*4+4] == bytes(FOOT)
                       for x in range(ax-3, ax+4) for y in range(ay-4, ay+1)):
                raise qa.QAFailure(f"approved {name} adapter did not paint at the existing anchor")
        else:
            if contains_color(crop, TOP) or contains_color(crop, FOOT):
                raise qa.QAFailure(f"unexpected synthetic image in {name} fallback")
            background = bytes((24, 33, 40, 255))
            if sum(crop[i:i+4] != background for i in range(0, len(crop), 4)) < 12:
                raise qa.QAFailure(f"fallback geometry is absent for {name}")
        if fallback is not None:
            prior = local_crop(fallback, VIEWPORT, probe.view_anchor)
            if (crop != prior) != (name in ready):
                raise qa.QAFailure(f"{name} pixels disagree with their expected fallback/sprite state")


def require_case_inventory(case: Path, expected: set[str]) -> None:
    dirs = {parent.as_posix() for name in expected for parent in Path(name).parents if parent != Path(".")}
    seen_files, seen_dirs = set(), set()
    for path in case.rglob("*"):
        if path.is_symlink() or path.resolve(strict=True) != path:
            raise qa.QAFailure("synthetic case must not contain linked files or directories")
        name = path.relative_to(case).as_posix()
        if path.is_file() and path.stat().st_nlink == 1:
            seen_files.add(name)
        elif path.is_dir():
            seen_dirs.add(name)
        else:
            raise qa.QAFailure("synthetic case contains a non-regular artifact")
    if seen_files != expected or seen_dirs != dirs:
        raise qa.QAFailure("unexpected/missing output in synthetic object case")


def prepare_candidate(exe: Path, work: Path) -> tuple[Path, str]:
    """Place a scan-checked candidate beside an empty local dir; cases own all art bytes."""
    work.mkdir(exist_ok=False)
    tool = work / "bin"
    tool.mkdir()
    local = tool / exe.name
    shutil.copyfile(exe, local)
    source, _ = qa.source_inputs()
    _, declared = qa.audited_geometry(source)
    qa.qa_asset_gate.tracked_source_inventory(qa.ROOT)
    if not {probe.path for probe in PROBES.values()} <= declared:
        raise qa.QAFailure("synthetic fixture is not confined to the exact reviewed sheet allowlist")
    payload = qa.qa_asset_gate.scan_executable_payload(local, require_pe=True)
    digest = payload["inspected_executable_sha256"]
    qa.verify_executable_digest(exe, digest)
    return local, digest


def synthetic_cases(exe: Path, work: Path, timeout: float, *, case_names: tuple[str,...] | None=None) -> dict[str, dict]:
    if case_names is not None and case_names != FALLBACK_CASES:
        raise qa.QAFailure("synthetic atlas QA requires the complete matrix or the exact fallback subset")
    local, digest = prepare_candidate(exe, work)
    fallback: bytes | None = None
    cases: dict[str, dict] = {}
    for name in tuple(CASE_READY) if case_names is None else case_names:
        ready = CASE_READY[name]
        case = work / name
        expected = make_case(case, name)
        out, _ = qa.run_logged([str(local), "--test-object-atlas-hidden", "--width=960", "--height=600"],
                               case, case / "runtime.log", timeout)
        count = (len(ready & {"oak", "birch", "spruce", "fruit"}),
                 int("chicken" in ready), int("bench" in ready))
        matching = f"QA_OBJECT_ATLAS={count[0]},{count[1]},{count[2]}"
        for marker in (matching, "QA_HIDDEN_WINDOW_CONFIRMED", "QA_OBJECT_ATLAS_PASS"):
            if out.splitlines().count(marker) != 1:
                raise qa.QAFailure(f"missing/invalid native synthetic proof marker: {name}")
        if len([line for line in out.splitlines() if line.startswith("QA_OBJECT_ATLAS=")]) != 1:
            raise qa.QAFailure(f"ambiguous native atlas result: {name}")
        qa.verify_viewports(out, VIEWPORT, 1)
        require_case_inventory(case, expected)
        image = read_raster(case / IMAGE, VIEWPORT)
        check_capture(image, ready, fallback)
        if name == "missing":
            fallback = image
        if name in {"corrupt", "wrong_size"} and image != fallback:
            raise qa.QAFailure(f"{name} did not paint pixel-identical fallback")
        cases[name] = {"painted": sorted(ready), "default_art": sorted(OBJECTS - ready),
                       "pixel_sha256": hashlib.sha256(image).hexdigest()}
    qa.verify_executable_digest(local, digest)
    return cases


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--exe", type=Path, help="Optional existing scan-checked Windows candidate")
    parser.add_argument("--timeout", type=float, default=120.0)
    args = parser.parse_args()
    try:
        with tempfile.TemporaryDirectory(prefix="cozy-synthetic-object-art-") as scratch:
            run = Path(scratch)
            exe = args.exe.resolve(strict=True) if args.exe is not None else qa.compile_candidate(run, None, args.timeout)[0]
            matrix = synthetic_cases(exe, run / "cases", args.timeout)
            print(json.dumps({"synthetic_only": True, "cases": matrix}, sort_keys=True))
    except (OSError, ValueError, qa.QAFailure) as exc:
        parser.exit(1, f"Object art QA failed: {exc}\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
