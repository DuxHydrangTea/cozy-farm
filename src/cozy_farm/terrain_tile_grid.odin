package cozy_farm_runtime

import "core:math"
import "core:testing"
import rl "vendor:raylib"

TERRAIN_SOURCE_TILE_PX :: 16

Terrain_Tile_Cell :: struct {col,row:i32}
Terrain_Grid :: struct {
    origin:rl.Vector2,
    world_units_per_tile:f32,
}

// Compact terrain sheets have no margin or spacing. Frames or props spanning
// multiple cells are authored separately; do not crop them into single tiles.
terrain_tile_source_rect :: proc(cell:Terrain_Tile_Cell,sheet_w,sheet_h:i32)->(rl.Rectangle,bool) {
    n :: TERRAIN_SOURCE_TILE_PX
    if sheet_w<=0 || sheet_h<=0 || sheet_w%n!=0 || sheet_h%n!=0 ||
       cell.col<0 || cell.row<0 || cell.col>=sheet_w/n || cell.row>=sheet_h/n {
        return {},false
    }
    return {f32(cell.col*n),f32(cell.row*n),n,n},true
}

terrain_grid_valid :: proc(grid:Terrain_Grid)->bool {
    return grid.world_units_per_tile>0 && !math.is_inf(grid.world_units_per_tile) &&
           !math.is_nan(grid.origin.x) && !math.is_inf(grid.origin.x) &&
           !math.is_nan(grid.origin.y) && !math.is_inf(grid.origin.y)
}

terrain_tile_world_rect :: proc(grid:Terrain_Grid,cell:Terrain_Tile_Cell)->(rl.Rectangle,bool) {
    if !terrain_grid_valid(grid) {return {},false}
    size:=grid.world_units_per_tile
    x:=grid.origin.x+f32(cell.col)*size
    y:=grid.origin.y+f32(cell.row)*size
    if math.is_inf(x) || math.is_inf(y) {return {},false}
    return {x,y,size,size},true
}

terrain_cell_at_world :: proc(grid:Terrain_Grid,p:rl.Vector2)->(Terrain_Tile_Cell,bool) {
    if !terrain_grid_valid(grid) {return {},false}
    x:=(f64(p.x)-f64(grid.origin.x))/f64(grid.world_units_per_tile)
    y:=(f64(p.y)-f64(grid.origin.y))/f64(grid.world_units_per_tile)
    // Ordered checks reject NaN and out-of-range casts. Floor also puts a
    // point just before the origin in cell -1, not in the first cell.
    if !(x>=-2147483648 && x<2147483648 && y>=-2147483648 && y<2147483648) {return {},false}
    return {i32(math.floor(x)),i32(math.floor(y))},true
}

// root-odin-test: terrain_tile_grid_headless_test
terrain_tile_grid_headless_test :: proc(t:^testing.T) {
    single,single_ok:=terrain_tile_source_rect({},16,16)
    testing.expect(t,single_ok && single=={0,0,16,16},"one 16-pixel image is one source cell")
    last,last_ok:=terrain_tile_source_rect({6,7},112,128)
    testing.expect(t,last_ok && last=={96,112,16,16},"last farmland atlas cell is addressed at 16-pixel strides")
    _,outside:=terrain_tile_source_rect({7,7},112,128)
    _,negative:=terrain_tile_source_rect({-1,0},112,128)
    _,misaligned:=terrain_tile_source_rect({},111,128)
    testing.expect(t,!outside && !negative && !misaligned,"invalid source coordinates or a partial-cell sheet are rejected")

    grid:=Terrain_Grid{origin={12,20},world_units_per_tile=32}
    world,world_ok:=terrain_tile_world_rect(grid,{2,3})
    testing.expect(t,world_ok && world=={76,116,32,32},"world scale and origin are independent of atlas pixels")
    before,before_ok:=terrain_cell_at_world(grid,{11.5,19.5})
    inside,inside_ok:=terrain_cell_at_world(grid,{43.5,51.5})
    edge,edge_ok:=terrain_cell_at_world(grid,{44,52})
    testing.expect(t,before_ok && before=={-1,-1} && inside_ok && inside=={0,0} &&
                     edge_ok && edge=={1,1},"world cells use half-open bounds on both sides of the origin")
    _,bad_grid:=terrain_cell_at_world({}, {12,20})
    _,far_point:=terrain_cell_at_world(grid,{1e20,20})
    testing.expect(t,!bad_grid && !far_point,"unconfigured grids and unrepresentable coordinates are rejected")
}
