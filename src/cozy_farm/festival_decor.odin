package cozy_farm_runtime

import "core:math"
import "core:testing"
import rl "vendor:raylib"

Festival_Decor_Palette :: struct {
    flag, accent, light, thread:rl.Color,
}

festival_decor_palette :: proc(season_index:int) -> Festival_Decor_Palette {
    values:=[4]Festival_Decor_Palette{
        {{196,95,104,255},{119,153,86,255},{253,227,172,255},{72,57,48,255}},
        {{213,150,55,255},{115,151,98,255},{255,241,179,255},{69,55,43,255}},
        {{177,81,62,255},{190,131,55,255},{252,221,153,255},{77,55,42,255}},
        {{101,132,145,255},{151,114,123,255},{241,234,211,255},{58,66,64,255}},
    }
    return values[clamp(season_index,0,3)]
}

festival_decor_luma :: proc(c:rl.Color) -> int {return int(c.r)*3+int(c.g)*6+int(c.b)}
festival_decor_palette_ok :: proc() -> bool {
    prev:Festival_Decor_Palette
    for season_index in 0..<4 {
        p:=festival_decor_palette(season_index)
        if p.flag.a!=255 || p.accent.a!=255 || p.light.a!=255 || p.thread.a!=255 {return false}
        if festival_decor_luma(p.light)-festival_decor_luma(p.thread)<1300 {return false}
        if season_index>0 && (p.flag==prev.flag || p.accent==prev.accent) {return false}
        prev=p
    }
    return festival_decor_palette(-1)==festival_decor_palette(0) &&
           festival_decor_palette(4)==festival_decor_palette(3)
}

festival_bunting_y :: proc(base,phase,t:f32) -> f32 {
    return base+11*(1-phase*phase)+1.3*math.sin(t*1.5+phase*4)
}

festival_bunting :: proc(p:rl.Vector2,t:f32,palette:Festival_Decor_Palette,contrast:bool) {
    // A suspended strand on the north edge of the fountain square, well away
    // from the east/west walking lane and all stall labels.
    base_y:=p.y-73
    last_x,last_y:=p.x-105,festival_bunting_y(base_y,-1,t)
    for i in 1..=14 {
        f:=f32(i)/14
        x,y:=p.x-105+210*f,festival_bunting_y(base_y,2*f-1,t)
        art_line(last_x,last_y,x,y,1.4,palette.thread)
        last_x,last_y=x,y
    }
    for i in 0..<11 {
        f:=f32(i+1)/12
        x,y:=p.x-105+210*f,festival_bunting_y(base_y,2*f-1,t)
        clr:=palette.flag if i%2==0 else palette.accent
        ink:=palette.thread
        if contrast {ink=SCENERY_HC_INK}
        if festival_bunting_sprite({x,y},t,i,contrast) {
            art_dot(x,y-1.0,1.45,clr) // The seasonal thread beads remain visible.
            continue
        }
        if i%2==0 {
            rl.DrawTriangle({x-6,y},{x,y+13},{x+6,y},ink)
            rl.DrawTriangle({x-4.3,y+1},{x,y+10},{x+4.3,y+1},clr)
        } else {
            art_round(x-5.5,y,11,11,0.32,ink)
            art_round(x-4,y+1,8,8.4,0.32,clr)
        }
        art_dot(x,y+3.6,1.2,palette.light)
    }
    art_dot(p.x-105,festival_bunting_y(base_y,-1,t),3.2,palette.thread)
    art_dot(p.x+105,festival_bunting_y(base_y,1,t),3.2,palette.thread)
}

festival_lanterns :: proc(p:rl.Vector2,t:f32,palette:Festival_Decor_Palette,contrast:bool) {
    for side in -1..=1 {
        if side==0 {continue}
        for i in 0..<2 {
            // Small glowing ornaments sit only on the existing planter rim.
            x:=p.x+f32(side)*(66+f32(i)*11)
            y:=p.y-9+f32(i)*9
            halo:=0.18+0.04*math.sin(t*1.7+f32(i+side))
            radius:=10.5+1.2*math.sin(t*1.3+f32(i))
            rl.DrawCircleGradient(i32(x),i32(y),radius,rl.Fade(palette.light,halo),rl.Fade(palette.light,0))
            thread,light:=palette.thread,palette.light
            if contrast {thread,light=SCENERY_HC_INK,SCENERY_HC_WHITE}
            art_round(x-3.6,y-4,7.2,8,0.35,thread)
            art_round(x-2.2,y-2.6,4.4,5.2,0.34,light)
        }
    }
}

festival_petals :: proc(p:rl.Vector2,t:f32,palette:Festival_Decor_Palette) {
    // Decorative pavement flecks only; they never imply an interactable tile.
    for i in 0..<16 {
        side:=f32(-1) if i%2==0 else 1
        x:=p.x+side*(49+art_noise(901+i)*47)+math.sin(t*0.38+f32(i))*2
        y:=p.y+13+art_noise(943+i)*24+math.cos(t*0.32+f32(i))*1.7
        tint:=palette.light if i%3==0 else palette.flag
        art_dot(x,y,1.35+art_noise(505+i)*0.55,rl.Fade(tint,0.76))
    }
}

festival_decor_open_at :: proc(g:^Game,clock:f32)->bool {
    return festival_day(g) && clock>=FESTIVAL_OPEN && clock<FESTIVAL_CLOSE
}

festival_draw_decor :: proc(g:^Game,elapsed:f32,view:Draw_View={}) {
    if g.area!=.Town {return}
    palette:=festival_decor_palette(season(g.day))
    if festival_decor_visible(view,FOUNTAIN_POS,.Petals) {festival_petals(FOUNTAIN_POS,elapsed,palette)}
    if festival_decor_visible(view,FOUNTAIN_POS,.Bunting) {festival_bunting(FOUNTAIN_POS,elapsed,palette,g.high_contrast)}
    if festival_decor_visible(view,FOUNTAIN_POS,.Lanterns) {festival_lanterns(FOUNTAIN_POS,elapsed,palette,g.high_contrast)}
}

// root-odin-test: festival_decor_palette_test
festival_decor_palette_test :: proc(t:^testing.T) {
    testing.expect(t,festival_decor_palette_ok(),"four contrasting festival palettes and bounded season selection")
}

