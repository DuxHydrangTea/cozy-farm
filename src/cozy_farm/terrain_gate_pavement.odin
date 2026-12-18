package cozy_farm_runtime

import "core:testing"
import rl "vendor:raylib"

farm_gate_pavement_box :: proc(p:rl.Vector2)->rl.Rectangle {
    // Inside the old rounded apron, clear of its darker external rim.
    return {p.x-43,p.y-3,86,26}
}

terrain_gate_pavement_rects :: proc(cell:Terrain_Tile_Cell,box:rl.Rectangle,area:=Area.Farm)->(src,dst:rl.Rectangle,ok:bool) {
    src,dst,ok=terrain_ground_path_rects(area,cell,box)
    if !ok {return {},{},false}
    // The upper-left 2x2 block is filled brick. Its adjacent atlas cells
    // are decorative frames; never sample them to complete a partial tile.
    atlas,available:=terrain_tile_source_rect({cell.col%2,cell.row%2},144,128)
    if !available {return {},{},false}
    src.x+=atlas.x
    src.y+=atlas.y
    return
}

terrain_gate_pavement_draw :: proc(p:rl.Vector2,view:Draw_View)->bool {
    return terrain_pavement_draw(.Farm,farm_gate_pavement_box(p),view)
}

terrain_pavement_draw :: proc(area:Area,box:rl.Rectangle,view:Draw_View)->bool {
    texture:=terrain_ground_texture(.Gate_Pavement)
    if texture.id==0 {return false}
    if !draw_view_hits(view,box.x,box.y,box.x+box.width,box.y+box.height) {return true}
    cells:=terrain_map_visible_cells(area,{box.x,box.y,box.x+box.width,box.y+box.height,true})
    for row in cells.row_begin..<cells.row_end {
        for col in cells.col_begin..<cells.col_end {
            src,dst,ok:=terrain_gate_pavement_rects({col,row},box,area)
            if ok {rl.DrawTexturePro(texture,src,dst,{},0,rl.WHITE)}
        }
    }
    return true
}

test_terrain_gate_pavement :: proc(t:^testing.T) {
    box:=farm_gate_pavement_box(GATE_FARM)
    testing.expect(t,box=={1407,507,86,26})
    s,d,ok:=terrain_gate_pavement_rects({43,15},box)
    testing.expect(t,ok && s=={31.5,29.5,0.5,2.5} && d=={1407,507,1,5})
    a,next,other:=terrain_gate_pavement_rects({44,15},box)
    testing.expect(t,other && d.x+d.width==next.x && a=={0,29.5,16,2.5})
    _,_,outside:=terrain_gate_pavement_rects({47,16},box)
    testing.expect(t,!outside)
    g:=new_game()
    g.player=GATE_FARM
    testing.expect(t,farm_gate_forecast(&g,false).shown &&
        target_at(&g,g.player).kind==.Gate && interact(&g,{kind=.Gate}))
    swap_area(&g)
    testing.expect(t,g.area==.Town && !farm_gate_forecast(&g,false).shown)
    g.player=GATE_TOWN
    testing.expect(t,target_at(&g,g.player).kind==.Gate && interact(&g,{kind=.Gate}))
    swap_area(&g)
    testing.expect(t,g.area==.Farm)
}
