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

sys.dont_write_bytecode = True
from qa_guard import LogBudgetExceeded, ScopeError, guarded, qa_results_directory, run_tracked
from qa_json import load_json_bound, load_json_object, read_json_bytes
from release_provenance import SHA256, ProvenanceError, require_expected_candidate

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


R10_CASES = ("overnight-panels-replay", "overnight-panels-1280x720",
             "overnight-panels-960x600", "lighting-1280x720")


R11_CASES = ("explicit-settings-json", "comfort-replay", "comfort-panels-1280x720",
             "comfort-panels-960x600", "high-contrast-1280x720", "high-contrast-1920x1080")


R12_CASES = ("save-migration-v1-v3", "save-migration-v2-v3", "artisan-readonly-replay",
             "artisan-panels-1280x720", "artisan-panels-960x600")


R13_CASES = ("custom-hotbar-replay", "hotbar-panel-1280x720", "hotbar-panel-960x600")


R14_CASES = ("invalid-profile-cli", "profile-path-validation", "named-profile-isolation",
             "profile-panels-1280x720", "profile-panels-960x600")


R15_CASES = ("vietnamese-guide-replay", "vietnamese-guide-panels-1280x720",
             "vietnamese-guide-panels-960x600")


R16_CASES = ("photo-storage", "photo-studio-replay", "photo-studio-preview-1280x720",
             "photo-studio-preview-960x600")


R17_CASES = ("festival-schedule", "festival-ui-replay", "festival-scenes-1280x720",
             "festival-scenes-960x600")


R18_CASES = ("save-migration-v1-v4", "save-migration-v2-v4", "save-migration-v3-v4",
             "courier-order-replay", "courier-order-panels-1280x720", "courier-order-panels-960x600")


R19_CASES = ("walking-route-replay", "walking-route-scenes-1280x720", "walking-route-scenes-960x600")


R20_CASES = ("farm-chest-replay", "farm-chest-scenes-1280x720", "farm-chest-scenes-960x600")


R21_CASES = ("focus-assist-replay", "focus-assist-scenes-1280x720", "focus-assist-scenes-960x600")


R22_CASES = ("scenery-view-parity-1280x720", "scenery-view-parity-960x600")


R23_CASES = ("animal-care-replay", "animal-care-panels-1280x720", "animal-care-panels-960x600")


R24_CASES = ("locale-settings-json", "localized-ui-replay", "localized-ui-panels-1280x720",
             "localized-ui-panels-960x600")


R25_CASES = ("practice-safety", "practice-reject-profile", "practice-native-replay",
             "practice-scenes-1280x720", "practice-scenes-960x600")


R26_CASES = ("controls-reference-replay", "controls-reference-panels-1280x720",
             "controls-reference-panels-960x600")


R27_CASES = ("windows-write-lease",)


R28_CASES = ("cross-system-replay-matrix",)


R29_CASES = ("window-pause-rules", "window-pause-scenes-1280x720", "window-pause-scenes-960x600")


R30_CASES = ("focus-precision-replay", "focus-precision-scenes-1280x720", "focus-precision-scenes-960x600")


R31_CASES = ("controller-chord-matrix",)


R32_CASES = ("profile-catalog-names", "profile-picker-cli-conflicts", "profile-picker-native",
             "profile-picker-scenes-1280x720", "profile-picker-scenes-960x600")


R33_CASES = ("save-review-projection", "save-review-native", "save-review-panels-1280x720",
             "save-review-panels-960x600")


R34_CASES = ("pace-diagnostic-headless",)


R35_CASES = ("frame-pacer-headless", "paced-1920x1080", "paced-long-1920x1080")


R36_CASES = ("git-release-pure-headless",)


R37_CASES = ("quick-guide-utf8", "guide-shortcuts-native")


R38_CASES = ("mouse-click-matrix",)


R39_CASES = ("market-outlook-native", "market-outlook-panels-1280x720", "market-outlook-panels-960x600")


R40_CASES = ("secondary-vietnamese-headless", "secondary-vietnamese-panels-1280x720", "secondary-vietnamese-panels-960x600")


R41_CASES = ("idle-pacer-headless",)


R42_CASES = ("start-vietnamese-headless", "start-vietnamese-panels-1280x720", "start-vietnamese-panels-960x600")


R43_CASES = ("panel-pins-headless", "panel-pins-native", "panel-pins-panels-1280x720", "panel-pins-panels-960x600")


R44_CASES = ("chest-review-headless", "chest-review-native", "chest-review-panels-1280x720", "chest-review-panels-960x600")


R45_CASES = ("studio-weather-headless", "studio-weather-native", "studio-weather-panels-1280x720", "studio-weather-panels-960x600")


R46_CASES = ("bag-search-headless", "bag-search-native", "bag-search-panels-1280x720", "bag-search-panels-960x600")


R47_CASES = ("vi-guide-large-headless", "vi-guide-large-native", "vi-guide-large-panels-1280x720", "vi-guide-large-panels-960x600")


R48_CASES = ("journal-summary-headless", "journal-summary-native", "journal-summary-panels-1280x720", "journal-summary-panels-960x600")


R49_CASES = ("read-dismiss-headless", "read-dismiss-native", "read-dismiss-panels-1280x720", "read-dismiss-panels-960x600")


R50_CASES = ("render-frame-parity-headless", "render-frame-parity-1280x720", "render-frame-parity-960x600")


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


def validate_large_guide_evidence(report: dict, run: Path) -> None:
    """Re-verify the exact R47+ production pagination evidence before packaging."""
    from qa import (PASS_LINE, PASS_MARKER, QAFailure, VI_GUIDE_LARGE_IMAGES,
                    inspect_png, vi_guide_page_evidence)

    cases = report.get("cases", {})
    extra = cases.get("vi-guide-large-headless", {})
    replay = cases.get("vi-guide-large-native", {})
    require(report.get("round47") is True and extra.get("status") == "pass" and
            extra.get("reported_passes") == 24 and extra.get("label_multiset_matches") is True and
            extra.get("native_window") is False and replay.get("status") == "pass" and
            replay.get("reported_passes") == 8 and replay.get("native_window") is True and
            all(c.get("unexpected_files_created") == 0 for c in (extra, replay)),
            "R47 requires exact 24 pure and 8 native large-guide checks")
    native = run / "vi-guide-large-native" / "runtime.log"
    require(native.resolve() == native and native.is_file(),
            "R47 large-guide replay log is missing or left the QA run")
    output = native.read_text(encoding="utf-8")
    require(len(PASS_LINE.findall(output)) == 8 and PASS_MARKER.search(output) and
            all("PASS " + label in output for label in (
                "large guide moves to next page only when valid",
                "large guide stops at its last page", "large guide returns to its first page")),
            "R47 large-guide replay log lacks verified Next, terminal, and Previous inputs")
    for width, height in ((1280, 720), (960, 600)):
        key = f"vi-guide-large-panels-{width}x{height}"
        case = cases.get(key, {})
        images = case.get("images", {})
        require(case.get("status") == "pass" and set(images) == set(VI_GUIDE_LARGE_IMAGES),
                f"R47 {key} does not contain all three expected images")
        folder = run / key
        log = folder / "runtime.log"
        require(folder.resolve() == folder and folder.is_dir() and log.resolve() == log and
                {item.name for item in folder.iterdir()} == {"runtime.log", *VI_GUIDE_LARGE_IMAGES},
                f"R47 {key} is not an isolated read-only visual result")
        for name in VI_GUIDE_LARGE_IMAGES:
            image_path = folder / name
            require(image_path.resolve() == image_path and image_path.is_file(),
                    f"R47 {key} capture escaped its QA run")
        try:
            observed = vi_guide_page_evidence(log.read_text(encoding="utf-8"), folder, (width, height))
            require(all(case.get(k) == v for k, v in observed.items()),
                    f"R47 {key} page metrics are missing or differ from decoded captures and the measured layout")
            hashes = set()
            for name in VI_GUIDE_LARGE_IMAGES:
                image_path = folder / name
                actual = inspect_png(image_path, (width, height))
                stored = images[name]
                require(stored.get("width") == width and stored.get("height") == height and
                        stored.get("pixel_sha256") == actual.pixel_sha256 and
                        actual.central_cream_percent >= 18,
                        f"R47 {key} capture dimensions, pixel SHA, or overlay changed")
                hashes.add(actual.pixel_sha256)
            require(len(hashes) == 3, f"R47 {key} has duplicated decoded pages")
        except (QAFailure, OSError, UnicodeError) as exc:
            raise PackagingError(f"R47 {key}: {exc}") from exc


# The same ordered catalog drives CLI flags and the flat legacy JSON keys.
ROUND_HELP = {
    4: "Require V1 migration and rare crop/bag cases",
    5: "Require real-MAIN exit and Daybook cases",
    6: "Require virtual controller, F2 photo, and strict CLI",
    7: "Require dusk, bed autosave, and paced 60 FPS cases",
    8: "Require pause, long paced run, and clean-room ZIP smoke",
    9: "Require starter route and clean-room version 0.9.0",
    10: "Require calendar, save health, lighting and clean-room 0.10.0",
    11: "Require comfort, JSON preferences, contrast and clean-room 0.11.0",
    12: "Require artisan UI, V1 and V2 migrations, and clean-room 0.12.0",
    13: "Require custom hotbar, options schema 2, and clean-room 0.13.0",
    14: "Require isolated named profiles and clean-room 0.14.0",
    15: "Require Vietnamese guide and clean-room 0.15.0",
    16: "Require Photo Studio and clean-room 0.16.0",
    17: "Require seasonal festival and clean-room 0.17.0",
    18: "Require courier order persistence and clean-room 0.18.0",
    19: "Require walking route validation and clean-room 0.19.0",
    20: "Require V5 chest validation and clean-room 0.20.0",
    21: "Require Focus Assist validation and clean-room 0.21.0",
    22: "Require exact scenery pixel parity and clean-room 0.22.0",
    23: "Require Animal Care validation and clean-room 0.23.0",
    24: "Require localized UI and exact V3 preferences and clean-room 0.24.0",
    25: "Require isolated practice validation and clean-room 0.25.0",
    26: "Require Controls reference validation and clean-room 0.26.0",
    27: "Require real Windows write lease and clean-room 0.27.0",
    28: "Require cross-system replay matrix and clean-room 0.28.0",
    29: "Require focus-pause validation and clean-room 0.29.0",
    30: "Require single-cue Focus validation and clean-room 0.30.0",
    31: "Require simulated controller chord matrix and clean-room 0.31.0",
    32: "Require safe name-only profile selection and clean-room 0.32.0",
    33: "Require read-only save comparison and clean-room 0.33.0",
    34: "Require paired diagnostic self-tests and clean-room 0.34.0",
    35: "Require actual pacing backend telemetry and clean-room 0.35.0",
    36: "Require pure Git release tool cases and clean-room 0.36.0",
    37: "Require exact verified Vietnamese guide and clean-room 0.37.0",
    38: "Require R38 evidence and clean-room 0.38.0",
    39: "Require R39 evidence and clean-room 0.39.0",
    40: "Require R40 evidence and clean-room 0.40.0",
    41: "Require R41 evidence and clean-room 0.41.0",
    42: "Require verified Vietnamese start panels and clean-room 0.42.0",
    43: "Require panel-pins verification and clean-room 0.43.0",
    44: "Require chest-review verification and clean-room 0.44.0",
    45: "Require studio-weather verification and clean-room 0.45.0",
    46: "Require bag-search verification and clean-room 0.46.0",
    47: "Require vi-guide-large verification and clean-room 0.47.0",
    48: "Require verified Daybook summary and clean-room 0.48.0",
    49: "Require actual read-only modal close and clean-room 0.49.0",
    50: "Require RGBA reference/optimized parity and clean-room 0.50.0",
}


def round_manifest(report: dict) -> dict[str, bool]:
    return {f"qa_round{n}": bool(report.get(f"round{n}")) for n in ROUND_HELP}


def canonical_run_file(run: Path, name: str) -> Path:
    path = run / name
    if path.is_symlink() or path.resolve() != path or not path.is_file():
        raise PackagingError(f"Expected a regular QA run file at the exact name {name}; redirects are not permitted")
    return path


class BoundReport(dict):
    """Keep the digest of the exact report bytes used by the packaging gates."""
    def __init__(self, source: dict, path: Path, raw: bytes) -> None:
        super().__init__(source)
        self.path = path
        self.parsed_sha256 = sha256(raw)


def assert_same_report(report: dict, report_path: Path) -> tuple[Path, str]:
    path = report_path.resolve()
    if isinstance(report, BoundReport):
        require(path == report.path, "The inspected QA report path changed during staging")
    digest = sha256(read_json_bytes(path))
    if isinstance(report, BoundReport):
        require(digest == report.parsed_sha256, "QA report changed after validation; no stage published")
    return path, digest


def strict_release_candidate(report: dict, expected: str, binary_sha: str,
                             source_repo: Path | None = None) -> dict:
    try:
        evidence = require_expected_candidate(source_repo.resolve() if source_repo else ROOT, report, expected)
    except ProvenanceError as exc:
        raise PackagingError(str(exc)) from exc
    cases = report["cases"]
    compiler = cases.get("build", {})
    geometry = cases.get("geometry-source", {}).get("source_sha256")
    integrity = cases.get("artifact-integrity", {})
    if (not isinstance(geometry, str) or not SHA256.fullmatch(geometry) or
            geometry != compiler.get("compiled_source_sha256") or geometry != evidence["odin_source_sha256"] or
            compiler.get("built_now") is not True):
        raise PackagingError("Expected commit release requires matching compiled and inspected source SHA-256")
    if (integrity.get("status") != "pass" or integrity.get("unchanged_through_last_case") is not True or
            integrity.get("executable_sha256") != binary_sha or compiler.get("executable_sha256") != binary_sha):
        raise PackagingError("Expected commit release requires the verified final executable SHA-256")
    readme = report.get("readme_sha256")
    if not isinstance(readme, str) or not SHA256.fullmatch(readme) or readme != evidence["readme_sha256"]:
        raise PackagingError("Expected commit release requires the QA-tested README to match the committed bytes")
    return {"git_commit": evidence["git_commit"], "git_tree": evidence["git_tree"],
            "source_origin": evidence["origin"], "candidate_sha256": evidence["candidate_sha256"]}


def verify_start_locale_evidence(report: dict, cases: dict, progress_schema: int) -> None:
    locale = cases.get("start-vietnamese-headless", {})
    # The localized status test checks every supported on-disk version.
    expected_passes = 28 if progress_schema == 6 else 27
    require(report.get("round42") is True and locale.get("reported_passes") == expected_passes and
            locale.get("label_multiset_matches") is True and locale.get("native_window") is False and
            locale.get("unexpected_files_created") == 0 and
            all(set(cases.get(key, {}).get("images", {})) ==
                {"qa-vi-lesson.png", "qa-vi-order.png", "qa-vi-festival.png", "qa-vi-health.png", "qa-vi-picker.png"}
                for key in R42_CASES[1:]),
            "R42 requires exact Vietnamese start rules and all ten independently verified frames")


def load_inputs(report_path: Path, *, require_extended: bool, required_round: int) -> tuple[dict, bytes, bytes, str]:
    report_path = report_path.resolve()
    results_dir = qa_results_directory(ROOT)
    require(report_path.name == "report.json" and report_path.is_relative_to(results_dir),
            "Use a report.json under this project's qa-results directory")
    parsed, raw = load_json_bound(report_path)
    report = BoundReport(parsed, report_path, raw)
    require(report.get("focused") is not True and report.get("release_eligible") is not False,
            "Build-only and focused QA are diagnostic; use a full QA matrix report for release")
    stamp = report.get("timestamp_utc", "")
    require(bool(STAMP.fullmatch(stamp)) and report_path.parent.name == stamp,
            "QA report timestamp does not match its run directory")
    require(report.get("status") == "pass", "The selected QA report is not green")
    cases = report.get("cases", {})
    if require_extended or required_round >= 4:
        require(report.get("extended") is True, "Run Python QA with --extended to stage this version")
    required = CORE_CASES + EXTENDED_CASES if require_extended or required_round >= 4 else CORE_CASES
    if required_round >= 4:
        require(report.get("round4") is True, "Run Python QA with --round4 to stage this version")
        required += tuple(case for case in R4_CASES if not (required_round >= 12 and case == "save-migration-v1-v2"))
    if required_round >= 5:
        require(report.get("round5") is True, "Run Python QA with --round5 to stage this version")
        required += R5_CASES
    if required_round >= 6:
        require(report.get("round6") is True, "Run Python QA with --round6 to stage this version")
        required += R6_CASES
    if required_round >= 7:
        require(report.get("round7") is True, "Run Python QA with --round7 to stage this version")
        required += R7_CASES
    if required_round >= 8:
        require(report.get("round8") is True, "Run Python QA with --round8 to stage this version")
        required += R8_CASES
    if required_round >= 9:
        require(report.get("round9") is True, "Run Python QA with --round9 to stage this version")
        required += R9_CASES
    if required_round >= 10:
        require(report.get("round10") is True and report.get("graphics_requested") is True,
                "R10 package requires a full graphical --round10 report, not headless fallback")
        required += R10_CASES
    if required_round >= 11:
        require(report.get("round11") is True, "Run Python QA with --round11 to stage this version")
        required += R11_CASES
    progress_schema = report.get("expected_progress_schema")
    options_schema = 3 if required_round >= 24 else 2
    if required_round >= 12:
        # The same R20+ matrix applies to historical V5 and current V6 saves,
        # but each report must prove migrations for its own declared target.
        supported = (5, 6) if required_round >= 20 else ((4,) if required_round >= 18 else (3,))
        require(type(progress_schema) is int and progress_schema in supported,
                f"Expected progress schema {' or '.join('V' + str(n) for n in supported)} for R{required_round} QA")
        require(report.get("round12") is True,
                f"Legacy migration gates require full --round12 QA with V{progress_schema} records")
        required += tuple(case for case in R12_CASES if not (required_round >= 18 and case.startswith("save-migration")))
    if required_round >= 13:
        require(report.get("round13") is True and report.get("expected_options_schema") == options_schema,
                f"Persisted hotbar requires full --round13 QA with options schema {options_schema}")
        required += R13_CASES
    if required_round >= 14:
        require(report.get("round14") is True,
                f"Named profiles require the full matrix with progress schema {progress_schema}")
        required += R14_CASES
    if required_round >= 15:
        require(report.get("round15") is True and report.get("expected_options_schema") == options_schema,
                f"Vietnamese guide requires all views with options V{options_schema}")
        required += R15_CASES
    if required_round >= 16:
        require(report.get("round16") is True, "R16 requires all isolated Photo Studio cases to pass")
        required += R16_CASES
    if required_round >= 17:
        require(report.get("round17") is True, "R17 requires Festival timing, replay, and both sizes")
        required += R17_CASES
    if required_round >= 18:
        require(report.get("round18") is True and cases.get("gameplay", {}).get("courier_rules_checks") == 12,
                "R18 requires the full V4/Courier matrix and headless rule coverage")
        required += tuple(case for case in R18_CASES if not (required_round >= 20 and case.startswith("save-migration")))
    if required_round >= 19:
        details = cases.get("gameplay", {}).get("walking_route_checks")
        require(report.get("round19") is True and details == {"solver": 8, "market": 5, "transient_save": 18},
                "R19 requires the complete route solver, market and V4 transience checks")
        required += R19_CASES
    if required_round >= 20:
        require(report.get("round20") is True and cases.get("gameplay", {}).get("farm_chest_checks") == 19,
                f"R20 requires the V{progress_schema} farmhouse chest, named profile migration and all transfer checks")
        sources = range(1, 5)
        migrations = tuple(f"save-migration-v{source}-v{progress_schema}" for source in sources)
        if progress_schema == 6:
            for source, name in zip(sources, migrations):
                evidence = cases.get(name, {})
                target = evidence.get("target_schema")
                require(type(target) is int and target == progress_schema and
                        evidence.get(f"v{source}_backup_byte_identical") is True,
                        f"R20 requires {name} evidence with target V6 and a byte-identical V{source} backup")
        required += migrations + R20_CASES
    if required_round >= 21:
        pure = cases.get("gameplay", {}).get("focus_assist_checks")
        require(report.get("round21") is True and pure == {"farm": 7, "town": 6, "labels": 26, "v5_transience": 12},
                "R21 requires complete focus reach, labels, transient V5 and replay evidence")
        required += R21_CASES
    if required_round >= 22:
        require(all(cases.get(key, {}).get("paced_backend") in ("win32-highres", "raylib-cap")
                    for key in ("paced-1920x1080", "paced-long-1920x1080")),
                "R22+ requires the actual selected pace backend at both unchanged paced gates")
        view = cases.get("gameplay", {}).get("scenery_view_checks")
        require(report.get("round22") is True and view == {"bounds_and_fallback": 26, "farm": 6, "town": 4, "quest_independence": 7},
                "R22 requires full scenery guard and both native-level parity cases")
        require(all(cases.get(label, {}).get("same_decoded_pixels_per_pair") is True for label in R22_CASES),
                "R22 requires independent exact decoded-pixel equality for all view pairs")
        required += R22_CASES
    if required_round >= 23:
        care = cases.get("gameplay", {}).get("animal_care_checks")
        require(report.get("round23") is True and care == {"status": 8, "trade_stock": 10, "guide": 9, "v5_transience": 13},
                "R23 requires exact care forecast, real stock constraints, directions and V5 transience")
        required += R23_CASES
    if required_round >= 24:
        require(report.get("round24") is True and report.get("expected_options_schema") == 3 and
                cases.get("localized-ui-replay", {}).get("options_version") == 3,
                f"R24 requires V3 language preferences separate from unchanged V{progress_schema} gameplay schema")
        required += R24_CASES
    if required_round >= 25:
        practice = cases.get("gameplay", {}).get("practice_logic_checks")
        require(report.get("round25") is True and practice == {"field": 5, "market": 5, "rest": 5} and
                cases.get("practice-safety", {}).get("fixture_bytes_unchanged") is True,
                "R25 requires real mechanics and exact isolation across all practices")
        required += R25_CASES
    if required_round >= 26:
        controls = cases.get("gameplay", {}).get("controls_reference_checks")
        require(report.get("round26") is True and controls == {"farm": 4, "town": 6, "navigation": 12, "save": 20},
                "R26 requires complete Controls reference layout and blocked action coverage")
        required += R26_CASES
    if required_round >= 27:
        mutex = cases.get("windows-write-lease", {})
        require(report.get("round27") is True and mutex.get("real_windows_sibling_contention") is True and
                mutex.get("busy_preserved_primary_and_preferences") is True and mutex.get("prior_backup_byte_identical") is True,
                "R27 requires real Win32 sibling contention evidence and byte-preserving busy/fresh-write assertions")
        required += R27_CASES
    if required_round >= 28:
        groups = {k: 4 for k in ("farm", "town", "guide", "save", "view")}
        require(report.get("round28") is True and cases.get("cross-system-replay-matrix", {}).get("checks_per_group") == groups and
                cases.get("gameplay", {}).get("replay_matrix_groups") == groups,
                "R28 requires exact cross-system matrix labels both standalone and in clean gameplay tests")
        required += R28_CASES
    if required_round >= 29:
        window = cases.get("window-pause-rules", {})
        require(report.get("round29") is True and window.get("reported_passes") == 39 and
                window.get("guard_groups") == {"core": 9, "farm": 3, "trade": 7, "guide": 3, "save_and_options": 14, "layout": 3} and
                window.get("accepted_opt_out_flag") is True,
                "R29 requires cross-feature window pause rules, opt-out parsing and both capture sizes")
        required += R29_CASES
    if required_round >= 30:
        action = cases.get("gameplay", {}).get("focus_precision_checks")
        require(report.get("round30") is True and action == {"farm": 8, "town": 4, "state": 16, "guide": 3} and
                all(cases.get(k, {}).get("single_focus_marker") is True for k in R30_CASES[1:]),
                "R30 requires exact selected actions and evidence of a single visible Focus cue at both sizes")
        required += R30_CASES
    if required_round >= 31:
        frames = cases.get("controller-chord-matrix", {})
        require(report.get("round31") is True and frames.get("reported_passes") == 20 and
                frames.get("checks_per_group") == {k: 4 for k in ("farm", "town", "nav", "save", "view")} and
                frames.get("physical_controller_verified") is False,
                "R31 requires complete simulated controller chords, without a physical hardware claim")
        required += R31_CASES
    if required_round >= 32:
        names = cases.get("profile-catalog-names", {})
        require(report.get("round32") is True and names.get("real_windows_junction_rejected") is True and
                names.get("all_fixture_bytes_preserved") is True and
                cases.get("gameplay", {}).get("profile_picker_checks") == {"slug": 6, "choice": 6, "copy": 13},
                "R32 requires native safe bounded profile directory, independent picker and rejected conflicting flags")
        required += R32_CASES
    if required_round >= 33:
        projection = cases.get("save-review-projection", {})
        replay = cases.get("save-review-native", {})
        require(report.get("round33") is True and projection.get("reported_passes") == 17 and
                projection.get("native_window") is False and replay.get("reported_passes") == 10 and
                replay.get("native_window") is True and
                all(c.get("unexpected_files_created") == 0 for c in (projection, replay)) and
                all(set(cases.get(key, {}).get("images", {})) ==
                    {"qa-review-compare.png", "qa-review-missing.png", "qa-review-demo.png",
                     "qa-review-profile-controller-vi.png", "qa-health-profile-controller-vi.png",
                     "qa-profile-controller-vi.png"}
                    for key in R33_CASES[2:]),
                "R33 requires exact headless and native read-only checks and both comparison panel sizes")
        required += R33_CASES
    if required_round >= 34:
        diagnostic = cases.get("pace-diagnostic-headless", {})
        require(report.get("round34") is True and diagnostic.get("pure_suites") == 4 and
                all(diagnostic.get(key) is True for key in
                    ("verified_only", "tampered_binary_rejected", "failed_control_rejected")) and
                diagnostic.get("native_samples") == 0 and diagnostic.get("release_gate_substitute") is False,
                "R34 requires pure and verify-only diagnostic evidence; it does not replace real paced gates")
        required += R34_CASES
    if required_round >= 35:
        timer = cases.get("frame-pacer-headless", {})
        require(report.get("round35") is True and timer.get("reported_passes") == 14 and
                timer.get("native_window") is False and timer.get("unexpected_files_created") == 0 and
                all(cases.get(key, {}).get("paced_backend") in ("win32-highres", "raylib-cap")
                    for key in R35_CASES[1:]),
                "R35 requires actual backend telemetry in both paced cases and exact headless pacing checks")
        required += R35_CASES
    if required_round >= 36:
        release = cases.get("git-release-pure-headless", {})
        checks = release.get("allowlist_assertions")
        require(report.get("round36") is True and
                release.get("pure_suites") == ["scope", "state", "audit", "receipt"] and type(checks) is int and checks >= 50 and
                release.get("actual_git_rehearsal") is False and release.get("push_verified_by_this_case") is False and
                release.get("unexpected_files_created") == 0,
                "R36 requires four pure release tool suites; this case does not certify an actual push")
        required += R36_CASES
    if required_round >= 37:
        doc = cases.get("quick-guide-utf8", {})
        replay = cases.get("guide-shortcuts-native", {})
        require(report.get("round37") is True and doc.get("sections") == 5 and doc.get("utf8_strict") is True and
                doc.get("readme_sha256") == report.get("readme_sha256") and
                doc.get("map_clears_pin_and_world_opens_calendar_documented") is True and
                replay.get("reported_passes") == 4 and replay.get("native_window") is True and
                replay.get("unexpected_files_created") == 0,
                "R37 requires the exact verified UTF-8 guide in the ZIP and matching native key behavior")
        required += R37_CASES
    if required_round >= 38:
        click = cases.get("mouse-click-matrix", {})
        require(report.get("round38") is True and click.get("reported_passes") == 20 and
                click.get("checks_per_group") == {k: 4 for k in ("farm", "town", "guide", "save", "view")} and
                click.get("npc_single_action_checks") == [
                    "Courier logs one Quest marker and one pair of actual deltas",
                    "NPC Enter and mouse in one real frame accept but cannot immediately deliver",
                    "NPC pad Confirm and mouse in one real frame deliver one slot only"] and
                click.get("graphics_initialized") is True and click.get("simulated_mouse_frames") is True and
                click.get("physical_mouse_verified") is False and click.get("unexpected_files_created") == 0,
                "R38 requires 20 exact native simulated mouse checks without extra game files")
        required += R38_CASES
    if required_round >= 39:
        replay = cases.get("market-outlook-native", {})
        require(report.get("round39") is True and cases.get("gameplay", {}).get("market_outlook_checks") ==
                {"model": 5, "crop": 5, "copy": 2, "transient": 11} and replay.get("reported_passes") == 7 and
                replay.get("native_window") is True and replay.get("unexpected_files_created") == 0 and
                all(set(cases.get(key, {}).get("images", {})) ==
                    {"qa-outlook-harvest.png", "qa-outlook-season.png", "qa-outlook-livestock.png",
                     "qa-outlook-three-dates.png", "qa-outlook-final-day-vi.png",
                     "qa-outlook-actual-wallet-vi.png", "qa-outlook-actual-wallet.png"} for key in R39_CASES[1:]),
                "R39 requires complete real quote rules, native no-write behavior and all fourteen PNGs")
        required += R39_CASES
    if required_round >= 40:
        locale = cases.get("secondary-vietnamese-headless", {})
        require(report.get("round40") is True and locale.get("reported_passes") == 35 and
                locale.get("label_multiset_matches") is True and locale.get("native_window") is False and
                locale.get("unexpected_files_created") == 0 and
                all(set(cases.get(key, {}).get("images", {})) == {"qa-vi-chest.png", "qa-vi-care.png",
                    "qa-vi-controls.png", "qa-vi-save-compare.png", "qa-vi-outlook.png"} for key in R40_CASES[1:]),
                "R40 requires exact secondary Vietnamese panel logic and both PNG sets")
        required += R40_CASES
    if required_round >= 41:
        idle = cases.get("idle-pacer-headless", {})
        require(report.get("round41") is True and idle.get("reported_passes") == 16 and
                idle.get("label_multiset_matches") is True and idle.get("native_window") is False and
                idle.get("unexpected_files_created") == 0,
                "R41 requires idle pacing rules without weakening either actual 60 Hz benchmark")
        required += R41_CASES
    if required_round >= 42:
        verify_start_locale_evidence(report, cases, progress_schema)
        required += R42_CASES
    if required_round >= 43:
        extra = cases.get("panel-pins-headless", {})
        replay = cases.get("panel-pins-native", {})
        require(report.get("round43") is True and extra.get("reported_passes") == 18 and
                extra.get("label_multiset_matches") is True and extra.get("native_window") is False and
                replay.get("reported_passes") == 16 and replay.get("native_window") is True and
                all(c.get("unexpected_files_created") == 0 for c in (extra, replay)) and
                all(set(cases.get(key, {}).get("images", {})) ==
                    {"qa-pin-pantry.png", "qa-pin-orders.png", "qa-pin-care.png",
                     "qa-pin-calendar-controller.png", "qa-pin-care-controller-vi.png",
                     "qa-pin-pantry-controller-vi.png"} for key in R43_CASES[2:]),
                "R43 requires panel-pins exact pure/native coverage plus both screenshot sizes")
        required += R43_CASES
    if required_round >= 44:
        extra = cases.get("chest-review-headless", {})
        replay = cases.get("chest-review-native", {})
        require(report.get("round44") is True and extra.get("reported_passes") == 35 and
                extra.get("label_multiset_matches") is True and extra.get("native_window") is False and
                replay.get("reported_passes") == 8 and replay.get("native_window") is True and
                all(c.get("unexpected_files_created") == 0 for c in (extra, replay)) and
                all(set(cases.get(key, {}).get("images", {})) ==
                    {"qa-chest-warning.png", "qa-chest-warning-confirm.png",
                     "qa-disposition-chest-cofit-vi.png", "qa-disposition-courier-stock-vi.png",
                     "qa-disposition-courier-pouch.png", "qa-disposition-market-single.png",
                     "qa-disposition-market-batch.png", "qa-disposition-workshop-vi.png",
                     "qa-disposition-duck-feed-vi.png", "qa-disposition-deed.png"} for key in R44_CASES[2:]),
                "R44 requires chest-review exact pure/native coverage plus both screenshot sizes")
        required += R44_CASES
    if required_round >= 45:
        extra = cases.get("studio-weather-headless", {})
        replay = cases.get("studio-weather-native", {})
        require(report.get("round45") is True and extra.get("reported_passes") == 16 and
                extra.get("label_multiset_matches") is True and extra.get("native_window") is False and
                replay.get("reported_passes") == 6 and replay.get("native_window") is True and
                all(c.get("unexpected_files_created") == 0 for c in (extra, replay)) and
                all(cases.get(key, {}).get("clear_vs_rain_decoded_rgb_percent", 0) >= 25 and
                    cases.get(key, {}).get("clear_vs_rain_median_luma", 0) >= 4 and
                    cases.get(key, {}).get("game_files_created") == 0 for key in R45_CASES[2:]) and
                all(set(cases.get(key, {}).get("images", {})) == {'qa-studio-sky-rain.png', 'qa-studio-sky-clear.png', 'qa-studio-sky-flurries.png'} for key in R45_CASES[2:]),
                "R45 requires studio-weather exact pure/native coverage plus both screenshot sizes")
        required += R45_CASES
    if required_round >= 46:
        extra = cases.get("bag-search-headless", {})
        replay = cases.get("bag-search-native", {})
        require(report.get("round46") is True and extra.get("reported_passes") == 25 and
                extra.get("label_multiset_matches") is True and extra.get("native_window") is False and
                replay.get("reported_passes") == 7 and replay.get("native_window") is True and
                all(c.get("unexpected_files_created") == 0 for c in (extra, replay)) and
                all(set(cases.get(key, {}).get("images", {})) == {'qa-bag-search-results.png', 'qa-bag-search-highlighted.png', 'qa-bag-search-empty.png'} for key in R46_CASES[2:]),
                "R46 requires bag-search exact pure/native coverage plus both screenshot sizes")
        required += R46_CASES
    if required_round >= 47:
        validate_large_guide_evidence(report, report_path.parent)
        required += R47_CASES
    if required_round >= 48:
        journal = cases.get("journal-summary-headless", {})
        replay = cases.get("journal-summary-native", {})
        require(report.get("round48") is True and journal.get("reported_passes") == 28 and
                journal.get("label_multiset_matches") is True and journal.get("native_window") is False and
                journal.get("completion_marker") == "PASS: journal summary pure" and
                replay.get("reported_passes") == 17 and replay.get("native_window") is True and
                all(case.get("unexpected_files_created") == 0 for case in (journal,replay)) and
                all(set(cases.get(key, {}).get("images", {})) ==
                    {"qa-journal-summary-today.png", "qa-journal-summary-yesterday.png", "qa-journal-summary-empty.png",
                     "qa-journal-summary-controller-vi.png"}
                    for key in R48_CASES[2:]),
                "R48 requires exact Daybook summary and mouse replay evidence with no game files")
        required += R48_CASES
    if required_round >= 49:
        rules = cases.get("read-dismiss-headless", {})
        replay = cases.get("read-dismiss-native", {})
        names = {"qa-read-close-controls.png", "qa-read-close-calendar.png", "qa-read-close-guide.png",
                 "qa-read-close-market.png", "qa-read-close-save.png"}
        require(report.get("round49") is True and rules.get("reported_passes") == 22 and
                rules.get("label_multiset_matches") is True and rules.get("native_window") is False and
                rules.get("completion_marker") == "PASS: read-only modal mouse dismissal" and
                replay.get("reported_passes") == 10 and replay.get("native_window") is True and
                all(case.get("unexpected_files_created") == 0 for case in (rules,replay)) and
                all(set(cases.get(key, {}).get("images", {})) == names and
                    set(cases.get(key, {}).get("close_markers", {})) == names and
                    all(v.get("independent_x_pixels") is True for v in cases[key]["close_markers"].values())
                    for key in R49_CASES[2:]),
                "R49 requires exact mouse close behavior and visible close markers in both screenshot sizes")
        required += R49_CASES
    if required_round >= 50:
        from render_parity_compare import NAMES, SCENES
        rules = cases.get("render-frame-parity-headless", {})
        require(report.get("round50") is True and rules.get("reported_passes") == 12 and
                rules.get("label_multiset_matches") is True and rules.get("native_window") is False and
                rules.get("completion_marker") == "PASS: frame-local render reuse" and
                rules.get("independent_comparator_self_test") is True and rules.get("unexpected_files_created") == 0,
                "R50 requires exact headless rules and working independent comparator")
        for name, (width, height) in zip(R50_CASES[1:], ((1280, 720), (960, 600))):
            pair = cases.get(name, {})
            digests = pair.get("pair_pixel_sha256", {})
            require(pair.get("width") == width and pair.get("height") == height and
                    pair.get("pair_count") == 6 and pair.get("image_count") == 12 and
                    pair.get("same_decoded_pixels_per_pair") is True and
                    pair.get("independently_redecoded_pixels_per_pair") == width * height and
                    pair.get("pair_channels") == dict.fromkeys(SCENES, 4) and
                    set(pair.get("images", {})) == NAMES and
                    set(digests) == set(SCENES) and len(set(digests.values())) == 6,
                    "R50 requires six distinct exact RGBA pairs in both viewports")
        required += R50_CASES
    failures = [name for name in required if cases.get(name, {}).get("status") != "pass"]
    require(not failures, "The selected run lacks passing full-matrix cases: " + ", ".join(failures))
    require(cases["build"].get("built_now") is True, "Package a binary built by this QA run, not an external --exe")
    binary_file = canonical_run_file(report_path.parent, NAME)
    payload = binary_file.read_bytes()
    binary_hash = sha256(payload)
    require(binary_hash == cases["build"].get("executable_sha256"),
            "Executable bytes differ from the artifact recorded in the QA report")
    check_windows_binary(payload)
    exact_doc = report.get("readme_sha256")
    if exact_doc:
        captured_doc = canonical_run_file(report_path.parent, "tested-readme.md")
        document = captured_doc.read_bytes()
        require(sha256(document) == exact_doc, "The README snapshot differs from the QA report")
    else:
        # Older reports did not snapshot documentation. The project README is
        # still safe for staged packaging; the binary always uses the exact SHA.
        document = (ROOT / DOC_NAME).read_bytes()
    return report, payload, document, binary_hash


CLEAN_ROOM_HELP = ("--demo", "--practice", "--profile", "--choose-farm",
                   "--no-gamepad", "--keep-running-unfocused", "F11")
CLEAN_ROOM_COMMANDS = (
    ("version", ("--version",), 0),
    ("help", ("--help",), 0),
    ("test", ("--test",), 0),
    ("conflict", ("--choose-farm", "--demo"), 2),
)

CLEAN_ROOM_PRIVATE_SLUG = "qa-private-example"
CLEAN_ROOM_LOCALE_COMMANDS = (
    ("help-en", ("--help", "--lang=en"), 0),
    ("help-vi", ("--help", "--lang=vi"), 0),
    ("conflict-vi", ("--choose-farm", f"--profile={CLEAN_ROOM_PRIVATE_SLUG}", "--lang=vi"), 2),
)


def clean_room_environment(work: Path) -> tuple[dict[str, str], tuple[Path, ...]]:
    # Do not inherit user-profile, toolchain, integration, or application variables.
    system = Path(os.environ.get("SYSTEMROOT") or os.environ.get("SystemRoot") or "C:/Windows")
    home = work / "home"
    roaming, local, temp = home / "AppData" / "Roaming", home / "AppData" / "Local", work / "temp"
    for directory in (roaming, local, temp):
        directory.mkdir(parents=True)
    env = {
        "SYSTEMROOT": str(system), "WINDIR": str(system),
        "PATH": os.pathsep.join((str(system / "System32"), str(system))),
        "PATHEXT": ".COM;.EXE;.BAT;.CMD",
        "USERPROFILE": str(home), "HOME": str(home),
        "HOMEDRIVE": home.drive, "HOMEPATH": str(home)[len(home.drive):],
        "APPDATA": str(roaming), "LOCALAPPDATA": str(local),
        "TEMP": str(temp), "TMP": str(temp), "TMPDIR": str(temp),
    }
    return env, (roaming, local, temp)


def clean_room_unpack(archive: Path, run: Path, hashes: dict[str, str]) -> tuple[Path, Path]:
    require(archive.is_file() and not archive.is_symlink() and
            0 < archive.stat().st_size <= sum(PORTABLE_LIMITS.values()) + 1024 * 1024,
            "Clean-room ZIP is missing, redirected, or exceeds the portable archive budget")
    with zipfile.ZipFile(archive, "r") as bundle:
        require(bundle.namelist() == [NAME, DOC_NAME], "Clean-room ZIP contains nonportable content")
        for member in bundle.infolist():
            require(0 < member.file_size <= PORTABLE_LIMITS[member.filename],
                    f"Clean-room member exceeds its uncompressed byte budget: {member.filename}")
        work = Path(tempfile.mkdtemp(prefix="clean-room-", dir=run))
        unpacked = work / "extracted"
        unpacked.mkdir()
        for member in bundle.infolist():
            name = member.filename
            stage = unpacked / (name + ".extracting")
            found = hashlib.sha256()
            remaining = member.file_size
            with bundle.open(member, "r") as incoming, stage.open("xb") as written:
                while remaining > 0:
                    block = incoming.read(min(1024 * 1024, remaining))
                    require(bool(block), f"Clean-room ZIP has a truncated member: {name}")
                    found.update(block)
                    written.write(block)
                    remaining -= len(block)
                require(not incoming.read(1), f"Clean-room ZIP member exceeded its declared length: {name}")
            require(found.hexdigest() == hashes[name], f"Clean-room ZIP SHA mismatch for {name}")
            stage.rename(unpacked / name)
    return work, unpacked


def clean_room_smoke(archive: Path, run: Path, executable_sha: str, readme_sha: str,
                     version: str, *, require_locale: bool = False) -> dict:
    """Run a Windows executable after extracting only the two verified ZIP members."""
    hashes = {NAME: executable_sha, DOC_NAME: readme_sha}
    work, unpacked = clean_room_unpack(archive, run, hashes)
    env, private = clean_room_environment(work)
    argv = str(unpacked / NAME)
    output = {}
    declared = re.fullmatch(r"0\.(\d+)\.0", version)
    current_contract = declared is not None and int(declared.group(1)) >= 50
    commands = CLEAN_ROOM_COMMANDS if current_contract else CLEAN_ROOM_COMMANDS[:3]
    def execute(label, flags, expected_status):
        log = work / (label + ".log")
        try:
            child = run_tracked(
                [argv, *flags], cwd=unpacked, env=env, stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace",
                timeout=60, check=False,
                creationflags=subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0,
            )
        except subprocess.TimeoutExpired as exc:
            raise PackagingError(f"Clean-room {label} timed out") from exc
        except LogBudgetExceeded as exc:
            raise PackagingError(f"Clean-room {label} exceeded its log budget") from exc
        log.write_text(child.stdout, encoding="utf-8")
        require(child.returncode == expected_status and not re.search(r"initializ(?:ed|ing) raylib", child.stdout, re.I),
                f"Clean-room {label} had unexpected exit/window initialization (see {log.name})")
        output[label] = child.stdout

    for command in commands:
        execute(*command)
    # Preserve historical .50 QA inputs built before --lang. The current-source
    # diagnostic opts in explicitly so a missing help flag fails the new contract.
    check_locale = require_locale or (current_contract and "--lang=" in output["help"])
    if check_locale:
        for command in CLEAN_ROOM_LOCALE_COMMANDS:
            execute(*command)
        require("--lang=en" in output["help-en"] and "--lang=vi" in output["help-en"]
                and "for this launch only" in output["help-en"],
                "Clean-room English help missing the launch-only language contract")
        require("--lang=en" in output["help-vi"] and "--lang=vi" in output["help-vi"]
                and "Ngôn ngữ của lượt này" in output["help-vi"],
                "Clean-room Vietnamese help missing the launch-only language contract")
        require("--choose-farm không dùng cùng --profile, --demo hoặc --practice" in output["conflict-vi"]
                and CLEAN_ROOM_PRIVATE_SLUG not in output["conflict-vi"],
                "Clean-room Vietnamese conflict explanation missing or disclosed its synthetic name")
        commands += CLEAN_ROOM_LOCALE_COMMANDS
    require(output["version"].strip() == f"Cozy Hollow Farm {version}", f"Clean-room expected release version {version}")
    expected_help = CLEAN_ROOM_HELP if current_contract else ("--demo", "F11")
    require(all(flag in output["help"] for flag in expected_help),
            "Clean-room help missing a documented launch, profile, or input option")
    if current_contract:
        require("--choose-farm cannot combine with --profile, --demo or --practice" in output["conflict"],
                "Clean-room conflicting profile flags did not produce the expected explanation")
    require(re.search(r"^QA_TEST_PASS\b", output["test"], re.MULTILINE) is not None, "Clean-room game assertions did not pass")
    expected_private_dirs = {"AppData", "AppData/Roaming", "AppData/Local"}
    require({p.relative_to(work / "home").as_posix() for p in (work / "home").rglob("*")} == expected_private_dirs
            and not any(next(directory.iterdir(), None) is not None for directory in private),
            "Clean-room execution left unexpected files in its synthetic HOME/APPDATA/TEMP")
    require({path.name for path in unpacked.iterdir()} == set(hashes),
            "Clean-room execution wrote a save, screenshot, or another unexpected game file")
    for name, expected in hashes.items():
        require(sha256((unpacked / name).read_bytes()) == expected, f"Clean-room execution modified {name}")
    detail = {"status": "pass", "version": version, "commands": [" ".join("--profile=<redacted>" if a == f"--profile={CLEAN_ROOM_PRIVATE_SLUG}" else a
                                   for a in flags) for _, flags, _ in commands],
              "headless": True, "os_only_path": True, "synthetic_profile_environment": True,
              "invalid_profile_flags_exit_code": 2 if current_contract else None, "extracted_files": [NAME, DOC_NAME],
              "extra_files_created": 0, "original_member_bytes_preserved": True,
              "gameplay_assertions": len(re.findall(r"^PASS\s+\S", output["test"], re.MULTILINE)),
              "directory": work.relative_to(ROOT).as_posix()}
    if check_locale:
        detail["localized_launch_contract"] = True
        detail["localized_profile_conflict_exit_code"] = 2
    (work / "report.json").write_text(json.dumps(detail, indent=2) + "\n", encoding="utf-8")
    print(f"CLEAN_ROOM_PASS {work.relative_to(ROOT)}")
    return detail


def publish_new(source: Path, destination: Path) -> None:
    """Publish a complete file without clobbering an existing stage."""
    if os.name == "nt":
        source.rename(destination)   # Windows rename fails if the target exists.
    else:
        os.link(source, destination)  # Atomic create, unlike POSIX rename.


def package(report_path: Path, *, require_extended: bool, save_manifest: bool, required_round: int,
            expect_commit: str | None = None, source_repo: Path | None = None) -> tuple[Path, str, str]:
    require(expect_commit is None or save_manifest, "Strict staging requires a manifest")
    report, executable, readme, binary_hash = load_inputs(
        report_path, require_extended=require_extended, required_round=required_round,
    )
    source = strict_release_candidate(report, expect_commit, binary_hash, source_repo) if expect_commit is not None else None
    verified_report, report_sha = assert_same_report(report, report_path)
    stamp = report["timestamp_utc"]
    dist = ROOT / "dist"
    require(dist.resolve() == dist, "Rejecting a linked or redirected distribution directory")
    dist.mkdir(exist_ok=True)
    target = dist / f"Cozy-Hollow-Farm-Windows-x64-staged-{stamp}.zip"
    manifest_file = target.with_suffix(".manifest.json")
    require(not target.exists(), "Stage already exists; use a fresh QA report instead of overwriting")
    if save_manifest:
        require(not manifest_file.exists(), "Stage manifest already exists; choose a fresh QA report")
    fd, name = tempfile.mkstemp(prefix=".cozy-stage-", suffix=".tmp", dir=dist)
    os.close(fd)
    pending = Path(name)
    pending_manifest = None
    smoke = None
    try:
        with zipfile.ZipFile(pending, "w") as bundle:
            for member, data in ((NAME, executable), (DOC_NAME, readme)):
                info = zipfile.ZipInfo(member, date_time=(1980, 1, 1, 0, 0, 0))
                info.create_system = 3   # stable even when built on Windows
                info.external_attr = 0o100644 << 16
                bundle.writestr(info, data, compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
        with zipfile.ZipFile(pending, "r") as bundle:
            require(bundle.namelist() == [NAME, DOC_NAME] and bundle.testzip() is None,
                    "Portable ZIP has unexpected members or invalid data")
            require(sha256(bundle.read(NAME)) == binary_hash and bundle.read(DOC_NAME) == readme,
                    "Portable ZIP content differs from the verified inputs")
        if required_round >= 8:
            version = f"0.{required_round}.0"
            smoke = clean_room_smoke(pending, ROOT / "qa-results" / stamp, binary_hash, sha256(readme), version)
        zip_hash = sha256(pending.read_bytes())
        current_report, current_sha = assert_same_report(report, report_path)
        require(current_report == verified_report and current_sha == report_sha,
                "QA report changed during staging; no stage published")
        if save_manifest:
            cases = report["cases"]
            manifest = {
                "schema": 1,
                "status": "staged",
                "created_at_utc": datetime.now(timezone.utc).isoformat(timespec="seconds"),
                "qa_run": stamp,
                "qa_extended": bool(report.get("extended")),
                **round_manifest(report),
                "options_schema": report.get("expected_options_schema"),
                "progress_schema": report.get("expected_progress_schema"),
                "release_version": smoke["version"] if smoke else None,
                "clean_room_smoke": smoke,
                "qa_cases_passed": sum(case.get("status") == "pass" for case in cases.values()),
                "qa_passed_case_names": sorted(name for name, case in cases.items() if case.get("status") == "pass"),
                "qa_report": verified_report.relative_to(ROOT).as_posix(),
                "qa_report_sha256": report_sha,
                "workflow_snapshot_sha256": report.get("workflow_snapshot_sha256"),
                "save_conflict_guard_verified": cases.get("save-conflict", {}).get("status") == "pass",
                "source_sha256": cases["geometry-source"].get("source_sha256"),
                "executable_sha256": binary_hash,
                "readme_sha256": sha256(readme),
                "zip_sha256": zip_hash,
                "zip_members": [NAME, DOC_NAME],
                "paced_backends": {key: cases.get(key, {}).get("paced_backend")
                                   for key in ("paced-1920x1080", "paced-long-1920x1080")},
                "zip_crc_verified": True,
                "zip_members_match_sha_verified_inputs": True,
            }
            if source is not None:
                manifest["strict_candidate"] = source
            fd, name = tempfile.mkstemp(prefix=".cozy-manifest-", suffix=".tmp", dir=dist)
            pending_manifest = Path(name)
            with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as out:
                out.write(json.dumps(manifest, indent=2) + "\n")
            identity = pending_manifest.stat()
            require(assert_same_report(report, report_path) == (verified_report, report_sha),
                    "QA report changed before staging the sidecar")
            publish_new(pending_manifest, manifest_file)
            try:
                require(assert_same_report(report, report_path) == (verified_report, report_sha),
                        "QA report changed before staging the ZIP")
                publish_new(pending, target)
            except BaseException:
                # Do not remove a pre-existing manifest or another writer's replacement.
                if manifest_file.exists() and os.path.samestat(identity, manifest_file.stat()):
                    manifest_file.unlink()
                raise
            print(f"MANIFEST {manifest_file.relative_to(ROOT)}")
        else:
            publish_new(pending, target)
    finally:
        pending.unlink(missing_ok=True)
        if pending_manifest is not None:
            pending_manifest.unlink(missing_ok=True)
    return target, binary_hash, zip_hash


STAGE_FILENAME = re.compile(r"Cozy-Hollow-Farm-Windows-x64-staged-(\d{8}T\d{12}Z)\.zip")
PORTABLE_LIMITS = {NAME: 128 * 1024 * 1024, DOC_NAME: 1024 * 1024}


def inspect_stage(archive_path: Path) -> dict:
    """Read-only validation of an existing ZIP/manifest/report set."""
    archive = Path(os.path.abspath(archive_path))
    dist = ROOT / "dist"
    match = STAGE_FILENAME.fullmatch(archive.name)
    require(match is not None and archive.parent == dist and dist.resolve() == dist,
            "Inspect the exact staged ZIP name under this project's real dist directory")
    stamp = match.group(1)
    manifest = archive.with_suffix(".manifest.json")
    if not archive.exists() and manifest.is_file():
        raise PackagingError("Orphan manifest has no matching ZIP; left untouched")
    if archive.is_file() and not manifest.exists():
        raise PackagingError("Stage has no matching manifest; left untouched")
    require(archive.resolve() == archive and manifest.resolve() == manifest and archive.is_file() and manifest.is_file(),
            "Expected a canonical, regular ZIP and manifest pair")
    info = load_json_object(manifest)
    require(info.get("schema") == 1 and info.get("status") == "staged" and info.get("qa_run") == stamp,
            "Manifest has wrong schema, status, or run ID")
    require(archive.stat().st_size <= sum(PORTABLE_LIMITS.values()) + (1024 * 1024),
            "Staged archive exceeds the portable size bound")
    digest = sha256(archive.read_bytes())
    require(info.get("zip_sha256") == digest, "Stage ZIP SHA differs from the manifest")
    path = info.get("qa_report")
    require(isinstance(path, str) and path and not Path(path).is_absolute(),
            "Manifest lacks a relative QA report")
    report = ROOT / path
    expected = qa_results_directory(ROOT)
    require(report.resolve() == report and report.is_relative_to(expected) and report.name == "report.json" and
            report.parent.name == stamp,
            "Manifest QA report redirects or does not match the staged run ID")
    report_value, raw_report = load_json_bound(report)
    require(sha256(raw_report) == info.get("qa_report_sha256"), "Stage QA report SHA differs from the manifest")
    require(report_value.get("status") == "pass" and report_value.get("timestamp_utc") == stamp and
            report_value.get("cases", {}).get("build", {}).get("executable_sha256") == info.get("executable_sha256"),
            "Stage QA report does not match the manifest's green build")
    if report_value.get("readme_sha256"):
        require(report_value["readme_sha256"] == info.get("readme_sha256"),
                "Stage README evidence differs between report and manifest")
    require(info.get("zip_members") == [NAME, DOC_NAME], "Manifest has unexpected portable ZIP members")
    with zipfile.ZipFile(archive) as bundle:
        require(bundle.namelist() == [NAME, DOC_NAME], "Staged ZIP contains unexpected members")
        for member, field in ((NAME, "executable_sha256"), (DOC_NAME, "readme_sha256")):
            require(0 < bundle.getinfo(member).file_size <= PORTABLE_LIMITS[member],
                    f"Invalid or oversized ZIP member: {member}")
            require(sha256(bundle.read(member)) == info.get(field),
                    f"Staged member SHA differs from the manifest: {member}")
    return {"status": "verified", "qa_run": stamp, "zip_sha256": digest,
            "members": [NAME, DOC_NAME], "report_sha256": info["qa_report_sha256"]}


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path, nargs="?", help="A full green qa-results/<run>/report.json")
    parser.add_argument("--inspect-stage", type=Path, help="Read-only verification of an existing staged ZIP and manifest")
    parser.add_argument("--expect-commit", help="Require exact QA evidence tied to this full local commit ID")
    parser.add_argument("--source-repo", type=Path, help="Local Git source for --expect-commit when running from an export")
    parser.add_argument("--require-extended", action="store_true",
                        help="Require demo, soak, save conflict, panorama, weather, and night UI to pass")
    for number, help_text in ROUND_HELP.items():
        parser.add_argument(f"--require-r{number}", dest="rounds", action="append_const",
                            const=number, help=help_text)
    parser.add_argument("--manifest", action="store_true",
                        help="Write a separate JSON checksum manifest, never included in the ZIP")
    parser.add_argument("--verify-only", action="store_true",
                        help="Verify QA evidence and inputs without writing the ZIP or launching a game")
    return parser


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(errors="backslashreplace")
    parser = build_parser()
    args = parser.parse_args()
    if args.verify_only and args.manifest:
        parser.error("--verify-only cannot write a manifest")
    required_round = max(args.rounds or (), default=0)
    if args.inspect_stage and (args.report or args.verify_only or args.manifest or args.expect_commit or
                               args.source_repo or required_round or args.require_extended):
        parser.error("--inspect-stage is read-only and cannot combine with a report or other gates")
    if not args.inspect_stage and not args.report:
        parser.error("provide a QA report or --inspect-stage")
    if args.source_repo and not args.expect_commit:
        parser.error("--source-repo requires --expect-commit")
    if args.expect_commit and not (args.verify_only or args.manifest):
        parser.error("--expect-commit requires --manifest when staging")
    try:
        if args.inspect_stage:
            verified = inspect_stage(args.inspect_stage)
            print(f"VERIFIED stage {verified['qa_run']}")
            print(f"ZIP_SHA256={verified['zip_sha256']}")
            return 0
        if args.verify_only:
            report, _, readme, binary = load_inputs(args.report, require_extended=args.require_extended,
                                                    required_round=required_round)
            if args.expect_commit:
                strict_release_candidate(report, args.expect_commit, binary, args.source_repo)
            if isinstance(report, BoundReport):
                assert_same_report(report, args.report)
            print("VERIFIED release inputs (no ZIP written; clean-room smoke not run)")
            print(f"EXE_SHA256={binary}")
            print(f"README_SHA256={sha256(readme)}")
            return 0
        extra = {"expect_commit": args.expect_commit} if args.expect_commit else {}
        if args.source_repo:
            extra["source_repo"] = args.source_repo
        archive, binary, zipped = package(
            args.report, require_extended=args.require_extended, save_manifest=args.manifest,
            required_round=required_round, **extra,
        )
    except (OSError, ValueError, KeyError, TypeError, ScopeError, PackagingError, zipfile.BadZipFile) as exc:
        print(f"FAIL package: {exc}", file=sys.stderr)
        return 1
    print(f"STAGED {archive.relative_to(ROOT)}")
    print(f"EXE_SHA256={binary}")
    print(f"ZIP_SHA256={zipped}")
    return 0


if __name__ == "__main__":
    read_only = any(arg == "--verify-only" or arg == "--inspect-stage" or arg.startswith("--inspect-stage=")
                    for arg in sys.argv[1:])
    raise SystemExit(main() if read_only else guarded(ROOT, main))

