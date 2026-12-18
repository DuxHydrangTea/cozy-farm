package cozy_farm_runtime

import "core:testing"
import rl "vendor:raylib"

PLOT_GRID_ORIGIN :: Terrain_Tile_Cell{11,13}
PLOT_GRID_SIDE :: 2

plot_terrain_cell :: proc(i:int)->Terrain_Tile_Cell {
    return {
        PLOT_GRID_ORIGIN.col+PLOT_GRID_SIDE*i32(i%PLOT_COLUMNS),
        PLOT_GRID_ORIGIN.row+PLOT_GRID_SIDE*i32(i/PLOT_COLUMNS),
    }
}

plot_world_footprint :: proc(i:int)->rl.Rectangle {
    r,_:=terrain_tile_world_rect(terrain_map_grid(.Farm),plot_terrain_cell(i))
    r.width*=PLOT_GRID_SIDE
    r.height*=PLOT_GRID_SIDE
    return r
}

// Save records use the same stable index; position is derived at runtime.
plot_pos :: proc(i:int)->rl.Vector2 {
    r:=plot_world_footprint(i)
    return {r.x+r.width/2,r.y+r.height/2}
}

// root-odin-test: farm_plot_grid_headless_test
farm_plot_grid_headless_test :: proc(t:^testing.T) {
    g:=new_game()
    testing.expect(t,plot_world_footprint(0)=={352,416,64,64} && plot_pos(0)=={384,448} &&
                     plot_pos(35)=={896,640},"first and final plots are centered in aligned 2 by 2 tile footprints")
    testing.expect(t,target_at(&g,plot_pos(5),true)=={.Plot,5} &&
                     target_at(&g,plot_pos(6),true).kind!=.Plot,"initial unlocks retain their saved plot indices")
    g.level=4
    for _,i in g.plots {
        r:=plot_world_footprint(i)
        c:=plot_terrain_cell(i)
        last:=Terrain_Tile_Cell{c.col+PLOT_GRID_SIDE-1,c.row+PLOT_GRID_SIDE-1}
        testing.expect(t,terrain_map_has_cell(c) && terrain_map_has_cell(last) &&
                         r.x+r.width/2==plot_pos(i).x && r.y+r.height/2==plot_pos(i).y &&
                         target_at(&g,plot_pos(i),true)=={.Plot,i} &&
                         target_at(&g,plot_pos(i),false)=={.Plot,i},
                         "one stable plot index maps to the same world anchor and interaction target")
    }
    a,b,c:=plot_world_footprint(0),plot_world_footprint(1),plot_world_footprint(PLOT_COLUMNS)
    testing.expect(t,a.x+a.width==b.x && a.y+a.height==c.y,"adjacent 2 by 2 footprints meet exactly")
}
