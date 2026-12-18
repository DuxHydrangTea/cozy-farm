"""Extend the legacy object report with individually proven R5 scope, not pack coverage."""

from __future__ import annotations

import argparse
import json
from pathlib import Path
import tempfile

import qa
from qa_object_art_coverage import coverage_report
from qa_object_art_cull import synthetic_culling
from qa_object_art_fixture import synthetic_cases
from qa_r5_object_cases import (CROP_VARIANTS, ICON_CELLS, STRUCTURE_STATES, UI_OBJECT_STATES,
                                prove_crop_sheets, prove_farm_structures, prove_ui_objects)

PROVEN_GROUPS = {
    "trees": ("oak","birch","spruce","fruit"),
    "livestock": ("chicken",),
    "furnishings": ("plaza_bench","farm_chest"),
    "buildings": ("farmhouse","workshop"),
    "icons": tuple(item[0] for item in ICON_CELLS),
    "props": ("plaza_planter_west","plaza_planter_east"),
    "crops": ("wheat","berry","pumpkin","sunflower"),
}
STABLE_R4_SCOPE={"trees","livestock","furnishings"}
EXACT_PROOF = {
    "buildings":{"buildings":list(PROVEN_GROUPS["buildings"]),"furnishings":["chest"],
                 "cases":list(STRUCTURE_STATES),"anchored_native_pixels":True,"contrast_uses_fallback":True},
    "crops":{"verified_crops":list(PROVEN_GROUPS["crops"]),"intentional_geometry_only":["melon"],
             "independent_sheets":["main","lower"],"berry_source_y":96,"red_root_decoy_rejected_y":128,
             "stage_probes_per_image":20,
             "cases":list(CROP_VARIANTS),"anchored_native_pixels":True},
    "ui":{"icons":list(PROVEN_GROUPS["icons"]),"props":list(PROVEN_GROUPS["props"]),
           "unsupported_icon_aliases":False,"tight_vietnamese_caption_unchanged":True,
           "contrast_planters_use_fallback":True,"cases":list(UI_OBJECT_STATES)},
}


def extend_native_coverage(base:dict,structures:dict,crops:dict,ui:dict)->dict:
    for key,result in (("buildings",structures),("crops",crops),("ui",ui)):
        expected=EXACT_PROOF[key] | {"synthetic_only":True}
        if not isinstance(result,dict) or result.keys()!=expected.keys() or any(
            result[k]!=v or type(result[k]) is not type(v) for k,v in expected.items()
        ):
            raise qa.QAFailure(f"missing, repeated or unexpected R5 coverage evidence for {key}")
    if base.get("licensed_pack_used_for_rendering") is not False or base.get("release_eligible") is not False or (
        base.get("scope")!="synthetic_object_art" or not isinstance(base.get("coverage"),list)
    ):
        raise qa.QAFailure("extended coverage requires the verified legacy synthetic matrix")
    rows={}
    for row in base["coverage"]:
        if not isinstance(row,dict) or row.get("group") not in PROVEN_GROUPS or row["group"] in rows:
            raise qa.QAFailure("legacy coverage contains a missing or different group")
        rows[row["group"]]=dict(row)
    if rows.keys()!=PROVEN_GROUPS.keys():
        raise qa.QAFailure("legacy coverage group matrix is incomplete")
    covered="fallback_and_synthetic_sprite_tested"
    for group,row in rows.items():
        expected_state=covered if group in STABLE_R4_SCOPE else "not_tested"
        if row.get("status")!=expected_state:
            raise qa.QAFailure("legacy fallback or synthetic scope cannot substitute for R5 evidence")
        row["status"]=covered
        row["scope_objects"]=list(PROVEN_GROUPS[group])
        if group=="trees":
            row["edge_scope"]=["one_existing_perimeter_canopy"]
        if group=="furnishings":
            row["edge_scope"]=["plaza_bench"]
        if group not in STABLE_R4_SCOPE:
            row["fixture_sources"]=["isolated_no_assets","generated_corrupt_and_wrong_size","generated_valid_rgba"]
        if group=="crops":
            row["intentional_geometry_only"]=["melon"]
            row["berry_source_y"]=96
            row["red_root_decoy_rejected_y"]=128
    return {"scope":"synthetic_object_art_r5","licensed_pack_used_for_rendering":False,
            "release_eligible":False,"covers_unlisted_objects":False,"coverage":list(rows.values())}


def run_coverage(exe:Path, work:Path, timeout:float)->dict:
    work.mkdir(exist_ok=False)
    basic=coverage_report(synthetic_cases(exe,work/"atlas",timeout),synthetic_culling(exe,work/"edges",timeout))
    return extend_native_coverage(basic,prove_farm_structures(exe,work/"structures",timeout),
                                  prove_crop_sheets(exe,work/"crops",timeout),prove_ui_objects(exe,work/"ui",timeout))


def main()->int:
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--exe",type=Path,required=True,help="Locally compiled combined Windows candidate")
    parser.add_argument("--timeout",type=float,default=100)
    args=parser.parse_args()
    try:
        with tempfile.TemporaryDirectory(prefix="cozy-r5-object-coverage-") as folder:
            report=run_coverage(args.exe.resolve(strict=True),Path(folder)/"cases",args.timeout)
            print(json.dumps(report,sort_keys=True),flush=True)
    except (OSError,ValueError,qa.QAFailure) as exc:
        parser.exit(1,f"Extended object art coverage failed: {exc}\n")
    return 0


if __name__=="__main__":
    raise SystemExit(main())
