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
from qa_guard import guarded, run_tracked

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


R20_CASES = ("save-migration-v1-v5", "save-migration-v2-v5", "save-migration-v3-v5", "save-migration-v4-v5",
             "farm-chest-replay", "farm-chest-scenes-1280x720", "farm-chest-scenes-960x600")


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


def load_inputs(report_path: Path, require_extended: bool, require_r4: bool, require_r5: bool, require_r6: bool, require_r7: bool, require_r8: bool, require_r9: bool, require_r10: bool, require_r11: bool, require_r12: bool, require_r13: bool, require_r14: bool, require_r15: bool, require_r16: bool, require_r17: bool, require_r18: bool, require_r19: bool, require_r20: bool, require_r21: bool, require_r22: bool, require_r23: bool, require_r24: bool, require_r25: bool, require_r26: bool, require_r27: bool, require_r28: bool, require_r29: bool, require_r30: bool, require_r31: bool, require_r32: bool, require_r33: bool, require_r34: bool, require_r35: bool, require_r36: bool, require_r37: bool, require_r38: bool, require_r39: bool, require_r40: bool, require_r41: bool, require_r42: bool, require_r43: bool, require_r44: bool, require_r45: bool, require_r46: bool, require_r47: bool, require_r48: bool, require_r49: bool, require_r50: bool) -> tuple[dict, bytes, bytes, str]:
    report_path = report_path.resolve()
    results_dir = (ROOT / "qa-results").resolve()
    require(report_path.name == "report.json" and report_path.is_relative_to(results_dir),
            "Use a report.json under this project's qa-results directory")
    require_r49 = require_r49 or require_r50
    require_r48 = require_r48 or require_r49
    require_r47 = require_r47 or require_r48
    require_r46 = require_r46 or require_r47
    require_r45 = require_r45 or require_r46
    require_r44 = require_r44 or require_r45
    require_r43 = require_r43 or require_r44
    require_r42 = require_r42 or require_r43
    require_r41 = require_r41 or require_r42
    require_r40 = require_r40 or require_r41
    require_r39 = require_r39 or require_r40
    require_r38 = require_r38 or require_r39
    require_r37 = require_r37 or require_r38
    require_r36 = require_r36 or require_r37
    require_r35 = require_r35 or require_r36
    require_r34 = require_r34 or require_r35
    require_r33 = require_r33 or require_r34
    require_r32 = require_r32 or require_r33
    require_r31 = require_r31 or require_r32
    require_r30 = require_r30 or require_r31
    require_r29 = require_r29 or require_r30
    require_r28 = require_r28 or require_r29
    require_r27 = require_r27 or require_r28
    require_r26 = require_r26 or require_r27
    require_r25 = require_r25 or require_r26
    require_r24 = require_r24 or require_r25
    require_r23 = require_r23 or require_r24
    require_r22 = require_r22 or require_r23
    require_r21 = require_r21 or require_r22
    require_r20 = require_r20 or require_r21
    require_r19 = require_r19 or require_r20
    require_r18 = require_r18 or require_r19
    require_r17 = require_r17 or require_r18
    require_r16 = require_r16 or require_r17
    require_r15 = require_r15 or require_r16
    require_r14 = require_r14 or require_r15
    require_r13 = require_r13 or require_r14
    require_r12 = require_r12 or require_r13
    report = json.loads(report_path.read_text(encoding="utf-8"))
    stamp = report.get("timestamp_utc", "")
    require(bool(STAMP.fullmatch(stamp)) and report_path.parent.name == stamp,
            "QA report timestamp does not match its run directory")
    require(report.get("status") == "pass", "The selected QA report is not green")
    cases = report.get("cases", {})
    if require_extended or require_r4 or require_r5 or require_r6 or require_r7 or require_r8 or require_r9 or require_r10 or require_r11 or require_r12:
        require(report.get("extended") is True, "Run Python QA with --extended to stage this version")
    required = CORE_CASES + EXTENDED_CASES if require_extended or require_r4 or require_r5 or require_r6 or require_r7 or require_r8 or require_r9 or require_r10 or require_r11 or require_r12 else CORE_CASES
    if require_r4 or require_r5 or require_r6 or require_r7 or require_r8 or require_r9 or require_r10 or require_r11 or require_r12:
        require(report.get("round4") is True, "Run Python QA with --round4 to stage this version")
        required += tuple(case for case in R4_CASES if not (require_r12 and case == "save-migration-v1-v2"))
    if require_r5 or require_r6 or require_r7 or require_r8 or require_r9 or require_r10 or require_r11 or require_r12:
        require(report.get("round5") is True, "Run Python QA with --round5 to stage this version")
        required += R5_CASES
    if require_r6 or require_r7 or require_r8 or require_r9 or require_r10 or require_r11 or require_r12:
        require(report.get("round6") is True, "Run Python QA with --round6 to stage this version")
        required += R6_CASES
    if require_r7 or require_r8 or require_r9 or require_r10 or require_r11 or require_r12:
        require(report.get("round7") is True, "Run Python QA with --round7 to stage this version")
        required += R7_CASES
    if require_r8 or require_r9 or require_r10 or require_r11 or require_r12:
        require(report.get("round8") is True, "Run Python QA with --round8 to stage this version")
        required += R8_CASES
    if require_r9 or require_r10 or require_r11 or require_r12:
        require(report.get("round9") is True, "Run Python QA with --round9 to stage this version")
        required += R9_CASES
    if require_r10 or require_r11 or require_r12:
        require(report.get("round10") is True and report.get("graphics_requested") is True,
                "R10 package requires a full graphical --round10 report, not headless fallback")
        required += R10_CASES
    if require_r11 or require_r12:
        require(report.get("round11") is True, "Run Python QA with --round11 to stage this version")
        required += R11_CASES
    progress_schema = 5 if require_r20 else (4 if require_r18 else 3)
    options_schema = 3 if require_r24 else 2
    if require_r12:
        require(report.get("round12") is True and report.get("expected_progress_schema") == progress_schema,
                f"Legacy migration gates require full --round12 QA with V{progress_schema} records")
        required += tuple(case for case in R12_CASES if not (require_r18 and case.startswith("save-migration")))
    if require_r13:
        require(report.get("round13") is True and report.get("expected_options_schema") == options_schema,
                f"Persisted hotbar requires full --round13 QA with options schema {options_schema}")
        required += R13_CASES
    if require_r14:
        require(report.get("round14") is True and report.get("expected_progress_schema") == progress_schema,
                f"Named profiles require the full matrix with progress schema {progress_schema}")
        required += R14_CASES
    if require_r15:
        require(report.get("round15") is True and report.get("expected_options_schema") == options_schema,
                f"Vietnamese guide requires all views with options V{options_schema}")
        required += R15_CASES
    if require_r16:
        require(report.get("round16") is True, "R16 requires all isolated Photo Studio cases to pass")
        required += R16_CASES
    if require_r17:
        require(report.get("round17") is True, "R17 requires Festival timing, replay, and both sizes")
        required += R17_CASES
    if require_r18:
        require(report.get("round18") is True and cases.get("gameplay", {}).get("courier_rules_checks") == 12,
                "R18 requires the full V4/Courier matrix and headless rule coverage")
        required += tuple(case for case in R18_CASES if not (require_r20 and case.startswith("save-migration")))
    if require_r19:
        details = cases.get("gameplay", {}).get("walking_route_checks")
        require(report.get("round19") is True and details == {"solver": 8, "market": 5, "transient_save": 18},
                "R19 requires the complete route solver, market and V4 transience checks")
        required += R19_CASES
    if require_r20:
        require(report.get("round20") is True and cases.get("gameplay", {}).get("farm_chest_checks") == 19,
                "R20 requires the V5 farmhouse chest, named profile migration and all transfer checks")
        required += R20_CASES
    if require_r21:
        pure = cases.get("gameplay", {}).get("focus_assist_checks")
        require(report.get("round21") is True and pure == {"farm": 7, "town": 6, "labels": 26, "v5_transience": 12},
                "R21 requires complete focus reach, labels, transient V5 and replay evidence")
        required += R21_CASES
    if require_r22:
        require(all(cases.get(key, {}).get("paced_backend") in ("win32-highres", "raylib-cap")
                    for key in ("paced-1920x1080", "paced-long-1920x1080")),
                "R22+ requires the actual selected pace backend at both unchanged paced gates")
        view = cases.get("gameplay", {}).get("scenery_view_checks")
        require(report.get("round22") is True and view == {"bounds_and_fallback": 26, "farm": 6, "town": 4, "quest_independence": 7},
                "R22 requires full scenery guard and both native-level parity cases")
        require(all(cases.get(label, {}).get("same_decoded_pixels_per_pair") is True for label in R22_CASES),
                "R22 requires independent exact decoded-pixel equality for all view pairs")
        required += R22_CASES
    if require_r23:
        care = cases.get("gameplay", {}).get("animal_care_checks")
        require(report.get("round23") is True and care == {"status": 8, "trade_stock": 10, "guide": 9, "v5_transience": 13},
                "R23 requires exact care forecast, real stock constraints, directions and V5 transience")
        required += R23_CASES
    if require_r24:
        require(report.get("round24") is True and report.get("expected_progress_schema") == 5 and
                report.get("expected_options_schema") == 3 and
                cases.get("localized-ui-replay", {}).get("options_version") == 3,
                "R24 requires V3 language preferences separate from unchanged V5 gameplay schema")
        required += R24_CASES
    if require_r25:
        practice = cases.get("gameplay", {}).get("practice_logic_checks")
        require(report.get("round25") is True and practice == {"field": 5, "market": 5, "rest": 5} and
                cases.get("practice-safety", {}).get("fixture_bytes_unchanged") is True,
                "R25 requires real mechanics and exact isolation across all practices")
        required += R25_CASES
    if require_r26:
        controls = cases.get("gameplay", {}).get("controls_reference_checks")
        require(report.get("round26") is True and controls == {"farm": 4, "town": 6, "navigation": 12, "save": 20},
                "R26 requires complete Controls reference layout and blocked action coverage")
        required += R26_CASES
    if require_r27:
        mutex = cases.get("windows-write-lease", {})
        require(report.get("round27") is True and mutex.get("real_windows_sibling_contention") is True and
                mutex.get("busy_preserved_primary_and_preferences") is True and mutex.get("prior_backup_byte_identical") is True,
                "R27 requires real Win32 sibling contention evidence and byte-preserving busy/fresh-write assertions")
        required += R27_CASES
    if require_r28:
        groups = {k: 4 for k in ("farm", "town", "guide", "save", "view")}
        require(report.get("round28") is True and cases.get("cross-system-replay-matrix", {}).get("checks_per_group") == groups and
                cases.get("gameplay", {}).get("replay_matrix_groups") == groups,
                "R28 requires exact cross-system matrix labels both standalone and in clean gameplay tests")
        required += R28_CASES
    if require_r29:
        window = cases.get("window-pause-rules", {})
        require(report.get("round29") is True and window.get("reported_passes") == 39 and
                window.get("guard_groups") == {"core": 9, "farm": 3, "trade": 7, "guide": 3, "save_and_options": 14, "layout": 3} and
                window.get("accepted_opt_out_flag") is True,
                "R29 requires cross-feature window pause rules, opt-out parsing and both capture sizes")
        required += R29_CASES
    if require_r30:
        action = cases.get("gameplay", {}).get("focus_precision_checks")
        require(report.get("round30") is True and action == {"farm": 8, "town": 4, "state": 16, "guide": 3} and
                all(cases.get(k, {}).get("single_focus_marker") is True for k in R30_CASES[1:]),
                "R30 requires exact selected actions and evidence of a single visible Focus cue at both sizes")
        required += R30_CASES
    if require_r31:
        frames = cases.get("controller-chord-matrix", {})
        require(report.get("round31") is True and frames.get("reported_passes") == 20 and
                frames.get("checks_per_group") == {k: 4 for k in ("farm", "town", "nav", "save", "view")} and
                frames.get("physical_controller_verified") is False,
                "R31 requires complete simulated controller chords, without a physical hardware claim")
        required += R31_CASES
    if require_r32:
        names = cases.get("profile-catalog-names", {})
        require(report.get("round32") is True and names.get("real_windows_junction_rejected") is True and
                names.get("all_fixture_bytes_preserved") is True and
                cases.get("gameplay", {}).get("profile_picker_checks") == {"slug": 6, "choice": 6, "copy": 13},
                "R32 requires native safe bounded profile directory, independent picker and rejected conflicting flags")
        required += R32_CASES
    if require_r33:
        projection = cases.get("save-review-projection", {})
        replay = cases.get("save-review-native", {})
        require(report.get("round33") is True and projection.get("reported_passes") == 17 and
                projection.get("native_window") is False and replay.get("reported_passes") == 6 and
                replay.get("native_window") is True and
                all(c.get("unexpected_files_created") == 0 for c in (projection, replay)) and
                all(set(cases.get(key, {}).get("images", {})) ==
                    {"qa-review-compare.png", "qa-review-missing.png", "qa-review-demo.png"}
                    for key in R33_CASES[2:]),
                "R33 requires exact headless and native read-only checks and both comparison panel sizes")
        required += R33_CASES
    if require_r34:
        diagnostic = cases.get("pace-diagnostic-headless", {})
        require(report.get("round34") is True and diagnostic.get("pure_suites") == 4 and
                all(diagnostic.get(key) is True for key in
                    ("verified_only", "tampered_binary_rejected", "failed_control_rejected")) and
                diagnostic.get("native_samples") == 0 and diagnostic.get("release_gate_substitute") is False,
                "R34 requires pure and verify-only diagnostic evidence; it does not replace real paced gates")
        required += R34_CASES
    if require_r35:
        timer = cases.get("frame-pacer-headless", {})
        require(report.get("round35") is True and timer.get("reported_passes") == 14 and
                timer.get("native_window") is False and timer.get("unexpected_files_created") == 0 and
                all(cases.get(key, {}).get("paced_backend") in ("win32-highres", "raylib-cap")
                    for key in R35_CASES[1:]),
                "R35 requires actual backend telemetry in both paced cases and exact headless pacing checks")
        required += R35_CASES
    if require_r36:
        release = cases.get("git-release-pure-headless", {})
        checks = release.get("allowlist_assertions")
        require(report.get("round36") is True and
                release.get("pure_suites") == ["scope", "state", "audit", "receipt"] and type(checks) is int and checks >= 50 and
                release.get("actual_git_rehearsal") is False and release.get("push_verified_by_this_case") is False and
                release.get("unexpected_files_created") == 0,
                "R36 requires four pure release tool suites; this case does not certify an actual push")
        required += R36_CASES
    if require_r37:
        doc = cases.get("quick-guide-utf8", {})
        replay = cases.get("guide-shortcuts-native", {})
        require(report.get("round37") is True and doc.get("sections") == 5 and doc.get("utf8_strict") is True and
                doc.get("readme_sha256") == report.get("readme_sha256") and
                doc.get("map_clears_pin_and_world_opens_calendar_documented") is True and
                replay.get("reported_passes") == 4 and replay.get("native_window") is True and
                replay.get("unexpected_files_created") == 0,
                "R37 requires the exact verified UTF-8 guide in the ZIP and matching native key behavior")
        required += R37_CASES
    if require_r38:
        click = cases.get("mouse-click-matrix", {})
        require(report.get("round38") is True and click.get("reported_passes") == 20 and
                click.get("checks_per_group") == {k: 4 for k in ("farm", "town", "guide", "save", "view")} and
                click.get("graphics_initialized") is True and click.get("simulated_mouse_frames") is True and
                click.get("physical_mouse_verified") is False and click.get("unexpected_files_created") == 0,
                "R38 requires 20 exact native simulated mouse checks without extra game files")
        required += R38_CASES
    if require_r39:
        replay = cases.get("market-outlook-native", {})
        require(report.get("round39") is True and cases.get("gameplay", {}).get("market_outlook_checks") ==
                {"model": 5, "crop": 5, "copy": 2, "transient": 11} and replay.get("reported_passes") == 6 and
                replay.get("native_window") is True and replay.get("unexpected_files_created") == 0 and
                all(set(cases.get(key, {}).get("images", {})) ==
                    {"qa-outlook-harvest.png", "qa-outlook-season.png", "qa-outlook-livestock.png"} for key in R39_CASES[1:]),
                "R39 requires complete real quote rules, native no-write behavior and all six PNGs")
        required += R39_CASES
    if require_r40:
        locale = cases.get("secondary-vietnamese-headless", {})
        require(report.get("round40") is True and locale.get("reported_passes") == 34 and
                locale.get("label_multiset_matches") is True and locale.get("native_window") is False and
                locale.get("unexpected_files_created") == 0 and
                all(set(cases.get(key, {}).get("images", {})) == {"qa-vi-chest.png", "qa-vi-care.png",
                    "qa-vi-controls.png", "qa-vi-save-compare.png", "qa-vi-outlook.png"} for key in R40_CASES[1:]),
                "R40 requires exact secondary Vietnamese panel logic and both PNG sets")
        required += R40_CASES
    if require_r41:
        idle = cases.get("idle-pacer-headless", {})
        require(report.get("round41") is True and idle.get("reported_passes") == 16 and
                idle.get("label_multiset_matches") is True and idle.get("native_window") is False and
                idle.get("unexpected_files_created") == 0,
                "R41 requires idle pacing rules without weakening either actual 60 Hz benchmark")
        required += R41_CASES
    if require_r42:
        locale = cases.get("start-vietnamese-headless", {})
        require(report.get("round42") is True and locale.get("reported_passes") == 23 and
                locale.get("label_multiset_matches") is True and locale.get("native_window") is False and
                locale.get("unexpected_files_created") == 0 and
                all(set(cases.get(key, {}).get("images", {})) == {"qa-vi-lesson.png", "qa-vi-order.png",
                    "qa-vi-festival.png", "qa-vi-health.png", "qa-vi-picker.png"} for key in R42_CASES[1:]),
                "R42 requires exact Vietnamese start rules and all ten independently verified frames")
        required += R42_CASES
    if require_r43:
        extra = cases.get("panel-pins-headless", {})
        replay = cases.get("panel-pins-native", {})
        require(report.get("round43") is True and extra.get("reported_passes") == 18 and
                extra.get("label_multiset_matches") is True and extra.get("native_window") is False and
                replay.get("reported_passes") == 5 and replay.get("native_window") is True and
                all(c.get("unexpected_files_created") == 0 for c in (extra, replay)) and
                all(set(cases.get(key, {}).get("images", {})) == {'qa-pin-pantry.png', 'qa-pin-orders.png', 'qa-pin-care.png'} for key in R43_CASES[2:]),
                "R43 requires panel-pins exact pure/native coverage plus both screenshot sizes")
        required += R43_CASES
    if require_r44:
        extra = cases.get("chest-review-headless", {})
        replay = cases.get("chest-review-native", {})
        require(report.get("round44") is True and extra.get("reported_passes") == 24 and
                extra.get("label_multiset_matches") is True and extra.get("native_window") is False and
                replay.get("reported_passes") == 6 and replay.get("native_window") is True and
                all(c.get("unexpected_files_created") == 0 for c in (extra, replay)) and
                all(set(cases.get(key, {}).get("images", {})) == {'qa-chest-warning.png', 'qa-chest-warning-confirm.png'} for key in R44_CASES[2:]),
                "R44 requires chest-review exact pure/native coverage plus both screenshot sizes")
        required += R44_CASES
    if require_r45:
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
    if require_r46:
        extra = cases.get("bag-search-headless", {})
        replay = cases.get("bag-search-native", {})
        require(report.get("round46") is True and extra.get("reported_passes") == 25 and
                extra.get("label_multiset_matches") is True and extra.get("native_window") is False and
                replay.get("reported_passes") == 7 and replay.get("native_window") is True and
                all(c.get("unexpected_files_created") == 0 for c in (extra, replay)) and
                all(set(cases.get(key, {}).get("images", {})) == {'qa-bag-search-results.png', 'qa-bag-search-highlighted.png', 'qa-bag-search-empty.png'} for key in R46_CASES[2:]),
                "R46 requires bag-search exact pure/native coverage plus both screenshot sizes")
        required += R46_CASES
    if require_r47:
        validate_large_guide_evidence(report, report_path.parent)
        required += R47_CASES
    if require_r48:
        journal = cases.get("journal-summary-headless", {})
        replay = cases.get("journal-summary-native", {})
        require(report.get("round48") is True and journal.get("reported_passes") == 28 and
                journal.get("label_multiset_matches") is True and journal.get("native_window") is False and
                journal.get("completion_marker") == "PASS: journal summary pure" and
                replay.get("reported_passes") == 9 and replay.get("native_window") is True and
                all(case.get("unexpected_files_created") == 0 for case in (journal,replay)) and
                all(set(cases.get(key, {}).get("images", {})) ==
                    {"qa-journal-summary-today.png", "qa-journal-summary-yesterday.png", "qa-journal-summary-empty.png"}
                    for key in R48_CASES[2:]),
                "R48 requires exact Daybook summary and mouse replay evidence with no game files")
        required += R48_CASES
    if require_r49:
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
    if require_r50:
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
            child = run_tracked(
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


def package(report_path: Path, require_extended: bool, save_manifest: bool, require_r4: bool, require_r5: bool, require_r6: bool, require_r7: bool, require_r8: bool, require_r9: bool, require_r10: bool, require_r11: bool, require_r12: bool, require_r13: bool, require_r14: bool, require_r15: bool, require_r16: bool, require_r17: bool, require_r18: bool, require_r19: bool, require_r20: bool, require_r21: bool, require_r22: bool, require_r23: bool, require_r24: bool, require_r25: bool, require_r26: bool, require_r27: bool, require_r28: bool, require_r29: bool, require_r30: bool, require_r31: bool, require_r32: bool, require_r33: bool, require_r34: bool, require_r35: bool, require_r36: bool, require_r37: bool, require_r38: bool, require_r39: bool, require_r40: bool, require_r41: bool, require_r42: bool, require_r43: bool, require_r44: bool, require_r45: bool, require_r46: bool, require_r47: bool, require_r48: bool, require_r49: bool, require_r50: bool) -> tuple[Path, str, str]:
    report, executable, readme, binary_hash = load_inputs(report_path, require_extended, require_r4, require_r5, require_r6, require_r7, require_r8, require_r9, require_r10, require_r11, require_r12, require_r13, require_r14, require_r15, require_r16, require_r17, require_r18, require_r19, require_r20, require_r21, require_r22, require_r23, require_r24, require_r25, require_r26, require_r27, require_r28, require_r29, require_r30, require_r31, require_r32, require_r33, require_r34, require_r35, require_r36, require_r37, require_r38, require_r39, require_r40, require_r41, require_r42, require_r43, require_r44, require_r45, require_r46, require_r47, require_r48, require_r49, require_r50)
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
        if require_r8 or require_r9 or require_r10 or require_r11 or require_r12 or require_r13 or require_r14 or require_r15 or require_r16 or require_r17 or require_r18 or require_r19 or require_r20 or require_r21 or require_r22 or require_r23 or require_r24 or require_r25 or require_r26 or require_r27 or require_r28 or require_r29 or require_r30 or require_r31 or require_r32 or require_r33 or require_r34 or require_r35 or require_r36 or require_r37 or require_r38 or require_r39 or require_r40 or require_r41 or require_r42 or require_r43 or require_r44 or require_r45 or require_r46 or require_r47 or require_r48 or require_r49 or require_r50:
            version = ("0.50.0" if require_r50 else "0.49.0" if require_r49 else "0.48.0" if require_r48 else "0.47.0" if require_r47 else "0.46.0" if require_r46 else "0.45.0" if require_r45 else "0.44.0" if require_r44 else "0.43.0" if require_r43 else "0.42.0" if require_r42 else "0.41.0" if require_r41 else "0.40.0" if require_r40 else "0.39.0" if require_r39 else "0.38.0" if require_r38 else "0.37.0" if require_r37 else "0.36.0" if require_r36 else "0.35.0" if require_r35 else "0.34.0" if require_r34 else "0.33.0" if require_r33 else "0.32.0" if require_r32 else "0.31.0" if require_r31 else "0.30.0" if require_r30 else "0.29.0" if require_r29 else "0.28.0" if require_r28 else "0.27.0" if require_r27 else "0.26.0" if require_r26 else "0.25.0" if require_r25 else "0.24.0" if require_r24 else "0.23.0" if require_r23 else "0.22.0" if require_r22 else "0.21.0" if require_r21 else "0.20.0" if require_r20 else "0.19.0" if require_r19 else "0.18.0" if require_r18 else "0.17.0" if require_r17 else "0.16.0" if require_r16 else "0.15.0" if require_r15 else "0.14.0" if require_r14 else "0.13.0" if require_r13 else "0.12.0" if require_r12 else "0.11.0" if require_r11 else
                       "0.10.0" if require_r10 else "0.9.0" if require_r9 else "0.8.0")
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
            "qa_round10": bool(report.get("round10")),
            "qa_round11": bool(report.get("round11")),
            "qa_round12": bool(report.get("round12")),
            "qa_round13": bool(report.get("round13")),
            "qa_round14": bool(report.get("round14")),
            "qa_round15": bool(report.get("round15")),
            "qa_round16": bool(report.get("round16")),
            "qa_round17": bool(report.get("round17")),
            "qa_round18": bool(report.get("round18")),
            "qa_round19": bool(report.get("round19")),
            "qa_round20": bool(report.get("round20")),
            "qa_round21": bool(report.get("round21")),
            "qa_round22": bool(report.get("round22")),
            "qa_round23": bool(report.get("round23")),
            "qa_round24": bool(report.get("round24")),
            "qa_round25": bool(report.get("round25")),
            "qa_round26": bool(report.get("round26")),
            "qa_round27": bool(report.get("round27")),
            "qa_round28": bool(report.get("round28")),
            "qa_round29": bool(report.get("round29")),
            "qa_round30": bool(report.get("round30")),
            "qa_round31": bool(report.get("round31")),
            "qa_round32": bool(report.get("round32")),
            "qa_round33": bool(report.get("round33")),
            "qa_round34": bool(report.get("round34")),
            "qa_round35": bool(report.get("round35")),
            "qa_round36": bool(report.get("round36")),
            "qa_round37": bool(report.get("round37")),
            "qa_round38": bool(report.get("round38")),
            "qa_round39": bool(report.get("round39")),
            "qa_round40": bool(report.get("round40")),
            "qa_round41": bool(report.get("round41")),
            "qa_round42": bool(report.get("round42")),
            "qa_round43": bool(report.get("round43")),
            "qa_round44": bool(report.get("round44")),
            "qa_round45": bool(report.get("round45")),
            "qa_round46": bool(report.get("round46")),
            "qa_round47": bool(report.get("round47")),
            "qa_round48": bool(report.get("round48")),
            "qa_round49": bool(report.get("round49")),
            "qa_round50": bool(report.get("round50")),
            "options_schema": report.get("expected_options_schema"),
            "progress_schema": report.get("expected_progress_schema"),
            "release_version": smoke["version"] if smoke else None,
            "clean_room_smoke": smoke,
            "qa_cases_passed": sum(case.get("status") == "pass" for case in cases.values()),
            "qa_passed_case_names": sorted(name for name, case in cases.items() if case.get("status") == "pass"),
            "qa_report": f"qa-results/{stamp}/report.json",
            "qa_report_sha256": sha256((ROOT / "qa-results" / stamp / "report.json").read_bytes()),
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
    parser.add_argument("--require-r10", action="store_true", help="Require calendar, save health, lighting and clean-room 0.10.0")
    parser.add_argument("--require-r11", action="store_true", help="Require comfort, JSON preferences, contrast and clean-room 0.11.0")
    parser.add_argument("--require-r12", action="store_true", help="Require artisan UI, V1 and V2 migrations, and clean-room 0.12.0")
    parser.add_argument("--require-r50", action="store_true", help="Require RGBA reference/optimized parity and clean-room 0.50.0")
    parser.add_argument("--require-r49", action="store_true", help="Require actual read-only modal close and clean-room 0.49.0")
    parser.add_argument("--require-r48", action="store_true", help="Require verified Daybook summary and clean-room 0.48.0")
    parser.add_argument("--require-r47", action="store_true", help="Require vi-guide-large verification and clean-room 0.47.0")
    parser.add_argument("--require-r46", action="store_true", help="Require bag-search verification and clean-room 0.46.0")
    parser.add_argument("--require-r45", action="store_true", help="Require studio-weather verification and clean-room 0.45.0")
    parser.add_argument("--require-r44", action="store_true", help="Require chest-review verification and clean-room 0.44.0")
    parser.add_argument("--require-r43", action="store_true", help="Require panel-pins verification and clean-room 0.43.0")
    parser.add_argument("--require-r42", action="store_true", help="Require verified Vietnamese start panels and clean-room 0.42.0")
    parser.add_argument("--require-r41", action="store_true", help="Require R41 evidence and clean-room 0.41.0")
    parser.add_argument("--require-r40", action="store_true", help="Require R40 evidence and clean-room 0.40.0")
    parser.add_argument("--require-r39", action="store_true", help="Require R39 evidence and clean-room 0.39.0")
    parser.add_argument("--require-r38", action="store_true", help="Require R38 evidence and clean-room 0.38.0")
    parser.add_argument("--require-r37", action="store_true", help="Require exact verified Vietnamese guide and clean-room 0.37.0")
    parser.add_argument("--require-r36", action="store_true", help="Require pure Git release tool cases and clean-room 0.36.0")
    parser.add_argument("--require-r35", action="store_true", help="Require actual pacing backend telemetry and clean-room 0.35.0")
    parser.add_argument("--require-r34", action="store_true", help="Require paired diagnostic self-tests and clean-room 0.34.0")
    parser.add_argument("--require-r33", action="store_true", help="Require read-only save comparison and clean-room 0.33.0")
    parser.add_argument("--require-r32", action="store_true", help="Require safe name-only profile selection and clean-room 0.32.0")
    parser.add_argument("--require-r31", action="store_true", help="Require simulated controller chord matrix and clean-room 0.31.0")
    parser.add_argument("--require-r30", action="store_true", help="Require single-cue Focus validation and clean-room 0.30.0")
    parser.add_argument("--require-r29", action="store_true", help="Require focus-pause validation and clean-room 0.29.0")
    parser.add_argument("--require-r28", action="store_true", help="Require cross-system replay matrix and clean-room 0.28.0")
    parser.add_argument("--require-r27", action="store_true", help="Require real Windows write lease and clean-room 0.27.0")
    parser.add_argument("--require-r26", action="store_true", help="Require Controls reference validation and clean-room 0.26.0")
    parser.add_argument("--require-r25", action="store_true", help="Require isolated practice validation and clean-room 0.25.0")
    parser.add_argument("--require-r24", action="store_true", help="Require localized UI and exact V3 preferences and clean-room 0.24.0")
    parser.add_argument("--require-r23", action="store_true", help="Require Animal Care validation and clean-room 0.23.0")
    parser.add_argument("--require-r22", action="store_true", help="Require exact scenery pixel parity and clean-room 0.22.0")
    parser.add_argument("--require-r21", action="store_true", help="Require Focus Assist validation and clean-room 0.21.0")
    parser.add_argument("--require-r20", action="store_true", help="Require V5 chest validation and clean-room 0.20.0")
    parser.add_argument("--require-r19", action="store_true", help="Require walking route validation and clean-room 0.19.0")
    parser.add_argument("--require-r18", action="store_true", help="Require courier order persistence and clean-room 0.18.0")
    parser.add_argument("--require-r17", action="store_true", help="Require seasonal festival and clean-room 0.17.0")
    parser.add_argument("--require-r16", action="store_true", help="Require Photo Studio and clean-room 0.16.0")
    parser.add_argument("--require-r15", action="store_true", help="Require Vietnamese guide and clean-room 0.15.0")
    parser.add_argument("--require-r14", action="store_true", help="Require isolated named profiles and clean-room 0.14.0")
    parser.add_argument("--require-r13", action="store_true", help="Require custom hotbar, options schema 2, and clean-room 0.13.0")
    parser.add_argument("--manifest", action="store_true",
                        help="Write a separate JSON checksum manifest, never included in the ZIP")
    args = parser.parse_args()
    try:
        archive, binary, zipped = package(args.report, args.require_extended, args.manifest, args.require_r4, args.require_r5, args.require_r6, args.require_r7, args.require_r8, args.require_r9, args.require_r10, args.require_r11, args.require_r12, args.require_r13, args.require_r14, args.require_r15, args.require_r16, args.require_r17, args.require_r18, args.require_r19, args.require_r20, args.require_r21, args.require_r22, args.require_r23, args.require_r24, args.require_r25, args.require_r26, args.require_r27, args.require_r28, args.require_r29, args.require_r30, args.require_r31, args.require_r32, args.require_r33, args.require_r34, args.require_r35, args.require_r36, args.require_r37, args.require_r38, args.require_r39, args.require_r40, args.require_r41, args.require_r42, args.require_r43, args.require_r44, args.require_r45, args.require_r46, args.require_r47, args.require_r48, args.require_r49, args.require_r50)
    except (OSError, ValueError, KeyError, TypeError, PackagingError, zipfile.BadZipFile) as exc:
        print(f"FAIL package: {exc}", file=sys.stderr)
        return 1
    print(f"STAGED {archive.relative_to(ROOT)}")
    print(f"EXE_SHA256={binary}")
    print(f"ZIP_SHA256={zipped}")
    return 0


if __name__ == "__main__":
    raise SystemExit(guarded(ROOT, main))

