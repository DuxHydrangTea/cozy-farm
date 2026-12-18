package cozy_farm_runtime

import "core:math"
import rl "vendor:raylib"

farm_chest_body :: proc(x,y,size:f32,contrast:bool) {
    ink:=art_ink
    wood:=rl.Color{152,104,63,255}
    lid:=rl.Color{201,150,91,255}
    strap:=rl.Color{100,76,54,255}
    lock:=art_gold
    if contrast {
        ink=SCENERY_HC_INK
        wood=rl.Color{211,182,142,255}
        lid=SCENERY_HC_WHITE
        strap=SCENERY_HC_INK
        lock=SCENERY_HC_WHITE
    }
    x0,y0:=x-size*0.50,y-size*0.29
    edge:=max(1.2,size*0.050)
    art_round(x0,y0+size*0.07,size,size*0.54,0.27,ink)
    art_round(x0+edge,y0+size*0.07+edge,size-2*edge,size*0.54-2*edge,0.25,wood)
    art_round(x0,y0,size,size*0.30,0.34,ink)
    art_round(x0+edge,y0+edge,size-2*edge,size*0.30-2*edge,0.31,lid)
    for sign in -1..=1 {
        if sign==0 {continue}
        sx:=x+size*0.30*f32(sign)
        art_line(sx,y0+edge,sx,y0+size*0.54,max(1.25,size*0.069),strap)
    }
    art_line(x0+edge,y0+size*0.31,x0+size-edge,y0+size*0.31,max(1.2,size*0.05),ink)
    art_round(x-size*0.13,y0+size*0.20,size*0.26,size*0.21,0.33,ink)
    art_round(x-size*0.088,y0+size*0.234,size*0.176,size*0.142,0.31,lock)
    art_dot(x,y0+size*0.297,max(0.85,size*0.027),ink)
}

// Centered at (x,y), fitting the requested square; no inventory or focus state.
farm_chest_icon :: proc(x,y,size:f32,contrast:=false) {
    if !(size>=8 && size<=512) {return}
    farm_chest_body(x,y,size,contrast)
}

farm_chest_draw_world :: proc(g:^Game,elapsed:f32,clean:=false,view:Draw_View={}) {
    if g==nil || g.area!=.Farm {return}
    p:=FARM_CHEST_POS
    art_shadow(p.x,p.y+7,24)
    if !farm_structure_draw(.Chest,p,g.high_contrast,view) {
        farm_chest_icon(p.x,p.y-2,34,g.high_contrast)
    }
    // A faint warm reflection only in the interactive scene. Never needed
    // for recognition; clean captures and still frames retain the wood chest.
    if clean || g.high_contrast || !(elapsed>0 && elapsed<1000000) {return}
    glint:=max(0,math.sin(elapsed*1.4)-0.58)
    if glint>0 {art_dot(p.x-1,p.y-3,1.1,rl.Fade(art_cream,0.77*glint))}
}

