package cozy_farm_runtime

import rl "vendor:raylib"

Map_Neighbor_Phase :: enum {Unknown,Patrol,To_Evening,Evening,Fair}

map_neighbor_phase :: proc(g:^Game)->Map_Neighbor_Phase {
    phase:=festival_phase(g)
    if phase==.Invalid {return .Unknown}
    if phase==.Open {return .Fair}
    if g.clock>=NEIGHBOR_EVENING_ARRIVE {return .Evening}
    if g.clock>=NEIGHBOR_EVENING_START {return .To_Evening}
    return .Patrol
}

map_neighbor_location :: proc(g:^Game,npc:int)->(en:cstring,vi:string) {
    if npc<0 || npc>=len(QUEST_NPCS) {return}
    switch map_neighbor_phase(g) {
    case .Patrol: return "Walking around town","Đang đi quanh phố"
    case .To_Evening: return "Heading to evening spot","Đang đến điểm hẹn"
    case .Evening:
        if npc==0 {return "West side of plaza","Phía tây quảng trường"}
        return "East end of town","Phía đông thị trấn"
    case .Fair: return "At the plaza fair","Ở hội quảng trường"
    case .Unknown: return
    }
    return
}

map_neighbor_location_rect :: proc(panel:rl.Rectangle,npc:int)->rl.Rectangle {
    column:=(panel.width-62)/2
    left:=panel.x+24+f32(npc)*(column+14)+73
    right:=panel.x+24+column-8 if npc==0 else town_corner_map_rect(panel).x-8
    return {left,panel.y+278,max(0,right-left),22}
}

map_neighbor_location_draw :: proc(g:^Game,panel:rl.Rectangle,npc:int) {
    en,vi:=map_neighbor_location(g,npc)
    r:=map_neighbor_location_rect(panel,npc)
    if en==nil || r.width<110 {return}
    ink:=SCENERY_HC_INK if g.high_contrast else Q_MUTED
    size:=i32(14)
    if g.vi_ui {
        size=map_vi_size(vi,i32(r.width),size)
    } else {
        for size>11 && rl.MeasureText(en,size)>i32(r.width) {size-=1}
    }
    locale_ui_text(g.vi_ui,en,vi,i32(r.x),i32(r.y)+2,size,ink)
}

test_map_neighbor_schedule :: proc() {
    s:=Session{game=new_game()}
    g:=&s.game;g.day=7;g.area=.Town;g.guide.pin=.Mira;g.guide.focus=.Theo;g.panel=.Map
    clocks:=[7]f32{FESTIVAL_OPEN-0.01,FESTIVAL_OPEN,FESTIVAL_CLOSE-0.01,FESTIVAL_CLOSE,
        NEIGHBOR_EVENING_START-0.01,NEIGHBOR_EVENING_START,NEIGHBOR_EVENING_ARRIVE}
    for c,i in clocks {
        expected:=[7]Map_Neighbor_Phase{.Patrol,.Fair,.Fair,.Patrol,.Patrol,.To_Evening,.Evening}
        g.clock=c
        old:=g^
        test_require(map_neighbor_phase(g)==expected[i],
            "map locator follows the inclusive opening and exclusive closing plus real neighborhood patrol cutoffs")
        for npc in 0..<len(QUEST_NPCS) {
            pin:=favor_track_waypoint(npc)
            area,at:=quest_landmark(g,pin)
            en,vi:=map_neighbor_location(g,npc)
            test_require(en!=nil && vi_supported(vi) && area==.Town && at==npc_position(g,npc) && g^==old,
                "reading a location does not replace a pin or alter a real neighbor position")
            if expected[i]==.Fair || expected[i]==.Evening {
                point:=festival_neighbor_point(npc) if expected[i]==.Fair else NEIGHBOR_EVENING_POINTS[npc]
                test_require(at==point,"the fair and evening descriptions correspond to their existing positions")
            }
            r:=rl.Rectangle{20,35,920,530}
            status:=map_neighbor_location_rect(r,npc)
            test_require(vi_width(vi,map_vi_size(vi,i32(status.width),14))<=i32(status.width) &&
                !rl.CheckCollisionRecs(status,town_corner_map_rect(r)) && status.y+status.height<r.y+306,
                "status fits the compact bilingual map and leaves the Corners button and quest rows free")
        }
    }
    g.day=6;g.clock=FESTIVAL_OPEN
    test_require(map_neighbor_phase(g)==.Patrol,"ordinary days do not display a fair")
    g.clock=-1
    en,vi:=map_neighbor_location(g,0)
    test_require(map_neighbor_phase(g)==.Unknown && en==nil && vi=="","unknown clock readings never fabricate a location")
}
