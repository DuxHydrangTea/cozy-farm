package cozy_farm_runtime

import rl "vendor:raylib"

test_town_corner_pins :: proc() {
    for corner in Town_Corner {
        s:=Session{game=new_game()};g:=&s.game
        g.area=.Town;g.day=3;g.clock=30;npc_update(g,0);npc_open(g,0)
        g.quests.records[0][0].status=.Active
        g.quests.records[0][0].deadline=g.day+1
        favor_track_toggle(g,0,0)
        original,favor:=g.guide.pin,g.guide.favor
        quest_open_map(g)
        _=town_corner_map_open(&s,true)
        test_require(favor.set && !town_corner_pin(&s,corner,true) && g.guide.pin==original && g.guide.favor==favor,
            "an undiscovered corner cannot replace a tracked neighbor request")
        _=town_corner_close(&s,true)
        test_require(g.guide.pin==original && g.guide.favor==favor,
            "browsing the corner panel and going back do not replace a route")
        g.panel=.None;g.player=TOWN_CORNERS[corner].at
        test_require(town_corner_arrive(&s,g.player+{0,36}),"the real exploration crossing unlocks only its own map pin")
        g.area=.Farm;g.player=FARM_RETURN_POS
        quest_open_map(g);_=town_corner_map_open(&s,true)
        before:=g^
        other:=Town_Corner(1-int(corner))
        test_require(!town_corner_pin(&s,corner,false) && !town_corner_pin(&s,other,true) &&
            g.guide.pin==original && s.town_corners[corner] && !s.town_corners[other],
            "only the discovered row accepts an explicit pin action")
        test_require(town_corner_pin(&s,corner,true) && !g.guide.favor.set && g.panel==.Map &&
            g.player==before.player && g.quests==before.quests && g.day==before.day &&
            g.clock==before.clock && g.inv==before.inv && g.coins==before.coins && g.save_token==before.save_token,
            "pinning replaces only the route, not the actual request or farm progression")
        next,_,ok:=quest_waypoint_target(g)
        dest,at:=quest_landmark(g,g.guide.pin)
        test_require(ok && next==GATE_FARM && dest==.Town && at==TOWN_CORNERS[corner].at,
            "from the Farm the corner route first uses the actual gate")
        g.panel=.None;g.area=.Town;g.player=TOWN_START;s.walk_line=true
        route_refresh(&s,0)
        next,_,ok=quest_waypoint_target(g)
        test_require(ok && next==at && s.walk_path.found && walk_route_eta(&s).available &&
            target_at(g,at).kind==.None,"the Town walking line reaches the exact existing corner without adding a world target")
        quest_map_move_focus(g,-1)
        test_require(g.guide.focus==.Plaza,"new corner choices stay within their own panel and do not steal regular Map focus")
        r:=town_corner_rect(960,600)
        b:=town_corner_pin_button(r,corner)
        test_require(vi_width("Lên/xuống: chọn. Ghim thay đường đi. Quay lại: giữ nguyên.",15)<650 &&
            b.x+b.width<r.x+r.width && !rl.CheckCollisionRecs(b,town_corner_pin_button(r,other)),
            "bilingual pin and keep-route affordances keep separate touch areas in the compact panel")
    }
}

test_town_corner_pin_native :: proc() {
    g:=new_game();g.demo_mode=true;g.guide.pin=.Seeds;g.panel=.Map
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    s.town_corners[.Fountain]=true
    qa_press_key(&s,.D)
    test_require(s.game.panel==.Town_Corners && s.game.guide.pin==.Seeds,
        "native corner panel open leaves the existing farm route")
    qa_press_key(&s,.DOWN)
    qa_press_key(&s,.ENTER)
    test_require(s.game.panel==.Town_Corners && s.game.guide.pin==.Seeds,
        "native Enter on an undiscovered corner never changes the route")
    qa_press_key(&s,.UP)
    qa_press_key(&s,.ENTER)
    test_require(s.game.panel==.Map && s.game.guide.pin==.Corner_Fountain,
        "native keyboard pins the discovered fountain nook, returns to the same Map")
    s.town_corners[.Flowers]=true
    qa_pad_simultaneous(&s,.RIGHT_TRIGGER_2,.LEFT_THUMB)
    qa_pad_simultaneous(&s,.LEFT_FACE_DOWN,.RIGHT_FACE_DOWN)
    test_require(s.game.panel==.Town_Corners && s.game.guide.pin==.Corner_Fountain &&
        s.town_corner_focus==.Flowers,"simultaneous pad focus and confirm only previews the next corner")
    qa_pad_simultaneous(&s,.RIGHT_FACE_DOWN)
    test_require(s.game.panel==.Map && s.game.guide.pin==.Corner_Flowers,
        "a separate native virtual-pad confirmation pins the flowers")
    qa_press_key(&s,.D)
    hit:=town_corner_pin_button(town_corner_rect(rl.GetScreenWidth(),rl.GetScreenHeight()),.Fountain)
    qa_click_screen(&s,{hit.x+30,hit.y+13})
    test_require(s.game.panel==.Map && s.game.guide.pin==.Corner_Fountain && s.game.inv==g.inv &&
        s.game.player==g.player && s.game.clock==g.clock && qa_window_is_hidden(),
        "native clicking the discovered row pins it without moving, advancing time or opening the hidden window")
}
