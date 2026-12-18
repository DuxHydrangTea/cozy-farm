package cozy_farm_runtime

import rl "vendor:raylib"

ROUTE_MARKET_FACE_OFFSET :: rl.Vector2{0,52}

@(rodata) ROUTE_MARKET_PINS := [5]Quest_Waypoint{
    .Seeds,.Animals,.Tools,.Market,.Recipes,
}
@(rodata) ROUTE_MARKET_HINTS := [5]cstring{
    "Seeds: check planting season and level.",
    "Animals: check pen room and feed.",
    "Tools: see farm expansion requirements.",
    "Market: sell produce or deliver a daily order.",
    "Recipes: review dishes and today's special.",
}

route_market_approach :: proc(pin:Quest_Waypoint) -> (rl.Vector2,bool) {
    marks:=STALL_POS
    for candidate,i in ROUTE_MARKET_PINS {
        if candidate==pin { return marks[i]+ROUTE_MARKET_FACE_OFFSET,true }
    }
    return {},false
}

route_nearest_market_counter :: proc(g:^Game) -> (Quest_Waypoint,cstring,bool) {
    if g.area!=.Town { return .None,nil,false }
    best_index:=-1
    best_sq:=WORLD_W*WORLD_W+WORLD_H*WORLD_H+1
    // Stable STALL_POS order breaks ties. This is a proximity hint, not a path-length claim.
    for pos,i in STALL_POS {
        d:=distance_sq(g.player,pos+ROUTE_MARKET_FACE_OFFSET)
        if d<best_sq { best_sq,best_index=d,i }
    }
    if best_index<0 { return .None,nil,false }
    return ROUTE_MARKET_PINS[best_index],ROUTE_MARKET_HINTS[best_index],true
}

test_route_market :: proc() {
    g:=new_game()
    invalid,_,active:=route_nearest_market_counter(&g)
    _,gate_is_counter:=route_market_approach(.Town_Gate)
    test_require(!active && invalid==.None && !gate_is_counter,"Market route hints do not fabricate a Town counter from Farm or a gate pin")
    g.area=.Town
    all_marks,all_clear,all_distinct,all_nearest:=true,true,true,true
    marks:=STALL_POS
    from_offsets:=[4]rl.Vector2{{0,15},{0,-15},{-15,0},{15,0}}
    for pin,i in ROUTE_MARKET_PINS {
        approach,found:=route_market_approach(pin)
        area,mark:=quest_landmark(&g,pin)
        interaction:=target_at(&g,approach)
        if !found || area!=.Town || mark!=marks[i] ||
           approach!=mark+ROUTE_MARKET_FACE_OFFSET || interaction.kind!=.Stall || interaction.index!=i {
            all_marks=false
        }
        if approach.x<36 || approach.x>WORLD_W-36 || approach.y<36 || approach.y>WORLD_H-36 {
            all_clear=false
        }
        for step in from_offsets {
            if world_blocks(.Town,approach+step,approach) { all_clear=false }
        }
        for j in 0..<i {
            other,_:=route_market_approach(ROUTE_MARKET_PINS[j])
            if approach==other { all_distinct=false }
        }
        g.player=approach
        nearest,tip,ok:=route_nearest_market_counter(&g)
        if nearest!=pin || tip==nil || len(string(tip))>52 || !ok { all_nearest=false }
    }
    test_require(all_marks && all_clear && all_distinct,"all five counter faces match landmarks, stand in open space and activate the correct stall")
    test_require(all_nearest,"each counter face resolves to its own short Town route hint")
    g.player=(STALL_POS[0]+STALL_POS[1])*0.5+ROUTE_MARKET_FACE_OFFSET
    before:=g
    tied,_,found:=route_nearest_market_counter(&g)
    test_require(found && tied==.Seeds,"equal counter distances break ties in stable stall order")
    test_require(g.player==before.player && g.area==before.area && g.clock==before.clock &&
        g.day==before.day && g.coins==before.coins && g.inv==before.inv && g.guide.pin==before.guide.pin,
        "counter hints never move, pin, trade or advance the player")
}

