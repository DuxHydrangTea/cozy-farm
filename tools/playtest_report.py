"""Evidence schema for scripted playtests. Never attests human interaction."""
from __future__ import annotations

import re
from pathlib import Path

SMOKE_SIZE = (960, 600)
SMOKE_DEFAULT_SECONDS = 90
SMOKE_MIN_SECONDS = 12
SMOKE_MAX_SECONDS = 180
SMOKE_MARKER_NAME = "qa-playtest-synthetic.marker"
SMOKE_MARKER_BYTES = b"cozy-fixture-playtest-v1"

NATIVE_STAGES = {
    "keyboard": ("keyboard-spawn", "keyboard-plant", "keyboard-harvest",
                 "keyboard-market", "keyboard-return", "keyboard-walk-home", "keyboard-dawn"),
    "virtual-pad": ("handover-market-open", "handover-pad-trade", "handover-reconnect",
                    "handover-keyboard-close"),
    "profiles": ("profile-picker", "profile-walk-save"),
}
NATIVE_IMAGES = {
    "keyboard": ("qa-playtest-sown-en.png", "qa-playtest-market-en.png", "qa-playtest-dawn-vi-hc.png"),
    "virtual-pad": ("qa-playtest-market-handover.png",),
    "profiles": ("qa-playtest-picker.png",),
}
R6_STAGE_NOTE = re.compile(r"^PLAYTEST_CAPABILITY r6-handoff=(verified|not-present)\r?$", re.M)

_STAGE_ID = re.compile(
    r"^PLAYTEST_STAGE id=([a-z][a-z-]+) mode=(keyboard|virtual-pad|headless-reload) "
    r"area=(Farm|Town) day=(\d{1,7}) elapsed=([0-9]+\.[0-9]{1,3}) viewport=(\d{1,5})x(\d{1,5})\r?$",
    re.M,
)

MANUAL_CHECKS = (
    ("keyboard", "Use WASD, 2, E, Shift+Enter, and Escape; reach town, sell five, and return without a stuck modal."),
    ("physical-pad", "Use a real pad, disconnect while holding confirm in Market, then reconnect and release before a fresh press. Check for no repeat sale."),
    ("focus", "Switch apps during play; confirm time pauses and that resuming does not also trigger a move or world action."),
    ("minimum-window", "At 960×600, check English and Vietnamese/high contrast for legible Market, HUD, and Farm picker prompts."),
    ("profile-reopen", "In a generated QA folder only, save to a named farm, close and reopen it, then confirm the Main fixture bytes are unchanged."),
)


def stages_from_log(output: str) -> list[dict]:
    return [
        {"id": name, "mode": mode, "area": area, "day": int(day),
         "elapsed_game_seconds": float(elapsed), "viewport": [int(width), int(height)]}
        for name, mode, area, day, elapsed, width, height in _STAGE_ID.findall(output)
    ]


def missing_stages(route: str, observed: list[dict]) -> list[str]:
    wanted = (*NATIVE_STAGES[route], "profile-reopen") if route == "profiles" else NATIVE_STAGES[route]
    ids = {row["id"] for row in observed}
    return [stage for stage in wanted if stage not in ids]


_STAGE_CONTEXT = {
    "keyboard-spawn": ("keyboard", "Farm", 1),
    "keyboard-plant": ("keyboard", "Farm", 1),
    "keyboard-harvest": ("keyboard", "Farm", 1),
    "keyboard-market": ("keyboard", "Farm", 1),
    "keyboard-return": ("keyboard", "Town", 1),
    "keyboard-walk-home": ("keyboard", "Farm", 1),
    "keyboard-dawn": ("keyboard", "Farm", 1),
    "handover-market-open": ("keyboard", "Town", 1),
    "handover-pad-trade": ("virtual-pad", "Town", 1),
    "handover-reconnect": ("virtual-pad", "Town", 1),
    "handover-keyboard-close": ("keyboard", "Town", 1),
    "profile-picker": ("keyboard", "Farm", 1),
    "profile-walk-save": ("keyboard", "Farm", 1),
    "profile-reopen": ("headless-reload", "Farm", 1),
}


def validate_stages(route: str, observed: list[dict], *, reopened: bool = False) -> None:
    wanted = (*NATIVE_STAGES[route], "profile-reopen") if reopened else NATIVE_STAGES[route]
    if tuple(row["id"] for row in observed) != wanted:
        raise ValueError("missing or out-of-order scripted checkpoints")
    prior = 0.0
    for row in observed:
        name = row["id"]
        ui = name != "profile-reopen"
        if (row["mode"], row["area"], row["day"]) != _STAGE_CONTEXT[name]:
            raise ValueError(f"{name}: unexpected input mode, area, or day")
        if row["viewport"] != (list(SMOKE_SIZE) if ui else [0, 0]):
            raise ValueError(f"{name}: unexpected viewport for native or headless stage")
        elapsed = row["elapsed_game_seconds"]
        if (ui and elapsed < prior) or (not ui and elapsed != 0):
            raise ValueError(f"{name}: elapsed game time regressed or a reopen was not fresh")
        prior = elapsed


def manual_checklist() -> list[dict]:
    return [{"id": name, "expected": expectation, "status": "not-run", "required_mode": "human-hands-on"}
            for name, expectation in MANUAL_CHECKS]


def evidence_scope(binary_sha: str) -> dict:
    return {
        "artifact_sha256": binary_sha,
        "native_keyboard": "scripted-in-raylib",
        "gamepad": "virtual-simulated-frames-only",
        "profile_data": "synthetic-generated-only",
        "physical_controller_verified": False,
        "human_hands_on_verified": False,
        "human_visual_review": "not-recorded-by-this-automated-recipe",
        "manual_checklist": manual_checklist(),
    }


def relative_tree(case: Path) -> set[str]:
    """List owned artifacts without following directory symlinks."""
    found = set()
    for path in case.rglob("*"):
        if path.is_symlink() or getattr(path, "is_junction", lambda: False)():
            raise ValueError("playtest generated an unexpected redirect")
        if path.is_file():
            found.add(path.relative_to(case).as_posix())
        elif path.is_dir():
            found.add(path.relative_to(case).as_posix() + "/")
    return found
