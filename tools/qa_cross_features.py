"""Native synthetic profiles for cross-feature regressions; never a release gate."""
from __future__ import annotations

from pathlib import Path

from qa_end_to_end import fixture, run_native, verify_files

PROFILE = "profiles/cozy-qa-coupled.json"
REHOMED = "profiles/cozy-qa-rehomed.json"
TERMINAL = "profiles/cozy-qa-terminal.json"
F8_BACKUP = "profiles/cozy-qa-f8-prep.json.bak"
NAMED_FIELDS = {"reload": PROFILE, "rehome": REHOMED, "terminal": TERMINAL}


def prepare(ctx, work: Path) -> None:
    fixture(ctx, work, stored_vi=True)
    (work / "qa-combined-fixture.marker").write_bytes(b"cozy-generated-combined-v1")


def case(ctx, executable: Path, work: Path, timeout: float, mode: str) -> dict:
    prepare(ctx, work)
    settings = work / "cozy-options.json"
    saved_settings = settings.read_bytes()
    _, checks = run_native(ctx, executable, work, timeout, "--test-combined-" + mode)
    expected = {ctx.SMOKE_MARKER_NAME, "qa-combined-fixture.marker", "cozy-options.json", "runtime.log"}
    reopened = mode in ("reload", "rehome")
    if mode in NAMED_FIELDS:
        target = NAMED_FIELDS[mode]
        expected.update(("profiles/", target))
        backup = work / (target + ".bak")
        if backup.is_file():
            expected.add(target + ".bak")
    if mode == "modal-f8":
        expected.update(("profiles/", F8_BACKUP))
    if reopened:
        target = NAMED_FIELDS[mode]
        original = (work / target).read_bytes()
        _, count = run_native(ctx, executable, work, timeout, "--test-combined-" + mode + "-reopen", log="reopen.log")
        checks += count
        expected.add("reopen.log")
        if (work / target).read_bytes() != original:
            raise ctx.QAFailure("Fresh verification process wrote the generated named primary")
    verify_files(ctx, work, expected)
    if settings.read_bytes() != saved_settings:
        raise ctx.QAFailure("Cross-feature replay changed generated preferences")
    return {"assertions": checks, "fresh_process_reopen": reopened,
            "scope": "generated-profile-only", "synthetic_settings_unchanged": True}


def run_bundle(ctx, executable: Path, work: Path, timeout: float) -> dict:
    modes = ("reload", "rehome", "chores", "pouch", "fertilizer", "modal-f8", "terminal")
    report = {"scope": "native-generated-fixtures", "release_eligible": False,
              "human_hands_on_verified": False, "focus_events_synthetic": True, "cases": {}}
    ok = True
    for mode in modes:
        ok = ctx.output_case(report, mode, work / mode,
                             lambda folder, mode=mode: case(ctx, executable, folder, timeout, mode)) and ok
    ctx.atomic_json(work / "combined-report.json", report)
    if not ok:
        raise ctx.QAFailure("Combined fixture coverage incomplete; see combined-report.json")
    return {"combined_report": f"{work.name}/combined-report.json",
            "routes": len(modes),
            "reported_passes": sum(result["assertions"] for result in report["cases"].values())}
