"""Classify one staged performance candidate bracketed by two controls."""

from __future__ import annotations

import math


def _positive_number(value: object) -> int | float | None:
    # JSON booleans are not measurements; don't coerce strings or round telemetry.
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        return None
    if isinstance(value, float) and not math.isfinite(value):
        return None
    return value if value > 0 else None


def _attempt(run: object, label: str, min_fps: int | float, max_p95: int | float):
    if not isinstance(run, dict):
        return None, f"{label} must contain a telemetry dictionary."
    fps = _positive_number(run.get("fps_reported"))
    p95 = _positive_number(run.get("frame_p95_ms"))
    missing = []
    if fps is None:
        missing.append("fps_reported")
    if p95 is None:
        missing.append("frame_p95_ms")
    if missing:
        return None, f"{label} has missing or invalid {', '.join(missing)}."
    failures = []
    if fps < min_fps:
        failures.append("fps_reported")
    if p95 > max_p95:
        failures.append("frame_p95_ms")
    return {
        "fps_reported": fps,
        "frame_p95_ms": p95,
        "passes": not failures,
        "failures": failures,
    }, None


def classify(
    controls: list[dict], candidate: dict, *, min_fps: float, max_p95: float
) -> dict:
    """Classify A/B/A threshold results without inferring causes or changing gates."""
    low = _positive_number(min_fps)
    high = _positive_number(max_p95)
    report = {
        "verdict": "invalid",
        "reason": "",
        "thresholds": {"min_fps": low, "max_p95": high},
        "controls": [],
        "candidate": None,
        "control_pass": None,
        "candidate_pass": None,
    }
    if low is None or high is None:
        report["reason"] = "Both thresholds must be finite positive numbers."
        return report
    if not isinstance(controls, list) or len(controls) != 2:
        report["reason"] = "A/B/A requires exactly two control measurements."
        return report

    before, before_error = _attempt(controls[0], "Control before", low, high)
    after, after_error = _attempt(controls[1], "Control after", low, high)
    trial, trial_error = _attempt(candidate, "Candidate", low, high)
    report["controls"] = [before, after]
    report["candidate"] = trial
    errors = [error for error in (before_error, trial_error, after_error) if error]
    if errors:
        report["reason"] = " ".join(errors)
        return report

    before_pass, after_pass = before["passes"], after["passes"]
    candidate_pass = trial["passes"]
    report["control_pass"] = [before_pass, after_pass]
    report["candidate_pass"] = candidate_pass

    if before_pass != after_pass:
        verdict, reason = "unstable", "The bracketing controls disagree at the fixed thresholds."
    elif before_pass and candidate_pass:
        verdict, reason = "stable", "Both controls and the candidate met both thresholds."
    elif before_pass:
        verdict, reason = "candidate_regression", "Both controls passed; the candidate missed at least one threshold."
    elif not candidate_pass:
        verdict, reason = (
            "host_constrained",
            "Both controls and the candidate missed a threshold. This is consistent "
            "with host constraints, but does not prove the cause or clear the candidate.",
        )
    else:
        verdict, reason = (
            "candidate_pass_controls_fail",
            "The candidate met both thresholds, but both controls failed, so this bracket is not stable.",
        )
    report["verdict"] = verdict
    report["reason"] = reason
    return report


def test_pace_verdict() -> None:
    """In-memory assertions; importing this module does not run them."""
    passing = {"fps_reported": 55, "frame_p95_ms": 22}
    slow = {"fps_reported": 54.999, "frame_p95_ms": 22}
    spiky = {"fps_reported": 60, "frame_p95_ms": 22.001}
    threshold = {"min_fps": 55, "max_p95": 22}

    assert classify([passing, passing], passing, **threshold)["verdict"] == "stable"
    regression = classify([passing, passing], slow, **threshold)
    assert regression["verdict"] == "candidate_regression"
    assert regression["candidate"]["failures"] == ["fps_reported"]
    assert classify([slow, spiky], slow, **threshold)["verdict"] == "host_constrained"
    assert classify([slow, passing], passing, **threshold)["verdict"] == "unstable"
    assert classify([slow, spiky], passing, **threshold)["verdict"] == "candidate_pass_controls_fail"
    assert classify([passing], passing, **threshold)["verdict"] == "invalid"
    assert classify([passing, passing], {"fps_reported": 60}, **threshold)["verdict"] == "invalid"
    for invalid in (True, "60", 0, float("nan"), float("inf")):
        assert classify([passing, passing], {**passing, "fps_reported": invalid}, **threshold)["verdict"] == "invalid"
    assert classify([passing, passing], passing, min_fps=0, max_p95=22)["verdict"] == "invalid"
