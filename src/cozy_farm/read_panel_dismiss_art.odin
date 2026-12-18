package cozy_farm_runtime

import "core:math"
import rl "vendor:raylib"

read_panel_dismiss_palette :: proc(contrast,hover:bool) -> (fill,ink,edge:rl.Color) {
    if contrast {
        return SCENERY_HC_INK,SCENERY_HC_WHITE,SCENERY_HC_WHITE if hover else SCENERY_HC_INK
    }
    if hover {return {68,79,57,255},art_cream,art_gold}
    return art_deep,art_cream,art_ink
}

read_panel_dismiss_drawable :: proc(r:rl.Rectangle) -> bool {
    return draw_view_finite(r.x) && draw_view_finite(r.y) &&
        draw_view_finite(r.width) && draw_view_finite(r.height) && min(r.width,r.height)>=24
}

read_panel_dismiss_mark :: proc(r:rl.Rectangle) -> (center:rl.Vector2,arm,line:f32) {
    size:=min(r.width,r.height)
    return {r.x+r.width*0.5,r.y+r.height*0.5},clamp(size*0.19,5,8),clamp(size*0.081,1.95,3)
}

// r is the caller's real input hitbox. at only controls the visual hover.
read_panel_dismiss_art :: proc(r:rl.Rectangle,at:rl.Vector2,contrast:bool) {
    if !read_panel_dismiss_drawable(r) {return}
    hover:=rl.CheckCollisionPointRec(at,r)
    fill,ink,edge:=read_panel_dismiss_palette(contrast,hover)
    art_round(r.x,r.y,r.width,r.height,0.31,edge)
    rim:f32=1.25 if hover else 1.0
    art_round(r.x+rim,r.y+rim,r.width-2*rim,r.height-2*rim,0.29,fill)
    c,a,line:=read_panel_dismiss_mark(r)
    art_line(c.x-a,c.y-a,c.x+a,c.y+a,line,ink)
    art_line(c.x+a,c.y-a,c.x-a,c.y+a,line,ink)
}

read_panel_dismiss_linear :: proc(channel:u8) -> f64 {
    s:=f64(channel)/255
    if s<=0.04045 {return s/12.92}
    return math.pow((s+0.055)/1.055,2.4)
}

read_panel_dismiss_luma :: proc(c:rl.Color) -> f64 {
    return 0.2126*read_panel_dismiss_linear(c.r) +
        0.7152*read_panel_dismiss_linear(c.g) + 0.0722*read_panel_dismiss_linear(c.b)
}

test_read_panel_dismiss_art :: proc() {
    clear:=true
    for i in 0..<4 {
        fill,ink,_:=read_panel_dismiss_palette(i>=2,i%2==1)
        f,l:=read_panel_dismiss_luma(fill),read_panel_dismiss_luma(ink)
        clear=clear && fill.a==255 && ink.a==255 && (max(f,l)+0.05)/(min(f,l)+0.05)>=4.5
    }
    test_require(clear,"read-panel dismiss X meets 4.5:1 in both palettes, hovered and resting")

    r:=rl.Rectangle{10,20,34,32}
    p,a,line:=read_panel_dismiss_mark(r)
    extent:=a+line*0.5
    test_require(read_panel_dismiss_drawable(r) && p.x==27 && p.y==36 &&
        p.x-extent>r.x+2 && p.x+extent<r.x+r.width-2 &&
        p.y-extent>r.y+2 && p.y+extent<r.y+r.height-2 &&
        !read_panel_dismiss_drawable({0,0,12,32}),
        "read-panel dismiss X stays centered and inside its 34 by 32 hitbox")
}
