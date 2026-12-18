package cozy_farm_runtime

import rl "vendor:raylib"

// Local strawberries: the fourth 32px row (y=96) in Crops_2, sprout
// through ripe plant in columns 3-6 (one-based). Seed and harvest
// cells match the reviewed Berry icons; y=128 is the red-root crop.
// A planted 16x32 sprite contacts the soil at local y=28.
BERRY_CROP_SHEET :: "assets/Crops/Crops_2.png"
BERRY_CROP_FEET :: rl.Vector2{8,28}
BERRY_CROP_SCALE :: f32(1.75)
BERRY_CROP_SOIL_Y :: f32(9)

WHEAT_CROP_SHEET :: "assets/Crops/Crops.png"
WHEAT_CROP_FEET :: rl.Vector2{8,29}

@(private) berry_crop_atlas,wheat_crop_atlas:Character_Atlas

farm_crop_assets_open :: proc()->bool {
    berry:=character_atlas_open(&berry_crop_atlas,BERRY_CROP_SHEET,112,256)
    wheat:=character_atlas_open(&wheat_crop_atlas,WHEAT_CROP_SHEET,112,704)
    return berry || wheat
}

farm_crop_asset_ready :: proc(crop:Crop)->bool {
    if crop==.Wheat {return wheat_crop_atlas.texture.id!=0}
    if crop==.Berry {return berry_crop_atlas.texture.id!=0}
    art:=farm_crop_object_art(crop)
    if art.sheet==.Main {return wheat_crop_atlas.texture.id!=0}
    if art.sheet==.Lower {return berry_crop_atlas.texture.id!=0}
    return false
}

farm_crop_assets_close :: proc() {
    character_atlas_close(&berry_crop_atlas)
    character_atlas_close(&wheat_crop_atlas)
}

farm_crop_sprite_stage :: proc(growth:f32,ready:bool)->int {
    return 3 if ready else 2 if growth>=0.65 else 1 if growth>=0.25 else 0
}

farm_berry_sprite_rect :: proc(growth:f32,ready:bool)->rl.Rectangle {
    return {f32(2+farm_crop_sprite_stage(growth,ready))*16,96,16,32}
}

farm_wheat_sprite_rect :: proc(growth:f32,ready:bool)->rl.Rectangle {
    // Wheat grows along the first row, after the two seed icons.
    return {f32(2+farm_crop_sprite_stage(growth,ready))*16,0,16,32}
}

farm_crop_sprite_draw :: proc(crop:Crop,growth:f32,ready:bool,x,y:f32)->bool {
    if crop==.Wheat {
        return character_atlas_draw(&wheat_crop_atlas,farm_wheat_sprite_rect(growth,ready),
            {x,y+BERRY_CROP_SOIL_Y},BERRY_CROP_SCALE,false,WHEAT_CROP_FEET)
    }
    if crop==.Berry {
        return character_atlas_draw(&berry_crop_atlas,farm_berry_sprite_rect(growth,ready),
            {x,y+BERRY_CROP_SOIL_Y},BERRY_CROP_SCALE,false,BERRY_CROP_FEET)
    }
    art:=farm_crop_object_art(crop)
    if art.sheet==.None {return false}
    atlas:=&wheat_crop_atlas if art.sheet==.Main else &berry_crop_atlas
    return character_atlas_draw(atlas,farm_crop_object_rect(art,growth,ready),
        {x,y+BERRY_CROP_SOIL_Y},BERRY_CROP_SCALE,false,art.feet)
}

test_farm_crop_sprite :: proc() {
    test_require(farm_berry_sprite_rect(0.249,false)==rl.Rectangle{32,96,16,32} &&
        farm_berry_sprite_rect(0.25,false)==rl.Rectangle{48,96,16,32} && farm_berry_sprite_rect(0.649,false)==rl.Rectangle{48,96,16,32} &&
        farm_berry_sprite_rect(0.65,false)==rl.Rectangle{64,96,16,32} && farm_berry_sprite_rect(1,true)==rl.Rectangle{80,96,16,32},
        "Farm R5 Berry selects the four anchored strawberry cells at each growth threshold")
    test_require(farm_berry_sprite_rect(0,true).y!=128 && farm_berry_sprite_rect(1,false).y!=128,
        "Farm R5 Berry never selects the red-root row, even when ripe state overrides progress")
    // Verified Strawberry alpha spans rows 17-27 inclusive over all four
    // stages. The soil anchor, scale and existing plot cull box are unchanged.
    wide:=max(BERRY_CROP_FEET.x,16-BERRY_CROP_FEET.x)*BERRY_CROP_SCALE
    top:=(BERRY_CROP_FEET.y-17)*BERRY_CROP_SCALE-BERRY_CROP_SOIL_Y
    bottom:=BERRY_CROP_SOIL_Y+(28-BERRY_CROP_FEET.y)*BERRY_CROP_SCALE
    test_require(wide<=ART_PLOT_VIEW_SIDE && top<=ART_PLOT_VIEW_TOP && bottom<=ART_PLOT_VIEW_BOTTOM,
        "crop sprite anchors its visible pixels inside the same plot cull box")
    test_require(farm_wheat_sprite_rect(0,false)==rl.Rectangle{32,0,16,32} &&
        farm_wheat_sprite_rect(0.25,false)==rl.Rectangle{48,0,16,32} &&
        farm_wheat_sprite_rect(0.65,false)==rl.Rectangle{64,0,16,32} &&
        farm_wheat_sprite_rect(1,true)==rl.Rectangle{80,0,16,32},
        "Farm R2 wheat picks its actual first-row growth stages")
    wheat_top:=(WHEAT_CROP_FEET.y-16)*BERRY_CROP_SCALE-BERRY_CROP_SOIL_Y
    wheat_bottom:=BERRY_CROP_SOIL_Y+(32-WHEAT_CROP_FEET.y)*BERRY_CROP_SCALE
    test_require(wide<=ART_PLOT_VIEW_SIDE && wheat_top<=ART_PLOT_VIEW_TOP && wheat_bottom<=ART_PLOT_VIEW_BOTTOM,
        "Farm R2 wheat keeps all growth pixels in the existing soil footprint and culling")
    test_require(!farm_crop_sprite_draw(.Berry,1,true,0,0) && !farm_crop_sprite_draw(.Wheat,1,true,0,0) &&
        !farm_crop_sprite_draw(.Melon,1,true,0,0),
        "headless plot render keeps the existing fallback for missing and unrelated art")
}
