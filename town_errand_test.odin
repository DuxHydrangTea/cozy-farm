package cozy_farm

import "core:fmt"
import "core:math"
import rl "vendor:raylib"

town_errand_fill_for_test :: proc(g:^Game,d:^Town_Errand)->int {
    count:=0
    for count<40 && town_errand_pump(g,d) {count+=1}
    return count
}

test_town_errand :: proc() {
    g:=new_game()
    d:=Town_Errand{focus=.Seeds,back=.Bed}
    town_errand_toggle_stop(&d,.Seeds);town_errand_toggle_stop(&d,.Market)
    town_errand_shift(&d,.Market,-1)
    test_require(d.count==2 && d.order[0]==.Market && d.order[1]==.Seeds,"Errand draft toggles and reorders unique counters")
    town_errand_toggle_stop(&d,.Seeds)
    orig:=g
    n:=town_errand_fill_for_test(&g,&d)
    trip:=town_errand_trip(&g,&d,d.order)
    direct:=town_errand_leg(.Farm,g.player,GATE_FARM)
    in_town:=town_errand_leg(.Town,TOWN_START,town_errand_point(.Market))
    out_town:=town_errand_leg(.Town,town_errand_point(.Market),GATE_TOWN)
    to_bed:=town_errand_leg(.Farm,FARM_RETURN_POS,BED_POS)
    test_require(n==4 && d.count==1 && d.order[1]==.None && g==orig && trip.total.state==.Found &&
        abs(trip.stops[0].world_units-(direct.world_units+in_town.world_units))<0.001 &&
        abs(trip.total.world_units-(direct.world_units+in_town.world_units+out_town.world_units+to_bed.world_units))<0.001,
        "Errand route crosses via real gate arrivals and adds the distinct return to bed without changing the player")
    start:=STALL_POS[0]+{0,-65}
    face:=town_errand_point(.Seeds)
    detour:=town_errand_leg(.Town,start,face)
    one:=town_errand_leg(.Town,TOWN_START,TOWN_START+{0,10})
    test_require(!walk_route_segment_clear(.Town,start,face) && detour.state==.Found &&
        detour.world_units>math.sqrt(distance_sq(start,face)) && one.world_units==10 &&
        town_errand_leg(.Town,{0,0},face).state==.No_Path,
        "Errand measurement includes the initial segment and detours real corners without fabricating unreachable paths")

    d.shortest=true;d.back=.Stay;d.count=2;d.order={.Market,.Seeds,.None,.None,.None}
    synthetic:=Town_Errand_Leg{state=.Found}
    d.cache.farm_start=synthetic
    d.cache.town[0][int(Town_Errand_Stop.Market)]={.Found,50}
    d.cache.town[0][int(Town_Errand_Stop.Seeds)]={.Found,15}
    d.cache.town[int(Town_Errand_Stop.Market)][int(Town_Errand_Stop.Seeds)]={.Found,12}
    d.cache.town[int(Town_Errand_Stop.Seeds)][int(Town_Errand_Stop.Market)]={.Found,10}
    before_order:=d.order
    best:=town_errand_best(&g,&d)
    test_require(best.order[0]==.Seeds && best.leg.world_units==25 && d.order==before_order &&
        town_errand_trip(&g,&d,d.order).total.world_units==62,
        "Shortest preview compares alternate measured orders without applying an itinerary")
    d.back=.Farm
    d.cache.town[int(Town_Errand_Stop.Market)][TOWN_ERRAND_GATE]={.Found,100}
    d.cache.town[int(Town_Errand_Stop.Seeds)][TOWN_ERRAND_GATE]={.Found,5}
    best=town_errand_best(&g,&d)
    test_require(best.order[0]==.Market && best.leg.world_units==67,
        "The shortest eligible visit order accounts for the last stop to the requested return gate")
    d.cache.town[int(Town_Errand_Stop.Market)][TOWN_ERRAND_GATE].world_units=42
    test_require(town_errand_best(&g,&d).order[0]==.Seeds,"Equal route lengths keep a repeatable counter-order tie")

    g.clock=DUSK-1;leg:=Town_Errand_Leg{.Found,WALKING_SPEED}
    at,dark:=town_errand_clock(&g,leg,false);early,sprint_dark:=town_errand_clock(&g,leg,true)
    g.clock=DAY_LENGTH;cap,late:=town_errand_clock(&g,leg,false)
    test_require(at==DUSK && dark && early<DUSK && !sprint_dark && cap==DAY_LENGTH && late,
        "Arrival at dusk counts as night, sprint matches movement speed, and the day never rolls over")
    g.area=.Town;g.player=town_errand_point(.Seeds);g.panel=.None
    _=interact(&g,target_at(&g,g.player))
    test_require(g.panel==.Seeds,"A counter still opens at the actual night clock")
    g.inv[.Wheat]=4;g.day=2;g.coins=TRADE_COIN_LIMIT
    snapshot:=g
    test_require(town_errand_counter(&g,.Market).status==.Space && town_errand_counter(&g,.Seeds).status==.Ready &&
        town_errand_courier(&g,false)=="Courier payout will not fit pouch." && g==snapshot,
        "Counter checks reflect true seed availability and pouch capacity including the Courier without any trade")
    g.coins=0;g.inv[.Wheat]=1
    snapshot=g
    test_require(town_errand_counter(&g,.Seeds).status==.Coins && town_errand_counter(&g,.Animals).status==.Coins &&
        town_errand_counter(&g,.Recipes).status==.Stock && town_errand_courier(&g,false)=="Today's courier: missing 2." && g==snapshot,
        "Counter blockers distinguish funds, missing special and Courier quantities read-only")
    box:=town_errand_bounds(960,600);mapr:=rl.Rectangle{20,35,920,530};chip:=town_errand_map_rect(mapr)
    _,map_footer:=map_controls_foot(false)
    test_require(box.x>=0 && box.y>=0 && box.x+box.width<=960 && box.y+box.height<=600 &&
        chip.y>=mapr.y+475 && chip.y+chip.height<=mapr.y+mapr.height-10 &&
        chip.x+chip.width<quest_roadmap_tab_rect(mapr).x && mapr.x+24+f32(vi_width(map_footer,14))<chip.x && vi_supported(town_errand_stop_series({.Market,.Recipes,.Seeds,.Animals,.Tools},5,true)),
        "Errand overlay, bilingual labels and Map entry fit the compact viewport")
    planned:=town_errand_right(box,4);done:=town_errand_done_button(planned);earlier:=town_errand_order_button(planned,false)
    test_require(planned.x+262<done.x && done.x+done.width<earlier.x &&
        done.y>=planned.y && done.y+done.height<=planned.y+planned.height &&
        vi_supported("Đã ghé; không tính giờ.") && vi_width("Đã ghé; không tính giờ.",13)<=252 &&
        vi_width("Bỏ dấu",12)<=i32(done.width)-15,
        "Done and Undo buttons leave room for compact Vietnamese labels and both reorder arrows")
    test_town_errand_follow_through()
}

test_town_errand_follow_through :: proc() {
    g:=new_game()
    d:=Town_Errand{back=.Bed,shortest=true,sprint=true}
    town_errand_toggle_stop(&d,.Market);town_errand_toggle_stop(&d,.Seeds)
    _=town_errand_fill_for_test(&g,&d)
    first:=d.cache;g.player+=rl.Vector2{25,0}
    moved:=g;town_errand_sync_origin(&g,&d)
    test_require(first.farm_start.state==.Found && d.cache.farm_start.state==.Pending &&
        d.cache.town==first.town && d.cache.bed==first.bed && d.cache.origin==g.player && g==moved,
        "Moving on Farm invalidates only dynamic departure, not the stationary Town spawn or return legs")
    test_require(town_errand_fill_for_test(&g,&d)==1 && d.cache.farm_start==town_errand_leg(.Farm,g.player,GATE_FARM),
        "Replanning from an exact Farm position recomputes the correct first path")
    g.area=.Town;g.player=town_errand_point(.Animals)
    town_errand_sync_origin(&g,&d)
    test_require(d.cache.town[0][int(Town_Errand_Stop.Seeds)].state==.Pending &&
        d.cache.town[int(Town_Errand_Stop.Market)]==first.town[int(Town_Errand_Stop.Market)] &&
        d.cache.origin_area==.Town && d.cache.bed==first.bed && town_errand_fill_for_test(&g,&d)==2,
        "Crossing areas rekeys the Town departure and preserves the fixed counter and bed cache")
    g.player.x+=1
    town_errand_sync_origin(&g,&d)
    move_cleared:=d.cache.town[0][int(Town_Errand_Stop.Seeds)].state==.Pending
    _=town_errand_fill_for_test(&g,&d)
    cache:=d.cache
    before,_:=town_errand_clock(&g,town_errand_trip(&g,&d,d.order).total,true)
    g.clock+=46
    after,_:=town_errand_clock(&g,town_errand_trip(&g,&d,d.order).total,true)
    test_require(move_cleared && town_errand_fill_for_test(&g,&d)==0 && d.cache==cache && after>before,
        "Exact Town movement rekeys departure, but changing clock reuses paths and updates arrival time")

    orig,order:=g,d.order
    marked:=town_errand_mark(&d,.Market)
    trip:=town_errand_trip(&g,&d,d.order);best:=town_errand_best(&g,&d)
    test_require(marked && !town_errand_mark(&d,.Animals) && d.order==order && d.done[.Market] && g==orig &&
        trip.stops[0].state==.Pending && trip.legs[1]==d.cache.town[0][int(Town_Errand_Stop.Seeds)] &&
        best.order[0]==.Seeds && best.order[1]==.None,
        "Manual done keeps numbering, skips the completed stop in both routes and changes no game state")
    _=town_errand_mark(&d,.Market)
    test_require(!d.done[.Market] && town_errand_trip(&g,&d,d.order).stops[0].state==.Found &&
        d.order==order && g==orig,"Undo restores a visit to the trip without changing the existing ordering")
    _=town_errand_mark(&d,.Market);_=town_errand_mark(&d,.Seeds)
    _=town_errand_fill_for_test(&g,&d)
    home:=town_errand_trip(&g,&d,d.order).total
    via:=town_errand_leg_join(town_errand_leg(.Town,g.player,GATE_TOWN),town_errand_leg(.Farm,FARM_RETURN_POS,BED_POS))
    test_require(home==via && home.state==.Found && g==orig,
        "All completed stops produce a direct Town gate plus Farm spawn-to-bed route")
    town_errand_clear_stops(&d)
    d.back=.Farm
    farm:=town_errand_trip(&g,&d,d.order).total
    test_require(d.count==0 && d.done=={} && farm==town_errand_leg(.Town,g.player,GATE_TOWN) &&
        d.sprint && d.shortest,"Clear stops removes visited marks but preserves route preferences and remaining return")
    g.area=.Farm;g.player=FARM_START
    _=town_errand_fill_for_test(&g,&d)
    here:=town_errand_trip(&g,&d,d.order).total
    d.back=.Bed;_=town_errand_fill_for_test(&g,&d)
    test_require(here.state==.Found && here.world_units==0 &&
        town_errand_trip(&g,&d,d.order).total==town_errand_leg(.Farm,g.player,BED_POS) &&
        d.cache.bed_direct.state==.Found,"Return-only from Farm stays here or goes directly to bed without detouring through Town")
}

town_errand_test_click :: proc(s:^Session,b:rl.Rectangle) {
    qa_click_screen(s,{b.x+b.width/2,b.y+b.height/2})
}
test_town_errand_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    old_mock,old_pad,old_frame:=pad_mock,pad_enabled,pad_frame
    defer {pad_mock,pad_enabled,pad_frame=old_mock,old_pad,old_frame}
    g:=new_game();g.demo_mode=true;g.area=.Town;g.player=TOWN_START;g.panel=.Map;g.guide.pin=.Market
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    before,stat:=save_payload(&g);defer delete(before)
    qa_press_key(&s,.T);qa_press_key(&s,.ENTER)
    test_require(s.game.panel==.Town_Errand && s.town_errand.count==1 && s.town_errand.order[0]==.Seeds,
        "Map T and Enter add a counter to the errand overlay")
    town_errand_test_click(&s,town_errand_left(town_errand_rect(),int(Town_Errand_Stop.Market)-1))
    b:=town_errand_right(town_errand_rect(),1)
    town_errand_test_click(&s,town_errand_order_button(b,false))
    test_require(s.town_errand.count==2 && s.town_errand.order[0]==.Market && s.game.guide.pin==g.guide.pin,
        "Mouse adds and reorders a counter without moving the existing pin")
    pad_mock=true;pad_enabled=true
    qa_chord_frame(&s,.RIGHT_FACE_LEFT)
    qa_chord_frame(&s,.RIGHT_FACE_UP)
    test_require(s.town_errand.back==.Farm && s.town_errand.shortest,
        "Virtual controller can include return and request a shortest-route comparison")
    for i in 0..<35 {qa_chord_frame(&s,rl.GamepadButton(0))}
    test_require(town_errand_best(&s.game,&s.town_errand).leg.state==.Found &&
        town_errand_trip(&s.game,&s.town_errand,s.town_errand.order).total.state==.Found,
        "Visible modal input ticks complete collision-aware calculations without a background executor")
    qa_chord_frame(&s,.RIGHT_FACE_DOWN,.LEFT_TRIGGER_1)
    marked:=s.town_errand.done[.Market]
    qa_chord_frame(&s,.RIGHT_FACE_RIGHT)
    pad_mock=false
    town_errand_test_click(&s,town_errand_map_rect(quest_panel_rect(true)))
    test_require(marked && s.game.panel==.Town_Errand && s.town_errand.count==2 &&
        s.town_errand.order[0]==.Market && s.town_errand.done[.Market] && s.town_errand.back==.Farm && s.town_errand.shortest,
        "Controller marks visited, and closing then reopening retains ordering, mark and trip options in this session")
    town_errand_test_click(&s,town_errand_done_button(town_errand_right(town_errand_rect(),0)))
    undone:=!s.town_errand.done[.Market]
    qa_press_key(&s,.D)
    test_require(undone && s.town_errand.done[.Market] && s.town_errand.count==2,
        "Mouse Undo and keyboard Done edit the visit mark without removing the stop")
    qa_press_key(&s,.DELETE)
    qa_press_key(&s,.R)
    for i in 0..<5 {qa_tick(&s,0.017)}
    test_require(s.town_errand.count==0 && s.town_errand.done=={} && s.town_errand.back==.Bed &&
        town_errand_trip(&s.game,&s.town_errand,s.town_errand.order).total.state==.Found,
        "Clearing marked counters leaves a usable direct bed route through the native UI")
    qa_press_key(&s,.F5);qa_press_key(&s,.F6);qa_press_key(&s,.F8);qa_press_key(&s,.F9)
    town_errand_test_click(&s,town_errand_exit(town_errand_rect()))
    after,result:=save_payload(&s.game);defer delete(after)
    test_require(s.game==g && stat==.OK && result==.OK && string(after)==string(before) &&
        profile_entry_status(SAVE_FILE,false)==.Missing,
        "Errand planner preserves game, position, clock, pin and byte-identical V5 and leaves no save file")
    bench:=Town_Errand{back=.Bed,shortest=true}
    for stop in Town_Errand_Stop {if stop!=.None {town_errand_toggle_stop(&bench,stop)}}
    jobs:=0;max_ms:=f64(0);measure:=rl.GetTime()
    for jobs<35 {
        started:=rl.GetTime()
        if !town_errand_pump(&g,&bench) {break}
        max_ms=max(max_ms,(rl.GetTime()-started)*1000)
        jobs+=1
    }
    test_require(jobs==31 && town_errand_best(&g,&bench).leg.state==.Found,
        "Five counters from Town with bed return require 31 cached paths, one solve per update")
    fmt.printf("NOTE town route matrix: %d jobs, %.3f ms total, %.3f ms largest single solve\n",
        jobs,(rl.GetTime()-measure)*1000,max_ms)
    fmt.println("QA_TEST_PASS")
}

capture_town_errand :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.panel=.Map;g.day=2;g.guide.pin=.Market;g.clock=DUSK-23
    g.inv[.Wheat]=2
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=2.5}
    qa_render_panel(&s,"qa-errand-map.png")
    s.game.panel=.Town_Errand;s.town_errand={focus=.Market,back=.Bed,shortest=true}
    stops:=[4]Town_Errand_Stop{.Animals,.Market,.Seeds,.Tools}
    for stop in stops {town_errand_toggle_stop(&s.town_errand,stop)}
    _=town_errand_fill_for_test(&s.game,&s.town_errand)
    qa_render_panel(&s,"qa-errand-farm-en.png")
    s.game.area=.Town;s.game.player=TOWN_START;s.game.clock=DUSK+25
    s.game.vi_ui=true;s.game.high_contrast=true;s.game.coins=TRADE_COIN_LIMIT
    s.town_errand.cache={};s.town_errand.sprint=true
    town_errand_toggle_stop(&s.town_errand,.Recipes)
    _=town_errand_fill_for_test(&s.game,&s.town_errand)
    _=town_errand_mark(&s.town_errand,.Market)
    _=town_errand_mark(&s.town_errand,.Tools)
    _=town_errand_fill_for_test(&s.game,&s.town_errand)
    qa_render_panel(&s,"qa-errand-town-vi.png")
    town_errand_clear_stops(&s.town_errand)
    _=town_errand_fill_for_test(&s.game,&s.town_errand)
    qa_render_panel(&s,"qa-errand-home-vi.png")
}
