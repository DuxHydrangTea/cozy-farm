"""Pure validation of one paced qa.visual_case result."""

import math


_TIMINGS = ("frame_median_ms", "frame_p95_ms", "frame_p99_ms", "frame_max_ms")
_OPTIONAL_METRICS = (
    "elapsed_seconds",
    "paced_measured_seconds",
    "paced_fps_gate",
    "paced_p95_ms_gate",
    "sample_pixels",
    "dark_percent",
    "opaque_percent",
    "quantized_colors",
    "luminance_range",
    "median_luminance",
    "central_median_luminance",
    "edge_median_luminance",
    "central_cream_percent",
    "min_edge_lit_percent",
)


def _finite_metric(case: dict, key: str) -> int | float:
    value = case.get(key)
    if type(value) not in (int, float):
        raise ValueError(f"{key} must be a finite number")
    try:
        finite = math.isfinite(value)
    except OverflowError:
        finite = False
    if not finite:
        raise ValueError(f"{key} must be a finite number")
    return value


def validate_sample(case: dict, *, width: int, height: int, frames: int) -> dict:
    """Return a copy of structurally valid telemetry, not a performance verdict."""
    if not isinstance(case, dict):
        raise ValueError("Paced sample must be a dictionary")
    expected_sizes = {"width": width, "height": height, "paced_measured_frames": frames}
    for key, value in expected_sizes.items():
        if type(value) is not int or value <= 0:
            raise ValueError(f"Expected {key} must be a positive integer")
    expected = {
        **expected_sizes,
        "benchmark_mode": "paced",
        "paced_target_fps": 60,
        "stress_plots": 36,
        "stress_animals": 20,
        "stress_camera": "pan",
    }
    for key, value in expected.items():
        actual = case.get(key)
        # JSON booleans and floats can compare equal to integers in Python.
        if type(actual) is not type(value) or actual != value:
            raise ValueError(f"{key} must be exactly {value!r}")

    fps = _finite_metric(case, "fps_reported")
    if fps <= 0:
        raise ValueError("fps_reported must be positive")
    median, p95, p99, maximum = (_finite_metric(case, key) for key in _TIMINGS)
    if not 0 <= median <= p95 <= p99 <= maximum:
        raise ValueError("Frame times must satisfy 0 <= median <= p95 <= p99 <= max")
    for key in _OPTIONAL_METRICS:
        if key in case:
            _finite_metric(case, key)
    return case.copy()


def test_validate_sample() -> None:
    expected = dict(width=1920, height=1080, frames=600)
    sample = {
        "width": 1920, "height": 1080, "benchmark_mode": "paced",
        "paced_target_fps": 60, "paced_measured_frames": 600,
        "stress_plots": 36, "stress_animals": 20, "stress_camera": "pan",
        "fps_reported": 59.8, "frame_median_ms": 16.67, "frame_p95_ms": 17.5,
        "frame_p99_ms": 19.25, "frame_max_ms": 22.0, "elapsed_seconds": 10.5,
    }
    result = validate_sample(sample, **expected)
    if result is sample or result != sample:
        raise AssertionError("Valid paced sample must return an equal independent dict")
    result["fps_reported"] = 1
    if sample["fps_reported"] != 59.8:
        raise AssertionError("Validation must leave caller telemetry unchanged")

    def reject(candidate: dict, **kwargs: int) -> None:
        try:
            validate_sample(candidate, **(expected | kwargs))
        except ValueError:
            return
        raise AssertionError(f"Invalid paced sample accepted: {candidate!r}, {kwargs!r}")

    for patch in (
        {"width": 1280}, {"height": 720}, {"width": 1920.0},
        {"benchmark_mode": "uncapped"}, {"paced_measured_frames": 240},
        {"paced_target_fps": 0}, {"paced_target_fps": 60.0},
        {"stress_plots": 35}, {"stress_animals": 19}, {"stress_camera": "still"},
        {"fps_reported": 0}, {"fps_reported": -1}, {"fps_reported": True},
        {"fps_reported": float("nan")}, {"fps_reported": float("inf")},
        {"frame_median_ms": -1}, {"frame_median_ms": 18},
        {"frame_p99_ms": 16.8}, {"frame_max_ms": 18.5},
        {"frame_p95_ms": "17.5"}, {"frame_p99_ms": 10**1000},
        {"elapsed_seconds": float("inf")},
    ):
        reject(sample | patch)
    for key in (*_TIMINGS, "fps_reported", "paced_measured_frames"):
        reject({k: v for k, v in sample.items() if k != key})
    reject(sample, frames=0)
    reject(sample, width=True)


def self_test() -> None:
    test_validate_sample()

