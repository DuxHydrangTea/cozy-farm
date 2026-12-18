package cozy_farm_runtime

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
    test_town_errand_polish()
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

test_town_errand_polish :: proc() {
    g:=new_game()
    g.area=.Town;g.player=TOWN_START;g.guide.pin=.Field
    d:=Town_Errand{back=.Bed,shortest=true}
    chosen:=[3]Town_Errand_Stop{.Seeds,.Market,.Tools}
    for stop in chosen {town_errand_toggle_stop(&d,stop)}
    _=town_errand_fill_for_test(&g,&d)
    trip:=town_errand_trip(&g,&d,d.order)
    last:=town_errand_point(.Tools)
    direct:=town_errand_leg_join(town_errand_leg(.Town,last,GATE_TOWN),town_errand_leg(.Farm,FARM_RETURN_POS,BED_POS))
    test_require(trip.return_leg==direct && trip.total.world_units>direct.world_units &&
        town_errand_return_copy(&g,.Bed,trip,false,false)!="","Detailed return uses the measured last stop to West gate and real Farm-to-bed leg")

    g.clock=DAY_LENGTH-0.05
    snap:=g
    test_require(town_errand_when(&g,trip.total,false,false)=="23:59 | Clock capped" &&
        town_errand_when(&g,trip.total,false,true)=="23:59 | Đồng hồ dừng" &&
        vi_width(town_errand_visit_copy(&g,trip.total,23,false,true),13)<=252 &&
        vi_supported(town_errand_visit_copy(&g,trip.total,23,false,true)) &&
        town_errand_seconds(trip.return_leg,false)>0 && g==snap,
        "Clock-cap copy keeps nominal travel and never rolls to the next day")
    fixed:=d.cache
    d.cache.town[int(Town_Errand_Stop.Seeds)][int(Town_Errand_Stop.Market)]={state=.No_Path}
    trip=town_errand_trip(&g,&d,d.order)
    test_require(trip.fault=={kind=.Counter,from=.Seeds,to=.Market} && trip.stops[0].state==.Found &&
        trip.stops[1].state==.No_Path && trip.stops[2].state==.Not_Reached && trip.return_leg.state==.Not_Reached &&
        town_errand_fault_copy(&g,trip.fault,false)=="No path: Seeds > Market.",
        "Failure copy names the first broken leg and leaves downstream counters and home unevaluated")
    d.cache=fixed
    g.area=.Farm;g.player={0,0}
    _=town_errand_fill_for_test(&g,&d)
    trip=town_errand_trip(&g,&d,d.order)
    test_require(trip.fault.kind==.Farm_Gate && trip.total.state==.No_Path &&
        trip.stops[1].state==.Not_Reached,"An unreachable real Farm origin reports the East gate rather than blaming a counter")

    g.area=.Town;g.player=TOWN_START
    d=Town_Errand{shortest=true,order={.Market,.Recipes,.Seeds,.None,.None},count=3,focus=.Market}
    _=town_errand_mark(&d,.Recipes)
    // Synthetic positive paths isolate comparison semantics from scenery.
    d.cache.town[0][int(Town_Errand_Stop.Market)]={.Found,800}
    d.cache.town[0][int(Town_Errand_Stop.Seeds)]={.Found,100}
    d.cache.town[int(Town_Errand_Stop.Market)][int(Town_Errand_Stop.Seeds)]={.Found,140}
    d.cache.town[int(Town_Errand_Stop.Seeds)][int(Town_Errand_Stop.Market)]={.Found,100}
    old,secure:=d,g
    compare:=town_errand_comparison(&g,&d,town_errand_trip(&g,&d,d.order))
    test_require(compare.state==.Better && town_errand_can_apply(compare) && d==old &&
        town_errand_apply_best(&g,&d) && d.order=={.Seeds,.Recipes,.Market,.None,.None} &&
        d.done[.Recipes] && d.cache==old.cache && g==secure,
        "Only explicit Apply changes pending order, preserving marked ordinal, static paths and live game")
    equal:=town_errand_comparison(&g,&d,town_errand_trip(&g,&d,d.order))
    test_require(equal.state==.Tied && !town_errand_apply_best(&g,&d) &&
        town_errand_compare_copy(equal,false)=="Your order is already as fast as the shortest route.",
        "Equal comparison is stated clearly and Apply cannot replace an equally fast order")
    d.order=old.order
    d.cache.town[0][int(Town_Errand_Stop.Market)].world_units=70
    sub:=town_errand_comparison(&g,&d,town_errand_trip(&g,&d,d.order))
    test_require(sub.state==.Sub_Second && sub.seconds_saved==0 && town_errand_can_apply(sub) &&
        town_errand_compare_copy(sub,false)=="Alternate order is under 1s faster.",
        "Positive sub-second difference is identified without presenting a false full second")
    d.cache.town[0][int(Town_Errand_Stop.Market)].state=.No_Path
    alt:=town_errand_comparison(&g,&d,town_errand_trip(&g,&d,d.order))
    test_require(alt.state==.Alternate && !town_errand_apply_best(&g,&d),"An alternate reachable route is shown without applying it to a failed plan")

    r:=rl.Rectangle{20,35,920,530}
    p,shown,show:=town_errand_next_map_point(r,&d)
    _=town_errand_mark(&d,.Market)
    q,next,ok:=town_errand_next_map_point(r,&d)
    d.focus=.Recipes;focused:=town_errand_focus_next(&d)
    test_require(show && shown==.Market && ok && next==.Seeds && p!=q && focused && d.focus==.Seeds &&
        g.guide.pin==secure.guide.pin,"Next Map mark and focus follow unfinished order, not the existing map pin or catalogue order")
    original:=d
    town_errand_clear_stops(&d)
    _,_,hidden:=town_errand_next_map_point(r,&d)
    test_require(!hidden && d.count==0 && town_errand_restore_stops(&d) && d==original,
        "Clear Undo restores exact order, manual marks and focus with no persisted route changes")
    town_errand_clear_stops(&d)
    town_errand_toggle_stop(&d,.Animals)
    test_require(!town_errand_restore_stops(&d) && d.count==1 && d.order[0]==.Animals,
        "A new route edit disarms stale clear undo instead of overwriting the replacement list")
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
    qa_press_key(&s,.N)
    test_require(s.town_errand.focus==.Seeds && s.town_errand.done[.Market],
        "Native next-stop shortcut follows the pending route without marking or executing it")
    qa_press_key(&s,.DELETE)
    cleared:=s.town_errand.count==0 && s.town_errand.undo.valid
    town_errand_test_click(&s,town_errand_tool(town_errand_rect(),3))
    test_require(cleared && s.town_errand.order[0]==.Market && s.town_errand.done[.Market] &&
        !s.town_errand.undo.valid,"Native Undo Clear restores the pending itinerary and visited marks")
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
    test_town_errand_native_modes(&g)
    test_town_errand_inputs(&g)
    test_town_errand_pin_next_ui(&g)
    fmt.println("QA_TEST_PASS")
}

test_town_errand_native_modes :: proc(base:^Game) {
    g:=base^
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    pad_mock=true;pad_enabled=true
    qa_chord_frame(&s,.LEFT_TRIGGER_2)
    opened:=s.game.panel==.Town_Errand
    qa_press_key(&s,.ESCAPE)
    escape:=s.game.panel==.Map
    qa_chord_frame(&s,.LEFT_TRIGGER_2)
    qa_chord_frame(&s,.RIGHT_FACE_RIGHT)
    closed_b:=s.game.panel==.Map
    qa_chord_frame(&s,.LEFT_TRIGGER_2)
    qa_chord_frame(&s,.LEFT_TRIGGER_2)
    closed_lt:=s.game.panel==.Map
    s.game.guide.show_help=true
    qa_chord_frame(&s,.LEFT_TRIGGER_2)
    help:=s.game.panel==.Map && s.game.guide.show_help
    s.game.guide.show_roadmap=true
    qa_chord_frame(&s,.LEFT_TRIGGER_2)
    roadmap:=s.game.panel==.Map && s.game.guide.show_roadmap
    s.game=g
    test_require(opened && escape && closed_b && closed_lt && help && roadmap && s.game.guide.pin==g.guide.pin,
        "LT opens and closes only regular Map errands while Esc/B return and Help/Roadmap keep their modes")

    s.game.day=2;s.game.inv[.Wheat]=6
    offer:=order_offer(&s.game)
    one:=sell_price(&s.game,.Wheat)
    s.game.coins=TRADE_COIN_LIMIT-one
    survey:=s.game
    qa_press_key(&s,.T)
    town_errand_test_click(&s,town_errand_left(town_errand_rect(),int(Town_Errand_Stop.Market)-1))
    rolled:=s.game;rolled.panel=survey.panel
    test_require(offer.reward>one && town_errand_counter(&s.game,.Market).status==.Ready &&
        order_offer(&s.game).status==.Pouch_Full && town_errand_courier(&s.game,false)=="Courier payout will not fit pouch." &&
        rolled==survey,"Market counter admits one exact-fit sale while the larger Courier payout is blocked, without trading")

    s.game=g;s.game.panel=.Town_Errand
    s.town_errand={back=.Bed,shortest=true}
    town_errand_toggle_stop(&s.town_errand,.Market)
    town_errand_toggle_stop(&s.town_errand,.Recipes)
    town_errand_toggle_stop(&s.town_errand,.Seeds)
    _=town_errand_mark(&s.town_errand,.Recipes)
    _=town_errand_fill_for_test(&s.game,&s.town_errand)
    d:=&s.town_errand
    if !town_errand_can_apply(town_errand_comparison(&s.game,d,town_errand_trip(&s.game,d,d.order))) {
        d.order[0],d.order[2]=d.order[2],d.order[0]
    }
    saved_route:=d.order
    before:=town_errand_trip(&s.game,d,d.order).total
    qa_tick(&s,0.017)
    untouched:=d.order==saved_route
    qa_press_key(&s,.P)
    after:=town_errand_trip(&s.game,d,d.order).total
    rolled=s.game;rolled.panel=g.panel
    test_require(untouched && before.state==.Found && after.state==.Found && after.world_units<before.world_units &&
        d.order[1]==.Recipes && d.done[.Recipes] && rolled==g,
        "Native Apply explicitly shortens the real route without moving visited ordinals, pin or player")
}

town_errand_input_sample :: proc(s:^Session,buttons:..rl.GamepadButton) {
    pad_frame={connected=true}
    for b in buttons {pad_frame.pressed[b]=true;pad_frame.down[b]=true}
    qa_tick(s,0.017)
    pad_frame={connected=true}
    qa_tick(s,0.017)
}

test_town_errand_inputs :: proc(base:^Game) {
    g:=base^;g.panel=.Town_Errand
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    pad_mock,pad_enabled=true,true
    d:=&s.town_errand
    town_errand_toggle_stop(d,.Market)
    town_errand_toggle_stop(d,.Seeds)
    keep:=d.order
    town_errand_input_sample(&s,.LEFT_FACE_DOWN,.RIGHT_FACE_DOWN)
    test_require(d.focus==.Animals && d.count==2 && d.order==keep,
        "Down plus A only focuses a new errand and cannot toggle the unseen counter")
    town_errand_input_sample(&s,.RIGHT_FACE_DOWN)
    test_require(d.count==3 && town_errand_index(d,.Animals)>=0,"A on its own frame toggles the visibly focused stop")
    town_errand_input_sample(&s,.RIGHT_FACE_DOWN)
    d.focus=.Tools
    town_errand_input_sample(&s,.LEFT_FACE_DOWN,.LEFT_FACE_RIGHT)
    test_require(d.focus==.Market && d.count==2 && d.order==keep,
        "A diagonal navigation sample cannot reorder the newly focused Market stop")
    town_errand_input_sample(&s,.LEFT_FACE_RIGHT)
    test_require(d.order[0]==.Seeds && d.order[1]==.Market,"Explicit Right still reorders the focused stop")
    d.focus=.Tools
    town_errand_input_sample(&s,.LEFT_FACE_DOWN,.LEFT_TRIGGER_1,.RIGHT_FACE_DOWN)
    test_require(d.focus==.Market && !d.done[.Market],
        "Down plus LB+A consumes navigation without marking an unseen visit")
    town_errand_input_sample(&s,.LEFT_TRIGGER_1,.RIGHT_FACE_DOWN)
    test_require(d.done[.Market] && s.game==g,
        "Standalone LB+A marks the displayed visit without changing the game")
    town_errand_input_sample(&s,.RIGHT_TRIGGER_2)
    clear:=d.count==0 && d.undo.valid && town_errand_tool_copy(d,3,true,false)=="Undo clear / RT"
    town_errand_input_sample(&s,.RIGHT_TRIGGER_2)
    test_require(clear && d.count==2 && d.done[.Market] && !d.undo.valid && s.game==g,
        "RT still clears and restores the scratch route including marked visits")

    // Measure every combination against the loaded pixel font and real button rails.
    ok:=true
    modes:=[2]bool{false,true}
    for via_pad in modes {
        for via_vi in modes {
            for back in Town_Errand_Return {
                for active in modes {
                    fixture:=Town_Errand{back=back,sprint=active,shortest=active}
                    fixture.undo.valid=active
                    for tool in 0..<4 {
                        label:=town_errand_tool_copy(&fixture,tool,via_pad,via_vi)
                        room:=i32(town_errand_tool(town_errand_rect(),tool).width)-15
                        fit:=rl.MeasureText(fmt.ctprintf("%s",label),12) if !via_vi else vi_width(label,12)
                        if fit>room || (via_vi && !vi_supported(label)) {fmt.println("Town button rail:",label,fit,room);ok=false}
                    }
                    footer:=town_errand_footer_copy(via_pad,via_vi)
                    ok=ok && (rl.MeasureText(fmt.ctprintf("%s",footer),12)<=865 if !via_vi else vi_supported(footer) && vi_width(footer,12)<=865)
                }
            }
        }
    }
    test_require(ok && town_errand_tool_copy(&Town_Errand{back=.Farm},1,true,false)=="To farm / X" &&
        town_errand_tool_copy(&Town_Errand{back=.Farm},1,false,true)=="Về trại / R",
        "Actual keyboard/controller toolbar and footer labels fit both locales and show only their device binding")
}

test_town_errand_pin_next_ui :: proc(base:^Game) {
    g:=base^;g.panel=.Town_Errand;g.guide.pin=.Field
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    before,status:=save_payload(&g);defer delete(before)
    d:=&s.town_errand
    town_errand_toggle_stop(d,.Seeds)
    town_errand_toggle_stop(d,.Animals)
    _=town_errand_mark(d,.Seeds)
    pad_enabled,pad_mock=true,true
    town_errand_input_sample(&s,.RIGHT_TRIGGER_1)
    test_require(s.game.guide.pin==.Field && d.focus==.Animals && !s.walk_line,
        "focus next pending stop does not opt into pinning or movement")
    town_errand_input_sample(&s,.LEFT_TRIGGER_1,.RIGHT_FACE_LEFT)
    test_require(s.game.guide.pin==.Animals && d.back==.Stay && s.game.player==g.player &&
        s.game.area==g.area && !s.walk_line && !s.walk_path.found,
        "LB+X pins the first unfinished stop, skips marked entries and does not cycle return or start walking")
    _=town_errand_mark(d,.Animals)
    qa_press_key(&s,.M)
    test_require(s.game.guide.pin==.Animals,"Pin next cannot clear or replace an existing map pin when all stops are done")
    _=town_errand_mark(d,.Seeds)
    qa_press_key(&s,.M)
    test_require(s.game.guide.pin==.Seeds && s.game.panel==.Town_Errand && !s.walk_line,
        "M chooses the first now-unfinished stop without closing the planner")
    _=town_errand_mark(d,.Seeds);_=town_errand_mark(d,.Animals)
    town_errand_test_click(&s,town_errand_pin_rect(town_errand_rect()))
    after,next:=save_payload(&s.game);defer delete(after)
    test_require(s.game.guide.pin==.Animals && status==.OK && next==.OK && string(before)==string(after),
        "Click pin is deliberate and still leaves all V5 progress byte-identical")
}

capture_town_errand :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.panel=.Map;g.day=2;g.guide.pin=.Market;g.clock=DUSK-23
    g.inv[.Wheat]=2
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=2.5}
    town_errand_toggle_stop(&s.town_errand,.Seeds)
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
    old_mock,old_enabled,old_frame,old_hint:=pad_mock,pad_enabled,pad_frame,pad_last_hint
    defer {pad_mock,pad_enabled,pad_frame,pad_last_hint=old_mock,old_enabled,old_frame,old_hint}
    pad_mock,pad_enabled,pad_last_hint=true,true,true
    pad_frame={connected=true}
    qa_render_panel(&s,"qa-errand-controller-vi.png")
    s.game.vi_ui=false;s.game.high_contrast=false
    qa_render_panel(&s,"qa-errand-controller-en.png")
    s.game.vi_ui=true;s.game.high_contrast=true;pad_last_hint=false
    town_errand_clear_stops(&s.town_errand)
    _=town_errand_fill_for_test(&s.game,&s.town_errand)
    qa_render_panel(&s,"qa-errand-home-vi.png")
    pad_last_hint=true
    qa_render_panel(&s,"qa-errand-controller-undo-vi.png")
    pad_last_hint=false

    s.game.clock=DAY_LENGTH;s.game.inv[.Wheat]=6;s.game.coins=TRADE_COIN_LIMIT-sell_price(&s.game,.Wheat)
    town_errand_toggle_stop(&s.town_errand,.Market)
    _=town_errand_fill_for_test(&s.game,&s.town_errand)
    qa_render_panel(&s,"qa-errand-capacity-cap-vi.png")

    s.game.vi_ui=false;s.game.high_contrast=false;s.game.clock=DUSK-18
    town_errand_toggle_stop(&s.town_errand,.Animals)
    town_errand_toggle_stop(&s.town_errand,.Tools)
    _=town_errand_fill_for_test(&s.game,&s.town_errand)
    s.town_errand.cache.town[int(Town_Errand_Stop.Market)][int(Town_Errand_Stop.Animals)]={state=.No_Path}
    qa_render_panel(&s,"qa-errand-failed-leg.png")
}
