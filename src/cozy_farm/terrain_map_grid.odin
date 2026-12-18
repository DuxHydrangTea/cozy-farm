package cozy_farm_runtime

import "core:math"
import "core:testing"
import rl "vendor:raylib"

TERRAIN_MAP_TILE_UNITS :: 32
TERRAIN_MAP_COLS :: (i32(WORLD_W)+TERRAIN_MAP_TILE_UNITS-1)/TERRAIN_MAP_TILE_UNITS
TERRAIN_MAP_ROWS :: (i32(WORLD_H)+TERRAIN_MAP_TILE_UNITS-1)/TERRAIN_MAP_TILE_UNITS
Terrain_Cell_Range :: struct {col_begin,col_end,row_begin,row_end:i32}

// Farm and Town have independent layers on the same canonical map grid.
// This scale applies to art placement only, not movement or save positions.
terrain_map_grid :: proc(area:Area)->Terrain_Grid {
    switch area {
    case .Farm,.Town: return {world_units_per_tile=TERRAIN_MAP_TILE_UNITS}
    }
    return {}
}

terrain_map_has_cell :: proc(cell:Terrain_Tile_Cell)->bool {
    return cell.col>=0 && cell.col<TERRAIN_MAP_COLS && cell.row>=0 && cell.row<TERRAIN_MAP_ROWS
}

// Return a matching source/destination pair. A partial edge clips the source
// at the same scale, so the final row is not a vertically squashed tile.
terrain_map_draw_rects :: proc(area:Area,cell,atlas_cell:Terrain_Tile_Cell,sheet_w,sheet_h:i32)->(source,dest:rl.Rectangle,ok:bool) {
    if !terrain_map_has_cell(cell) {return {},{},false}
    grid:=terrain_map_grid(area)
    source,ok=terrain_tile_source_rect(atlas_cell,sheet_w,sheet_h)
    if !ok {return {},{},false}
    dest,ok=terrain_tile_world_rect(grid,cell)
    if !ok {return {},{},false}
    w:=min(dest.width,grid.origin.x+WORLD_W-dest.x)
    h:=min(dest.height,grid.origin.y+WORLD_H-dest.y)
    source.width*=w/dest.width
    source.height*=h/dest.height
    dest.width,dest.height=w,h
    return source,dest,true
}

// End indices are exclusive. Clip in world space before converting, so
// an overview or off-map camera cannot generate out-of-range indices.
terrain_map_visible_cells :: proc(area:Area,view:Draw_View)->Terrain_Cell_Range {
    if !view.valid {return {0,TERRAIN_MAP_COLS,0,TERRAIN_MAP_ROWS}}
    grid:=terrain_map_grid(area)
    if !terrain_grid_valid(grid) {return {}}
    l,r:=clamp(view.left-grid.origin.x,0,WORLD_W),clamp(view.right-grid.origin.x,0,WORLD_W)
    t,b:=clamp(view.top-grid.origin.y,0,WORLD_H),clamp(view.bottom-grid.origin.y,0,WORLD_H)
    if !(l<r && t<b) {return {}}
    n:=grid.world_units_per_tile
    return {i32(math.floor(l/n)),i32(math.ceil(r/n)),i32(math.floor(t/n)),i32(math.ceil(b/n))}
}

// root-odin-test: terrain_map_grid_headless_test
terrain_map_grid_headless_test :: proc(t:^testing.T) {
    farm,town:=terrain_map_grid(.Farm),terrain_map_grid(.Town)
    testing.expect(t,farm.origin=={0,0} && farm==town && farm.world_units_per_tile==32 &&
                     TERRAIN_MAP_COLS==50 && TERRAIN_MAP_ROWS==32,"both legacy maps use the same 50 by 32 art grid")
    src,dst,ok:=terrain_map_draw_rects(.Farm,{49,31},{1,2},48,80)
    testing.expect(t,ok && src=={16,32,16,4} && dst=={1568,992,32,8},
                     "bottom row clips to four source pixels; no scaling or wrapped sampling")
    src,dst,ok=terrain_map_draw_rects(.Town,{0,30},{2,4},48,80)
    testing.expect(t,ok && src=={32,64,16,16} && dst=={0,960,32,32},
                     "interior cell remains a full 16-pixel source rectangle")
    _,_,outside:=terrain_map_draw_rects(.Farm,{0,32},{0,0},16,16)
    _,_,bad_frame:=terrain_map_draw_rects(.Town,{0,0},{1,0},16,16)
    testing.expect(t,!outside && !bad_frame,"outside world or atlas cells are rejected")

    full:=terrain_map_visible_cells(.Farm,{})
    crop:=terrain_map_visible_cells(.Town,{left=32,top=960,right=64,bottom=1001,valid=true})
    off:=terrain_map_visible_cells(.Town,{left=1600,top=0,right=1900,bottom=100,valid=true})
    testing.expect(t,full=={0,50,0,32} && crop=={1,2,30,32} && off=={},
                     "view restriction retains the final row and skips a fully off-map camera")
}
