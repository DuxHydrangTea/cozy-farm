package cozy_farm_runtime

import "core:math"
import rl "vendor:raylib"

CHICKEN_SHEET :: "assets/Animals/Chicken/Chicken_01.png"
CHICKEN_FRAME :: 32
CHICKEN_WALK_FRAMES :: 6
CHICKEN_SCALE :: f32(1.75)
CHICKEN_FEET :: rl.Vector2{16,24}
@(private) chicken_atlas:Character_Atlas

farm_chicken_assets_open :: proc()->bool {
    return character_atlas_open(&chicken_atlas,CHICKEN_SHEET,256,512)
}
farm_chicken_assets_close :: proc() {character_atlas_close(&chicken_atlas)}

farm_chicken_frame :: proc(t:f32,index:int,daylight:bool)->(src:rl.Rectangle,flip:bool) {
    // Use the authored walk sequence only for moving/daylight birds.
    // Normal reduced-motion and paused preview paths send t=0.
    src={0,0,CHICKEN_FRAME,CHICKEN_FRAME}
    if !daylight || !(t>0 && t<1e7) || index<0 {return}
    src.x=f32(CHICKEN_FRAME*(int(t*5+f32(index)*0.65)%CHICKEN_WALK_FRAMES))
    src.y=CHICKEN_FRAME
    flip=math.cos(t*0.48+f32(index)*2.39996)>0
    return
}

art_farm_chicken_sprite :: proc(p:rl.Vector2,t:f32,index:int,daylight,ready:bool)->bool {
    if chicken_atlas.texture.id==0 {return false}
    src,flip:=farm_chicken_frame(t,index,daylight)
    art_shadow(p.x,p.y+3,15)
    if !character_atlas_draw(&chicken_atlas,src,p,CHICKEN_SCALE,flip,CHICKEN_FEET) {return false}
    if ready {
        art_dot(p.x,p.y-28,4.2,art_deep)
        art_dot(p.x,p.y-28,2.6,art_gold)
    }
    return true
}

test_farm_chicken_sprite :: proc() {
    still,still_flip:=farm_chicken_frame(0,8,true)
    night_src,night_flip:=farm_chicken_frame(4,8,false)
    first,first_flip:=farm_chicken_frame(0.05,0,true)
    next,_:=farm_chicken_frame(0.25,0,true)
    _,turned:=farm_chicken_frame(8,0,true)
    test_require(still=={0,0,32,32} && night_src==still && !still_flip && !night_flip,
        "Farm R2 chicken uses the same still frame for night and reduced motion")
    test_require(first=={0,32,32,32} && next=={32,32,32,32} && first_flip && !turned,
        "Farm R2 chicken advances through authored frames and faces its real stride")
    // Visible alpha bounds measured from the local PNG (y 9..23).
    test_require((CHICKEN_FEET.y-9)*CHICKEN_SCALE<=36 &&
        max(CHICKEN_FEET.x-9,23-CHICKEN_FEET.x)*CHICKEN_SCALE<=18 &&
        !art_farm_chicken_sprite({},1,0,true,false),
        "Farm R2 chicken feet and silhouette fit the paint cull box; missing art uses fallback")
}
