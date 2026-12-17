"""Aggregate already-inspected PNG metrics for paired pacing samples.

The caller must run qa.inspect_png independently for each PNG. This module
never opens a file, decodes a frame, or demands equality between captures
taken at different animation times.
"""

from __future__ import annotations

import math
import re
from itertools import combinations


_SHA256 = re.compile(r"[0-9a-f]{64}")
_MAX_PNG_DIMENSION = (1 << 31) - 1


def _integer(sample: dict, key: str, minimum: int, maximum: int, number: int) -> int:
    value = sample.get(key)
    if type(value) is not int or not minimum <= value <= maximum:
        raise ValueError(f"visual sample {number}: invalid {key}")
    return value


def _metric(sample: dict, key: str, maximum: float, number: int) -> float:
    value = sample.get(key)
    if type(value) not in (int, float) or not 0 <= value <= maximum or not math.isfinite(value):
        raise ValueError(f"visual sample {number}: invalid {key}")
    return float(value)


def _sample_row(sample: dict, number: int) -> dict:
    if not isinstance(sample, dict):
        raise ValueError(f"visual sample {number}: expected inspected PNG metrics")
    width = _integer(sample, "width", 2, _MAX_PNG_DIMENSION, number)
    height = _integer(sample, "height", 2, _MAX_PNG_DIMENSION, number)
    sample_pixels = _integer(sample, "sample_pixels", 1, width * height, number)
    bins = _integer(sample, "quantized_colors", 1, min(4096, sample_pixels), number)
    darkness = _metric(sample, "dark_percent", 100, number)
    opacity = _metric(sample, "opaque_percent", 100, number)
    contrast = _metric(sample, "luminance_range", 255, number)
    edge = _metric(sample, "min_edge_lit_percent", 100, number)
    digest = sample.get("pixel_sha256")
    if not isinstance(digest, str) or _SHA256.fullmatch(digest) is None:
        raise ValueError(f"visual sample {number}: invalid pixel_sha256")
    # Match the independent inspect_png gates; never average away a bad frame.
    if darkness >= 92 or opacity < 95 or bins < 12 or contrast < 20 or edge < 70:
        raise ValueError(f"visual sample {number}: blank, low-content or black-edged")
    row = {
        "sample": number,
        "width": width,
        "height": height,
        "sample_pixels": sample_pixels,
        "pixel_sha256": digest,
        "dark_percent": darkness,
        "opaque_percent": opacity,
        "quantized_colors": bins,
        "luminance_range": contrast,
        "min_edge_lit_percent": edge,
    }
    if "edge_median_luminance" in sample:
        row["edge_median_luminance"] = _metric(sample, "edge_median_luminance", 255, number)
    return row


def sample_image_evidence(samples: list[dict]) -> dict:
    """Validate one viewport cohort and report 1-based pixel equality flags.

    Raises ValueError for absent, malformed or inadmissible QA metrics.
    Exact digest matches are observations, not performance or animation gates.
    """
    if not isinstance(samples, list) or len(samples) < 2:
        raise ValueError("visual evidence needs at least two independently inspected samples")
    rows = [_sample_row(sample, i) for i, sample in enumerate(samples, 1)]
    viewport = (rows[0]["width"], rows[0]["height"])
    for row in rows[1:]:
        if (row["width"], row["height"]) != viewport:
            raise ValueError(f"visual sample {row['sample']}: viewport differs from sample 1")

    pairs = [
        {
            "left": a["sample"],
            "right": b["sample"],
            "exact_pixels": a["pixel_sha256"] == b["pixel_sha256"],
        }
        for a, b in combinations(rows, 2)
    ]
    return {
        "viewport": {"width": viewport[0], "height": viewport[1]},
        "sample_count": len(rows),
        "samples": rows,
        "pairs": pairs,
        "all_exact_pixels": all(pair["exact_pixels"] for pair in pairs),
        "min_edge_lit_percent": min(row["min_edge_lit_percent"] for row in rows),
    }


def selftest_sample_image_evidence() -> None:
    frame = {
        "width": 1280,
        "height": 720,
        "sample_pixels": 3000,
        "dark_percent": 1,
        "opaque_percent": 100,
        "quantized_colors": 34,
        "luminance_range": 116,
        "min_edge_lit_percent": 96,
        "edge_median_luminance": 122,
        "pixel_sha256": "a" * 64,
    }
    altered = dict(frame, pixel_sha256="b" * 64, min_edge_lit_percent=91)
    evidence = sample_image_evidence([frame, altered, dict(frame)])
    assert evidence["viewport"] == {"width": 1280, "height": 720}
    assert evidence["sample_count"] == 3 and evidence["min_edge_lit_percent"] == 91
    assert [pair["exact_pixels"] for pair in evidence["pairs"]] == [False, True, False]
    assert not evidence["all_exact_pixels"]
    assert sample_image_evidence([frame, dict(frame)])["all_exact_pixels"]

    rejected = (
        dict(frame, width=True),
        dict(frame, width=960),
        dict(frame, height=0),
        dict(frame, sample_pixels=0),
        dict(frame, opaque_percent=float("nan")),
        dict(frame, min_edge_lit_percent=float("inf")),
        dict(frame, min_edge_lit_percent=69),
        dict(frame, quantized_colors=11),
        dict(frame, pixel_sha256="not-a-digest"),
    )
    for bad in rejected:
        try:
            sample_image_evidence([frame, bad])
        except ValueError:
            continue
        raise AssertionError("invalid visual evidence row was accepted")

