package cozy_farm_runtime

import rl "vendor:raylib"

TOWN_SIGN_SHEET_W :: 96
TOWN_SIGN_SHEET_H :: 528
TOWN_WAY_SIGN_WOOD :: rl.Rectangle{4,353,16,8}
TOWN_BULLETIN_SIGN_SOURCE :: rl.Rectangle{2,152,27,40}
TOWN_BULLETIN_SIGN_PIVOT :: rl.Vector2{10,39}
TOWN_BULLETIN_SIGN_SCALE :: f32(0.92)
@(private) town_sign_atlas:Character_Atlas

town_sign_assets_open :: proc()->bool {
    return character_atlas_open(&town_sign_atlas,"assets/Outdoor decoration/Signs.png",TOWN_SIGN_SHEET_W,TOWN_SIGN_SHEET_H)
}
town_sign_assets_close :: proc() {character_atlas_close(&town_sign_atlas)}

town_waypost_wood_source :: proc(part:int)->(rl.Rectangle,bool) {
    tile:=TOWN_WAY_SIGN_WOOD
    switch part {
    case 0: return {tile.x,tile.y,3,tile.height},true
    case 1: return {tile.x+3,tile.y,tile.width-6,tile.height},true
    case 2: return {tile.x+tile.width-3,tile.y,3,tile.height},true
    }
    return {},false
}

town_waypost_wood_dest :: proc(plate:rl.Rectangle,part:int)->(rl.Rectangle,bool) {
    if plate.width<15 || plate.height<4 {return {},false}
    x,y,w,h:=plate.x+2,plate.y+2,plate.width-4,plate.height-4
    cap:=f32(5)
    switch part {
    case 0: return {x,y,cap,h},true
    case 1: return {x+cap,y,w-2*cap,h},true
    case 2: return {x+w-cap,y,cap,h},true
    }
    return {},false
}

town_waypost_wood_draw :: proc(r:rl.Rectangle,contrast:bool) {
    if contrast || town_sign_atlas.texture.id==0 {return}
    for part in 0..<3 {
        source,source_ok:=town_waypost_wood_source(part)
        dest,dest_ok:=town_waypost_wood_dest(r,part)
        if source_ok && dest_ok {
            // Keep the letter ink readable and tint only the existing wood surface.
            rl.DrawTexturePro(town_sign_atlas.texture,source,dest,{},0,{128,116,111,255})
        }
    }
}

town_bulletin_sprite :: proc(p:rl.Vector2,contrast:bool)->bool {
    return !contrast && character_atlas_draw(&town_sign_atlas,TOWN_BULLETIN_SIGN_SOURCE,
        p,TOWN_BULLETIN_SIGN_SCALE,anchor=TOWN_BULLETIN_SIGN_PIVOT)
}

test_town_bulletin_art :: proc() {
    g:=new_game();g.area=.Town;g.player=FESTIVAL_PLAZA_POINT
    p:=g.player
    test_require(TOWN_BULLETIN_SIGN_SOURCE=={2,152,27,40} &&
        TOWN_BULLETIN_SIGN_PIVOT.x<TOWN_BULLETIN_SIGN_SOURCE.width/2 &&
        TOWN_BULLETIN_SIGN_SCALE*TOWN_BULLETIN_SIGN_PIVOT.y<42,
        "the notice face stays at the real Bulletin interaction point, not its off-center feet")
    test_require(!festival_active(&g) && target_at(&g,p)==Target{.Festival_Board,0},
        "the decorated bulletin is still an ordinary readable notice off festival days")
    g.day=7;g.clock=FESTIVAL_OPEN
    test_require(festival_active(&g) && target_at(&g,p)==Target{.Festival_Board,0} &&
        walk_route_find(.Town,TOWN_START,p).found,
        "festival opening does not change the reach, plaza route or bulletin interaction")
    edge:=Draw_View{left=p.x-3,right=p.x+3,top=p.y-39,bottom=p.y-34,valid=true}
    off:=Draw_View{left=p.x-3,right=p.x+3,top=p.y-51,bottom=p.y-43,valid=true}
    test_require(festival_bulletin_visible(p,edge) && !festival_bulletin_visible(p,off),
        "the longer hanging-board trim stays visible at the top edge and is culled beyond it")
}

test_town_waypost_wood :: proc() {
    r:=rl.Rectangle{100,150,152,25}
    collected_width,edge:=f32(0),r.x+2
    for part in 0..<3 {
        source,src_ok:=town_waypost_wood_source(part)
        dest,dst_ok:=town_waypost_wood_dest(r,part)
        test_require(src_ok && dst_ok && source.y==353 && source.height==8 && source.x>=4 &&
            source.x+source.width<=20 && dest.x==edge && dest.y==r.y+2 &&
            dest.height==r.height-4 && dest.x+dest.width<=r.x+r.width-2,
            "wayfinding wood stays in its reviewed atlas fragment and within the original placard")
        collected_width+=dest.width
        edge=dest.x+dest.width
    }
    test_require(collected_width==r.width-4 && town_waypoint_arrow(town_waypost_anchor(),GATE_TOWN)=={-1,0},
        "the wood backing joins without gaps and the live west-to-farm arrow is unchanged")
}
