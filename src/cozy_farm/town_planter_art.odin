package cozy_farm_runtime

import rl "vendor:raylib"

@(rodata) TOWN_PLANTER_FEET := [2]rl.Vector2{{742,424},{876,424}}
@(private) town_planter_atlas:Character_Atlas

town_planter_assets_open :: proc()->bool {
    return character_atlas_open(&town_planter_atlas,"assets/Buildings/House_Decor/Planters.png",160,96)
}
town_planter_assets_close :: proc() {character_atlas_close(&town_planter_atlas)}

town_planter_source :: proc(index:int)->(rl.Rectangle,bool) {
    if index<0 || index>=len(TOWN_PLANTER_FEET) {return {},false}
    return {88,12+f32(index)*32,33,19},true
}

town_planter_sprite :: proc(p:rl.Vector2,index:int,contrast:bool)->bool {
    source,ok:=town_planter_source(index)
    return ok && !contrast && character_atlas_draw(&town_planter_atlas,source,p,1)
}

town_planter_visible :: proc(p:rl.Vector2,view:Draw_View)->bool {
    return draw_view_hits(view,p.x-18,p.y-21,p.x+18,p.y+3)
}

town_planter_object :: proc(index:int,contrast:bool,view:Draw_View) {
    if index<0 || index>=len(TOWN_PLANTER_FEET) {return}
    p:=TOWN_PLANTER_FEET[index]
    if !town_planter_visible(p,view) || town_planter_sprite(p,index,contrast) {return}
    art_round(p.x-17,p.y-14,34,14,0.74,art_umber)
    art_round(p.x-15,p.y-15,30,10,0.74,art_leaf)
    art_dot(p.x-8,p.y-13,2.4,art_cream)
    art_dot(p.x+6,p.y-12,2.4,art_gold)
}

town_planters_draw :: proc(g:^Game,view:Draw_View) {
    if g.area!=.Town {return}
    for _,i in TOWN_PLANTER_FEET {town_planter_object(i,g.high_contrast,view)}
}

test_town_planter_art :: proc() {
    for p,i in TOWN_PLANTER_FEET {
        rect,ok:=town_planter_source(i)
        test_require(ok && rect=={88,12+f32(i)*32,33,19} && p.y==424 &&
            walk_route_open(.Town,p),
            "Town planter shadow and planted-pot crop keep the original feet outside the fountain collider")
        edge:=Draw_View{left=p.x+12,right=p.x+20,top=p.y-18,bottom=p.y-12,valid=true}
        off:=Draw_View{left=p.x+26,right=p.x+34,top=p.y-18,bottom=p.y-12,valid=true}
        test_require(town_planter_visible(p,edge) && !town_planter_visible(p,off),
            "Town potted leaves are retained at the viewport edge but culled beyond the crop")
    }
    g:=new_game();g.area=.Town
    _,bad:=town_planter_source(-1)
    test_require(!bad && walk_route_open(.Town,TOWN_CORNERS[.Fountain].at) &&
        walk_route_find(.Town,TOWN_START,FESTIVAL_PLAZA_POINT).found,"plaza discovery and festival approach still route normally")
}
