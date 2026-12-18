package cozy_farm_runtime

import rl "vendor:raylib"

chest_warning_badge_valid :: proc(x,y,size:f32) -> bool {
    return draw_view_finite(x) && draw_view_finite(y) && size>=12 && size<=96
}

// Centered warning. Armed adds a next-step arrow, not a completion check.
// The icon changes shape as well as palette and never reads or mutates state.
chest_warning_badge :: proc(x,y,size:f32,armed,contrast:bool) {
    if !chest_warning_badge_valid(x,y,size) {return}
    edge,fill,paper:=art_ink,art_gold,art_cream
    if contrast {edge,fill,paper=SCENERY_HC_INK,SCENERY_HC_WHITE,SCENERY_HC_WHITE}

    px:=x-0.065*size if armed else x
    py:=y-0.025*size if armed else y
    rl.DrawTriangle({px-0.42*size,py+0.34*size},{px+0.42*size,py+0.34*size},{px,py-0.42*size},edge)
    rl.DrawTriangle({px-0.33*size,py+0.27*size},{px+0.33*size,py+0.27*size},{px,py-0.28*size},fill)
    art_line(px,py-0.13*size,px,py+0.062*size,max(1.1,0.104*size),edge)
    art_dot(px,py+0.17*size,max(0.85,0.056*size),edge)
    if armed {
        cx,cy:=x+0.24*size,y+0.22*size
        art_dot(cx,cy,0.22*size,edge)
        art_dot(cx,cy,0.168*size,paper)
        stroke:=max(1.05,0.062*size)
        art_line(cx-0.09*size,cy,cx+0.084*size,cy,stroke,edge)
        art_line(cx+0.084*size,cy,cx+0.006*size,cy-0.074*size,stroke,edge)
        art_line(cx+0.084*size,cy,cx+0.006*size,cy+0.074*size,stroke,edge)
    }
}

test_chest_warning_badge :: proc() {
    nan:=transmute(f32)u32(0x7fc00000)
    test_require(chest_warning_badge_valid(34,34,18) &&
        chest_warning_badge_valid(0,2,12) &&
        !chest_warning_badge_valid(0,0,11) &&
        !chest_warning_badge_valid(0,0,97) &&
        !chest_warning_badge_valid(nan,0,18) &&
        !chest_warning_badge_valid(0,0,nan),
        "chest warning badge accepts small control icons and refuses invalid geometry")
}
