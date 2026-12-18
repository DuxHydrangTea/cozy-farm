package cozy_farm_runtime

import rl "vendor:raylib"

// Decorative post uses the map's real tile center. It is not a world target.
TOWN_POST_CELL :: Terrain_Tile_Cell{8,14}
Town_Wayfinding :: enum {Farm,Plaza,Stalls}
Town_Wayplate :: struct {en:cstring,vi:string,goal:rl.Vector2}
@(rodata) TOWN_WAYPLATES := [Town_Wayfinding]Town_Wayplate{
    .Farm={"To farm","Về trại",GATE_TOWN},
    .Plaza={"Plaza","Quảng trường",FESTIVAL_PLAZA_POINT},
    .Stalls={"Stalls","Dãy quầy",STALL_POS[0]},
}

town_waypost_anchor :: proc()->rl.Vector2 {
    tile,_:=terrain_tile_world_rect(terrain_map_grid(.Town),TOWN_POST_CELL)
    return {tile.x+tile.width/2,tile.y+tile.height/2}
}

town_waypoint_arrow :: proc(start,goal:rl.Vector2)->rl.Vector2 {
    delta:=goal-start
    if delta=={} {return {}}
    if abs(delta.x)>=abs(delta.y) {return {1 if delta.x>0 else -1,0}}
    return {0,1 if delta.y>0 else -1}
}

town_waypost_visible :: proc(view:Draw_View,at:rl.Vector2)->bool {
    return draw_view_hits(view,at.x-76,at.y-102,at.x+76,at.y+5)
}

town_waypost_arrow_draw :: proc(at,dir:rl.Vector2,ink:rl.Color) {
    if dir=={} {return}
    normal:=rl.Vector2{-dir.y,dir.x}
    tip:=at+dir*7
    tail:=at-dir*7
    head:=at+dir*1
    rl.DrawLineEx(tail,tip,2,ink)
    rl.DrawLineEx(tip,head+normal*5,2,ink)
    rl.DrawLineEx(tip,head-normal*5,2,ink)
}

town_waypost_draw :: proc(g:^Game,view:Draw_View) {
    if g.area!=.Town {return}
    at:=town_waypost_anchor()
    if !town_waypost_visible(view,at) {return}
    dark,wood,ink:=art_deep,art_umber,art_cream
    if g.high_contrast {dark,wood,ink=SCENERY_HC_INK,SCENERY_HC_INK,SCENERY_HC_WHITE}
    art_round(at.x-4,at.y-101,8,102,0.20,wood)
    for entry in Town_Wayfinding {
        plate:=TOWN_WAYPLATES[entry]
        y:=at.y-101+f32(int(entry))*29
        art_round(at.x-76,y,152,25,0.30,dark)
        town_waypost_wood_draw({at.x-76,y,152,25},g.high_contrast)
        if g.high_contrast {art_round(at.x-74,y+2,148,21,0.28,ink)}
        foreground:=dark if g.high_contrast else ink
        town_waypost_arrow_draw({at.x-59,y+12},town_waypoint_arrow(at,plate.goal),foreground)
        if g.vi_ui {
            size:=map_vi_size(plate.vi,115,12)
            vi_draw(plate.vi,i32(at.x)-46,i32(y)+(25-vi_line_height(size))/2,size,foreground)
        } else {
            art_text(plate.en,at.x-46,y+6,13,foreground)
        }
    }
}

test_town_wayfinding :: proc() {
    at:=town_waypost_anchor()
    cell,found:=terrain_cell_at_world(terrain_map_grid(.Town),at)
    test_require(found && cell==TOWN_POST_CELL && at=={272,464} &&
        TOWN_WAYPLATES[.Farm].goal==GATE_TOWN &&
        TOWN_WAYPLATES[.Plaza].goal==FESTIVAL_PLAZA_POINT &&
        TOWN_WAYPLATES[.Stalls].goal==STALL_POS[0],
        "town signs align to the terrain grid and resolve the existing gate, plaza and stalls")
    basic,toward:=TOWN_WAYPLATES[.Farm].goal,TOWN_WAYPLATES[.Stalls].goal
    test_require(town_waypoint_arrow(at,basic)=={-1,0} &&
        town_waypoint_arrow(at,TOWN_WAYPLATES[.Plaza].goal)=={1,0} &&
        town_waypoint_arrow(at,toward)=={0,-1} &&
        town_waypoint_arrow(at,at)=={},"wayfinding arrows point west, east and north toward the real places")
    visible:=Draw_View{left=at.x+60,top=at.y-98,right=at.x+73,bottom=at.y-86,valid=true}
    outside:=Draw_View{left=at.x+90,top=at.y-100,right=at.x+150,bottom=at.y-25,valid=true}
    test_require(town_waypost_visible(visible,at) && !town_waypost_visible(outside,at) &&
        town_waypost_visible({},at),"town post cull retains sign tips and fails open for an unmeasured view")
    g:=new_game();g.area=.Town;g.player=at
    test_require(target_at(&g,at).kind==.None && walk_route_open(.Town,at) &&
        walk_route_find(.Town,TOWN_START,FESTIVAL_PLAZA_POINT).found,
        "decorative signs do not add a target, collision or detour to the approach route")
    fit:=true
    for entry in Town_Wayfinding {
        line:=TOWN_WAYPLATES[entry].vi
        fit=fit && vi_supported(line) && vi_width(line,map_vi_size(line,115,12))<=115
    }
    test_require(fit,"Vietnamese labels fit the placards at the real world width")
}
