package cozy_farm_runtime

import "core:testing"
import rl "vendor:raylib"

FOUNTAIN_TILE_WORLD :: f32(22)

terrain_fountain_basin_rects :: proc(center:rl.Vector2,col,row:i32)->(src,dst:rl.Rectangle,ok:bool) {
    if col<0 || col>=3 || row<0 || row>=3 {return {},{},false}
    src,ok=terrain_tile_source_rect({col,row},48,80)
    if !ok {return {},{},false}
    grid:=Terrain_Grid{origin=center+{-33,-33},world_units_per_tile=FOUNTAIN_TILE_WORLD}
    dst,ok=terrain_tile_world_rect(grid,{col,row})
    return
}

terrain_fountain_basin_draw :: proc(center:rl.Vector2,contrast:bool,view:Draw_View)->bool {
    texture:=terrain_ground_texture(.Fountain_Stone)
    if contrast || texture.id==0 {return false}
    for row in i32(0)..<3 {
        for col in i32(0)..<3 {
            src,dst,ok:=terrain_fountain_basin_rects(center,col,row)
            if ok && draw_view_hits(view,dst.x,dst.y,dst.x+dst.width,dst.y+dst.height) {
                rl.DrawTexturePro(texture,src,dst,{},0,rl.WHITE)
            }
        }
    }
    return true
}

terrain_fountain_approach_box :: proc(center:rl.Vector2)->rl.Rectangle {
    // Start below the existing collision clearance (+24 and player radius).
    // This joins the avenue without implying travel through the water.
    return {center.x-17,center.y+34,34,17}
}

terrain_fountain_approach_draw :: proc(center:rl.Vector2,contrast:bool,view:Draw_View) {
    if contrast {return}
    _=terrain_pavement_draw(.Town,terrain_fountain_approach_box(center),view)
}

test_terrain_fountain_art :: proc(t:^testing.T) {
    for row in i32(0)..<3 {
        for col in i32(0)..<3 {
            s,d,ok:=terrain_fountain_basin_rects(FOUNTAIN_POS,col,row)
            testing.expect(t,ok && s=={f32(col)*16,f32(row)*16,16,16} &&
                d=={FOUNTAIN_POS.x-33+f32(col)*22,FOUNTAIN_POS.y-33+f32(row)*22,22,22})
        }
    }
    p:=FOUNTAIN_POS
    apron:=terrain_fountain_approach_box(p)
    testing.expect(t,apron.y>p.y+24+WORLD_PLAYER_RADIUS &&
        apron.y<RAIN_TOWN_MAIN_ROAD.y && apron.y+apron.height>=RAIN_TOWN_MAIN_ROAD.y)
    testing.expect(t,world_blocks(.Town,p+{0,61},p+{0,29}) &&
        !world_blocks(.Town,p+{0,61},p+{0,34}))
    route:=walk_route_find(.Town,TOWN_START,FESTIVAL_PLAZA_POINT)
    testing.expect(t,route.found)
    g:=new_game()
    g.area=.Town;g.player=FESTIVAL_PLAZA_POINT;g.day=7;g.clock=FESTIVAL_OPEN
    before:=g.player
    _=interact(&g,{kind=.Festival_Board})
    testing.expect(t,g.panel==.Festival && g.player==before && g.day==7)
}
