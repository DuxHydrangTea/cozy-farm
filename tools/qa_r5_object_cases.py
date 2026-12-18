"""Approved synthetic-only regression cases for the R5 object endpoints."""

from __future__ import annotations

import argparse
from collections.abc import Mapping
from dataclasses import dataclass
from pathlib import Path
import struct
import tempfile
import zlib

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


RGBA = tuple[int,int,int,int]
Bounds = tuple[int,int,int,int]


def rgba_sheet(size: tuple[int,int], marks: list[tuple[Bounds,RGBA]]) -> bytes:
    """Generate test art from rectangles only, with no source art or copied bytes."""
    w,h = size
    if min(w,h)<1 or max(w,h)>1024:
        raise ValueError("synthetic sheet dimensions are outside the fixture budget")
    stride=w*4+1
    raster=bytearray(h*stride)
    for (left,top,right,bottom),color in marks:
        if not (0<=left<right<=w and 0<=top<bottom<=h):
            raise ValueError("synthetic marker escapes declared sheet")
        line=bytes(color)*(right-left)
        for y in range(top,bottom):
            at=y*stride+1+left*4
            raster[at:at+len(line)]=line

    def chunk(tag:bytes,data:bytes)->bytes:
        body=tag+data
        return struct.pack(">I",len(data))+body+struct.pack(">I",zlib.crc32(body))

    ihdr=struct.pack(">IIBBBBB",w,h,8,6,0,0,0)
    return qa.PNG_SIGNATURE+chunk(b"IHDR",ihdr)+chunk(b"IDAT",zlib.compress(raster))+chunk(b"IEND",b"")


def image_region(raster: bytes, rect: Bounds) -> bytes:
    left,top,right,bottom=rect
    w,h=VIEW
    if len(raster)!=w*h*4 or not (0<=left<right<=w and 0<=top<bottom<=h):
        raise qa.QAFailure("invalid isolated pixel proof bounds")
    return b"".join(raster[4*(y*w+left):4*(y*w+right)] for y in range(top,bottom))


@dataclass(frozen=True)
class Structure_Probe:
    path: str
    size: tuple[int,int]
    top_ink: RGBA
    foot_ink: RGBA
    authored_top: Bounds
    authored_foot: Bounds
    anchor: tuple[int,int]


STRUCTURES = {
    "farmhouse": Structure_Probe("assets/Buildings/Buildings/Houses/Wood/House_1_Wood_Base_Red.png",
        (96,128),(243,26,188,255),(21,210,228,255),(43,24,53,35),(44,109,52,114),(160,314)),
    "workshop": Structure_Probe("assets/Buildings/Buildings/Unique_Buildings/Blacksmith_House/Blacksmith_House_Red.png",
        (160,128),(207,17,240,255),(21,221,165,255),(72,20,91,34),(74,115,88,121),(480,314)),
    "chest": Structure_Probe(CHEST_PATH,(96,16),(250,31,177,255),(66,210,232,255),
        (5,3,11,8),(6,12,10,15),(800,329)),
}
STRUCTURE_OUTPUTS={"qa-farm-objects-normal.png","qa-farm-objects-high-contrast.png"}
STRUCTURE_STATES={
    "missing":frozenset(), "corrupt":frozenset(), "wrong_size":frozenset(),
    "all_valid":frozenset(STRUCTURES), "one_workshop":frozenset({"workshop"}),
}


def structure_sheets(name: str) -> dict[str,bytes]:
    if name=="missing":
        return {}
    sheets={}
    for site, probe in STRUCTURES.items():
        if site in STRUCTURE_STATES[name]:
            sheets[probe.path]=rgba_sheet(probe.size,[(probe.authored_top,probe.top_ink),(probe.authored_foot,probe.foot_ink)])
        elif name=="corrupt":
            sheets[probe.path]=qa.PNG_SIGNATURE+b"truncated fixture"
        else:
            sheets[probe.path]=rgba_sheet((3,4),[( (0,0,1,1),probe.top_ink)])
    return sheets


def check_structure_marks(image: bytes, present: frozenset[str]) -> None:
    for site,probe in STRUCTURES.items():
        ax,ay=probe.anchor
        crown=image_region(image,(ax-24,ay-125,ax+25,ay-7))
        anchor=image_region(image,(ax-8,ay-9,ax+9,ay+2))
        top=contains_color(crown,probe.top_ink)
        foot=contains_color(anchor,probe.foot_ink)
        if top!=(site in present) or foot!=(site in present):
            raise qa.QAFailure(f"{site} did not paint expected structure art at its original anchor")


def prove_farm_structures(exe: Path,work: Path,timeout: float)->dict:
    local,digest=prepare_reviewed_candidate(exe,work,{p.path for p in STRUCTURES.values()})
    before,contrast_before=None,None
    for name, present in STRUCTURE_STATES.items():
        case=work/name
        out=native_case(local,case,"--test-farm-objects-hidden",STRUCTURE_OUTPUTS,structure_sheets(name),timeout)
        need_once(out,f"QA_FARM_OBJECTS_LOAD={len(present)}")
        need_once(out,"QA_FARM_OBJECTS_PASS")
        showing=read_raster(case/"qa-farm-objects-normal.png",VIEW)
        contrast=read_raster(case/"qa-farm-objects-high-contrast.png",VIEW)
        check_structure_marks(showing,present)
        check_structure_marks(contrast,frozenset())
        if before is None:
            before,contrast_before=showing,contrast
        elif (showing==before)!=(not present) or contrast!=contrast_before:
            raise qa.QAFailure(f"{name} changed required geometry or intentional contrast fallback")
    qa.verify_executable_digest(local,digest)
    return {"synthetic_only":True,"buildings":["farmhouse","workshop"],"furnishings":["chest"],
            "cases":list(STRUCTURE_STATES),"anchored_native_pixels":True,"contrast_uses_fallback":True}


MAIN_CROPS="assets/Crops/Crops.png"
LOWER_CROPS="assets/Crops/Crops_2.png"
CROP_ROWS = (
    ("wheat",MAIN_CROPS,0,29),
    # Independent authored-row expectation. Do not derive it from runtime metadata.
    ("berry",LOWER_CROPS,96,28),
    ("pumpkin",MAIN_CROPS,160,30),
    ("sunflower",LOWER_CROPS,0,28),
    # Deliberate decoy in the formerly misidentified tomato row:
    # even with this sheet loaded no Melon cell may show its marks.
    ("melon",MAIN_CROPS,32,28),
)
CROP_RECEIPT="qa-r5-crop-sheets.png"
CROP_VARIANTS={
    "missing":frozenset(),
    "main_only":frozenset({MAIN_CROPS}),
    "lower_only":frozenset({LOWER_CROPS}),
    "both_valid":frozenset({MAIN_CROPS,LOWER_CROPS}),
    "corrupt_main":frozenset({LOWER_CROPS}),
    "wrong_size_lower":frozenset({MAIN_CROPS}),
}


def crop_stage_colors(row:int,stage:int)->tuple[RGBA,RGBA]:
    return (230,29+row*27,193+stage*10,255),(31+row*27,200+stage*11,214,255)


def rejected_red_root_colors(stage:int)->tuple[RGBA,RGBA]:
    return (252,15+stage*7,58+stage*11,255),(247,89+stage*4,225-stage*7,255)


def crop_fixture_sheets(name: str) -> dict[str,bytes]:
    valid=CROP_VARIANTS[name]
    pixels:dict[str,list[tuple[Bounds,RGBA]]]={MAIN_CROPS:[],LOWER_CROPS:[]}
    for i,(_crop,sheet,y,foot) in enumerate(CROP_ROWS):
        for j in range(4):
            x=32+16*j
            top_ink,foot_ink=crop_stage_colors(i,j)
            pixels[sheet].extend((((x+4,y+13,x+12,y+19),top_ink),
                                  ((x+6,y+foot-4,x+10,y+foot),foot_ink)))
    # Fill the mistaken 128 row too. A bad reader must paint its distinctive
    # red-root marks and fail, not merely encounter a transparent blank cell.
    for j in range(4):
        x=32+16*j
        crown,foot=rejected_red_root_colors(j)
        pixels[LOWER_CROPS].extend((((x+4,141,x+12,147),crown),((x+6,152,x+10,156),foot)))
    inputs={}
    for sheet,size in ((MAIN_CROPS,(112,704)),(LOWER_CROPS,(112,256))):
        if sheet in valid:
            inputs[sheet]=rgba_sheet(size,pixels[sheet])
    if name=="corrupt_main":
        inputs[MAIN_CROPS]=qa.PNG_SIGNATURE+b"synthetic invalid crop sheet"
    if name=="wrong_size_lower":
        inputs[LOWER_CROPS]=rgba_sheet((3,4),[((0,0,1,1),(35,22,200,255))])
    return inputs


def compare_crop_regions(current:bytes, base:bytes, valid:frozenset[str])->None:
    for i,(crop,sheet,_y,_foot) in enumerate(CROP_ROWS):
        for j in range(4):
            # Five crop columns and four stage rows use the original
            # 64-world-unit grid; plot zero projects to (110,92) at 1.6.
            ax,ay=int(110+64*1.6*i),int(92+64*1.6*j)
            rect=(ax-38,ay-41,ax+39,ay+41)
            foot=int(ay+9*1.6)
            top_probe=image_region(current,(ax-18,ay-41,ax+19,foot-9))
            foot_probe=image_region(current,(ax-8,foot-11,ax+9,foot+2))
            top_color,foot_color=crop_stage_colors(i,j)
            if crop=="berry":
                red_top,red_foot=rejected_red_root_colors(j)
                if contains_color(top_probe,red_top) or contains_color(foot_probe,red_foot):
                    raise qa.QAFailure(f"berry stage-{j} rendered the rejected red-root row y128")
            ready=sheet in valid and crop!="melon"
            if contains_color(top_probe,top_color)!=ready or contains_color(foot_probe,foot_color)!=ready:
                raise qa.QAFailure(f"wrong {crop} stage-{j} row, crop sheet, or foot anchor")
            if (image_region(current,rect)!=image_region(base,rect))!=ready:
                raise qa.QAFailure(f"{crop} stage-{j} failed independent sprite/fallback parity")


def prove_crop_sheets(exe:Path,work:Path,timeout:float)->dict:
    local,digest=prepare_reviewed_candidate(exe,work,{MAIN_CROPS,LOWER_CROPS})
    fallback:bytes|None=None
    for name, valid in CROP_VARIANTS.items():
        case=work/name
        out=native_case(local,case,"--test-r5-crop-sheets-hidden",{CROP_RECEIPT},crop_fixture_sheets(name),timeout)
        a,b=int(MAIN_CROPS in valid),int(LOWER_CROPS in valid)
        need_once(out,f"QA_CROP_MATRIX={a},{b},{a},{b},0")
        need_once(out,"QA_R5_CROP_PASS")
        raster=read_raster(case/CROP_RECEIPT,VIEW)
        if fallback is None:
            fallback=raster
        compare_crop_regions(raster,fallback,valid)
    qa.verify_executable_digest(local,digest)
    return {"synthetic_only":True,"verified_crops":["wheat","berry","pumpkin","sunflower"],
            "intentional_geometry_only":["melon"],"independent_sheets":["main","lower"],
            "berry_source_y":96,"red_root_decoy_rejected_y":128,
            "stage_probes_per_image":20,"cases":list(CROP_VARIANTS),"anchored_native_pixels":True}


ICON_SHEET = "assets/Icons/Outline/Food_Icons_Outline.png"
PLANTER_SHEET = "assets/Buildings/House_Decor/Planters.png"
ICON_CELLS=(
    ("wheat",0,48),("wheat_seed",16,48),("berry",0,176),("berry_seed",16,176),
    ("pumpkin",0,96),("pumpkin_seed",16,96),("sunflower",0,128),("sunflower_seed",16,128),
    ("egg",96,16),("milk",112,144),("cheese",96,128),
)
UI_OBJECT_OUTPUTS={"qa-r5-ui-objects-default.png","qa-r5-ui-objects-contrast.png"}
UI_OBJECT_STATES={
    "missing":frozenset(), "corrupt":frozenset(), "wrong_size":frozenset(),
    "both_valid":frozenset({ICON_SHEET,PLANTER_SHEET}), "icons_only":frozenset({ICON_SHEET}),
    "planters_only":frozenset({PLANTER_SHEET}),
}


def ui_icon_color(index:int)->RGBA:
    return (224,34+14*index,181+5*index,255)


def planter_colors(index:int)->tuple[RGBA,RGBA]:
    return (222-10*index,63+19*index,224+9*index,255),(37+17*index,223,177+index,255)


def ui_object_sheets(name:str)->dict[str,bytes]:
    valid=UI_OBJECT_STATES[name]
    if name=="corrupt":
        return {sheet:qa.PNG_SIGNATURE+b"invalid object fixture" for sheet in (ICON_SHEET,PLANTER_SHEET)}
    if name=="wrong_size":
        return {sheet:rgba_sheet((4,3),[((0,0,1,1),(233,33,191,255))]) for sheet in (ICON_SHEET,PLANTER_SHEET)}
    inputs={}
    if ICON_SHEET in valid:
        inputs[ICON_SHEET]=rgba_sheet((128,192),[((x+4,y+4,x+12,y+12),ui_icon_color(i))
                                                for i,(_name,x,y) in enumerate(ICON_CELLS)])
    if PLANTER_SHEET in valid:
        marks=[]
        for i in range(2):
            y=12+i*32
            top,foot=planter_colors(i)
            marks.extend((((100,y+2,109,y+9),top),((102,y+15,107,y+19),foot)))
        inputs[PLANTER_SHEET]=rgba_sheet((160,96),marks)
    return inputs


def compare_ui_objects(raster:bytes, baseline:bytes, valid:frozenset[str], contrast:bool) -> None:
    icon=ICON_SHEET in valid
    planter=PLANTER_SHEET in valid and not contrast
    for i,(name,*_) in enumerate(ICON_CELLS):
        x,y=70+(i%6)*140,82+(i//6)*88
        region=(x,y,x+16,y+16)
        pixels=image_region(raster,region)
        if contains_color(pixels,ui_icon_color(i))!=icon or (pixels!=image_region(baseline,region))!=icon:
            raise qa.QAFailure(f"unsupported atlas interpretation for confirmed identity {name}")
    if image_region(raster,(118,325,173,351)) != image_region(baseline,(118,325,173,351)):
        raise qa.QAFailure("a missing or unknown item borrowed the appearance of an unrelated icon")
    tight=(418,240,642,270)
    if image_region(raster,tight)!=image_region(baseline,tight):
        raise qa.QAFailure("optional icon moved or obscured the tight Vietnamese caption")
    for i,x in enumerate((270,670)):
        pot=(x-37,423,x+38,472)
        top,foot=planter_colors(i)
        foliage=image_region(raster,(x-26,427,x+27,448))
        contact=image_region(raster,(x-11,454,x+12,465))
        if contains_color(foliage,top)!=planter or contains_color(contact,foot)!=planter or (
            image_region(raster,pot)!=image_region(baseline,pot)
        )!=planter:
            raise qa.QAFailure("planter crop, foot, contrast or fallback is inconsistent")


def prove_ui_objects(exe:Path,work:Path,timeout:float)->dict:
    local,digest=prepare_reviewed_candidate(exe,work,{ICON_SHEET,PLANTER_SHEET})
    baselines:dict[str,bytes]={}
    for name,valid in UI_OBJECT_STATES.items():
        case=work/name
        out=native_case(local,case,"--test-r5-ui-objects-hidden",UI_OBJECT_OUTPUTS,ui_object_sheets(name),timeout)
        need_once(out,f"QA_R5_UI_OBJECTS={int(ICON_SHEET in valid)},{int(PLANTER_SHEET in valid)}")
        need_once(out,"QA_R5_UI_OBJECTS_PASS")
        for view in ("default","contrast"):
            raster=read_raster(case/f"qa-r5-ui-objects-{view}.png",VIEW)
            if name=="missing":
                baselines[view]=raster
            compare_ui_objects(raster,baselines[view],valid,view=="contrast")
    qa.verify_executable_digest(local,digest)
    return {"synthetic_only":True,"icons":[item[0] for item in ICON_CELLS],
            "props":["plaza_planter_west","plaza_planter_east"],"unsupported_icon_aliases":False,
            "tight_vietnamese_caption_unchanged":True,"contrast_planters_use_fallback":True,
            "cases":list(UI_OBJECT_STATES)}


def main() -> int:
    import json

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--case",choices=("chest-view","farm-structures","crop-sheets","ui-objects"),default="chest-view")
    parser.add_argument("--exe",required=True,type=Path,help="Locally compiled game candidate")
    parser.add_argument("--timeout",type=float,default=90)
    args=parser.parse_args()
    try:
        with tempfile.TemporaryDirectory(prefix="cozy-r5-chest-view-") as folder:
            selected={"chest-view":prove_chest_view,"farm-structures":prove_farm_structures,"crop-sheets":prove_crop_sheets,"ui-objects":prove_ui_objects}[args.case]
            print(json.dumps(selected(args.exe.resolve(strict=True),Path(folder)/"cases",args.timeout),
                             sort_keys=True))
    except (OSError, ValueError, qa.QAFailure) as exc:
        parser.exit(1,f"Object case failed: {exc}\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
