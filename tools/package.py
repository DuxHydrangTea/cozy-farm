#!/usr/bin/env python3
"""Create a staged Windows ZIP from an exact executable that passed the graphical QA."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import struct
import subprocess
import sys
import tempfile
import zipfile
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
STAMP = re.compile(r"\d{8}T\d{12}Z")
NAME = "cozy_farm.exe"
DOC_NAME = "README.md"
CORE_CASES = (
    "geometry-source", "build", "gameplay", "persistence", "save-backup-recovery",
    "save-export", "graphics-input", "validator-negatives",
    "farm-1280x720", "town-1280x720", "farm-night-1280x720", "panels-1280x720",
    "farm-1920x1080", "town-1920x1080", "farm-night-1920x1080", "stress-1920x1080", "panels-1920x1080",
    "farm-960x600", "town-960x600", "panels-960x600",
)


EXTENDED_CASES = (
    "demo-save-isolation", "simulation-soak", "panorama-1280x720", "weather-1280x720", "snow-1280x720",
    "night-panels-1280x720", "save-conflict",
    "panorama-1920x1080", "weather-1920x1080", "snow-1920x1080",
)


R4_CASES = ("save-migration-v1-v2", "rare-1280x720", "rare-1920x1080", "rare-bag-960x600")


R5_CASES = (
    "normal-main-exit", "normal-main-exit-protected", "stale-close-auto-copy",
    "stale-close-f6-copy", "daybook-1280x720", "daybook-960x600",
)


R6_CASES = ("unknown-cli", "virtual-controller", "f2-player-photo")


R7_CASES = ("bed-autosave", "dusk-replay", "dusk-review-1280x720", "dusk-review-960x600", "paced-1920x1080")


R8_CASES = ("pause-replay", "guarded-dusk-conflict", "pause-960x600", "paced-long-1920x1080")


R9_CASES = ("starter-walkthrough",)


class PackagingError(Exception):
    pass


def require(condition: bool, message: str) -> None:
    if not condition:
        raise PackagingError(message)


def sha256(value: bytes) -> str:
    return hashlib.sha256(value).hexdigest()


def check_windows_binary(value: bytes) -> None:
    require(len(value) > 64 and value.startswith(b"MZ"), "Expected a Windows PE executable")
    offset = struct.unpack_from("<I", value, 60)[0]
    require(64 <= offset <= len(value) - 6 and value[offset:offset+4] == b"PE\0\0",
            "Invalid executable or missing PE header")
    require(struct.unpack_from("<H", value, offset + 4)[0] == 0x8664,
            "Executable is not Windows x86-64")


def load_inputs(report_path: Path, require_extended: bool, require_r4: bool, require_r5: bool, require_r6: bool, require_r7: bool, require_r8: bool, require_r9: bool) -> tuple[dict, bytes, bytes, str]:
    report_path = report_path.resolve()
    results_dir = (ROOT / "qa-results").resolve()
    require(report_path.name == "report.json" and report_path.is_relative_to(results_dir),
            "Use a report.json under this project's qa-results directory")
    report = json.loads(report_path.read_text(encoding="utf-8"))
    stamp = report.get("timestamp_utc", "")
    require(bool(STAMP.fullmatch(stamp)) and report_path.parent.name == stamp,
            "QA report timestamp does not match its run directory")
    require(report.get("status") == "pass", "The selected QA report is not green")
    cases = report.get("cases", {})
    if require_extended or require_r4 or require_r5 or require_r6 or require_r7 or require_r8 or require_r9:
        require(report.get("extended") is True, "Run Python QA with --extended to stage this version")
    required = CORE_CASES + EXTENDED_CASES if require_extended or require_r4 or require_r5 or require_r6 or require_r7 or require_r8 or require_r9 else CORE_CASES
    if require_r4 or require_r5 or require_r6 or require_r7 or require_r8 or require_r9:
        require(report.get("round4") is True, "Run Python QA with --round4 to stage this version")
        required += R4_CASES
    if require_r5 or require_r6 or require_r7 or require_r8 or require_r9:
        require(report.get("round5") is True, "Run Python QA with --round5 to stage this version")
        required += R5_CASES
    if require_r6 or require_r7 or require_r8 or require_r9:
        require(report.get("round6") is True, "Run Python QA with --round6 to stage this version")
        required += R6_CASES
    if require_r7 or require_r8 or require_r9:
        require(report.get("round7") is True, "Run Python QA with --round7 to stage this version")
        required += R7_CASES
    if require_r8 or require_r9:
        require(report.get("round8") is True, "Run Python QA with --round8 to stage this version")
        required += R8_CASES
    if require_r9:
        require(report.get("round9") is True, "Run Python QA with --round9 to stage this version")
        required += R9_CASES
    failures = [name for name in required if cases.get(name, {}).get("status") != "pass"]
    require(not failures, "The selected run lacks passing full-matrix cases: " + ", ".join(failures))
    require(cases["build"].get("built_now") is True, "Package a binary built by this QA run, not an external --exe")
    binary_file = report_path.parent / NAME
    require(binary_file.resolve().parent == report_path.parent, "Rejecting executable outside its QA run directory")
    payload = binary_file.read_bytes()
    binary_hash = sha256(payload)
    require(binary_hash == cases["build"].get("executable_sha256"),
            "Executable bytes differ from the artifact recorded in the QA report")
    check_windows_binary(payload)
    captured_doc = report_path.parent / "tested-readme.md"
    exact_doc = report.get("readme_sha256")
    if exact_doc:
        document = captured_doc.read_bytes()
        require(sha256(document) == exact_doc, "The README snapshot differs from the QA report")
    else:
        # Older reports did not snapshot documentation. The project README is
        # still safe for staged packaging; the binary always uses the exact SHA.
        document = (ROOT / DOC_NAME).read_bytes()
    return report, payload, document, binary_hash


def clean_room_smoke(archive: Path, run: Path, executable_sha: str, readme_sha: str,
                     version: str) -> dict:
    """Run a Windows executable after extracting only the two verified ZIP members."""
    work = Path(tempfile.mkdtemp(prefix="clean-room-", dir=run))
    unpacked = work / "extracted"
    unpacked.mkdir()
    hashes = {NAME: executable_sha, DOC_NAME: readme_sha}
    with zipfile.ZipFile(archive, "r") as bundle:
        require(bundle.namelist() == [NAME, DOC_NAME], "Clean-room ZIP contains nonportable content")
        for name, expected in hashes.items():
            extracted = bundle.read(name)
            require(sha256(extracted) == expected, f"Clean-room ZIP SHA mismatch for {name}")
            (unpacked / name).write_bytes(extracted)
    env = dict(os.environ)
    system = Path(env.get("SYSTEMROOT") or env.get("SystemRoot") or "C:/Windows")
    # No project/toolchain directories in the child path, just the OS runtime.
    env["PATH"] = os.pathsep.join((str(system / "System32"), str(system)))
    argv = str(unpacked / NAME)
    output = {}
    for flag in ("--version", "--help", "--test"):
        log = work / (flag[2:] + ".log")
        try:
            child = subprocess.run(
                [argv, flag], cwd=unpacked, env=env, stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace",
                timeout=60, check=False,
                creationflags=subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0,
            )
        except subprocess.TimeoutExpired as exc:
            raise PackagingError(f"Clean-room {flag} timed out") from exc
        log.write_text(child.stdout, encoding="utf-8")
        require(child.returncode == 0 and "initializing raylib" not in child.stdout.lower(),
                f"Clean-room {flag} failed or initialized a graphical window (see {log.name})")
        output[flag] = child.stdout
    require(output["--version"].strip() == f"Cozy Hollow Farm {version}", f"Clean-room expected release version {version}")
    require("--demo" in output["--help"] and "F11" in output["--help"], "Clean-room help missing documented options")
    require(re.search(r"^QA_TEST_PASS\b", output["--test"], re.MULTILINE) is not None, "Clean-room game assertions did not pass")
    require({path.name for path in unpacked.iterdir()} == set(hashes),
            "Clean-room execution wrote a save, screenshot, or another unexpected game file")
    for name, expected in hashes.items():
        require(sha256((unpacked / name).read_bytes()) == expected, f"Clean-room execution modified {name}")
    detail = {"status": "pass", "version": version, "commands": ["--version", "--help", "--test"],
              "headless": True, "os_only_path": True, "extracted_files": [NAME, DOC_NAME],
              "extra_files_created": 0, "original_member_bytes_preserved": True,
              "gameplay_assertions": len(re.findall(r"^PASS\s+\S", output["--test"], re.MULTILINE)),
              "directory": work.relative_to(ROOT).as_posix()}
    (work / "report.json").write_text(json.dumps(detail, indent=2) + "\n", encoding="utf-8")
    print(f"CLEAN_ROOM_PASS {work.relative_to(ROOT)}")
    return detail


def package(report_path: Path, require_extended: bool, save_manifest: bool, require_r4: bool, require_r5: bool, require_r6: bool, require_r7: bool, require_r8: bool, require_r9: bool) -> tuple[Path, str, str]:
    report, executable, readme, binary_hash = load_inputs(report_path, require_extended, require_r4, require_r5, require_r6, require_r7, require_r8, require_r9)
    stamp = report["timestamp_utc"]
    dist = ROOT / "dist"
    dist.mkdir(exist_ok=True)
    require(dist.resolve().parent == ROOT, "Rejecting a distribution directory outside the project")
    target = dist / f"Cozy-Hollow-Farm-Windows-x64-staged-{stamp}.zip"
    manifest_file = target.with_suffix(".manifest.json")
    require(not target.exists(), "Stage already exists; use a fresh QA report instead of overwriting")
    if save_manifest:
        require(not manifest_file.exists(), "Stage manifest already exists; choose a fresh QA report")
    fd, name = tempfile.mkstemp(prefix=".cozy-stage-", suffix=".tmp", dir=dist)
    os.close(fd)
    pending = Path(name)
    smoke = None
    try:
        with zipfile.ZipFile(pending, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as bundle:
            bundle.writestr(NAME, executable)
            bundle.writestr(DOC_NAME, readme)
        with zipfile.ZipFile(pending, "r") as bundle:
            require(bundle.namelist() == [NAME, DOC_NAME] and bundle.testzip() is None,
                    "Portable ZIP has unexpected members or invalid data")
            require(sha256(bundle.read(NAME)) == binary_hash and bundle.read(DOC_NAME) == readme,
                    "Portable ZIP content differs from the verified inputs")
        if require_r8 or require_r9:
            version = "0.9.0" if require_r9 else "0.8.0"
            smoke = clean_room_smoke(pending, ROOT / "qa-results" / stamp, binary_hash, sha256(readme), version)
        # On Windows, rename publishes atomically and will not replace the destination.
        pending.rename(target)
    finally:
        pending.unlink(missing_ok=True)
    zip_hash = sha256(target.read_bytes())
    if save_manifest:
        cases = report["cases"]
        manifest = {
            "schema": 1,
            "status": "staged",
            "created_at_utc": datetime.now(timezone.utc).isoformat(timespec="seconds"),
            "qa_run": stamp,
            "qa_extended": bool(report.get("extended")),
            "qa_round4": bool(report.get("round4")),
            "qa_round5": bool(report.get("round5")),
            "qa_round6": bool(report.get("round6")),
            "qa_round7": bool(report.get("round7")),
            "qa_round8": bool(report.get("round8")),
            "qa_round9": bool(report.get("round9")),
            "clean_room_smoke": smoke,
            "qa_cases_passed": sum(case.get("status") == "pass" for case in cases.values()),
            "qa_passed_case_names": sorted(name for name, case in cases.items() if case.get("status") == "pass"),
            "qa_report": f"qa-results/{stamp}/report.json",
            "save_conflict_guard_verified": cases.get("save-conflict", {}).get("status") == "pass",
            "source_sha256": cases["geometry-source"].get("source_sha256"),
            "executable_sha256": binary_hash,
            "readme_sha256": sha256(readme),
            "zip_sha256": zip_hash,
            "zip_members": [NAME, DOC_NAME],
            "zip_crc_verified": True,
            "zip_members_match_sha_verified_inputs": True,
        }
        with manifest_file.open("x", encoding="utf-8") as out:
            out.write(json.dumps(manifest, indent=2) + "\n")
        print(f"MANIFEST {manifest_file.relative_to(ROOT)}")
    return target, binary_hash, zip_hash


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(errors="backslashreplace")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path, help="A full green qa-results/<run>/report.json")
    parser.add_argument("--require-extended", action="store_true",
                        help="Require demo, soak, save conflict, panorama, weather, and night UI to pass")
    parser.add_argument("--require-r4", action="store_true", help="Require V1 migration and rare crop/bag cases")
    parser.add_argument("--require-r5", action="store_true", help="Require real-MAIN exit and Daybook cases")
    parser.add_argument("--require-r6", action="store_true", help="Require virtual controller, F2 photo, and strict CLI")
    parser.add_argument("--require-r7", action="store_true", help="Require dusk, bed autosave, and paced 60 FPS cases")
    parser.add_argument("--require-r8", action="store_true", help="Require pause, long paced run, and clean-room ZIP smoke")
    parser.add_argument("--require-r9", action="store_true", help="Require starter route and clean-room version 0.9.0")
    parser.add_argument("--manifest", action="store_true",
                        help="Write a separate JSON checksum manifest, never included in the ZIP")
    args = parser.parse_args()
    try:
        archive, binary, zipped = package(args.report, args.require_extended, args.manifest, args.require_r4, args.require_r5, args.require_r6, args.require_r7, args.require_r8, args.require_r9)
    except (OSError, ValueError, KeyError, TypeError, PackagingError, zipfile.BadZipFile) as exc:
        print(f"FAIL package: {exc}", file=sys.stderr)
        return 1
    print(f"STAGED {archive.relative_to(ROOT)}")
    print(f"EXE_SHA256={binary}")
    print(f"ZIP_SHA256={zipped}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

