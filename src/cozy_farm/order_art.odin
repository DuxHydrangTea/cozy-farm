package cozy_farm_runtime

import rl "vendor:raylib"

// Center (x,y) anchors both icons; status is shown by the seal glyph, never
// by color alone. At board size 34–48, control labels remain separate text.
order_draw_stamp :: proc(x,y,size:f32,claimed:bool,contrast:=false) {
    if size<8 {return}
    outline:=art_deep
    paper:=art_cream
    seal:=art_gold
    if claimed {seal=art_leaf}
    if contrast {
        outline=SCENERY_HC_INK
        paper=SCENERY_HC_WHITE
        seal=SCENERY_HC_WHITE
    }
    k:=size
    l,t:=x-0.46*k,y-0.34*k
    w,h:=0.80*k,0.60*k
    edge:=max(1.05,0.052*k)
    art_round(l,t,w,h,0.24,outline)
    art_round(l+edge,t+edge,w-2*edge,h-2*edge,0.22,paper)
    hinge_x,hinge_y:=l+w/2,t+h*0.59
    fold:=max(1.0,0.033*k)
    art_line(l+0.083*k,t+0.09*k,hinge_x,hinge_y,fold,outline)
    art_line(l+w-0.083*k,t+0.09*k,hinge_x,hinge_y,fold,outline)
    art_line(l+0.083*k,t+h-0.085*k,l+0.24*k,t+h*0.66,fold,outline)

    sx,sy:=x+0.30*k,y+0.19*k
    art_dot(sx,sy,0.18*k,outline)
    art_dot(sx,sy,0.141*k,seal)
    stroke:=max(1.1,0.046*k)
    if claimed {
        art_line(sx-0.077*k,sy+0.005*k,sx-0.021*k,sy+0.056*k,stroke,outline)
        art_line(sx-0.021*k,sy+0.056*k,sx+0.081*k,sy-0.063*k,stroke,outline)
    } else {
        art_line(sx,sy-0.072*k,sx,sy+0.003*k,stroke,outline)
        art_line(sx,sy+0.003*k,sx+0.067*k,sy+0.036*k,stroke,outline)
    }
}

