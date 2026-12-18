package cozy_farm_runtime

import rl "vendor:raylib"

panel_pin_mark_valid :: proc(x,y,size:f32) -> bool {
    return draw_view_finite(x) && draw_view_finite(y) && size>=12 && size<=128
}

panel_pin_strokes :: proc(x,y,s,line:f32,ink:rl.Color) {
    // Cap, neck, wide shoulder and point make a diagonal pushpin silhouette.
    art_line(x-0.08*s,y-0.36*s,x+0.29*s,y-0.16*s,line,ink)
    art_line(x+0.105*s,y-0.26*s,x-0.01*s,y-0.04*s,line,ink)
    art_line(x-0.20*s,y-0.16*s,x+0.18*s,y+0.08*s,line,ink)
    art_line(x-0.01*s,y-0.04*s,x-0.22*s,y+0.33*s,line,ink)
}

// Centered, fits the requested square. A check badge marks the pinned state
// independently of color; an outlined pushpin reads on light and dark buttons.
panel_pin_mark :: proc(x,y,size:f32,active,contrast:bool) {
    if !panel_pin_mark_valid(x,y,size) {return}
    edge,fill:=art_ink,art_cream
    if contrast {edge,fill=SCENERY_HC_INK,SCENERY_HC_WHITE}
    px:=x-0.075*size if active else x
    py:=y-0.025*size if active else y
    panel_pin_strokes(px,py,size,max(2.35,0.18*size),edge)
    panel_pin_strokes(px,py,size,max(0.95,0.073*size),fill)
    if active {
        bx,by:=x+0.22*size,y+0.20*size
        art_dot(bx,by,0.23*size,edge)
        art_dot(bx,by,0.17*size,fill)
        w:=max(1.05,0.072*size)
        art_line(bx-0.095*size,by+0.005*size,bx-0.027*size,by+0.070*size,w,edge)
        art_line(bx-0.027*size,by+0.070*size,bx+0.106*size,by-0.070*size,w,edge)
    }
}

test_panel_pin_art :: proc() {
    bad:=transmute(f32)u32(0x7fc00000)
    test_require(panel_pin_mark_valid(0,0,18) && panel_pin_mark_valid(640,360,12) &&
        !panel_pin_mark_valid(0,0,11) && !panel_pin_mark_valid(0,0,129) &&
        !panel_pin_mark_valid(bad,0,18) && !panel_pin_mark_valid(0,0,bad),
        "panel pin geometry accepts compact button sizes and rejects invalid inputs")
}
