"""Compare actual decoded world frames with culling on/off, using only synthetic local object sprites."""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import tempfile

import qa
from qa_object_art_fixture import IMAGE, TOP, make_case, prepare_candidate, read_raster, require_case_inventory

VIEWS = ((960, 600), (1280, 720))
STATES = ("normal", "studio")
CAPTURES = frozenset(f"qa-object-cull-{state}-{variant}.png" for state in STATES for variant in ("full", "culled"))
_RECORD = re.compile(r"^QA_OBJECT_CULL=(normal|studio),([0-9]+),([0-9]+),([0-9]+),([0-9]+)$", re.M)


def require_edge_marker(image: bytes, viewport: tuple[int, int], x: int, y: int) -> int:
    """Require a centered crown mark, not a generic colorful screenshot."""
    w, h = viewport
    expected = bytes(TOP)
    if not 0 <= x < w or not 0 <= y < h:
        raise qa.QAFailure("object crown projection is outside the actual viewport")
    count = sum(image[4*(row*w+col):4*(row*w+col)+4] == expected
                for row in range(max(0, y-10), min(h, y+11))
                for col in range(max(0, x-13), min(w, x+14)))
    if count < 12:
        raise qa.QAFailure("the predicted canopy or bench back did not paint synthetic pixels")
    return count


def compare_culling(work: Path, viewport: tuple[int, int], out: str) -> dict[str, dict]:
    qa.verify_viewports(out, viewport, len(CAPTURES))
    rows = _RECORD.findall(out)
    if len(rows) != len(STATES) or {row[0] for row in rows} != set(STATES):
        raise qa.QAFailure("native culling summary must contain each expected edge projection exactly once")
    lines = out.splitlines()
    if sum(line.startswith("QA_OBJECT_CULL=") for line in lines) != len(STATES):
        raise qa.QAFailure("unexpected native culling result")
    for marker in ("QA_HIDDEN_WINDOW_CONFIRMED", "QA_OBJECT_CULL_PASS"):
        if lines.count(marker) != 1:
            raise qa.QAFailure("isolated native culling did not complete with exactly one hidden proof")
    report = {}
    for scene, skipped, x, y, foot in rows:
        skipped, x, y, foot = map(int, (skipped, x, y, foot))
        if not 2 <= skipped <= 15 or not viewport[1]+2 < foot < viewport[1]+120:
            raise qa.QAFailure("scene did not hide a real object anchor and skip offscreen perimeter samples")
        expected_x = viewport[0]//2 + (18 if scene == "studio" else 0)
        if not viewport[1]-150 <= y < viewport[1] or abs(x-expected_x)>2:
            raise qa.QAFailure("edge proof is not at the predicted lower camera position")
        full = read_raster(work / f"qa-object-cull-{scene}-full.png", viewport)
        culled = read_raster(work / f"qa-object-cull-{scene}-culled.png", viewport)
        if full != culled:
            raise qa.QAFailure(f"{scene} synthetic object frame changed when enabling culling at {viewport}")
        region_pixels = require_edge_marker(full, viewport, x, y)
        report[scene] = {"rgba_equal": True, "rgba_sha256": hashlib.sha256(full).hexdigest(),
                         "offscreen_perimeter_samples": skipped, "visible_marker_pixels": region_pixels,
                         "object_foot_below_view": True}
    if len({value["rgba_sha256"] for value in report.values()}) != len(STATES):
        raise qa.QAFailure("normal and Studio cases captured the same frame")
    return report


def synthetic_culling(exe: Path, work: Path, timeout: float) -> dict[str, dict]:
    local, digest = prepare_candidate(exe, work)
    report = {}
    for viewport in VIEWS:
        w, h = viewport
        label = f"{w}x{h}"
        case = work / label
        expected = (make_case(case, "valid_anchor") - {IMAGE}) | CAPTURES
        out, _ = qa.run_logged([str(local), "--test-object-cull-hidden", f"--width={w}", f"--height={h}"],
                               case, case / "runtime.log", timeout)
        require_case_inventory(case, expected)
        report[label] = compare_culling(case, viewport, out)
    qa.verify_executable_digest(local, digest)
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--exe", type=Path, help="Optional existing scan-checked Windows candidate")
    parser.add_argument("--timeout", type=float, default=120.0)
    args = parser.parse_args()
    try:
        with tempfile.TemporaryDirectory(prefix="cozy-synthetic-object-cull-") as scratch:
            run = Path(scratch)
            exe = args.exe.resolve(strict=True) if args.exe is not None else qa.compile_candidate(run, None, args.timeout)[0]
            print(json.dumps({"synthetic_only": True, "viewports": synthetic_culling(exe, run / "cases", args.timeout)},
                             sort_keys=True))
    except (OSError, ValueError, qa.QAFailure) as exc:
        parser.exit(1, f"Object art culling QA failed: {exc}\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
