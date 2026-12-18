"""Approved synthetic-only regression cases for the R5 object endpoints."""

from __future__ import annotations

import argparse
from collections.abc import Mapping
from pathlib import Path
import tempfile

import qa
from qa_object_art_fixture import GUARD, GUARD_VALUE, Probe, TOP, contains_color, prepare_candidate, read_raster
from qa_object_art_fixture import require_case_inventory, synthesize

VIEW = (960, 600)
BACKGROUND = bytes((24, 33, 40, 255))
CHEST_PATH = "assets/Buildings/House_Decor/Chest_Anim.png"
CHEST_PROBE = Probe(CHEST_PATH, (96, 16), (5, 3, 11, 8), (6, 12, 10, 15), (480, 300))
CHEST_STATES = ("body", "shadow", "offscreen", "contrast")
CHEST_NAMES = {f"qa-chest-view-{state}-{variant}.png" for state in CHEST_STATES for variant in ("full", "culled")}


def prepare_reviewed_candidate(exe: Path, work: Path, request: set[str]) -> tuple[Path, str]:
    inputs, _ = qa.source_inputs()
    _, reviewed = qa.audited_geometry(inputs)
    if not request or not request <= reviewed:
        raise qa.QAFailure("test fixture must use only exact approved local sheets")
    return prepare_candidate(exe, work)


def make_isolated_case(case: Path, inputs: Mapping[str, bytes], receipts: set[str]) -> set[str]:
    case.mkdir(exist_ok=False)
    (case / GUARD).write_bytes(GUARD_VALUE)
    for name, data in inputs.items():
        if not name.startswith("assets/") or ".." in name or not name.endswith(".png"):
            raise qa.QAFailure("invalid synthetic sheet path")
        target = case / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
    return {GUARD, "runtime.log", *inputs.keys(), *receipts}


def native_case(exe: Path, case: Path, flag: str, names: set[str], inputs: Mapping[str, bytes],
                timeout: float, *, count: int | None=None) -> str:
    expected = make_isolated_case(case, inputs, names)
    out, _ = qa.run_logged([str(exe), flag, "--width=960", "--height=600"], case, case/"runtime.log", timeout)
    require_case_inventory(case, expected)
    qa.verify_viewports(out, VIEW, len(names) if count is None else count)
    need_once(out, "QA_HIDDEN_WINDOW_CONFIRMED")
    return out


def need_once(out: str, marker: str) -> None:
    if out.splitlines().count(marker) != 1:
        raise qa.QAFailure(f"missing or duplicate native proof: {marker}")


def compare_chest_view(case: Path, is_sprite: bool) -> dict[str, bytes]:
    result = {}
    for state in CHEST_STATES:
        full = read_raster(case / f"qa-chest-view-{state}-full.png",VIEW)
        culled = read_raster(case / f"qa-chest-view-{state}-culled.png",VIEW)
        if full != culled:
            raise qa.QAFailure(f"chest {state} pixels changed with culling")
        non_blank = sum(full[i:i+4] != BACKGROUND for i in range(0,len(full),4))
        if (non_blank >= 12) != (state != "offscreen"):
            raise qa.QAFailure(f"chest {state} did not prove its visible shadow/body or actual eviction")
        if contains_color(full,TOP) != (is_sprite and state == "body"):
            raise qa.QAFailure(f"chest {state} did not use the expected sprite/contrast/geometry")
        result[state] = full
    return result


def prove_chest_view(exe: Path, work: Path, timeout: float) -> dict:
    local, digest = prepare_reviewed_candidate(exe,work,{CHEST_PATH})
    states = {}
    for is_sprite in (False,True):
        label = "synthetic" if is_sprite else "fallback"
        case = work/label
        sheets = {CHEST_PATH:synthesize(CHEST_PROBE)} if is_sprite else {}
        out = native_case(local,case,"--test-chest-view-hidden",CHEST_NAMES,sheets,timeout)
        need_once(out,f"QA_CHEST_VIEW_LOADED={int(is_sprite)}")
        need_once(out,"QA_CHEST_VIEW_PASS")
        states[label]=compare_chest_view(case,is_sprite)
    fallback,sprite=states["fallback"],states["synthetic"]
    if fallback["body"] == sprite["body"] or fallback["contrast"] != sprite["contrast"] or fallback["shadow"] != sprite["shadow"]:
        raise qa.QAFailure("chest art changed contrast fallback/shadow or failed to change the normal body")
    qa.verify_executable_digest(local,digest)
    return {"resolutions":[list(VIEW)],"art":["geometry","synthetic"],"rgba_equal_pairs":8,
            "partial_shadow_and_offscreen_verified":True,"contrast_uses_fallback":True}


def main() -> int:
    import json

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--exe",required=True,type=Path,help="Locally compiled game candidate")
    parser.add_argument("--timeout",type=float,default=90)
    args=parser.parse_args()
    try:
        with tempfile.TemporaryDirectory(prefix="cozy-r5-chest-view-") as folder:
            print(json.dumps(prove_chest_view(args.exe.resolve(strict=True),Path(folder)/"cases",args.timeout),
                             sort_keys=True))
    except (OSError, ValueError, qa.QAFailure) as exc:
        parser.exit(1,f"Object case failed: {exc}\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
