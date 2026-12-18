package cozy_farm_runtime

import rl "vendor:raylib"

// Local Cute Fantasy Premium strawberries: the fifth row in Crops_2,
// sprout through ripe plant in columns 3-6 (one-based). A source
// 16x32 sprite spans two art cells, with the soil contact at y=28.
BERRY_CROP_SHEET :: "assets/Crops/Crops_2.png"
BERRY_CROP_FEET :: rl.Vector2{8,28}
BERRY_CROP_SCALE :: f32(1.75)
BERRY_CROP_SOIL_Y :: f32(9)

@(private) berry_crop_atlas:Character_Atlas

farm_crop_assets_open :: proc()->bool {
    return character_atlas_open(&berry_crop_atlas,BERRY_CROP_SHEET,112,256)
}

farm_crop_assets_close :: proc() {character_atlas_close(&berry_crop_atlas)}

farm_berry_sprite_rect :: proc(growth:f32,ready:bool)->rl.Rectangle {
    stage:=3 if ready else 2 if growth>=0.65 else 1 if growth>=0.25 else 0
    return {f32(2+stage)*16,128,16,32}
}

farm_crop_sprite_draw :: proc(crop:Crop,growth:f32,ready:bool,x,y:f32)->bool {
    if crop!=.Berry {return false}
    return character_atlas_draw(&berry_crop_atlas,farm_berry_sprite_rect(growth,ready),
        {x,y+BERRY_CROP_SOIL_Y},BERRY_CROP_SCALE,false,BERRY_CROP_FEET)
}

test_farm_crop_sprite :: proc() {
    test_require(farm_berry_sprite_rect(0.249,false)==rl.Rectangle{32,128,16,32} &&
        farm_berry_sprite_rect(0.25,false)==rl.Rectangle{48,128,16,32} &&
        farm_berry_sprite_rect(0.649,false)==rl.Rectangle{48,128,16,32} &&
        farm_berry_sprite_rect(0.65,false)==rl.Rectangle{64,128,16,32} &&
        farm_berry_sprite_rect(1,true)==rl.Rectangle{80,128,16,32},
        "crop sprite selects anchored strawberry frames at each growth threshold")
    // New artwork remains inside the existing plot cull box including
    // the actual nontransparent vertical interval (frame rows 10-27).
    wide:=max(BERRY_CROP_FEET.x,16-BERRY_CROP_FEET.x)*BERRY_CROP_SCALE
    top:=(BERRY_CROP_FEET.y-10)*BERRY_CROP_SCALE-BERRY_CROP_SOIL_Y
    bottom:=BERRY_CROP_SOIL_Y+(28-BERRY_CROP_FEET.y)*BERRY_CROP_SCALE
    test_require(wide<=ART_PLOT_VIEW_SIDE && top<=ART_PLOT_VIEW_TOP && bottom<=ART_PLOT_VIEW_BOTTOM,
        "crop sprite anchors its visible pixels inside the same plot cull box")
    test_require(!farm_crop_sprite_draw(.Berry,1,true,0,0) && !farm_crop_sprite_draw(.Wheat,1,true,0,0),
        "headless plot render keeps the existing fallback for missing and unrelated art")
}
