#!/usr/bin/env python3
"""Run a diagnostic A/B/A comparison of two existing Cozy Farm QA builds."""
from __future__ import annotations

import argparse
import json
import re
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

import qa
import qa_guard
from pace_provenance import BuildProof, load_build
from pace_sample import validate_sample
from pace_summary import describe
from pace_verdict import classify
from pace_visual import sample_image_evidence

WIDTH, HEIGHT = 1920, 1080
ALLOWED_ID = re.compile(r"[A-Za-z0-9][A-Za-z0-9_-]{0,63}\Z")


def diagnostic_root(root: Path, name: str) -> Path:
    if not ALLOWED_ID.fullmatch(name):
        raise ValueError("Result ID must be 1 to 64 safe ASCII characters")
    projects = (root / "qa-results").resolve()
    if projects.parent != root:
        raise ValueError("QA result directory must stay inside the project")
    output = (projects / "perf-controls" / name).resolve()
    if not output.is_relative_to(projects) or output == projects:
        raise ValueError("Diagnostic path escapes QA results")
    output.mkdir(parents=True, exist_ok=False)
    return output


def describe_build(root: Path, build: BuildProof) -> dict:
    return {"qa_report": build.report.relative_to(root).as_posix(),
            "executable_sha256": build.executable_sha256,
            "source_sha256": build.source_sha256, "original_qa_status": build.status}


def campaign(root: Path, a: BuildProof, b: BuildProof, args: argparse.Namespace) -> dict:
    if a.executable_sha256 == b.executable_sha256:
        raise ValueError("Use distinct reference and candidate binaries for an A/B/A diagnostic")
    scene = "paced-long" if args.long else "paced"
    frames = 600 if args.long else 240
    name = args.out_id or datetime.now(timezone.utc).strftime("paced-%Y%m%dT%H%M%S%fZ")
    flag = {"scene": scene, "width": WIDTH, "height": HEIGHT, "frames": frames,
            "cap_fps": 60, "fps_floor": qa.PACED_MIN_FPS, "p95_ceiling_ms": qa.PACED_MAX_P95_MS}
    state = {"status": "not_started", "type": "paired_diagnostic_not_release_gate",
             "fixture": flag, "control": describe_build(root, a), "candidate": describe_build(root, b),
             "samples": {}}
    # Existing overnight engine may already be measuring; don't add another waiting window
    # or allow this run to steal the slot between its headless and graphics phases.
    with qa_guard.lease(root, "driver"), qa_guard.lease(root, "engine"):
        folder = diagnostic_root(root, name)
        record = folder / "report.json"
        state["status"] = "running"
        qa_guard.atomic_json(record, state)
        try:
            for index, (label, build) in enumerate((("control_before", a), ("candidate", b), ("control_after", a))):
                if index and args.settle:
                    time.sleep(args.settle)
                work = folder / label
                work.mkdir()
                state["active_sample"] = label
                qa_guard.atomic_json(record, state)
                # Neither branch gets a weaker release threshold. Gather all metrics
                # first for diagnosis; applying the original floors occurs below.
                # Historical releases predate measured elapsed telemetry. Only
                # this explicitly non-release A/B/A diagnostic can classify it.
                raw = qa.visual_case(build.exe, work, scene, (WIDTH, HEIGHT), args.timeout,
                                     legacy_diagnostic=True)
                sample = validate_sample(raw, width=WIDTH, height=HEIGHT, frames=frames)
                allowed = {"runtime.log", sample["image"]}
                if {p.name for p in work.iterdir()} != allowed:
                    raise RuntimeError("Paced fixture wrote unexpected data")
                state["samples"][label] = sample
                qa_guard.atomic_json(record, state)
            before, target, after = [state["samples"][k] for k in ("control_before", "candidate", "control_after")]
            verdict = classify([before, after], target, min_fps=qa.PACED_MIN_FPS, max_p95=qa.PACED_MAX_P95_MS)
            state["image_evidence"] = sample_image_evidence([before, target, after])
            state["verdict"] = verdict
            state["interpretation"] = describe(verdict)
            state["status"] = "complete"
        except BaseException as exc:
            state["status"] = "incomplete"
            state["error"] = str(exc)
            raise
        finally:
            state.pop("active_sample", None)
            qa_guard.atomic_json(record, state)
    return {"report": record.relative_to(root).as_posix(),
            "status": state["status"], "verdict": state["verdict"], "summary": state["interpretation"]}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, required=True, help="Cozy Farm project root")
    parser.add_argument("--control-report", type=Path, required=True, help="Previously green QA report")
    parser.add_argument("--candidate-report", type=Path, required=True, help="Candidate with a verified build")
    parser.add_argument("--out-id", help="New diagnostic directory name under qa-results")
    parser.add_argument("--long", action="store_true", help="Use 600 rather than 240 measured frames")
    parser.add_argument("--settle", type=float, default=1.0, help="Seconds between probes, 0–10")
    parser.add_argument("--timeout", type=float, default=60.0, help="Per-probe timeout in seconds, 20–120")
    parser.add_argument("--verify-only", action="store_true", help="Verify artifact provenance without starting windows")
    parser.add_argument("--allow-graphics", action="store_true", help="Required to run the three native probes")
    args = parser.parse_args()
    if not (0 <= args.settle <= 10 and 20 <= args.timeout <= 120):
        parser.error("invalid settle or timeout limit")
    if args.verify_only == args.allow_graphics:
        parser.error("choose exactly one of --verify-only or --allow-graphics")
    root = args.root.resolve()
    try:
        control = load_build(root, args.control_report, must_pass=True)
        candidate = load_build(root, args.candidate_report, must_pass=False)
        if args.verify_only:
            output = {"status":"verified", "control":describe_build(root,control),
                      "candidate":describe_build(root,candidate)}
        else:
            output = campaign(root, control, candidate, args)
        print(json.dumps(output, ensure_ascii=True, sort_keys=True))
        return 0
    except qa_guard.Busy as exc:
        print(str(exc),file=sys.stderr)
        return qa_guard.BUSY_EXIT
    except Exception as exc:
        print(f"Paced diagnostic did not complete: {exc}",file=sys.stderr)
        return 1

if __name__=="__main__":
    raise SystemExit(main())
