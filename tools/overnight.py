#!/usr/bin/env python3
"""Headless-first, resumable overnight QA. Graphics require explicit opt-in."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
from datetime import datetime, timedelta, timezone
from pathlib import Path

sys.dont_write_bytecode = True
from qa_guard import (BUSY_EXIT, WORKER_CUTOFF_ENV, WORKER_CUTOFF_EXIT, Busy, ScopeError, atomic_json,
                      check_child_scope, lease, process_identity, still_running, tracked_child,
                      child_records, repository, utc_now)

from qa_json import load_json_object
from release_provenance import FROZEN_FIXTURES, source_allowed
from source_layout import read_odin_sources, read_regular_project_file

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "qa-results"
STAMP = re.compile(r"[0-9]{8}T[0-9]{12}Z")
IDENTIFIER = re.compile(r"[A-Za-z0-9][A-Za-z0-9_-]{0,59}")
MIN_SECONDS = {"headless": 60, "graphics": 240, "package": 35}
MAX_OBSERVE_SECONDS = {"headless": 900, "graphics": 2700, "package": 900}
DISPLAY_ERROR = re.compile(
    r"unable to (?:open|initialize).*display|cannot open display|no available video device|"
    r"wgl:.*(?:failed|unsupported)|glfw:.*(?:display|monitor|context).*failed|"
    r"failed to initialize GLFW|failed to initialize window|no desktop session",
    re.I,
)


class WorkflowError(RuntimeError):
    pass


def sha(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def stamp() -> str:
    return datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")


def must(test: bool, message: str) -> None:
    if not test:
        raise WorkflowError(message)


def load(path: Path) -> dict:
    try:
        return load_json_object(path)
    except ValueError as exc:
        raise WorkflowError(str(exc)) from exc


def confined(path: Path, root: Path) -> Path:
    root, path = root.resolve(), path.resolve()
    if not path.is_relative_to(root):
        raise ScopeError(f"Artifact escapes {root.name}: {path.name}")
    return path


def source_snapshot(root: Path) -> dict:
    source, odin_sha = read_odin_sources(root)
    tool_candidates = [p.relative_to(root).as_posix() for p in (root / "tools").glob("*.py")]
    tool_names = sorted(name for name in tool_candidates if source_allowed(name))
    fixture_names = sorted(name for name in FROZEN_FIXTURES if (root / name).exists())
    must(bool(tool_names), "Candidate must contain Odin source and QA tools")
    # The original group ordering and raw fixture bytes stay stable. Do not
    # recurse into a fixtures folder that might also contain unrelated data.
    readme = read_regular_project_file(root, "README.md")
    files = source + [("README.md", readme)] + [
        (name, read_regular_project_file(root, name)) for name in tool_names + fixture_names
    ]
    all_bytes = hashlib.sha256()
    for name, raw in files:
        all_bytes.update(name.encode("utf-8") + b"\0" + hashlib.sha256(raw).digest() + b"\0")
    return {"snapshot_sha256": all_bytes.hexdigest(), "odin_source_sha256": odin_sha,
            "candidate_file_count": len(files), "readme_sha256": sha(readme)}


def deadline_value(text: str | None) -> datetime | None:
    if not text:
        return None
    value = datetime.fromisoformat(text.replace("Z", "+00:00"))
    must(value.utcoffset() is not None, "Use a deadline with an explicit UTC offset, e.g. 2026-12-18T06:00:00+07:00")
    return value


def has_time(deadline: datetime | None, phase: str) -> bool:
    return deadline is None or (deadline - datetime.now(timezone.utc)).total_seconds() >= MIN_SECONDS[phase]


def scope_state(ident: str) -> Path:
    must(bool(IDENTIFIER.fullmatch(ident)), "Invalid checkpoint ID")
    return confined(OUT / "overnight" / ident / "checkpoint.json", ROOT)


def write_state(path: Path, state: dict, status: str | None = None, note: str | None = None) -> None:
    state["updated_at_utc"] = utc_now()
    if status is not None:
        state["status"] = status
    if note is not None:
        state["note"] = note
    atomic_json(path, state)


def file_ref(path: Path) -> str:
    return confined(path, ROOT).relative_to(ROOT).as_posix()


def report_for(run_id: str) -> Path:
    must(bool(STAMP.fullmatch(run_id)), "Invalid recorded QA run ID")
    return confined(OUT / run_id / "report.json", ROOT)


def validate_report(report_path: Path, state: dict, phase: str) -> dict:
    report = load(report_path)
    must(report.get("status") == "pass", "QA report is not green")
    must(report.get("timestamp_utc") == report_path.parent.name, "QA report run ID mismatch")
    must(report.get(f'round{state["profile"]}') is True, "QA report is missing the expected profile")
    must(report.get("graphics_requested") is (phase == "graphics"), "QA report mode did not match the phase")
    must(report.get("workflow_snapshot_sha256") == state["snapshot"]["snapshot_sha256"], "QA report snapshot SHA mismatch")
    must(report.get("readme_sha256") == state["snapshot"]["readme_sha256"], "QA README bytes changed")
    cases = report["cases"]
    build = cases["build"]
    must(build.get("built_now") is True, "Workflow can only use a fresh candidate binary")
    must(build.get("compiled_source_sha256") == state["snapshot"]["odin_source_sha256"], "QA compiled a different source snapshot")
    exe_name = "cozy_farm.exe" if os.name == "nt" else "cozy_farm"
    exe = confined(report_path.parent / exe_name, ROOT)
    must(sha(exe.read_bytes()) == build["executable_sha256"], "QA executable SHA differs from the report")
    if phase == "graphics":
        target = report.get("thresholds", {})
        must(target.get("average_fps_min") == 60 and target.get("frame_p95_ms_max") == 16.67,
             "Graphical report is missing the strict uncapped thresholds")
    checks = sum(v for c in cases.values() for key, v in c.items() if key.endswith("reported_passes") and type(v) is int)
    images = sum(len(c.get("images", {})) + bool(c.get("image")) for c in cases.values())
    return {"status": "pass", "run_id": report_path.parent.name, "report": file_ref(report_path),
            "report_sha256": sha(report_path.read_bytes()), "executable_sha256": build["executable_sha256"],
            "assertions": checks, "images": images, "elapsed_seconds": report.get("elapsed_seconds")}


def archive_for(run_id: str) -> Path:
    must(bool(STAMP.fullmatch(run_id)), "Invalid graphical run ID for packaging")
    return confined(ROOT / "dist" / f"Cozy-Hollow-Farm-Windows-x64-staged-{run_id}.zip", ROOT)


def validate_archive(state: dict, archive: Path) -> dict:
    graph = state["phases"]["graphics"]["result"]
    manifest_path = archive.with_suffix(".manifest.json")
    manifest = load(manifest_path)
    smoke = manifest.get("clean_room_smoke") or {}
    must(manifest.get("qa_run") == graph["run_id"] and manifest.get("qa_report_sha256") == graph["report_sha256"],
         "Archive manifest references a different graphical report")
    must(manifest.get("workflow_snapshot_sha256") == state["snapshot"]["snapshot_sha256"], "Archive snapshot SHA mismatch")
    must(manifest.get("source_sha256") == state["snapshot"]["odin_source_sha256"], "Archive source SHA mismatch")
    must(manifest.get("readme_sha256") == state["snapshot"]["readme_sha256"], "Archive README SHA mismatch")
    must(manifest.get("executable_sha256") == graph["executable_sha256"], "Archive executable SHA mismatch")
    must(manifest.get("release_version") == state["version"] and smoke.get("version") == state["version"] and smoke.get("status") == "pass",
         "Expected clean-room validation for the candidate version")
    must(manifest.get("zip_members") == ["cozy_farm.exe", "README.md"] and manifest.get("zip_crc_verified") is True,
         "Archive manifest does not attest its two-file CRC")
    digest = sha(archive.read_bytes())
    must(digest == manifest.get("zip_sha256"), "Archive SHA differs from the manifest")
    return {"status": "pass", "archive": file_ref(archive), "manifest": file_ref(manifest_path),
            "archive_sha256": digest, "version": state["version"], "clean_room_pass": True}


def read_log_tail(path: Path, limit: int = 5 * 1024) -> str:
    """Read and decode only the end of a log, tolerating split UTF-8 and CRLF."""
    with path.open("rb") as handle:
        size = handle.seek(0, os.SEEK_END)
        start = max(0, size - limit)
        handle.seek(start)
        tail = handle.read(limit)
    if start:
        # Do not turn the middle of the first multibyte character into an artifact.
        while tail and tail[0] & 0xC0 == 0x80:
            tail = tail[1:]
    return tail.decode("utf-8", errors="replace").replace("\r\n", "\n")


def failure_log_paths(base: Path, name: str, detail: dict) -> list[Path]:
    supplied = detail.get("logs")
    guesses = list(supplied[:12]) if isinstance(supplied, list) else []
    subdir = detail.get("directory", ".")
    if isinstance(subdir, str):
        guesses.append(str(Path(subdir) / "runtime.log"))
    if name == "build":
        guesses.append("build.log")
        guesses.append("compiler.log")
    paths = []
    for item in guesses:
        if not isinstance(item, str) or not item or Path(item).is_absolute():
            continue
        try:
            path = confined(base / item, base)
            if path.suffix.lower() == ".log" and path.is_file() and path not in paths:
                paths.append(path)
        except (OSError, ValueError, RuntimeError):
            # Corrupt evidence must not distract from the original QA failure.
            continue
    return paths


def diagnose_report(report_path: Path, phase: str) -> tuple[str, list[dict]]:
    if not report_path.exists():
        return "failed", [{"case": "runner", "error": "No complete report was written"}]
    report = load(report_path)
    failures, display_failures = [], 0
    for name, detail in report.get("cases", {}).items():
        if detail.get("status") != "fail":
            continue
        messages = detail.get("error", "")
        logs = failure_log_paths(report_path.parent, name, detail)
        windows = []
        for log in logs:
            try:
                windows.append(read_log_tail(log))
            except OSError:
                continue
        unavailable = bool(DISPLAY_ERROR.search(str(messages) + "\n" + "\n".join(windows)))
        display_failures += unavailable
        refs = [file_ref(log) for log in logs]
        failures.append({"case": name, "error": messages, "log": refs[0] if refs else None, "logs": refs,
                         "diagnosis": "display unavailable" if unavailable else "test failed"})
    if not failures:
        failures.append({"case": "runner", "error": "Reported failure without case details"})
    return ("blocked" if phase == "graphics" and display_failures == len(failures) else "failed"), failures


def worker_cutoff(state: dict, phase_name: str, now: datetime) -> datetime:
    maximum = now + timedelta(seconds=MAX_OBSERVE_SECONDS[phase_name])
    requested = deadline_value(state.get("deadline"))
    return min(maximum, requested) if requested else maximum


def wait_owned_worker(child: subprocess.Popen, seconds: float) -> int | None:
    """Wait only for the owned worker. Do not signal or wait for its descendants."""
    try:
        return child.wait(timeout=max(0, seconds))
    except subprocess.TimeoutExpired:
        return None


def recorded_worker_active(attempt: dict) -> bool:
    record = attempt.get("worker")
    if record is None:
        return False
    must(isinstance(record, dict), "Invalid recorded worker identity")
    rows = child_records(record)
    must(len(rows) == 1, "Checkpoint must identify exactly one worker")
    return still_running(rows[0])


def invoke(tool: str, args: list[str], log: Path, state: dict, path: Path,
           attempt: dict, phase_name: str) -> int | None:
    environment = dict(os.environ)
    environment["COZY_QA_SNAPSHOT_SHA256"] = state["snapshot"]["snapshot_sha256"]
    cutoff = worker_cutoff(state, phase_name, datetime.now(timezone.utc))
    environment[WORKER_CUTOFF_ENV] = str(cutoff.timestamp())
    with log.open("x", encoding="utf-8", newline="\n") as handle:
        child = subprocess.Popen([sys.executable, "-B", str(ROOT / "tools" / tool), *args],
                                 cwd=ROOT, env=environment, stdout=handle, stderr=subprocess.STDOUT)
        _, creation = process_identity(child.pid)
        attempt["worker"] = {"pid": child.pid, "creation": creation}
        attempt["worker_cutoff_utc"] = cutoff.isoformat()
        write_state(path, state)
        # Deliberately not a Popen context manager: __exit__ would wait again.
        return wait_owned_worker(child, (cutoff - datetime.now(timezone.utc)).total_seconds())


def engine_idle() -> None:
    # A previous driver may have been interrupted while its child still owns the engine.
    with lease(ROOT, "engine"):
        pass


def finish_phase(phase: dict, attempt: dict, result: dict) -> None:
    attempt.update(status="pass", finished_at_utc=utc_now())
    phase.update(status="pass", result=result)


def require_same_snapshot(state: dict) -> None:
    must(source_snapshot(ROOT) == state["snapshot"], "Candidate bytes changed; start a new checkpoint, do not reuse passes")


COMPILER_RETRY_REASON = "Windows compiler access violation with no compiler diagnostic"
COMPILER_CRASH_MESSAGES = ("Process exit code 3221225477, expected 0 (see build.log)",
                           "Process exit code -1073741819, expected 0 (see build.log)")


def silent_windows_optimizer_crash(artifact: Path, diagnostics: list[dict], platform_name: str) -> bool:
    if platform_name != "win32" or len(diagnostics) != 1:
        return False
    issue = diagnostics[0]
    if issue.get("case") != "build" or issue.get("error") not in COMPILER_CRASH_MESSAGES:
        return False
    raw_log = artifact.parent / "build.log"
    return raw_log.is_file() and not raw_log.read_bytes()


def phase_run(path: Path, state: dict, phase_name: str, args) -> bool:
    require_same_snapshot(state)
    phase = state["phases"].setdefault(phase_name, {"status": "pending", "attempts": []})
    is_package = phase_name == "package"
    if phase["status"] == "pass":
        prior = phase["result"]
        fresh = (validate_archive(state, confined(ROOT / prior["archive"], ROOT)) if is_package else
                 validate_report(confined(ROOT / prior["report"], ROOT), state, phase_name))
        must(fresh == prior, f"{phase_name} evidence changed on disk")
        return True
    previous = phase["attempts"][-1] if phase["attempts"] else None
    if previous and previous.get("status") == "running":
        if recorded_worker_active(previous):
            write_state(path, state, "worker_pending",
                        f"{phase_name} worker is still owned by its engine; no second worker started")
            return False
        expected = archive_for(previous["run_id"]) if is_package else report_for(previous["run_id"])
        if expected.exists():
            if is_package and not expected.with_suffix(".manifest.json").exists():
                phase["status"] = "blocked"
                write_state(path, state, "blocked", "Package exists without manifest after interruption; preserve it and inspect before retrying")
                return False
            try:
                result = validate_archive(state, expected) if is_package else validate_report(expected, state, phase_name)
            except (OSError, ValueError, KeyError, WorkflowError):
                if is_package:
                    raise
                status, failures = diagnose_report(expected, phase_name)
                previous.update(status=status, diagnostics=failures, finished_at_utc=utc_now())
                phase["status"] = status
            else:
                finish_phase(phase, previous, result)
                write_state(path, state, f"{phase_name}_passed", "Recovered completed worker result")
                return True
        else:
            engine_idle()  # Refuses to proceed if the earlier worker is still active.
            previous.update(status="interrupted", finished_at_utc=utc_now(),
                            diagnostics=[{"case": "runner", "error": "Worker finished without an atomic report"}])
            phase["status"] = "interrupted"
    automatic_retry = (len(phase["attempts"]) == 1 and previous is not None and
                       previous.get("retry_scheduled") == COMPILER_RETRY_REASON)
    if phase["status"] == "failed" and not (args.retry_failed or automatic_retry):
        write_state(path, state, "failed", f"{phase_name} previously failed; inspect logs or explicitly use --retry-failed")
        return False
    if not has_time(deadline_value(state.get("deadline")), phase_name):
        phase["status"] = "deferred"
        write_state(path, state, "deadline_deferred", f"Not starting {phase_name}; insufficient time before cutoff")
        return False

    engine_idle()
    run_id = state["phases"]["graphics"]["result"]["run_id"] if is_package else stamp()
    attempt_stamp = stamp()
    logfile = path.parent / f"{phase_name}-{attempt_stamp}.log"
    expected = archive_for(run_id) if is_package else report_for(run_id)
    attempt = {"status": "running", "run_id": run_id, "started_at_utc": utc_now(),
               "log": file_ref(logfile), "artifact": file_ref(expected)}
    if automatic_retry:
        attempt["retry_reason"] = COMPILER_RETRY_REASON
    phase["attempts"].append(attempt)
    phase["status"] = "running"
    write_state(path, state, f"{phase_name}_running", "Input snapshot frozen for phase")
    if is_package:
        tool, command = "package.py", [file_ref(report_for(run_id)), f"--require-r{state['profile']}", "--manifest"]
    else:
        tool = "qa.py"
        command = [f"--round{state['profile']}", "--run-id", run_id, "--timeout", f"{args.timeout:g}"]
        if phase_name == "headless":
            command.append("--skip-visual")
        else:
            command.extend(("--min-fps", "60", "--max-p95-ms", "16.67"))
    print(f"RUN {phase_name} {attempt['artifact']}", flush=True)
    code = invoke(tool, command, logfile, state, path, attempt, phase_name)
    if code is None:
        # The already-launched native case may finish under its own deadline.
        # Keep the worker identity and original evidence; resume reads it later.
        write_state(path, state, "worker_pending", f"{phase_name} cutoff reached; worker was not terminated")
        return False
    if code == WORKER_CUTOFF_EXIT:
        attempt.update(status="deferred", exit_code=code, finished_at_utc=utc_now())
        phase["status"] = "deferred"
        write_state(path, state, "deadline_deferred", f"{phase_name} stopped safely before the next child")
        return False
    attempt["exit_code"] = code
    require_same_snapshot(state)
    if code == 0:
        result = validate_archive(state, expected) if is_package else validate_report(expected, state, phase_name)
        finish_phase(phase, attempt, result)
        write_state(path, state, f"{phase_name}_passed", "Phase verified")
        print(f"PASS {phase_name} {attempt['artifact']}", flush=True)
        return True
    if code == BUSY_EXIT:
        status, diagnostics = "blocked", [{"case": "coordination", "error": "Another QA engine holds the shared lease"}]
    elif is_package:
        status, diagnostics = "failed", [{"case": "package", "error": "Staging or clean-room smoke failed", "log": file_ref(logfile)}]
    else:
        status, diagnostics = diagnose_report(expected, phase_name)
    attempt.update(status=status, diagnostics=diagnostics, finished_at_utc=utc_now())
    phase["status"] = status
    if not is_package and len(phase["attempts"]) == 1 and silent_windows_optimizer_crash(expected, diagnostics, sys.platform):
        attempt["retry_scheduled"] = COMPILER_RETRY_REASON
        write_state(path, state, "compiler_retry_pending", "One same-source optimizer retry; first report and log retained")
        print(f"RETRY {phase_name}: {COMPILER_RETRY_REASON}; original {attempt['artifact']} preserved", flush=True)
        return phase_run(path, state, phase_name, args)
    write_state(path, state, status, f"{phase_name} did not pass; report/log retained")
    return False


def self_test() -> int:
    OUT.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="overnight-self-", dir=OUT) as tmp:
        work = Path(tmp)
        lock_folder = work / "leases"
        probe = """
import sys
from pathlib import Path
sys.path.insert(0, sys.argv[1])
from qa_guard import Busy, lease
try:
    with lease(Path(sys.argv[2]), 'engine', test_directory=Path(sys.argv[3])):
        pass
except Busy:
    raise SystemExit(75)
"""
        with lease(ROOT, "engine", test_directory=lock_folder):
            other = subprocess.run([sys.executable, "-B", "-c", probe, str(ROOT / "tools"),
                                    str(ROOT), str(lock_folder)], cwd=work, check=False)
            must(other.returncode == BUSY_EXIT, "Second actual process did not respect repository lease")
        with lease(ROOT, "engine", test_directory=lock_folder):
            pass  # Dead/finished owners do not leave a permanent lock.
        live, created = process_identity(os.getpid())
        must(live is True, "Could not verify the active QA PID")
        atomic_json(lock_folder / "active-child.json", {"pid": os.getpid(), "creation": created, "label": "self-test"})
        try:
            with lease(ROOT, "engine", test_directory=lock_folder):
                raise WorkflowError("An active process was not protected")
        except Busy:
            pass
        (lock_folder / "active-child.json").unlink()
        check_child_scope(ROOT, ["test.exe"], work)
        with lease(ROOT, "engine", test_directory=lock_folder):
            sleeper = [sys.executable, "-c", "import time;time.sleep(2)"]
            with tracked_child(sleeper, cwd=work) as first:
                with tracked_child(sleeper, cwd=work) as second:
                    evidence = load(lock_folder / "active-child.json")
                    must({c["pid"] for c in child_records(evidence)} == {first.pid, second.pid},
                         "QA must track both live siblings without overwriting holder evidence")
                evidence = load(lock_folder / "active-child.json")
                must([c["pid"] for c in child_records(evidence)] == [first.pid],
                     "Exiting contender dropped other active holder evidence")
            must(not (lock_folder / "active-child.json").exists(), "Completed siblings left stale active evidence")
        try:
            check_child_scope(ROOT, ["test.exe"], ROOT)
        except ScopeError:
            pass
        else:
            raise WorkflowError("Root working directory would allow a game process")
        check = work / "checkpoint.json"
        atomic_json(check, {"status": "blocked", "number": 42})
        must(load(check) == {"status": "blocked", "number": 42}, "Atomic checkpoint round-trip failed")
        must(source_snapshot(ROOT) == source_snapshot(ROOT), "Candidate SHA is not stable")
        build_log = work / "build.log"
        build_log.write_bytes(b"")
        art = work / "report.json"
        fixture = [{"case": "build", "error": COMPILER_CRASH_MESSAGES[0]}]
        must(silent_windows_optimizer_crash(art, fixture, "win32"), "Silent Windows compiler crash is not retryable")
        must(not silent_windows_optimizer_crash(art, fixture + [{"case": "gameplay"}], "win32"),
             "Ordinary assertion failure is incorrectly retryable")
        build_log.write_bytes(b"actual compiler diagnostic")
        must(not silent_windows_optimizer_crash(art, fixture, "win32"), "Diagnostic compiler failure is incorrectly retryable")
    print("PASS overnight self-test (multi-process lock, orphan refusal, CWD scope, atomic checkpoint, stable digest, compiler retry discrimination)")
    return 0


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(errors="backslashreplace")
    parser = argparse.ArgumentParser(description=__doc__)
    selection = parser.add_mutually_exclusive_group()
    selection.add_argument("--checkpoint", help="Create a new named checkpoint")
    selection.add_argument("--resume", help="Resume a named checkpoint after verifying all prior evidence")
    selection.add_argument("--status", help="Read an existing checkpoint without running anything")
    parser.add_argument("--profile", type=int, default=50, help="QA round number on new checkpoints")
    parser.add_argument("--version", help="Exact candidate version for clean-room gate; defaults to 0.<profile>.0")
    parser.add_argument("--allow-graphics", action="store_true", help="Opt in to native game windows only after coordination")
    parser.add_argument("--package", action="store_true", help="Stage ZIP only after verified graphical QA")
    parser.add_argument("--retry-failed", action="store_true", help="Explicitly retry a prior failing phase with identical inputs")
    parser.add_argument("--deadline", help="Latest time window as ISO-8601 with explicit offset")
    parser.add_argument("--timeout", type=float, default=45, help="Per-process QA timeout; each phase also has a bounded observation deadline")
    parser.add_argument("--self-test", action="store_true", help="Test checkpoints and mutex only; no game launched")
    args = parser.parse_args()
    must(0 < args.timeout < float("inf"), "Timeout must be finite and positive")
    if args.self_test:
        return self_test()
    if args.status:
        print(json.dumps(load(scope_state(args.status)), indent=2))
        return 0
    id_value = args.resume or args.checkpoint or f"night-{stamp()}"
    path = scope_state(id_value)
    with lease(ROOT, "driver"):
        if args.resume:
            state = load(path)
            must(state.get("schema") == 1 and state.get("id") == id_value and state.get("candidate") == ROOT.name,
                 "Checkpoint belongs to a different candidate or schema")
            require_same_snapshot(state)
            if args.version:
                must(args.version == state["version"], "Checkpoint expects a different version")
        else:
            must(10 <= args.profile <= 99, "Invalid nightly QA profile")
            version = args.version or f"0.{args.profile}.0"
            must(bool(re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+(?:-[A-Za-z0-9.-]+)?", version)), "Invalid exact version")
            path.parent.mkdir(parents=True)
            state = {"schema": 1, "id": id_value, "candidate": ROOT.name, "created_at_utc": utc_now(),
                     "profile": args.profile, "version": version, "snapshot": source_snapshot(ROOT), "phases": {}}
        if args.deadline is not None:
            deadline_value(args.deadline)
            state["deadline"] = args.deadline
        write_state(path, state)
        try:
            if not phase_run(path, state, "headless", args):
                return 1 if state["status"] == "failed" else BUSY_EXIT
            if not args.allow_graphics and state["phases"].get("graphics", {}).get("status") != "pass":
                write_state(path, state, "headless_pass_graphics_deferred",
                            "Headless evidence only. Resume with --allow-graphics when desktop activity is coordinated.")
                print(f"DEFERRED graphics {file_ref(path)}", flush=True)
                return 0
            if not phase_run(path, state, "graphics", args):
                return 1 if state["status"] == "failed" else BUSY_EXIT
            if not args.package:
                write_state(path, state, "graphics_pass_package_deferred", "Graphical checks verified; package not requested")
                return 0
            if not phase_run(path, state, "package", args):
                return 1 if state["status"] == "failed" else BUSY_EXIT
            write_state(path, state, "verified_candidate_staged", "Candidate only; no promotion or delivery")
            print(f"STAGED {state['phases']['package']['result']['archive']}", flush=True)
            return 0
        except Busy as exc:
            write_state(path, state, "blocked", str(exc))
            print(f"QA_BUSY: {exc}", file=sys.stderr, flush=True)
            return BUSY_EXIT
        except KeyboardInterrupt:
            write_state(path, state, "interrupted", "Driver interrupted; do not assume the worker stopped")
            return 130
        except (OSError, ValueError, KeyError, WorkflowError) as exc:
            write_state(path, state, "failed", str(exc))
            raise


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Busy as exc:
        print(f"QA_BUSY: {exc}", file=sys.stderr, flush=True)
        raise SystemExit(BUSY_EXIT)
    except (OSError, ValueError, KeyError, TypeError, WorkflowError) as exc:
        print(f"FAIL overnight: {exc}", file=sys.stderr, flush=True)
        raise SystemExit(1)

