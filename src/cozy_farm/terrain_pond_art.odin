package cozy_farm_runtime

import "core:math"
import "core:testing"
import rl "vendor:raylib"

// The pen retains its existing anchor, collision and animal positions. Use
// native 16px cells at a uniform 24 world units on this small local art grid.
POND_BANK_COLS :: 5
POND_BANK_ROWS :: 3
POND_TILE_WORLD :: f32(24)

terrain_pond_rects :: proc(center:rl.Vector2,col,row:i32)->(src,dst:rl.Rectangle,ok:bool) {
    if col<0 || col>=POND_BANK_COLS || row<0 || row>=POND_BANK_ROWS {return {},{},false}
    atlas_col:=i32(1)
    if col==0 {atlas_col=0}
    if col==POND_BANK_COLS-1 {atlas_col=2}
    src,ok=terrain_tile_source_rect({atlas_col,row},48,80)
    if !ok {return {},{},false}
    grid:=Terrain_Grid{
        origin=center-rl.Vector2{POND_BANK_COLS*POND_TILE_WORLD/2,POND_BANK_ROWS*POND_TILE_WORLD/2},
        world_units_per_tile=POND_TILE_WORLD,
    }
    dst,ok=terrain_tile_world_rect(grid,{col,row})
    return
}

POND_RIPPLE_FRAMES :: 8
POND_RIPPLE_FPS :: f32(4)
POND_RIPPLE_LOOP :: f32(POND_RIPPLE_FRAMES)/POND_RIPPLE_FPS

terrain_pond_ripple_source :: proc(col,row:i32,elapsed:f32)->(src:rl.Rectangle,ok:bool) {
    if row!=1 || col<=0 || col>=POND_BANK_COLS-1 {return {},false}
    phase:=f32(0)
    if elapsed>0 && !math.is_inf(elapsed) {
        phase=elapsed-POND_RIPPLE_LOOP*math.floor(elapsed/POND_RIPPLE_LOOP)
    }
    frame:=(i32(phase*POND_RIPPLE_FPS)+(col-1)*2)%POND_RIPPLE_FRAMES
    return terrain_tile_source_rect({frame,0},128,16)
}

terrain_pond_shore_draw :: proc(center:rl.Vector2,elapsed:f32,contrast:bool,view:Draw_View)->bool {
    texture:=terrain_ground_texture(.Duck_Shore)
    // Keep the original, high-contrast-readable pen and old portable art
    // when the local water atlas is absent.
    if contrast || texture.id==0 {return false}
    ripples:=terrain_ground_texture(.Duck_Ripple)
    for row in i32(0)..<POND_BANK_ROWS {
        for col in i32(0)..<POND_BANK_COLS {
            src,dst,ok:=terrain_pond_rects(center,col,row)
            if ok && draw_view_hits(view,dst.x,dst.y,dst.x+dst.width,dst.y+dst.height) {
                if ripples.id!=0 {
                    if ripple,ready:=terrain_pond_ripple_source(col,row,elapsed);ready {
                        rl.DrawTexturePro(ripples,ripple,dst,{},0,rl.WHITE)
                        continue
                    }
                }
                rl.DrawTexturePro(texture,src,dst,{},0,rl.WHITE)
            }
        }
    }
    return true
}

test_terrain_pond_shore :: proc(t:^testing.T) {
    p:=pen_pos(.Duck)
    center:=p+{0,3}
    expected:=[POND_BANK_COLS]f32{0,16,16,16,32}
    for row in i32(0)..<POND_BANK_ROWS {
        for col in i32(0)..<POND_BANK_COLS {
            src,dst,ok:=terrain_pond_rects(center,col,row)
            testing.expect(t,ok && src=={expected[col],f32(row)*16,16,16} &&
                dst=={center.x-60+f32(col)*24,center.y-36+f32(row)*24,24,24})
        }
    }
    _,_,outside:=terrain_pond_rects(center,5,1)
    testing.expect(t,!outside && !terrain_pond_shore_draw(center,0,true,{}))
    g:=new_game()
    g.level=4
    g.player=p+{0,66}
    testing.expect(t,target_at(&g,g.player)=={kind=.Pen,index=int(Beast.Duck)})
    testing.expect(t,world_blocks(.Farm,g.player,p+{0,27}) &&
        !world_blocks(.Farm,g.player,p+{0,46}))
}

test_terrain_pond_ripple :: proc(t:^testing.T) {
    a,a_ok:=terrain_pond_ripple_source(1,1,0)
    b,b_ok:=terrain_pond_ripple_source(1,1,0.5)
    c,c_ok:=terrain_pond_ripple_source(3,1,0)
    wrap,w_ok:=terrain_pond_ripple_source(1,1,POND_RIPPLE_LOOP)
    _,bank:=terrain_pond_ripple_source(0,1,0.5)
    _,north:=terrain_pond_ripple_source(2,0,0.5)
    testing.expect(t,a_ok && b_ok && c_ok && w_ok && !bank && !north)
    testing.expect(t,a=={0,0,16,16} && b=={32,0,16,16} &&
        c=={64,0,16,16} && wrap==a)
}
