package cozy_farm_runtime

import "core:testing"
import rl "vendor:raylib"

Lawn_Group :: struct {x,y,radius:f32}
Lawn_Layout :: struct {hills:[64]Lawn_Group,tufts:[330]Lawn_Group}

@(private) lawn_layouts:[2]Lawn_Layout
@(private) lawn_ready:[2]bool

lawn_generate :: proc(w,h:i32,seed:int)->(layout:Lawn_Layout) {
    for &p,index in layout.hills {
        p={art_noise(index+seed)*f32(w),art_noise(index+seed+244)*f32(h),28+art_noise(index+314)*62}
    }
    for &p,index in layout.tufts {
        p={14+art_noise(index+seed+376)*f32(w-28),14+art_noise(index+seed+833)*f32(h-28),0}
    }
    return
}
lawn_cache_index :: proc(w,h:i32,seed:int)->int {
    if w!=i32(WORLD_W) || h!=i32(WORLD_H) {return -1}
    if seed==501 {return 0}
    if seed==229 {return 1}
    return -1
}

// Match the original art_lawn group order and world gradient. Only complete
// decorative groups outside the padded view may be omitted.
art_lawn_view :: proc(w,h:i32,local_seed:int,t:f32,view:Draw_View,draw_base:=true) {
    if draw_base {rl.DrawRectangleGradientV(0,0,w,h,{180,194,128,255},art_grass)}
    slot:=lawn_cache_index(w,h,local_seed)
    if slot<0 {
        layout:=lawn_generate(w,h,local_seed)
        lawn_draw_layout(&layout,view)
        return
    }
    if !lawn_ready[slot] {
        lawn_layouts[slot]=lawn_generate(w,h,local_seed)
        lawn_ready[slot]=true
    }
    lawn_draw_layout(&lawn_layouts[slot],view)
}

lawn_draw_layout :: proc(layout:^Lawn_Layout,view:Draw_View) {
    for p,index in layout.hills {
        x,y,radius:=p.x,p.y,p.radius
        half_height:=radius*0.28
        if !draw_view_hits(view,x-radius-1,y-half_height-1,x+radius+1,y+half_height+1) {continue}
        tint:=rl.Fade(art_leaf,0.12)
        if index%3==0 {tint=rl.Fade(art_cream,0.15)}
        art_round(x-radius,y-half_height,radius*2,radius*0.56,1,tint)
    }
    for p,index in layout.tufts {
        x,y:=p.x,p.y
        if index%9==0 {
            // Both dots, including truncation of their screen-independent origins.
            if !draw_view_hits(view,x-4,y-4,x+8,y+6) {continue}
            accent:=art_gold
            if index%2==0 {accent=art_cream}
            art_dot(x,y,2.2,accent)
            art_dot(x+5,y+3,1.4,accent)
        } else {
            // Three 1.3-wide strokes; line corners stay within this inflated box.
            if !draw_view_hits(view,x-6,y-5,x+8,y+7) {continue}
            art_tuft(x,y,rl.Fade(art_leaf,0.68))
        }
    }
}

scenery_tree_view_bounds :: proc(x,y,scale:f32) -> (left,top,right,bottom:f32) {
    // Bounds contain all sprite silhouettes and the geometry fallback with
    // its wider 40s shadow. Primitives truncate centers to i32, so keep a
    // 2-unit margin. Cover art added to SCENERY_TREES with the test below.
    return x-41*scale-2,y-82*scale-2,x+41*scale+2,y+52*scale+2
}

scenery_tree_in_view :: proc(view:Draw_View,x,y,scale:f32) -> bool {
    l,t,r,b:=scenery_tree_view_bounds(x,y,scale)
    return draw_view_hits(view,l,t,r,b)
}

// Identical perimeter seeds and sequence: north/south pairs, then east/west
// pairs, then shrubs. Shadows remain immediately behind each retained tree.
art_edges_view :: proc(town:bool,season_index:int,view:Draw_View) {
    colors:=[4]rl.Color{{146,167,88,255},{131,159,78,255},{183,153,77,255},{142,161,114,255}}
    leaf:=colors[clamp(season_index,0,3)]
    for col in 0..<15 {
        x:=46+f32(col)*108
        a:=0.72+art_noise(col+224)*0.35
        north_y:=44+art_noise(col+431)*28
        south_y:=997-art_noise(col+622)*22
        south_scale:=0.84+a*0.2
        if scenery_tree_in_view(view,x,north_y,a) {
            art_tree(x,north_y,a,leaf,scenery_tree_kind(town,col+124),season_index)
        }
        if scenery_tree_in_view(view,x,south_y,south_scale) {
            art_tree(x,south_y,south_scale,leaf,scenery_tree_kind(town,col+285),season_index)
        }
    }
    for row in 0..<7 {
        y:=130+f32(row)*122
        if row==3 || row==4 {continue}
        west_x:=40+art_noise(row+451)*31
        east_x:=WORLD_W-40-art_noise(row+480)*31
        if scenery_tree_in_view(view,west_x,y,0.88) {
            art_tree(west_x,y,0.88,leaf,scenery_tree_kind(town,row+513),season_index)
        }
        if scenery_tree_in_view(view,east_x,y,0.9) {
            art_tree(east_x,y,0.9,leaf,scenery_tree_kind(town,row+642),season_index)
        }
    }
    for i in 0..<31 {
        x:=105+art_noise(i+802)*(WORLD_W-210)
        y:=90+art_noise(i+652)*33
        if i%2!=0 {y=WORLD_H-y}
        // Leaves and pre-truncated berry/dot positions can project above the shrub.
        if !draw_view_hits(view,x-14,y-9,x+14,y+7) {continue}
        art_round(x-12,y-5,24,10,0.85,art_leaf)
        art_dot(x-3,y-4,3,leaf)
        if town {art_dot(x+4,y-3,2.3,art_gold)}
    }
}


// root-odin-test: scenery_ground_view_headless_test
scenery_ground_view_headless_test :: proc(t:^testing.T) {
    // A canopy-only crop and a shadow-only crop must both retain the tree.
    crown:=Draw_View{left=90,top=17,right=110,bottom=24,valid=true}
    shadow:=Draw_View{left=90,top=149,right=110,bottom=154,valid=true}
    away:=Draw_View{left=200,top=170,right=250,bottom=220,valid=true}
    testing.expect(t,scenery_tree_in_view(crown,100,100,1) &&
                     scenery_tree_in_view(shadow,100,100,1) &&
                     !scenery_tree_in_view(away,100,100,1),
                     "tree bounds preserve canopy and shadow and skip remote trees")
    scales:=[3]f32{0.72,1,1.06}
    for sprite in SCENERY_TREES {
        for scale in scales {
            box,anchor:=scenery_tree_sprite_geometry(sprite,100,100,scale)
            l,t0,r,b:=scenery_tree_view_bounds(100,100,scale)
            testing.expect(t,box.x==100 && box.y==100+14*scale &&
                             box.x-anchor.x>=l && box.x-anchor.x+box.width<=r &&
                             box.y-anchor.y>=t0 && box.y-anchor.y+box.height<=b,
                             "whole tree sprite fits the culling bounds and shares the trunk contact")
        }
    }
    testing.expect(t,scenery_tree_in_view(Draw_View{},100,100,1) &&
                     draw_view_hits(Draw_View{},20,20,24,24),
                     "untrusted/empty view retains every ground group")
}
