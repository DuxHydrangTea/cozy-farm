"""Fixture-only combined native flows; this diagnostic never certifies a release."""
from __future__ import annotations

import json
import math
import re
import zipfile
from dataclasses import asdict
from pathlib import Path

import package as release

SIZE = (960, 600)
TOWN_IMAGES = ("qa-e2e-errand-plan.png", "qa-e2e-errand-dawn.png")
STUDIO_IMAGES = ("qa-e2e-small-display-vi.png", "qa-e2e-small-display-en.png", "qa-e2e-studio-clean.png",
                 "qa-e2e-studio-receipt-vi.png", "qa-e2e-studio-receipt-en.png")
PHOTO_PATTERN = re.compile(r"screenshots/cozy-photo-day000004-farm-studio-[A-Za-z0-9_-]+\.png")
RECOVERY_NAME = "profiles/cozy-qa-recovery.json"
TOWN_STAGES = (("errand-plan", "Farm", 2), ("errand-market", "Town", 2),
               ("errand-seeds", "Town", 2), ("errand-dawn", "Farm", 3))
STUDIO_STAGES = (("studio-toggle", "Farm", 4), ("studio-fresh-capture", "Farm", 4))


def verify_native_stages(text: str, stages: list[dict], *, studio: bool) -> None:
    expected = STUDIO_STAGES if studio else TOWN_STAGES
    # Refuse extra malformed stage lines rather than ignoring them during parse.
    count = sum(line.startswith("PLAYTEST_STAGE ") for line in text.splitlines())
    if len(stages) != len(expected) or count != len(expected):
        raise ValueError("Combined workflow checkpoint count differs from the contract")
    prior = 0.0
    for row, (name, area, day) in zip(stages, expected):
        if (row.get("id"), row.get("mode"), row.get("area"), row.get("day"), row.get("viewport")) != (
                name, "keyboard", area, day, list(SIZE)):
            raise ValueError(f"{name}: wrong checkpoint identity, input mode, area, day or viewport")
        elapsed = row.get("elapsed_game_seconds")
        if type(elapsed) not in (int, float) or not math.isfinite(elapsed) or elapsed < prior:
            raise ValueError(f"{name}: unexpected elapsed game time")
        prior = elapsed


def fixture(ctx, work: Path, *, stored_vi: bool | None = None) -> None:
    (work / ctx.SMOKE_MARKER_NAME).write_bytes(ctx.SMOKE_MARKER_BYTES)
    if stored_vi is not None:
        (work / "cozy-options.json").write_text(json.dumps({
            "version": 3, "preferences": {
                "reduced_motion": False, "overview": False, "high_contrast": True,
                "diagnostics": False, "bar_custom": False, "bar_layout": [0] * 9,
                "vietnamese_ui": stored_vi,
            }
        }), encoding="utf-8")


def run_native(ctx, executable: Path, work: Path, timeout: float, flag: str,
               *extra: str, log: str = "runtime.log") -> tuple[str, int]:
    width, height = SIZE
    text, _ = ctx.run_logged([str(executable), flag, f"--width={width}",
                              f"--height={height}", *extra], work, work / log, timeout)
    checks = len(ctx.PASS_LINE.findall(text))
    if not ctx.PASS_MARKER.search(text) or checks <= 0:
        raise ctx.QAFailure(f"Missing assertions or completion marker in {log}")
    return text, checks


def verify_files(ctx, work: Path, expected: set[str], allowed: re.Pattern | None = None) -> set[str]:
    try:
        paths = ctx.playtest_relative_tree(work)
    except ValueError as exc:
        raise ctx.QAFailure(str(exc)) from exc
    optional = {p for p in paths if allowed and allowed.fullmatch(p)}
    if paths != expected | optional:
        raise ctx.QAFailure("Combined workflow emitted unexpected or omitted expected files: "
                            + ", ".join(sorted((expected | optional) ^ paths)))
    return optional


def visual_case(ctx, exe: Path, work: Path, timeout: float, *, studio: bool) -> dict:
    fixture(ctx, work)
    names = STUDIO_IMAGES if studio else TOWN_IMAGES
    flag = "--test-e2e-studio" if studio else "--test-e2e-town"
    text, checks = run_native(ctx, exe, work, timeout, flag)
    ctx.verify_viewports(text, SIZE, len(names))
    stages = ctx.playtest_stages_from_log(text)
    try:
        verify_native_stages(text, stages, studio=studio)
    except ValueError as exc:
        raise ctx.QAFailure(str(exc)) from exc
    expected = {ctx.SMOKE_MARKER_NAME, "runtime.log", *names}
    photos = verify_files(ctx, work, expected | ({"screenshots/"} if studio else set()),
                          PHOTO_PATTERN if studio else None)
    images = {name: asdict(ctx.inspect_png(work / name, SIZE)) for name in names}
    if len({v["pixel_sha256"] for v in images.values()}) != len(images):
        raise ctx.QAFailure("Combined workflow rendered duplicate evidence frames")
    detail = {}
    if studio:
        if len(photos) != 1:
            raise ctx.QAFailure("Studio did not create exactly one approved basename")
        photo, = photos
        actual = asdict(ctx.inspect_png(work / photo, SIZE))
        clean = images["qa-e2e-studio-clean.png"]
        if actual["pixel_sha256"] != clean["pixel_sha256"]:
            raise ctx.QAFailure("Export contains Studio UI/receipt or differs from settled clean composition")
        detail = {"exported_photo": photo, "clean_pixels_match_export": True,
                  "focus_transitions": "synthetic", "borderless_toggle": "native"}
    return {"reported_passes": checks, "images": images, "stages": stages, **detail}


def profile_case(ctx, exe: Path, work: Path, timeout: float) -> dict:
    fixture(ctx, work, stored_vi=False)
    opts = (work / "cozy-options.json").read_bytes()
    _, one = run_native(ctx, exe, work, timeout, "--test-e2e-profile")
    related = ("cozy-save.json", RECOVERY_NAME, RECOVERY_NAME + ".bak")
    before = tuple((work / p).read_bytes() for p in related)
    _, two = run_native(ctx, exe, work, timeout, "--test-e2e-reopen",
                        "--profile=qa-recovery", log="reopen.log")
    if (work / "cozy-options.json").read_bytes() != opts or tuple((work / p).read_bytes() for p in related) != before:
        raise ctx.QAFailure("Fresh named reopen wrote generated progress or preferences")
    archives = verify_files(ctx, work, {ctx.SMOKE_MARKER_NAME, "runtime.log", "reopen.log",
                                       "cozy-options.json", "profiles/", *related},
                            re.compile(re.escape(RECOVERY_NAME) + r"\.corrupt-[A-Za-z0-9_-]+\.json"))
    if len(archives) != 1:
        raise ctx.QAFailure("An exact corrupt named archive was not preserved")
    return {"reported_passes": one + two, "separate_process_reopen": True,
            "generated_main_and_preferences_unchanged": True}


def language_case(ctx, exe: Path, work: Path, timeout: float) -> dict:
    total = 0
    paths = []
    for stored in (False, True):
        folder = work / ("stored-vi" if stored else "stored-en")
        folder.mkdir()
        fixture(ctx, folder, stored_vi=stored)
        opts = (folder / "cozy-options.json").read_bytes()
        logs = []
        for language, active in (("vi", True), ("en", False), ("stored", stored)):
            flags = () if language == "stored" else (f"--lang={language}",)
            log = f"{language}.log"
            text, count = run_native(ctx, exe, folder, timeout, "--test-e2e-language", *flags, log=log)
            label = f"E2E_LANGUAGE active={str(active).lower()} stored={str(stored).lower()}"
            if label not in text.splitlines() or (folder / "cozy-options.json").read_bytes() != opts:
                raise ctx.QAFailure("Temporary launch language unexpectedly changed the stored preference")
            total += count
            logs.append(log)
        verify_files(ctx, folder, {ctx.SMOKE_MARKER_NAME, "cozy-options.json", "cozy-save.json", *logs})
        paths.append(folder.name)
    return {"reported_passes": total, "launches": 6, "generated_settings_fixtures": paths}


def clean_room_case(ctx, exe: Path, work: Path, timeout: float) -> dict:
    version_log = work / "version.log"
    version_out, _ = ctx.run_logged([str(exe), "--version"], work, version_log, timeout)
    matched = re.fullmatch(r"Cozy Hollow Farm (0\.\d+\.0)", version_out.strip())
    if not matched:
        raise ctx.QAFailure("Unexpected candidate version in synthetic launch")
    # Not a staged distributable. Reuse the real ZIP verification contract on
    # this throwaway archive, containing only the fixture executable and stub docs.
    archive = work / "fixture-not-a-release.zip"
    doc = b"Generated smoke fixture only; not shipping documentation.\n"
    with zipfile.ZipFile(archive, "x") as bundle:
        bundle.write(exe, release.NAME)
        bundle.writestr(release.DOC_NAME, doc)
    try:
        return release.clean_room_smoke(archive, work, ctx.executable_digest(exe),
                                        release.sha256(doc), matched[1], require_locale=True)
    except release.PackagingError as exc:
        raise ctx.QAFailure(str(exc)) from exc


def run_bundle(ctx, exe: Path, work: Path, timeout: float) -> dict:
    report = {"scope": "generated-fixture-diagnostic", "release_eligible": False,
              "human_hands_on_verified": False, "physical_controller_verified": False,
              "native_window_restore_verified": False, "cases": {}}
    cases = {
        "town-night": lambda folder: visual_case(ctx, exe, folder, timeout, studio=False),
        "studio-compact": lambda folder: visual_case(ctx, exe, folder, timeout, studio=True),
        "named-recovery": lambda folder: profile_case(ctx, exe, folder, timeout),
        "temporary-language": lambda folder: language_case(ctx, exe, folder, timeout),
        "localized-zip-fixture": lambda folder: clean_room_case(ctx, exe, folder, timeout),
    }
    ok = True
    for name, check in cases.items():
        ok = ctx.output_case(report, name, work / name, check) and ok
    ctx.atomic_json(work / "end-to-end-report.json", report)
    if not ok:
        raise ctx.QAFailure("Combined workflow failed; see end-to-end-report.json for exact case/log")
    return {"end_to_end_report": f"{work.name}/end-to-end-report.json",
            "cases_verified": len(cases),
            "reported_passes": sum(case.get("reported_passes", case.get("gameplay_assertions", 0))
                                   for case in report["cases"].values())}
