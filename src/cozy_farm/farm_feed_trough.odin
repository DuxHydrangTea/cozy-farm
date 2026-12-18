package cozy_farm_runtime

import rl "vendor:raylib"

FARM_FEED_TROUGH_PATH :: "assets/Outdoor decoration/Water_Troughs.png"
FARM_FEED_TROUGH_FRAME :: rl.Rectangle{64,0,32,16}
FARM_FEED_TROUGH_FOOT :: rl.Vector2{16,14}
FARM_FEED_TROUGH_SHIFT :: rl.Vector2{-62,27}

@(private) feed_trough_atlas:Character_Atlas

farm_feed_trough_assets_open :: proc()->bool {
    return character_atlas_open(&feed_trough_atlas,FARM_FEED_TROUGH_PATH,96,32)
}
farm_feed_trough_assets_close :: proc() {
    character_atlas_close(&feed_trough_atlas)
}

// Mirror the next normal pen action without pricing feed in the render path.
// The trough is an urgency cue, not an extra interactable or a source of water.
farm_feed_trough_needed :: proc(g:^Game,kind:Beast)->bool {
    if g==nil || g.area!=.Farm || (kind!=.Cow && kind!=.Sheep) ||
        night(g.clock) || g.level<beast_unlock(kind) {return false}
    ready,hungry,_:=animal_activity(g,kind)
    return ready==nil && hungry!=nil
}

farm_feed_trough_bounds :: proc(kind:Beast)->rl.Rectangle {
    p:=pen_pos(kind)+FARM_FEED_TROUGH_SHIFT-FARM_FEED_TROUGH_FOOT
    return {p.x,p.y,FARM_FEED_TROUGH_FRAME.width,FARM_FEED_TROUGH_FRAME.height}
}

farm_feed_trough_draw :: proc(g:^Game,kind:Beast,view:Draw_View)->bool {
    if g==nil || g.high_contrast || feed_trough_atlas.texture.id==0 {return false}
    r:=farm_feed_trough_bounds(kind)
    if !draw_view_hits(view,r.x,r.y,r.x+r.width,r.y+r.height) || !farm_feed_trough_needed(g,kind) {return false}
    return character_atlas_draw(&feed_trough_atlas,FARM_FEED_TROUGH_FRAME,
        pen_pos(kind)+FARM_FEED_TROUGH_SHIFT,1,false,FARM_FEED_TROUGH_FOOT)
}

test_farm_feed_trough :: proc() {
    g:=new_game();g.level=4;g.clock=150
    g.animals[0]={kind=.Cow}
    g.animals[1]={kind=.Sheep,feed=18,progress=0.2}
    g.animals[2]={kind=.Chicken}
    keep:=g
    test_require(farm_feed_trough_needed(&g,.Cow) && !farm_feed_trough_needed(&g,.Sheep) &&
        !farm_feed_trough_needed(&g,.Chicken) && !farm_feed_trough_needed(&g,.Duck) &&
        !farm_feed_trough_needed(nil,.Cow) && g==keep &&
        !farm_feed_trough_draw(&g,.Cow,{}),
        "Farm R5 trough signals an actual hungry feed action without implying new food, water or interaction")
    g.inv[.Wheat]=1
    test_require(farm_feed_trough_needed(&g,.Cow) && farm_pen_prompt(&g,.Cow,.None).kind==.Feed,
        "Farm R5 trough does not depend on bag availability and agrees with the feed prompt")
    g.animals[3]={kind=.Cow,progress=1}
    g.inv[.Milk]=INV_LIMIT
    test_require(!farm_feed_trough_needed(&g,.Cow) && farm_pen_prompt(&g,.Cow,.None).kind==.Product_Full,
        "Farm R5 trough does not override collection even when it is bag-blocked")
    g.animals[3]={};g.inv[.Milk]=0
    g.clock=DUSK
    test_require(!farm_feed_trough_needed(&g,.Cow),"Farm R5 trough is not a nighttime urgency marker")
    g.clock=150
    g.level=beast_unlock(.Cow)-1
    test_require(!farm_feed_trough_needed(&g,.Cow),"Farm R5 trough is hidden for locked pens")
    g.level=4
    farm_animals(&g,.Cow)
    test_require(g.inv[.Wheat]==0 && g.animals[0].feed>0 && !farm_feed_trough_needed(&g,.Cow),
        "Farm R5 trough clears after an existing successful feeding without changing its ration")
    r:=farm_feed_trough_bounds(.Cow);p:=pen_pos(.Cow);front:=p+{0,67}
    view:=Draw_View{r.x-5,r.y,r.x-DRAW_VIEW_GUARD,r.y+16,true}
    test_require(FARM_FEED_TROUGH_FRAME=={64,0,32,16} &&
        r.x>=p.x-81 && r.x+r.width<p.x-35 && r.y>=p.y+9 && r.y+r.height<p.y+79 &&
        draw_view_hits(view,r.x,r.y,r.x+r.width,r.y+r.height) &&
        !draw_view_hits({view.left,view.top,view.right-0.01,view.bottom,true},r.x,r.y,r.x+r.width,r.y+r.height) &&
        walk_route_find(.Farm,GATE_FARM,front).found && walk_route_find(.Farm,front,plot_pos(35)).found &&
        target_at(&g,front)=={.Pen,int(Beast.Cow)},
        "Farm R5 trough uses the authored empty frame beyond the pen opening; culling, targeting and routes stay exact")
}
