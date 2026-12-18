package cozy_farm_runtime

import "core:strings"
import rl "vendor:raylib"

test_festival_visit_model :: proc() {
    test_require(festival_arrival_phase(FESTIVAL_OPEN-0.001)==.Early && festival_arrival_phase(FESTIVAL_OPEN)==.Open &&
        festival_arrival_phase(FESTIVAL_CLOSE-0.001)==.Open && festival_arrival_phase(FESTIVAL_CLOSE)==.Late,
        "Festival arrival follows exactly the inclusive opening and exclusive closing")
    s:=Session{game=new_game()}
    g:=&s.game
    g.day=6;g.clock=110
    test_require(festival_headline(g,false)=="UPCOMING FESTIVAL" && festival_next_day(g)==7,"Off-day shows genuinely upcoming lore")
    g.day=7
    test_require(festival_headline(g,false)=="TODAY'S FESTIVAL" && festival_next_day(g)==7,"Before opening the featured lore describes today")
    g.clock=FESTIVAL_CLOSE
    test_require(festival_headline(g,true)=="LỄ HỘI SẮP TỚI" && festival_next_day(g)==14,"Exactly closing switches the headline to the next festival")
    g.day=28;g.level=0;g.inv[.Snow_Turnip]=0;g.stash[.Snow_Turnip]=1
    quote:=sell_price(g,.Snow_Turnip)
    g.coins=TRADE_COIN_LIMIT-quote+1
    before:=g^
    m:=festival_market_reference(g)
    test_require(m.item==.Snow_Turnip && m.stock==0 && m.chest==1 && m.status==.Chest_Stock && m.wallet_gap==1 &&
        strings.contains(festival_market_copy(g,false),"Take from chest; free 1 g") && g^==before &&
        string(festival_board_lore(g).title)=="Creekblossom Fair",
        "Closed winter quotes only today's actual crop, shows Chest retrieval and exact pouch gap")
    g.inv[.Snow_Turnip]=1;g.coins-=1
    test_require(festival_market_reference(g).status==.Ready && sell_reason(g,.Snow_Turnip,1)== "",
        "Exact coin room permits selling already owned produce even before its seed unlock")
    g.coins+=1
    test_require(festival_market_reference(g).status==.Pouch_Limit && festival_market_reference(g).wallet_gap==1,
        "One less unit of pouch capacity blocks actual bag produce")
    g.day=LAST_PLAYABLE_DAY-1
    test_require(festival_headline(g,false)=="FESTIVAL SCHEDULE" && festival_next_day(g)<0 &&
        festival_arrival_copy(g,{},false)=="","Terminal closed season has neither a future festival nor a same-day ETA")

    g^=new_game();g.day=7;g.clock=FESTIVAL_CLOSE-2
    g.player=GATE_FARM
    original:=g^
    festival_visit_pump(&s)
    test_require(s.festival_visit.farm.state==.Found && s.festival_visit.town.state==.Pending,
        "Farm preview measures only one leg during its first update")
    festival_visit_pump(&s)
    test_require(s.festival_visit.town.state==.Found && s.festival_visit.town.world_units>0 &&
        strings.contains(festival_arrival_copy(g,s.festival_visit,false),"Walk arrives") && g^==original,
        "Farm arrival joins the actual gate and Town paths without moving or advancing time")
    g.area=.Town;g.player=FESTIVAL_PLAZA_POINT;g.clock=FESTIVAL_OPEN
    festival_visit_pump(&s)
    test_require(s.festival_visit.area==.Town && s.festival_visit.town.state==.Found &&
        strings.contains(festival_arrival_copy(g,s.festival_visit,false),"(open)"),
        "Town origin is remeasured and an already-reached plaza is open at the exact boundary")
    g.player=TOWN_START
    test_require(strings.contains(festival_arrival_copy(g,s.festival_visit,false),"Measuring") &&
        strings.contains(festival_arrival_copy(g,{valid=true,area=.Town,origin=TOWN_START,
            farm={state=.Found},town={state=.No_Path}},false),"No walkable"),
        "Stale origin never reuses ETA; impossible route is reported explicitly")

    g.area=.Farm;g.day=7
    snapshot,state:=save_payload(g);defer if snapshot!=nil {delete(snapshot)}
    festival_pin_plaza(g)
    after,state_after:=save_payload(g);defer if after!=nil {delete(after)}
    point,_,ok:=quest_waypoint_target(g)
    destination,goal:=quest_landmark(g,.Plaza)
    fresh:=new_game()
    test_require(state==.OK && state_after==.OK && string(snapshot)==string(after) && SAVE_VERSION==6 &&
        save_apply(&fresh,after)==.OK && fresh.guide.pin==.None && ok && point==GATE_FARM &&
        destination==.Town && goal==FESTIVAL_PLAZA_POINT && walk_route_open(.Town,goal),
        "Plaza pin uses the Farm gate then the reachable ground; adding its runtime ordinal changes no V5 bytes")

    fits:=true
    for l in FESTIVAL_LORE_VI {
        fits=fits && locale_farm_glyphs_fit(l.title,25,686) && locale_farm_glyphs_fit(l.lines[0],15,704) &&
            locale_farm_glyphs_fit(l.lines[1],15,704)
    }
    test_require(fits && locale_farm_glyphs_fit(festival_pin_caption_vi(false,false),14,187) &&
        locale_farm_glyphs_fit(festival_pin_caption_vi(true,false),14,187) &&
        locale_farm_glyphs_fit(festival_pin_caption_vi(false,true),14,187),
        "All 4 Vietnamese festival titles, 8 lines and device-aware pin labels fit the production font")
}

test_festival_bulletin_native :: proc(s:^Session) {
    g:=&s.game
    g.day=7;g.clock=FESTIVAL_OPEN+5;g.area=.Town;g.player=FESTIVAL_PLAZA_POINT
    s.camera=fit_camera(g.player,g.player,1)
    qa_press_key(s,.E)
    test_require(g.panel==.Festival && s.festival_visit.valid,
        "Normal E opens the visible Town bulletin and initializes its arrival preview")
    pin:=festival_pin_rect(festival_board_rect())
    g.guide.pin=.None
    rl.PlayAutomationEvent({type=QA_MOUSE_POS,params={i32(pin.x+35),i32(pin.y+15),0,0}})
    rl.PlayAutomationEvent({type=QA_MOUSE_DOWN,params={0,0,0,0}})
    before_clock:=g.clock
    step(s,0,true)
    rl.PlayAutomationEvent({type=QA_MOUSE_UP,params={0,0,0,0}})
    qa_tick(s,0)
    test_require(g.guide.pin==.None && g.panel==.Festival && g.clock==before_clock,
        "A resized frame cannot activate the old painted Plaza button")
    qa_click_screen(s,{pin.x+35,pin.y+15})
    loc,_,ok:=quest_waypoint_target(g)
    test_require(g.guide.pin==.Plaza && ok && loc==FESTIVAL_PLAZA_POINT && g.player==loc,
        "Clicking the board pins the exact Town forecourt without walking")
    close:=read_panel_close_rect(festival_board_rect())
    time:=g.clock
    qa_click_screen(s,{close.x+12,close.y+12})
    test_require(g.panel==.None && g.clock>=time,"Actual X closes the board without taking a second action")
    qa_click_world(s,FESTIVAL_PLAZA_POINT)
    test_require(g.panel==.Festival,"Pointer can read the reachable world bulletin itself")
    qa_press_key(s,.ESCAPE)
    remote:=TOWN_START+{125,0}
    g.player=remote;s.camera=fit_camera(g.player,g.player,1)
    qa_press_key(s,.E)
    test_require(g.panel==.None && s.fade==0,"E cannot read the distant plaza bulletin")
    quest_open_map(g)
    g.guide.pin=.None
    views:=quest_map_views(quest_panel_rect(true))
    p:=quest_map_point(views[int(Area.Town)],FESTIVAL_PLAZA_POINT)+{0,3}
    qa_click_screen(s,p)
    test_require(g.guide.pin==.Plaza && g.player==remote,"Real Map pointer selects Plaza instead of nearby Mira or Theo")
    g.guide.pin=.None;g.guide.focus=.Theo
    qa_press_key(s,.RIGHT);qa_press_key(s,.ENTER)
    test_require(g.guide.pin==.Plaza && g.player==remote,"Map keyboard can focus and pin the Plaza landmark")
    for i in 0..<2 {
        g.player=festival_neighbor_point(i)
        test_require(target_at(g,g.player)==Target{.NPC,i},"The adjacent festival NPC keeps original local talk precedence")
    }
}
