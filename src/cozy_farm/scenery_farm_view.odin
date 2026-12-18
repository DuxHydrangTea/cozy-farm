package cozy_farm_runtime

import rl "vendor:raylib"

// The 49px plot, soil shadow, tuft, crop art and high-contrast marks fit these
// bounds. Keep a little guard around the 24.5px sides/top and 27.5px shadow
// bottom for pixel rounding at the viewport edge.
ART_PLOT_VIEW_SIDE :: f32(27)
ART_PLOT_VIEW_TOP :: f32(27)
ART_PLOT_VIEW_BOTTOM :: f32(30)

art_plot_visible :: proc(p: rl.Vector2, view: Draw_View) -> bool {
    side,top,bottom:=ART_PLOT_VIEW_SIDE,ART_PLOT_VIEW_TOP,ART_PLOT_VIEW_BOTTOM
    if farm_plot_soil_ready() {
        // Atlas dirt is a full 2x2 terrain footprint, wider than the old
        // 49-unit terrain stamp. Cull the crop and soil as one unit.
        extent:=f32(TERRAIN_MAP_TILE_UNITS*PLOT_GRID_SIDE)/2
        side,top,bottom=max(side,extent),max(top,extent),max(bottom,extent)
    }
    return draw_view_hits(view,p.x-side,p.y-top,p.x+side,p.y+bottom)
}

test_art_plot_visible :: proc() {
    p := plot_pos(0)
    center := Draw_View{left=p.x-8,top=p.y-8,right=p.x+8,bottom=p.y+8,valid=true}
    test_require(art_plot_visible(p,center),"plot culling retains a fully visible center")

    side := Draw_View{left=p.x+24.25,top=p.y-3,right=p.x+35,bottom=p.y+3,valid=true}
    foot := Draw_View{left=p.x-3,top=p.y+27.25,right=p.x+3,bottom=p.y+35,valid=true}
    test_require(art_plot_visible(p,side) && art_plot_visible(p,foot),
        "plot culling keeps the soil edge and deepest lower shadow overhang")

    // The tallest mature sunflower flower is drawn on an outer stem at y-7,
    // with its petal radius/offset reaching almost another 5.5px upward.
    head := rl.Vector2{p.x-49*0.23,p.y-12.5}
    rare := Draw_View{left=head.x-2,top=head.y,right=head.x+1,bottom=head.y+2,valid=true}
    test_require(art_plot_visible(p,rare),"plot culling retains a narrow rare sunflower fringe")

    off_side := Draw_View{left=p.x+36,top=p.y-5,right=p.x+52,bottom=p.y+5,valid=true}
    off_top := Draw_View{left=p.x-5,top=p.y-44,right=p.x+5,bottom=p.y-36,valid=true}
    test_require(!art_plot_visible(p,off_side) && !art_plot_visible(p,off_top),
        "plot culling skips cells completely outside padded camera bounds")

    full := Draw_View{left=0,top=0,right=WORLD_W,bottom=WORLD_H,valid=true}
    invalid := draw_view({zoom=0},100,100)
    test_require(art_plot_visible(plot_pos(35),full) && art_plot_visible(p,{}) &&
        art_plot_visible(p,invalid), "plot culling preserves whole-field and invalid-view fallback")

    near := draw_view({offset={50,50},target=p,zoom=2},100,100)
    test_require(art_plot_visible(p,near) && !art_plot_visible(plot_pos(1),near),
        "plot culling distinguishes adjacent offscreen cells at photo zoom")
}

