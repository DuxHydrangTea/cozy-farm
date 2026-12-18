package cozy_farm_runtime

import "core:testing"
import rl "vendor:raylib"

// Four outer corners of the dry farmland patch in the 7 by 8 Cute Fantasy
// atlas. The interior-facing edges are soil; no wet-state art is implied.
@(rodata) FARM_SOIL_CORNERS := [2][2]Terrain_Tile_Cell{
    {{1,0},{3,0}},
    {{1,2},{3,2}},
}

farm_plot_soil_rects :: proc(index:int,qx,qy:i32)->(rl.Rectangle,rl.Rectangle,bool) {
    if index<0 || index>=plot_capacity(4) || qx<0 || qx>=PLOT_GRID_SIDE || qy<0 || qy>=PLOT_GRID_SIDE {
        return {},{},false
    }
    cell:=plot_terrain_cell(index)
    cell.col+=qx
    cell.row+=qy
    sheet:=TERRAIN_GROUND_SHEETS[.Farmland]
    return terrain_map_draw_rects(.Farm,cell,FARM_SOIL_CORNERS[qy][qx],sheet.width,sheet.height)
}

farm_plot_soil_ready :: proc()->bool {return terrain_ground_texture(.Farmland).id!=0}

farm_plot_soil_draw :: proc(index:int)->bool {
    if index<0 || !farm_plot_soil_ready() {return false}
    texture:=terrain_ground_texture(.Farmland)
    sources,targets:[PLOT_GRID_SIDE*PLOT_GRID_SIDE]rl.Rectangle
    for y in 0..<PLOT_GRID_SIDE {
        for x in 0..<PLOT_GRID_SIDE {
            i:=y*PLOT_GRID_SIDE+x
            src,dst,ok:=farm_plot_soil_rects(index,i32(x),i32(y))
            if !ok {return false}
            sources[i],targets[i]=src,dst
        }
    }
    for src,i in sources {rl.DrawTexturePro(texture,src,targets[i],{},0,rl.WHITE)}
    return true
}

// root-odin-test: farm_plot_soil_headless_test
farm_plot_soil_headless_test :: proc(t:^testing.T) {
    src,dst,ok:=farm_plot_soil_rects(0,0,0)
    testing.expect(t,ok && src=={16,0,16,16} && dst=={352,416,32,32},
                     "first soil quadrant follows its atlas cell and the actual first plot")
    src,dst,ok=farm_plot_soil_rects(35,1,1)
    testing.expect(t,ok && src=={48,32,16,16} && dst=={896,640,32,32},
                     "bottom-right soil quadrant meets the last plot center without rescaling")
    for i in 0..<plot_capacity(4) {
        r:=plot_world_footprint(i)
        for y in 0..<PLOT_GRID_SIDE {
            for x in 0..<PLOT_GRID_SIDE {
                _,q,valid:=farm_plot_soil_rects(i,i32(x),i32(y))
                testing.expect(t,valid && q=={r.x+32*f32(x),r.y+32*f32(y),32,32},
                                 "soil quadrants occupy exactly the stable field footprint")
            }
        }
    }
    _,_,outside:=farm_plot_soil_rects(36,0,0)
    _,_,bad_quadrant:=farm_plot_soil_rects(0,2,0)
    testing.expect(t,!outside && !bad_quadrant,"soil renderer cannot paint outside a valid plot and quadrant")
}
