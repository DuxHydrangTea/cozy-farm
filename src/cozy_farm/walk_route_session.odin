package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

WALK_ROUTE_REFRESH :: f32(0.30)
WALK_ROUTE_MIN_SHIFT_SQ :: f32(17*17)

route_refresh :: proc(s:^Session,dt:f32) {
    g:=&s.game
    spot,_,active:=quest_waypoint_target(g)
    if !s.walk_line || !active {
        if s.walk_path.found || s.walk_path.count!=0 {s.walk_path={}}
        s.walk_cooldown=0;s.walk_pin=.None
        return
    }
    if g.panel!=.None {return}
    if g.area==.Town {if approach,ok:=route_market_approach(g.guide.pin);ok {spot=approach}}
    s.walk_cooldown=max(0,s.walk_cooldown-dt)
    forced:=s.walk_pin!=g.guide.pin || s.walk_area!=g.area
    if !forced && s.walk_cooldown>0 {return}
    if !forced && distance_sq(g.player,s.walk_origin)<WALK_ROUTE_MIN_SHIFT_SQ && distance_sq(spot,s.walk_goal)<WALK_ROUTE_MIN_SHIFT_SQ {return}
    s.walk_path=walk_route_find(g.area,g.player,spot)
    s.walk_pin=g.guide.pin
    s.walk_area=g.area
    s.walk_origin=g.player
    s.walk_goal=spot
    s.walk_cooldown=WALK_ROUTE_REFRESH
}

route_toggle :: proc(s:^Session) {
    s.walk_line=!s.walk_line
    s.walk_pin=.None
    route_refresh(s,0)
    g:=&s.game
    notice:=Map_Travel_Notice.Line_On
    if !s.walk_line {notice=.Line_Off}
    else if g.guide.pin==.None {notice=.Need_Pin}
    else if !s.walk_path.found {notice=.No_Path}
    tell(g,map_travel_notice(notice,g.vi_ui,pad_hint_ready()))
}

test_walk_route_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game()
    g.area=.Town;g.player=FOUNTAIN_POS+{0,115};g.guide.pin=.Market
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.N)
    test_require(s.walk_line && s.walk_path.found,"N enables a real path to the selected map pin")
    test_require(s.game.player==g.player && s.game.guide.pin==g.guide.pin,"walking line never moves player or changes pin")
    s.game.guide.pin=.Bed
    route_refresh(&s,0)
    first:=s.walk_goal
    test_require(first==GATE_TOWN && s.walk_path.found,"opposite-area pin routes to the current map gate")
    s.game.area=.Farm
    s.game.player=FARM_START
    route_refresh(&s,0)
    test_require(s.walk_goal==BED_POS && s.walk_path.found,"area crossing automatically refreshes the pinned farm destination")
    s.game.guide.pin=.None
    route_refresh(&s,0)
    test_require(!s.walk_path.found && s.walk_path.count==0 && s.walk_line,"clearing pin removes line without disabling feature")
    qa_press_key(&s,.N)
    test_require(!s.walk_line && !s.walk_path.found,"N disables line")
    test_walk_route_turn_pixels()
    test_require(profile_entry_status(SAVE_FILE,false)==.Missing,"route mode does not create a save")
    fmt.println("QA_TEST_PASS")
}

capture_walk_route :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.area=.Town;g.clock=215;g.player=FOUNTAIN_POS+{0,116};g.guide.pin=.Seeds
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1,true),elapsed=2.4,walk_line=true}
    route_refresh(&s,0)
    qa_render_panel(&s,"qa-route-town.png")
    s.game.area=.Farm;s.game.player=FARM_START;s.game.guide.pin=.Bed
    s.camera=fit_camera(s.game.player,s.game.player,1,true)
    route_refresh(&s,0)
    qa_render_panel(&s,"qa-route-farm.png")
    s.walk_line=false
    qa_render_panel(&s,"qa-route-disabled.png")
    s.game.day=3;s.game.player={780,390}
    s.camera=fit_camera(s.game.player,s.game.player,1,true)
    qa_render_panel(&s,"qa-route-rain-road.png")
}
