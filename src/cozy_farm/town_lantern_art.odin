package cozy_farm_runtime

import "core:math"
import rl "vendor:raylib"

TOWN_LANTERN_SOURCE :: rl.Rectangle{0,0,16,16}
@(private) town_lantern_atlas:Character_Atlas

town_lantern_assets_open :: proc()->bool {
    return character_atlas_open(&town_lantern_atlas,"assets/Outdoor decoration/Lantern.png",16,16)
}
town_lantern_assets_close :: proc() {character_atlas_close(&town_lantern_atlas)}

town_lantern_box :: proc(center:rl.Vector2,zoom:f32)->(rl.Rectangle,bool) {
    if !(zoom>0 && zoom<=10) {return {},false}
    // The lamp's art center sits on the old flame position, not on the path.
    return {center.x-8*zoom,center.y-7*zoom,16*zoom,16*zoom},true
}

town_lantern_object :: proc(p:rl.Vector2,camera:rl.Camera2D,elapsed,strength:f32,contrast:bool) {
    if !(strength>0) {return}
    c:=rl.GetWorldToScreen2D(p,camera)
    box,ok:=town_lantern_box(c,camera.zoom)
    if contrast || !ok || town_lantern_atlas.texture.id==0 {
        art_glowing_lamp(p,camera,elapsed,strength)
        return
    }
    radius:=(21+1.6*math.sin(elapsed*2.6+p.x*0.2))*camera.zoom
    rl.DrawCircleGradient(i32(c.x),i32(c.y),radius,rl.Fade(art_gold,0.52*strength),rl.Fade(art_gold,0))
    rl.DrawTexturePro(town_lantern_atlas.texture,TOWN_LANTERN_SOURCE,box,{},0,rl.Fade(rl.WHITE,strength))
}

test_town_lantern_art :: proc() {
    px:=rl.Vector2{320,240}
    one,yes:=town_lantern_box(px,1)
    two,hi:=town_lantern_box(px,2)
    _,bad:=town_lantern_box(px,0)
    test_require(yes && hi && !bad && one=={312,233,16,16} &&
        two=={304,226,32,32} && TOWN_LANTERN_SOURCE=={0,0,16,16},
        "Town lantern keeps the existing projected flame center at each camera zoom")
    test_require(!world_blocks(.Town,GATE_TOWN+{0,20},GATE_TOWN) &&
        walk_route_find(.Town,GATE_TOWN,FESTIVAL_PLAZA_POINT).found &&
        !world_blocks(.Farm,GATE_FARM+{0,20},GATE_FARM),"lantern art adds no Town or Farm interaction footprint")
}
