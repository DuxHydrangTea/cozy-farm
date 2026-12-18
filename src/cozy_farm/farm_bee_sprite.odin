package cozy_farm_runtime

import rl "vendor:raylib"

BEE_FLIGHT_SHEET :: "assets/Animals/Bee/Bee_Flying_Animation.png"
BEE_FLIGHT_CENTER :: rl.Vector2{8,8}
BEE_FLIGHT_SCALE :: f32(1.25)
@(private) bee_flight_atlas:Character_Atlas

farm_bee_assets_open :: proc()->bool {
    return character_atlas_open(&bee_flight_atlas,BEE_FLIGHT_SHEET,64,32)
}
farm_bee_assets_close :: proc() {
    character_atlas_close(&bee_flight_atlas)
}

farm_bee_sprite_frame :: proc(t:f32,index:int,daylight:bool)->rl.Rectangle {
    // Take the four side-flying frames from the upper blue-wing row.
    col:=0
    if daylight && t>0 && t<1e7 && index>=0 {col=(int(t*8)+index%4)%4}
    return {f32(16*col),0,16,16}
}

art_farm_bee_sprite :: proc(p:rl.Vector2,t:f32,index:int,daylight,contrast:bool)->bool {
    if contrast {return false}
    return character_atlas_draw(&bee_flight_atlas,farm_bee_sprite_frame(t,index,daylight),
        p,BEE_FLIGHT_SCALE,false,BEE_FLIGHT_CENTER)
}

test_farm_bee_sprite :: proc() {
    test_require(farm_bee_sprite_frame(0,3,true)=={0,0,16,16} &&
        farm_bee_sprite_frame(0.126,0,true)=={16,0,16,16} &&
        farm_bee_sprite_frame(0.251,0,true)=={32,0,16,16} &&
        farm_bee_sprite_frame(0.376,0,true)=={48,0,16,16} &&
        farm_bee_sprite_frame(0.501,0,true)=={0,0,16,16} &&
        farm_bee_sprite_frame(1,2,false)=={0,0,16,16},
        "Farm R5 bee flaps all four authored frames and freezes for reduced motion or dusk")
    // Nontransparent pixels occupy x=3..12 and y=4..12 inclusive. The
    // sprite's top is below the existing readiness badge baseline.
    test_require((BEE_FLIGHT_CENTER.y-4)*BEE_FLIGHT_SCALE<=5 &&
        max(BEE_FLIGHT_CENTER.x-3,13-BEE_FLIGHT_CENTER.x)*BEE_FLIGHT_SCALE<=18 &&
        (13-BEE_FLIGHT_CENTER.y)*BEE_FLIGHT_SCALE<=20 &&
        !art_farm_bee_sprite({},1,0,true,false) && !art_farm_bee_sprite({},1,0,true,true),
        "Farm R5 bee retains badge clearance, existing culling and high contrast or missing-art fallback")
    g:=new_game()
    g.level=beast_unlock(.Bee)
    g.animals[1]={kind=.Bee,progress=1}
    g.animals[3]={kind=.Bee,progress=0.5}
    before:=g
    places:=render_animal_places(&g,0.61)
    test_require(places[1]==animal_pos(&g,1,0.61) && places[3]==animal_pos(&g,3,0.61) &&
        farm_world_animal_cue(g.animals[1],g.clock)==.Ready &&
        farm_world_animal_cue(g.animals[3],g.clock)==.Hungry && g==before,
        "Farm R5 sprite positions and readiness use the unchanged apiary trajectory without modifying play")
    farm_animals(&g,.Bee)
    test_require(g.inv[.Honey]==1 && g.animals[1].progress==0 && g.animals[3].progress==0.5,
        "Farm R5 bee art leaves honey collection and the other bee's feed state unchanged")
}
