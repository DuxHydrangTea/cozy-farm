package cozy_farm_runtime

import rl "vendor:raylib"

TOWN_STALL_SHEET_W :: 192
TOWN_STALL_SHEET_H :: 48
TOWN_STALL_SCALE :: f32(1.75)
@(rodata) TOWN_STALL_VARIANTS := [5]i32{1,3,2,0,1}
@(private) town_stall_atlas:Character_Atlas

town_stall_assets_open :: proc()->bool {
    return character_atlas_open(&town_stall_atlas,
        "assets/Buildings/Buildings/Unique_Buildings/Stalls/Market_Stalls.png",TOWN_STALL_SHEET_W,TOWN_STALL_SHEET_H)
}
town_stall_assets_close :: proc() {character_atlas_close(&town_stall_atlas)}

town_stall_rect :: proc(index:int)->(rl.Rectangle,bool) {
    if index<0 || index>=len(TOWN_STALL_VARIANTS) {return {},false}
    return {f32(TOWN_STALL_VARIANTS[index]*48+1),10,46,38},true
}

town_stall_sprite :: proc(p:rl.Vector2,index:int,contrast:bool)->bool {
    cell,ok:=town_stall_rect(index)
    return ok && !contrast && character_atlas_draw(&town_stall_atlas,cell,p,TOWN_STALL_SCALE)
}

town_stall_object :: proc(p:rl.Vector2,index:int,contrast:bool) {
    labels:=[5]cstring{"SEED SHOP","LIVESTOCK","TOOLS & LAND","HARVEST MARKET","RECIPE STALL"}
    accents:=[5]rl.Color{art_leaf,art_gold,art_clay,art_umber,{129,145,95,255}}
    if index<0 || index>=len(labels) {return}
    styled:=false
    if !contrast && town_stall_atlas.texture.id!=0 {
        art_shadow(p.x,p.y-8,50)
        styled=town_stall_sprite(p,index,contrast)
        if styled {art_label(labels[index],p.x,p.y-83,contrast)}
    }
    if !styled {art_stall(p.x,p.y,accents[index],labels[index],contrast)}
    scenery_shop_badge(p,index)
}

test_town_stall_art :: proc() {
    wanted:=[5]f32{49,145,97,1,49}
    g:=new_game();g.area=.Town
    for point,i in STALL_POS {
        cell,ok:=town_stall_rect(i)
        test_require(ok && cell=={wanted[i],10,46,38} &&
            cell.x+cell.width<=TOWN_STALL_SHEET_W && cell.y+cell.height==TOWN_STALL_SHEET_H,
            "Town shop uses its reviewed atlas frame with no neighboring pixels")
        g.player=point
        test_require(target_at(&g,point)==Target{.Stall,i} && target_at(&g,point,true)==Target{.Stall,i} &&
            !world_blocks(.Town,point+{0,35},point+{0,20}) &&
            world_blocks(.Town,point+{0,25},point+{0,-14}),"Town sprite leaves the counter interaction and collision intact")
    }
    _,bad:=town_stall_rect(len(STALL_POS))
    test_require(!bad && TOWN_STALL_SCALE*38<TOWN_STALL_VIEW_UP,"Town sprite stays within the previous stall culling height")
}
