package cozy_farm_runtime

import "core:math"
import "core:testing"
import rl "vendor:raylib"

farm_chest_body :: proc(x,y,size:f32,contrast:bool,opened:=false) {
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
    if opened {
        // The open lid and dark interior stay inside the existing silhouette.
        art_round(x0+2*edge,y0+size*0.10,size-4*edge,size*0.19,0.26,ink)
        art_line(x0+2*edge,y0+2*edge,x0+size-2*edge,y0+2*edge,edge,lid)
    }
}

// Centered at (x,y), fitting the requested square; no inventory or focus state.
farm_chest_icon :: proc(x,y,size:f32,contrast:=false) {
    if !(size>=8 && size<=512) {return}
    farm_chest_body(x,y,size,contrast)
}

farm_chest_draw_visible :: proc(view:Draw_View,p:rl.Vector2)->bool {
    sprite:=farm_structure_bounds(.Chest,p)
    // The radius-24 shadow extends farther than the lid and glint. Reserve
    // two pixels for integer primitive rounding and keep the entire sprite
    // envelope, including future animation frames that share its footprint.
    return draw_view_hits(view,min(p.x-26,sprite.x-2),min(p.y-24,sprite.y-2),
        max(p.x+26,sprite.x+sprite.width+2),max(p.y+33,sprite.y+sprite.height+2))
}

FARM_CHEST_OPEN_FRAME :: rl.Rectangle{80,0,16,16}

farm_chest_open_world :: proc(g:^Game)->bool {
    return g!=nil && g.panel==.Chest && farm_chest_near(g)
}

farm_chest_open_sprite :: proc(pos,anchor:rl.Vector2,scale:f32,contrast:bool)->bool {
    if contrast {return false}
    return character_atlas_draw(&farm_structure_atlases[.Chest],FARM_CHEST_OPEN_FRAME,pos,scale,false,anchor)
}

farm_chest_open_icon :: proc(x,y,size:f32,contrast:bool) {
    if !(size>=8 && size<=256) {return}
    if !farm_chest_open_sprite({x,y},{8,8},size/16,contrast) {
        farm_chest_body(x,y,size,contrast,true)
    }
}

test_farm_chest_open_art :: proc() {
    g:=new_game();g.player=FARM_CHEST_POS
    g.stash[.Wheat]=7
    closed:=g
    test_require(!farm_chest_open_world(&g) && g==closed,
        "Farm R5 proximity or highlighting leaves the chest closed")
    g.panel=.Chest
    opened:=g
    meta:=FARM_STRUCTURE_ART[.Chest]
    test_require(farm_chest_open_world(&g) && g==opened &&
        FARM_CHEST_OPEN_FRAME=={80,0,16,16} && meta.source=={0,0,16,16} &&
        farm_structure_bounds(.Chest,FARM_CHEST_POS)=={FARM_CHEST_POS.x-16,FARM_CHEST_POS.y-23,32,32} &&
        !farm_chest_open_sprite({},meta.foot,meta.scale,false) &&
        !farm_chest_open_sprite({},meta.foot,meta.scale,true),
        "Farm R5 open chest uses its own frame, the closed envelope and safe fallback")
    g.player.x+=FARM_CHEST_RADIUS+1
    test_require(!farm_chest_open_world(&g),"Farm R5 out-of-range modal cannot leave an open world chest")
    g.player=FARM_CHEST_POS;g.area=.Town
    test_require(!farm_chest_open_world(&g),"Farm R5 Town never gets the farmhouse open chest silhouette")
    g.area=.Farm;g.panel=.None
    test_require(!farm_chest_open_world(&g) && g.inv==closed.inv && g.stash==closed.stash &&
        g.clock==closed.clock && g.day==closed.day,
        "Farm R5 closing the panel closes the silhouette without moving stock or time")
}

farm_chest_draw_world :: proc(g:^Game,elapsed:f32,clean:=false,view:Draw_View={}) {
    if g==nil || g.area!=.Farm {return}
    p:=FARM_CHEST_POS
    if !farm_chest_draw_visible(view,p) {return}
    art_shadow(p.x,p.y+7,24)
    opened:=farm_chest_open_world(g)
    if opened {
        meta:=FARM_STRUCTURE_ART[.Chest]
        r:=farm_structure_bounds(.Chest,p)
        if draw_view_hits(view,r.x,r.y,r.x+r.width,r.y+r.height) &&
            !farm_chest_open_sprite(p+{0,meta.y_offset},meta.foot,meta.scale,g.high_contrast) {
            farm_chest_body(p.x,p.y-2,34,g.high_contrast,true)
        }
    } else if !farm_structure_draw(.Chest,p,g.high_contrast,view) {
        farm_chest_icon(p.x,p.y-2,34,g.high_contrast)
    }
    // A faint warm reflection only on a closed chest in the interactive scene.
    if opened || clean || g.high_contrast || !(elapsed>0 && elapsed<1000000) {return}
    glint:=max(0,math.sin(elapsed*1.4)-0.58)
    if glint>0 {art_dot(p.x-1,p.y-3,1.1,rl.Fade(art_cream,0.77*glint))}
}

// root-odin-test: farm_chest_cull_headless_test
farm_chest_cull_headless_test :: proc(t:^testing.T) {
    p:=FARM_CHEST_POS
    shadow:=Draw_View{left=p.x+21,top=p.y,bottom=p.y+14,right=p.x+39,valid=true}
    bottom:=Draw_View{left=p.x-7,top=p.y+28,bottom=p.y+50,right=p.x+7,valid=true}
    lid:=Draw_View{left=p.x-2,top=p.y-25,bottom=p.y-19,right=p.x+2,valid=true}
    off:=Draw_View{left=p.x+30,top=p.y,bottom=p.y+14,right=p.x+55,valid=true}
    testing.expect(t,farm_chest_draw_visible(shadow,p) && farm_chest_draw_visible(bottom,p) &&
        farm_chest_draw_visible(lid,p) && !farm_chest_draw_visible(off,p),
        "union retains sprite/lid and fallback shadow edges, but excludes objects beyond their margin")
    testing.expect(t,farm_chest_draw_visible({},p) &&
        farm_chest_draw_visible({left=5,right=1,top=8,bottom=9,valid=true},p),
        "untrusted camera bounds fail open")
    g:=new_game()
    g.player=p+{FARM_CHEST_RADIUS,0}
    before:=g
    testing.expect(t,!farm_chest_draw_visible(off,p) && farm_chest_near(&g) && g==before,
        "pure visibility neither mutates nor controls user interaction")
}
