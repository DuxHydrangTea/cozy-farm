"""Render paired game-process pacing results without inferring a cause."""
from __future__ import annotations

from math import isfinite


_OUTCOMES = {
    "stable": "Both controls and the candidate met both thresholds.",
    "candidate_regression": "Both controls passed; the candidate missed a threshold in this bracket.",
    "host_constrained": "Both controls and the candidate missed at least one threshold.",
    "unstable": "The controls disagree; the candidate cannot be isolated by this bracket.",
    "invalid": "The bracket does not contain enough valid data for a comparison.",
    "candidate_pass_controls_fail": "The candidate passed, but both controls missed a threshold.",
}

_PENDING = {
    "verified": "Build provenance was verified; no pacing was measured.",
    "not_started": "The bracket has not started; there is no comparison.",
    "running": "The bracket is not finished; there is no comparison yet.",
    "incomplete": "The bracket did not complete; there is no comparison.",
    "blocked": "The bracket could not run; there is no comparison.",
    "error": "The bracket did not complete; there is no comparison.",
}


def _dict(value: object) -> dict:
    return value if isinstance(value, dict) else {}


def _key(value: object) -> str:
    return value if isinstance(value, str) else ""


def _number(value: object) -> str | None:
    # Quote only numeric telemetry; do not interpolate arbitrary report values.
    if type(value) not in (int, float):
        return None
    if not (0 < value < 1e9) or not isfinite(value):
        return None
    return str(value).removesuffix(".0")


def describe(verdict: dict) -> str:
    """Format the classifier result (or an outer campaign status) without I/O."""
    campaign = _dict(verdict)
    result = _dict(campaign.get("verdict")) or campaign
    status = _key(campaign.get("status"))
    classification = _key(result.get("classification")) or _key(result.get("verdict"))
    observation = _PENDING.get(status)
    if observation is None:
        observation = _OUTCOMES.get(classification or status, _OUTCOMES["invalid"])

    thresholds = _dict(result.get("thresholds"))
    fixture = _dict(campaign.get("fixture"))
    floor = _number(thresholds.get("min_fps", fixture.get("fps_floor")))
    ceiling = _number(thresholds.get("max_p95", fixture.get("p95_ceiling_ms")))
    lines = [observation]
    if floor is not None and ceiling is not None:
        lines.append(f"Thresholds: mean FPS >= {floor}; frame p95 <= {ceiling} ms.")
    lines.extend((
        "Diagnostic only, not a release gate. It does not establish a cause.",
        "Measures the game process; does not verify physical controllers.",
    ))
    return "\n".join(lines)


def test_pace_summary() -> None:
    """Pure self-test for the bracket text, threshold values, and redaction."""
    source = {
        "thresholds": {"min_fps": 57.125, "max_p95": 24.25},
        "reason": r"secret path C:\Users\qa\cozy\runtime.log",
        "candidate": {"image": "/tmp/qa-fixture/private.png"},
    }
    expected = (
        ("stable", "Both controls and the candidate met both thresholds."),
        ("candidate_regression", "Both controls passed; the candidate missed"),
        ("host_constrained", "Both controls and the candidate missed"),
        ("unstable", "The controls disagree"),
        ("invalid", "does not contain enough valid data"),
        ("candidate_pass_controls_fail", "candidate passed, but both controls missed"),
    )
    for label, observation in expected:
        rendered = describe({**source, "verdict": label})
        assert observation in rendered
        assert "mean FPS >= 57.125; frame p95 <= 24.25 ms" in rendered
        assert "not a release gate" in rendered and "does not establish a cause" in rendered
        assert "does not verify physical controllers" in rendered
        assert "runtime.log" not in rendered and "/tmp/" not in rendered
        assert rendered.isascii() and all(len(line) <= 88 for line in rendered.splitlines())

    pending = describe({"status": "incomplete", "verdict": {**source, "classification": "stable"}})
    assert "did not complete" in pending and "met both thresholds" not in pending
    wrapped = describe({"status": "complete", "verdict": {**source, "classification": "stable"}})
    assert expected[0][1] in wrapped
    verified = describe({"status": "verified"})
    assert "no pacing was measured" in verified and "Thresholds:" not in verified
    unknown = describe({"classification": r"C:\internal\path", "thresholds": {"min_fps": "57", "max_p95": True}})
    assert "does not contain enough valid data" in unknown
    assert "internal" not in unknown and "Thresholds:" not in unknown


if __name__ == "__main__":
    test_pace_summary()
