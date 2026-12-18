package cozy_farm_runtime

import "core:testing"
import rl "vendor:raylib"

POND_DECK_COLS :: 3
POND_DECK_ROWS :: 2
POND_DECK_TILE_WORLD :: f32(16)
POND_DECK_START :: f32(44)

terrain_pond_deck_rects :: proc(center:rl.Vector2,col,row:i32)->(src,dst:rl.Rectangle,ok:bool) {
    if col<0 || col>=POND_DECK_COLS || row<0 || row>=POND_DECK_ROWS {return {},{},false}
    // Only the three deck cells in the first row. Later rows include shipping
    // bridges with posts: this boardwalk deliberately does not span water.
    src,ok=terrain_tile_source_rect({col,0},144,64)
    if !ok {return {},{},false}
    grid:=Terrain_Grid{origin=center+{-24,POND_DECK_START},world_units_per_tile=POND_DECK_TILE_WORLD}
    dst,ok=terrain_tile_world_rect(grid,{col,row})
    return
}

terrain_pond_deck_draw :: proc(center:rl.Vector2,contrast:bool,view:Draw_View) {
    texture:=terrain_ground_texture(.Duck_Deck)
    if contrast || texture.id==0 {return}
    for row in i32(0)..<POND_DECK_ROWS {
        for col in i32(0)..<POND_DECK_COLS {
            src,dst,ok:=terrain_pond_deck_rects(center,col,row)
            if ok && draw_view_hits(view,dst.x,dst.y,dst.x+dst.width,dst.y+dst.height) {
                rl.DrawTexturePro(texture,src,dst,{},0,rl.WHITE)
            }
        }
    }
}

test_terrain_pond_deck :: proc(t:^testing.T) {
    p:=pen_pos(.Duck)
    for row in i32(0)..<POND_DECK_ROWS {
        for col in i32(0)..<POND_DECK_COLS {
            s,d,ok:=terrain_pond_deck_rects(p,col,row)
            testing.expect(t,ok && s=={f32(col)*16,0,16,16} && d.width==16 && d.height==16)
            testing.expect(t,d.y>=p.y+44 && d.y+d.height<p.y+79)
            testing.expect(t,!world_blocks(.Farm,p+{0,86},{d.x+8,d.y+8}))
        }
    }
    _,_,outside:=terrain_pond_deck_rects(p,1,2)
    testing.expect(t,!outside && world_blocks(.Farm,p+{0,46},p+{0,28}))
    g:=new_game()
    g.level=4
    g.player=p+{0,66}
    testing.expect(t,target_at(&g,g.player)=={kind=.Pen,index=int(Beast.Duck)})
}
