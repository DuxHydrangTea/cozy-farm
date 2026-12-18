package cozy_farm_runtime

import rl "vendor:raylib"

TOWN_FOUNTAIN_FRAME_W :: 32
TOWN_FOUNTAIN_FRAME_H :: 48
TOWN_FOUNTAIN_FRAME_COUNT :: 8
TOWN_FOUNTAIN_OBJECT_SCALE :: f32(2)
@(private) town_fountain_atlas:Character_Atlas

town_fountain_object_assets_open :: proc()->bool {
    return character_atlas_open(&town_fountain_atlas,
        "assets/Outdoor decoration/Outdoor_Decor_Animations/Other_Animations/Fountain_Anim.png",
        TOWN_FOUNTAIN_FRAME_W*TOWN_FOUNTAIN_FRAME_COUNT,TOWN_FOUNTAIN_FRAME_H)
}
town_fountain_object_assets_close :: proc() {character_atlas_close(&town_fountain_atlas)}

town_fountain_frame :: proc(t:f32)->int {
    if !(t>0 && t<1e7) {return 0}
    return int(t*6)%TOWN_FOUNTAIN_FRAME_COUNT
}

town_fountain_object_source :: proc(t:f32,part:int)->(rl.Rectangle,rl.Vector2,bool) {
    x:=f32(town_fountain_frame(t)*TOWN_FOUNTAIN_FRAME_W)
    // Deliberately not the basin sprite. Select the jet crown plus narrow
    // stem and foot strips whose destination tracks the old central pedestal.
    switch part {
    case 0: return {x+8,10,16,9},{0,-23},true
    case 1: return {x+14,19,4,9},{0,-5},true
    case 2: return {x+12,28,8,4},{0,3},true
    }
    return {},{},false
}

town_fountain_sprite :: proc(p:rl.Vector2,t:f32,contrast:bool)->bool {
    if contrast || town_fountain_atlas.texture.id==0 {return false}
    for part in 0..<3 {
        source,off,ok:=town_fountain_object_source(t,part)
        if !ok || !character_atlas_draw(&town_fountain_atlas,source,p+off,TOWN_FOUNTAIN_OBJECT_SCALE) {return false}
    }
    return true
}

test_town_fountain_object :: proc() {
    test_require(town_fountain_frame(0)==0 && town_fountain_frame(0.2)==1 &&
        town_fountain_frame(1.35)==0,"reduced motion uses the first fountain frame and play animation cycles")
    for frame in 0..<TOWN_FOUNTAIN_FRAME_COUNT {
        for part in 0..<3 {
            source,off,ok:=town_fountain_object_source((f32(frame)+0.2)/6,part)
            test_require(ok && source.x>=f32(frame*32+8) && source.x+source.width<=f32(frame*32+24) &&
                source.y>=10 && source.y+source.height<=32 &&
                source.width*TOWN_FOUNTAIN_OBJECT_SCALE<=32 && off.y<=3,
                "only the fountain's central object strips are read and scaled, never the basin layer")
        }
    }
    g:=new_game();g.area=.Town
    g.player=FESTIVAL_PLAZA_POINT
    test_require(world_blocks(.Town,FOUNTAIN_POS+{0,60},FOUNTAIN_POS+{0,27}) &&
        target_at(&g,g.player).kind==.Festival_Board,"fountain collision and existing festival bulletin remain unchanged")
}
