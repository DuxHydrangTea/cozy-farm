package cozy_farm_runtime

import rl "vendor:raylib"

CARE_EGG_NEST_SHEET :: "assets/Outdoor decoration/Nests.png"
CARE_EGG_NEST_FRAME :: rl.Rectangle{0,16,16,16}
@(private) care_egg_nest_atlas:Character_Atlas

farm_care_nest_assets_open :: proc()->bool {
    return character_atlas_open(&care_egg_nest_atlas,CARE_EGG_NEST_SHEET,48,64)
}
farm_care_nest_assets_close :: proc() {
    character_atlas_close(&care_egg_nest_atlas)
}

farm_care_nest_visible :: proc(status:Care_Summary)->bool {
    return status.capacity>0 && status.ready>0 && (status.kind==.Chicken || status.kind==.Duck)
}

farm_care_nest_draw :: proc(p:rl.Vector2,status:Care_Summary,contrast:bool)->bool {
    if contrast || !farm_care_nest_visible(status) {return false}
    return character_atlas_draw(&care_egg_nest_atlas,CARE_EGG_NEST_FRAME,p,1,false,{8,8})
}

test_farm_care_nest :: proc() {
    g:=new_game();g.level=4
    for b in Beast {
        if b==.None {continue}
        g.animals[int(b)]={kind=b,progress=1}
    }
    g.inv[.Egg]=INV_LIMIT;g.inv[.Duck_Egg]=INV_LIMIT-1
    before:=g
    test_require(farm_care_nest_visible(care_summary(&g,.Chicken)) &&
        farm_care_nest_visible(care_summary(&g,.Duck)) &&
        !farm_care_nest_visible(care_summary(&g,.Cow)) &&
        !farm_care_nest_visible(care_summary(&g,.Sheep)) &&
        !farm_care_nest_visible(care_summary(&g,.Bee)) &&
        care_collection_stock(&g,.Chicken).collectible==0 && g==before,
        "Farm R5 nests mark existing ready eggs even when bag-blocked, never milk, wool or honey")
    g.level=0
    g.animals[int(Beast.Chicken)]={kind=.Chicken,feed=20,progress=0.25}
    test_require(!farm_care_nest_visible(care_summary(&g,.Chicken)) &&
        !farm_care_nest_visible(care_summary(&g,.Duck)) &&
        CARE_EGG_NEST_FRAME=={0,16,16,16} &&
        !farm_care_nest_draw({},care_summary(&before,.Chicken),false) &&
        !farm_care_nest_draw({},care_summary(&before,.Duck),true),
        "Farm R5 the authored egg frame is optional, never showing for locked, still-producing, or contrast-only rows")
}
