"""Verify provenance of an existing Cozy Hollow Farm QA build without running it."""
from __future__ import annotations

from dataclasses import dataclass
import hashlib
import json
import math
from pathlib import Path
import re
import stat
from typing import Any


_REPORT_NAME = "report.json"
_EXECUTABLE_NAMES = ("cozy_farm.exe", "cozy_farm")
_REPORT_LIMIT = 2 * 1024 * 1024
_EXECUTABLE_LIMIT = 128 * 1024 * 1024
_SHA256 = re.compile(r"[A-Fa-f0-9]{64}")
_PACED_CASE = "paced-long-1920x1080"
_BASELINE_MIN_FPS = 57.0
_BASELINE_MAX_P95_MS = 24.0


class BuildProofError(ValueError):
    """Missing, invalid, or ineligible QA evidence."""


@dataclass(frozen=True)
class BuildProof:
    report: Path
    exe: Path
    executable_sha256: str
    source_sha256: str
    status: str


def _object(value: Any, label: str) -> dict[str, Any]:
    if not isinstance(value, dict):
        raise BuildProofError(f"{label} must be a JSON object")
    return value


def _unique_pairs(pairs: list[tuple[str, Any]]) -> dict[str, Any]:
    result: dict[str, Any] = {}
    for key, value in pairs:
        if key in result:
            raise BuildProofError("QA report has a duplicate JSON key")
        result[key] = value
    return result


def _reject_constant(_literal: str) -> None:
    raise BuildProofError("QA report has a non-finite JSON number")


def _sha(value: Any, label: str) -> str:
    if not isinstance(value, str) or _SHA256.fullmatch(value) is None:
        raise BuildProofError(f"{label} must be exactly 64 hexadecimal characters")
    return value.lower()


def _is_under(path: Path, directory: Path) -> bool:
    return path != directory and directory in path.parents


def _resolve(path: Path, label: str) -> Path:
    try:
        return path.resolve(strict=True)
    except (OSError, RuntimeError, ValueError) as exc:
        raise BuildProofError(f"{label} cannot be resolved: {exc}") from exc


def _regular_file(path: Path, max_size: int, label: str) -> None:
    try:
        info = path.stat()
    except OSError as exc:
        raise BuildProofError(f"{label} cannot be inspected: {exc}") from exc
    if not stat.S_ISREG(info.st_mode) or not 0 < info.st_size <= max_size:
        raise BuildProofError(f"{label} is not a bounded regular file")


def _read_report(path: Path) -> dict[str, Any]:
    _regular_file(path, _REPORT_LIMIT, "QA report")
    try:
        with path.open("rb") as handle:
            data = handle.read(_REPORT_LIMIT + 1)
        if len(data) > _REPORT_LIMIT:
            raise BuildProofError("QA report exceeded its size limit")
        document = json.loads(
            data.decode("utf-8"), object_pairs_hook=_unique_pairs,
            parse_constant=_reject_constant,
        )
    except (OSError, UnicodeError, json.JSONDecodeError, RecursionError) as exc:
        raise BuildProofError(f"QA report cannot be read as UTF-8 JSON: {exc}") from exc
    return _object(document, "QA report")


def _executable(report: Path) -> Path:
    # Never take an executable path from JSON. A completed QA run emits one
    # canonical binary next to its report; allow either platform's basename.
    present: list[Path] = []
    for name in _EXECUTABLE_NAMES:
        sibling = report.parent / name
        try:
            sibling.lstat()
        except FileNotFoundError:
            continue
        except OSError as exc:
            raise BuildProofError(f"QA executable cannot be inspected: {exc}") from exc
        present.append(sibling)
    if len(present) != 1:
        raise BuildProofError("QA run needs exactly one canonical sibling executable")
    exe = _resolve(present[0], "QA executable")
    if exe.parent != report.parent or exe.name != present[0].name:
        raise BuildProofError("QA executable may not redirect to a different file")
    return exe


def _file_sha256(path: Path) -> str:
    _regular_file(path, _EXECUTABLE_LIMIT, "QA executable")
    digest = hashlib.sha256()
    total = 0
    try:
        with path.open("rb") as handle:
            for block in iter(lambda: handle.read(1024 * 1024), b""):
                total += len(block)
                if total > _EXECUTABLE_LIMIT:
                    raise BuildProofError("QA executable exceeded its size limit")
                digest.update(block)
    except OSError as exc:
        raise BuildProofError(f"QA executable cannot be hashed: {exc}") from exc
    if not total:
        raise BuildProofError("QA executable is empty")
    return digest.hexdigest()


def _numeric(value: Any) -> bool:
    return type(value) in (int, float) and 0 < value < 1_000_000 and math.isfinite(value)


def _require_baseline(cases: dict[str, Any]) -> None:
    paced = _object(cases.get(_PACED_CASE), f"baseline {_PACED_CASE}")
    if (
        paced.get("status") != "pass"
        or paced.get("benchmark_mode") != "paced"
        or paced.get("paced_target_fps") != 60
        or paced.get("paced_measured_frames") != 600
    ):
        raise BuildProofError("baseline lacks a passing 600-frame, 60 FPS paced run")
    fps = paced.get("fps_reported")
    p95 = paced.get("frame_p95_ms")
    if not (
        _numeric(fps) and fps >= _BASELINE_MIN_FPS
        and _numeric(p95) and p95 <= _BASELINE_MAX_P95_MS
    ):
        raise BuildProofError("baseline telemetry does not meet the paced FPS and p95 gates")


def load_build(root: Path, report: Path, *, must_pass: bool) -> BuildProof:
    """Validate a finalized QA build. Relative report paths are project-root relative.

    The known-green baseline needs the full passing report and strong paced
    evidence. A candidate may have failed QA if its build itself is proven;
    its original pass/fail status is preserved, not reclassified by this tool.
    Paths and digests are checked now, not authenticated after verification:
    callers should not treat mutable local artifacts as a signed attestation.
    """
    root_path = _resolve(Path(root), "project root")
    evidence = _resolve(root_path / "qa-results", "project qa-results directory")
    if not evidence.is_dir() or not _is_under(evidence, root_path):
        raise BuildProofError("qa-results must resolve to a directory inside the project")
    supplied = Path(report)
    if supplied.name != _REPORT_NAME:
        raise BuildProofError("QA report must be named report.json")
    canonical = _resolve(supplied if supplied.is_absolute() else root_path / supplied, "QA report")
    if canonical.name != _REPORT_NAME or not _is_under(canonical, evidence):
        raise BuildProofError("QA report must resolve inside the project's qa-results directory")

    document = _read_report(canonical)
    status = document.get("status")
    if status not in ("pass", "fail"):
        raise BuildProofError("QA report is incomplete or has an invalid final status")
    if must_pass and status != "pass":
        raise BuildProofError("baseline QA report is not passing")
    cases = _object(document.get("cases"), "QA cases")
    build = _object(cases.get("build"), "QA build case")
    if build.get("status") != "pass" or build.get("built_now") is not True:
        raise BuildProofError("QA report does not attest a fresh passing build")
    executable_digest = _sha(build.get("executable_sha256"), "build executable SHA-256")
    source_digest = _sha(build.get("compiled_source_sha256"), "compiled source SHA-256")
    if "geometry-source" in cases:
        geometry = _object(cases["geometry-source"], "QA geometry-source case")
        if (
            geometry.get("status") != "pass"
            or _sha(geometry.get("source_sha256"), "audited source SHA-256") != source_digest
        ):
            raise BuildProofError("audited source does not match the compiled source")
    if must_pass:
        _require_baseline(cases)

    exe = _executable(canonical)
    if _file_sha256(exe) != executable_digest:
        raise BuildProofError("actual QA executable does not match the report SHA-256")
    return BuildProof(canonical, exe, executable_digest, source_digest, status)
