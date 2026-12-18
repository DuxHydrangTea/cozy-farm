"""Report verified fallback and synthetic-sprite coverage for optional object art."""

from __future__ import annotations

import argparse
import json
from pathlib import Path
import re
import tempfile

import qa
from qa_object_art_cull import STATES, VIEWS, synthetic_culling
from qa_object_art_fixture import CASE_READY, FALLBACK_CASES, OBJECTS, synthetic_cases

GROUPS = {
    "trees": frozenset({"oak", "birch", "spruce", "fruit"}),
    "livestock": frozenset({"chicken"}),
    "furnishings": frozenset({"bench"}),
    "buildings": frozenset(),
    "icons": frozenset(),
    "props": frozenset(),
    "crops": frozenset(),
}
EDGE_SCENES = {"normal": "trees", "studio": "furnishings"}
NO_USABLE_ART = FALLBACK_CASES
_SHA = re.compile(r"[0-9a-f]{64}")


def coverage_label(fallback: bool, sprite: bool) -> str:
    if fallback and sprite:
        return "fallback_and_synthetic_sprite_tested"
    if fallback:
        return "fallback_tested_sprite_not_tested"
    if sprite:
        return "synthetic_sprite_tested_fallback_not_tested"
    return "not_tested"


def _valid_hash(field: object) -> bool:
    return isinstance(field, str) and _SHA.fullmatch(field) is not None


def _names(field: object) -> set[str]:
    if not isinstance(field, list) or not all(isinstance(value, str) for value in field):
        raise qa.QAFailure("coverage row does not contain an exact object list")
    result = set(field)
    if len(result) != len(field) or result - OBJECTS:
        raise qa.QAFailure("coverage row lists duplicate or unknown objects")
    return result


def _atlas_rows(rows: object, fallback_only: bool) -> tuple[set[str], set[str]]:
    required = set(NO_USABLE_ART if fallback_only else CASE_READY)
    if not isinstance(rows, dict) or rows.keys() != required:
        raise qa.QAFailure("missing or unexpected mandatory atlas coverage rows")
    proven_fallback = set(OBJECTS)
    proven_sprite: set[str] = set()
    for label, row in rows.items():
        if not isinstance(row, dict) or row.keys() != {"painted", "default_art", "pixel_sha256"}:
            raise qa.QAFailure("incorrect atlas result shape")
        painted, default = _names(row["painted"]), _names(row["default_art"])
        if painted != CASE_READY[label] or default != OBJECTS - painted or not _valid_hash(row["pixel_sha256"]):
            raise qa.QAFailure("atlas rows contradict required visible sprite or fallback proof")
        if label in NO_USABLE_ART:
            proven_fallback &= default
        elif label == "valid_anchor":
            proven_sprite.update(painted)
    fallback_hashes = {rows[key]["pixel_sha256"] for key in NO_USABLE_ART}
    if len(fallback_hashes) != 1:
        raise qa.QAFailure("unavailable art did not retain the same geometry pixels")
    if not fallback_only and len(fallback_hashes | {rows["valid_anchor"]["pixel_sha256"], rows["mixed"]["pixel_sha256"]}) != 3:
        raise qa.QAFailure("test mislabeled fallback as a successful sprite capture")
    return proven_fallback, proven_sprite


def _edge_rows(rows: object, not_run: bool) -> dict[str, list[str]]:
    viewports = {f"{w}x{h}" for w, h in VIEWS}
    expected = set() if not_run else viewports
    if not isinstance(rows, dict) or rows.keys() != expected:
        raise qa.QAFailure("wrong or missing object culling viewport rows")
    evidence = {group: [] for group in EDGE_SCENES.values()}
    for viewport, states in rows.items():
        if not isinstance(states, dict) or states.keys() != set(STATES):
            raise qa.QAFailure("normal and Studio culling proof must be distinct and complete")
        for name, row in states.items():
            if (
                not isinstance(row, dict)
                or row.keys() != {"rgba_equal", "rgba_sha256", "offscreen_perimeter_samples",
                                  "visible_marker_pixels", "object_foot_below_view"}
                or row["rgba_equal"] is not True or row["object_foot_below_view"] is not True
                or not _valid_hash(row["rgba_sha256"])
                or type(row["offscreen_perimeter_samples"]) is not int or not 2 <= row["offscreen_perimeter_samples"] <= 15
                or type(row["visible_marker_pixels"]) is not int or not 12 <= row["visible_marker_pixels"] <= 27*21
            ):
                raise qa.QAFailure("object culling row cannot claim parity without expected evidence")
            evidence[EDGE_SCENES[name]].append(f"{name}:{viewport}")
        if len({row["rgba_sha256"] for row in states.values()}) != len(STATES):
            raise qa.QAFailure("duplicated native culling images used for distinct states")
    return evidence


def coverage_report(atlas: object, edges: object, *, fallback_only: bool=False) -> dict:
    fallback, sprites = _atlas_rows(atlas, fallback_only)
    edge = _edge_rows(edges, fallback_only)
    groups = []
    for group, probes in GROUPS.items():
        fallback_done, sprite_done = bool(probes and probes <= fallback), bool(probes and probes <= sprites)
        proof_sources = []
        if fallback_done:
            proof_sources.extend(("isolated_no_assets", "generated_corrupt_and_wrong_size"))
        if sprite_done:
            proof_sources.append("generated_valid_rgba")
        groups.append({"group": group, "status": coverage_label(fallback_done, sprite_done),
                       "fixture_sources": proof_sources, "edge_culling": sorted(edge.get(group, []))})
    return {"licensed_pack_used_for_rendering": False, "release_eligible": False,
            "scope": "synthetic_fallback_only" if fallback_only else "synthetic_object_art",
            "coverage": groups}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--exe", type=Path, help="Optional existing scan-checked Windows candidate")
    parser.add_argument("--timeout", type=float, default=120.0)
    parser.add_argument("--fallback-only", action="store_true", help="Run only the required geometric fallback cases")
    args = parser.parse_args()
    try:
        with tempfile.TemporaryDirectory(prefix="cozy-object-art-coverage-") as scratch:
            run = Path(scratch)
            exe = args.exe.resolve(strict=True) if args.exe is not None else qa.compile_candidate(run, None, args.timeout)[0]
            atlas = synthetic_cases(exe, run / "atlas", args.timeout,
                                    case_names=NO_USABLE_ART if args.fallback_only else None)
            edges = {} if args.fallback_only else synthetic_culling(exe, run / "edges", args.timeout)
            print(json.dumps(coverage_report(atlas, edges, fallback_only=args.fallback_only), sort_keys=True))
    except (OSError, ValueError, qa.QAFailure) as exc:
        parser.exit(1, f"Object art coverage failed: {exc}\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
