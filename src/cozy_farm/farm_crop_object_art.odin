package cozy_farm_runtime

import rl "vendor:raylib"

Farm_Crop_Object_Sheet :: enum {None, Main, Lower}
Farm_Crop_Object_Art :: struct {sheet:Farm_Crop_Object_Sheet, source_y:f32, feet:rl.Vector2}

farm_crop_object_art :: proc(crop:Crop)->Farm_Crop_Object_Art {
    #partial switch crop {
    case .Melon: return {.Main,32,{8,28}}
    case .Pumpkin: return {.Main,160,{8,30}}
    case .Sunflower: return {.Lower,0,{8,28}}
    }
    return {}
}

farm_crop_object_rect :: proc(art:Farm_Crop_Object_Art,growth:f32,ready:bool)->rl.Rectangle {
    return {f32(2+farm_crop_sprite_stage(growth,ready))*16,art.source_y,16,32}
}

test_farm_crop_object_melon :: proc() {
    art:=farm_crop_object_art(.Melon)
    test_require(art.sheet==.Main && farm_crop_object_rect(art,0,false)=={32,32,16,32} &&
        farm_crop_object_rect(art,0.25,false)=={48,32,16,32} &&
        farm_crop_object_rect(art,0.65,false)=={64,32,16,32} &&
        farm_crop_object_rect(art,1,true)=={80,32,16,32},
        "Farm R4 melon samples the four authored growth cells")
    top:=(art.feet.y-14)*BERRY_CROP_SCALE-BERRY_CROP_SOIL_Y
    bottom:=BERRY_CROP_SOIL_Y+(28-art.feet.y)*BERRY_CROP_SCALE
    test_require(top<=ART_PLOT_VIEW_TOP && bottom<=ART_PLOT_VIEW_BOTTOM &&
        max(art.feet.x,16-art.feet.x)*BERRY_CROP_SCALE<=ART_PLOT_VIEW_SIDE &&
        !farm_crop_asset_ready(.Melon) && !farm_crop_sprite_draw(.Melon,1,true,0,0),
        "Farm R4 melon stays within the original plot culling and has a headless fallback")
}
test_farm_crop_object_pumpkin :: proc() {
    art:=farm_crop_object_art(.Pumpkin)
    test_require(art.sheet==.Main && farm_crop_object_rect(art,0,false)=={32,160,16,32} &&
        farm_crop_object_rect(art,0.25,false)=={48,160,16,32} &&
        farm_crop_object_rect(art,0.65,false)=={64,160,16,32} &&
        farm_crop_object_rect(art,1,true)=={80,160,16,32},
        "Farm R4 pumpkin uses the correct orange squash row and four planted stages")
    top:=(art.feet.y-12)*BERRY_CROP_SCALE-BERRY_CROP_SOIL_Y
    bottom:=BERRY_CROP_SOIL_Y+(31-art.feet.y)*BERRY_CROP_SCALE
    test_require(top<=ART_PLOT_VIEW_TOP && bottom<=ART_PLOT_VIEW_BOTTOM &&
        max(art.feet.x,16-art.feet.x)*BERRY_CROP_SCALE<=ART_PLOT_VIEW_SIDE &&
        !farm_crop_asset_ready(.Pumpkin) && !farm_crop_sprite_draw(.Pumpkin,1,true,0,0),
        "Farm R4 pumpkin remains in the same plot and falls back independently of the lower crop sheet")
}
test_farm_crop_object_sunflower :: proc() {
    art:=farm_crop_object_art(.Sunflower)
    test_require(art.sheet==.Lower && farm_crop_object_rect(art,0,false)=={32,0,16,32} &&
        farm_crop_object_rect(art,0.25,false)=={48,0,16,32} &&
        farm_crop_object_rect(art,0.65,false)=={64,0,16,32} &&
        farm_crop_object_rect(art,1,true)=={80,0,16,32},
        "Farm R4 sunflower uses its own lower-atlas row, never the overlapping wheat coordinates")
    top:=(art.feet.y-8)*BERRY_CROP_SCALE-BERRY_CROP_SOIL_Y
    bottom:=BERRY_CROP_SOIL_Y+(28-art.feet.y)*BERRY_CROP_SCALE
    test_require(top<=ART_PLOT_VIEW_TOP && bottom<=ART_PLOT_VIEW_BOTTOM &&
        max(art.feet.x,16-art.feet.x)*BERRY_CROP_SCALE<=ART_PLOT_VIEW_SIDE &&
        !farm_crop_asset_ready(.Sunflower) && !farm_crop_sprite_draw(.Sunflower,1,true,0,0),
        "Farm R4 tall sunflower fits the cull box, and missing sheet uses the original silhouette")
}
