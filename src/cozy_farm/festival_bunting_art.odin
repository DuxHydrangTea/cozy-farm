package cozy_farm_runtime

import rl "vendor:raylib"

FESTIVAL_BUNTING_FRAME_W :: 32
FESTIVAL_BUNTING_FRAME_H :: 32
FESTIVAL_BUNTING_FRAMES :: 8
@(private) festival_bunting_atlas:Character_Atlas

festival_bunting_assets_open :: proc()->bool {
    return character_atlas_open(&festival_bunting_atlas,
        "assets/Outdoor decoration/Outdoor_Decor_Animations/Other_Animations/Pole_and_Bunting_1_Anim.png",
        FESTIVAL_BUNTING_FRAME_W*FESTIVAL_BUNTING_FRAMES,FESTIVAL_BUNTING_FRAME_H)
}

festival_bunting_assets_close :: proc() {character_atlas_close(&festival_bunting_atlas)}

festival_bunting_source :: proc(elapsed:f32,flag:int)->rl.Rectangle {
    frame:=0
    if elapsed>0 && elapsed<1e7 {frame=int(elapsed*5)%FESTIVAL_BUNTING_FRAMES}
    x:=f32(frame*FESTIVAL_BUNTING_FRAME_W)
    // Only the pennants. The sheet's poles and shadow rows never enter the scene.
    switch flag%3 {
    case 1: return {x+12,5,8,7}
    case 2: return {x+20,5,7,6}
    }
    return {x+6,5,6,6}
}

festival_bunting_sprite :: proc(at:rl.Vector2,elapsed:f32,flag:int,contrast:bool)->bool {
    return !contrast && character_atlas_draw(&festival_bunting_atlas,
        festival_bunting_source(elapsed,flag),at,1.5,false,{ -1,0 })
}

test_festival_bunting_art :: proc() {
    test_require(festival_bunting_source(0,0)=={6,5,6,6} &&
        festival_bunting_source(0.21,1)=={44,5,8,7} &&
        festival_bunting_source(1.61,2)=={20,5,7,6},
        "festival sprite uses the still first frame and cycles only the reviewed pennant pixels")
    for frame in 0..<FESTIVAL_BUNTING_FRAMES {
        for flag in 0..<3 {
            source:=festival_bunting_source((f32(frame)+0.04)/5,flag)
            test_require(source.x>=f32(frame*32+6) && source.x+source.width<=f32(frame*32+27) &&
                source.y>=5 && source.y+source.height<=12,
                "festival sprite never reads a pole or underlay and stays inside its 32px atlas cell")
        }
    }
    g:=new_game();g.area=.Town;g.day=7;g.clock=FESTIVAL_OPEN
    test_require(festival_decor_open_at(&g,FESTIVAL_OPEN) &&
        !festival_decor_open_at(&g,FESTIVAL_OPEN-0.01) && !festival_decor_open_at(&g,FESTIVAL_CLOSE) &&
        festival_decor_visible({left=FOUNTAIN_POS.x-95,top=FOUNTAIN_POS.y-73,
            right=FOUNTAIN_POS.x-84,bottom=FOUNTAIN_POS.y-56,valid=true},FOUNTAIN_POS,.Bunting),
        "the atlas is on the same opening bounds and north-edge cull as the original party flags")
    g.day=6
    test_require(!festival_decor_open_at(&g,FESTIVAL_OPEN),"the party flag texture cannot activate an off day")
}
