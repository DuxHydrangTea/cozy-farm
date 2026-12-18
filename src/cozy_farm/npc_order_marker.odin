package cozy_farm_runtime

import rl "vendor:raylib"

Neighbor_Marker :: enum {Quiet,Offer,Urgent,Ready}

neighbor_marker :: proc(g:^Game,npc:int)->Neighbor_Marker {
    if g.area!=.Town || npc<0 || npc>=len(g.quests.records) {return .Quiet}
    urgent,offered:=false,false
    for q in g.quests.records[npc] {
        status:=quest_delivery_status(g,q)
        if status==.Ready {return .Ready}
        if quest_playable_deadline(q)==g.day && (status==.Bag_Short || status==.Pouch_Full) {urgent=true}
        if quest_offer_deadline(g,q)>0 {offered=true}
    }
    if urgent {return .Urgent}
    return .Offer if offered else .Quiet
}

neighbor_marker_style :: proc(kind:Neighbor_Marker,contrast:bool)->(fill,ink:rl.Color,glyph:cstring) {
    ink=Q_INK
    switch kind {
    case .Quiet: fill,glyph=Q_CREAM,"..."
    case .Offer: fill,glyph=Q_GOLD,"?"
    case .Urgent: fill,glyph={237,166,125,255},""
    case .Ready: fill,glyph=Q_GREEN,"!"
    }
    if contrast {fill,ink=SCENERY_HC_WHITE,SCENERY_HC_INK}
    return
}

neighbor_marker_visible :: proc(at:rl.Vector2,view:Draw_View)->bool {
    return draw_view_hits(view,at.x-13,at.y-58,at.x+13,at.y-34)
}

neighbor_urgent_clock_draw :: proc(x,y:f32,ink:rl.Color) {
    rl.DrawRing({x,y},4.2,5.5,0,360,16,ink)
    art_line(x,y-3,x,y,1.2,ink)
    art_line(x,y,x+2.0,y+1.3,1.2,ink)
}

test_neighbor_order_marker :: proc() {
    g:=new_game();g.area=.Town;g.day=3
    npc_update(&g,0)
    test_require(neighbor_marker(&g,0)==.Offer,"a legitimate new offer keeps its question mark")
    g.quests.records[0][0]={status=.Active,item=.Wheat,qty=2,reward=30,offer_day=2,deadline=3}
    before:=g
    test_require(neighbor_marker(&g,0)==.Urgent && g==before,"a due-today order short on goods takes clock priority over new offers")
    g.inv[.Wheat]=2;g.coins=Q_COINS_MAX-2
    test_require(neighbor_marker(&g,0)==.Urgent,"coin-space blocker also gets a deadline clock")
    g.coins=0
    g.quests.records[0][1]={status=.Active,item=.Melon,qty=2,reward=20,offer_day=2,deadline=3}
    test_require(neighbor_marker(&g,0)==.Ready,"deliverable stock takes priority over a second blocked deadline")
    g.day=LAST_PLAYABLE_DAY
    g.quests.records[0][0]={status=.Offered,item=.Wheat,qty=2,reward=30,offer_day=g.day}
    g.quests.records[0][1]={status=.Expired,item=.Melon,qty=2,reward=20,offer_day=2,deadline=3,closed_day=4}
    test_require(neighbor_marker(&g,0)==.Quiet && neighbor_marker(&g,2)==.Quiet,
        "expired and final-day blocked offers never advertise an action")
    a,ink,ready:=neighbor_marker_style(.Ready,true)
    b,other,urgent:=neighbor_marker_style(.Urgent,true)
    _,_,offered:=neighbor_marker_style(.Offer,true)
    p:=rl.Vector2{550,440}
    edge:=Draw_View{left=p.x+8,top=p.y-56,right=p.x+21,bottom=p.y-48,valid=true}
    off:=Draw_View{left=p.x+20,top=p.y-60,right=p.x+49,bottom=p.y-42,valid=true}
    test_require(a==b && ink==other && ready=="!" && offered=="?" && urgent=="" &&
        neighbor_marker_visible(p,edge) && !neighbor_marker_visible(p,off),
        "monochrome icons remain distinguishable and the cull preserves the visible clock edge")
}
