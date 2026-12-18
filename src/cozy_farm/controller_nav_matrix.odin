package cozy_farm_runtime

// Four independent cases run the production step with a virtual controller.
// Fixtures require no platform input simulation or file-backed actions.
test_controller_nav_matrix :: proc() {
    old_enabled,old_mock,old_frame:=pad_enabled,pad_mock,pad_frame
    defer {pad_enabled,pad_mock,pad_frame=old_enabled,old_mock,old_frame}
    pad_enabled=true;pad_mock=true

    controller_nav_route()
    controller_nav_guide()
    controller_nav_practice()
    controller_nav_practice_denied()
}

controller_nav_route :: proc() {
    s:=Session{game=new_game()}
    g:=&s.game
    g.area=.Town;g.player=FOUNTAIN_POS+{0,115};g.guide.pin=.Market
    player,clock:=g.player,g.clock

    qa_chord_frame(&s,.RIGHT_FACE_LEFT,.LEFT_TRIGGER_1)
    line_only:=s.walk_line && s.walk_path.found && s.walk_pin==.Market && g.panel==.None
    qa_chord_frame(&s,.RIGHT_FACE_LEFT)
    map_only:=g.panel==.Map && !g.guide.show_help && s.walk_line && s.walk_path.found
    qa_chord_frame(&s,.RIGHT_FACE_RIGHT)
    closed:=g.panel==.None && s.walk_line
    qa_chord_frame(&s,.RIGHT_FACE_LEFT,.LEFT_TRIGGER_1)
    test_require(line_only && map_only && closed && g.panel==.None && !s.walk_line &&
        !s.walk_path.found && g.guide.pin==.Market && g.player==player && g.clock>=clock && g.clock<clock+1,
        "pad-matrix/nav/LB+X exclusively toggles the pinned walking line, plain X opens Map")
}

controller_nav_guide :: proc() {
    s:=Session{game=new_game()}
    g:=&s.game
    g.guide.pin=.Theo
    npc_update(g,0)
    accepted:=quest_accept(g,0,0)
    quest_state:=transmute([size_of(Quest_State)]byte)g.quests
    stock,player:=g.inv,g.player

    qa_chord_frame(&s,.RIGHT_FACE_LEFT)
    map_normal:=g.panel==.Map && !g.guide.show_help
    qa_chord_frame(&s,.MIDDLE_RIGHT)
    guide_open:=g.panel==.Map && g.guide.show_help && !g.guide.show_roadmap
    qa_chord_frame(&s,.RIGHT_FACE_RIGHT)
    test_require(accepted && map_normal && guide_open && g.panel==.None &&
        g.guide.pin==.Theo && g.inv==stock && g.player==player &&
        transmute([size_of(Quest_State)]byte)g.quests==quest_state,
        "pad-matrix/nav/Start opens the Field Guide from Map and B closes without changing the pin or quest")
}

controller_nav_practice :: proc() {
    s:=Session{game=new_game(),practice_enabled=true,practice_index=int(Practice_Scenario.Rest)}
    g:=&s.game
    g.demo_mode=true;g.day=3;g.clock=200;g.coins=303;g.inv[.Wheat]=7
    stock:=g.inv

    qa_chord_frame(&s,.RIGHT_FACE_DOWN,.RIGHT_TRIGGER_1)
    first:=g.panel==.Practice
    qa_chord_frame(&s,.RIGHT_FACE_RIGHT)
    closed:=g.panel==.None
    qa_chord_frame(&s,.RIGHT_FACE_DOWN,.RIGHT_TRIGGER_1)
    reopened:=g.panel==.Practice && g.day==3 && g.clock>=200 && g.clock<201 && g.coins==303 && g.inv==stock
    qa_chord_frame(&s,.RIGHT_FACE_DOWN)
    previewed:=g.panel==.Practice && s.practice.preview && g.day==3 && g.coins==303 && g.inv==stock
    qa_chord_frame(&s,.RIGHT_FACE_DOWN)
    test_require(first && closed && reopened && previewed && s.practice.active && s.practice_enabled && g.demo_mode && !pause_save_allowed(&s) &&
        g.save_profile=="" && g.panel==.None && g.day==PRACTICE_REST_DAY && g.clock>=PRACTICE_REST_CLOCK && g.clock<PRACTICE_REST_CLOCK+1 &&
        g.player==BED_POS && g.plots[0].crop==.Wheat,
        "pad-matrix/nav/RB+A reopens Demo Practice, B cancels, first A previews, and a fresh A starts")
}

controller_nav_practice_denied :: proc() {
    live:=Session{game=new_game(),practice_enabled=true}
    g:=&live.game
    g.area=.Farm;g.player={210,780};g.save_profile="orchard"
    g.day=5;g.clock=260;g.coins=307;g.inv[.Egg]=2;g.stash[.Egg]=3;g.guide.pin=.Bed
    stock,stash,plots,token:=g.inv,g.stash,g.plots,g.save_token
    qa_chord_frame(&live,.RIGHT_FACE_DOWN,.RIGHT_TRIGGER_1)

    demo:=Session{game=new_game()}
    d:=&demo.game
    d.demo_mode=true;d.player={210,780};d.day=4;d.clock=275;d.coins=198
    demo_stock:=d.inv
    qa_chord_frame(&demo,.RIGHT_FACE_DOWN,.RIGHT_TRIGGER_1)
    test_require(live.practice_enabled && !g.demo_mode && g.panel==.None &&
        g.save_profile=="orchard" && g.save_token==token && g.day==5 && g.clock>=260 && g.clock<261 && g.coins==307 &&
        g.inv==stock && g.stash==stash && g.plots==plots && g.guide.pin==.Bed &&
        !demo.practice_enabled && d.demo_mode && d.panel==.None &&
        d.day==4 && d.clock>=275 && d.clock<276 && d.coins==198 && d.inv==demo_stock,
        "pad-matrix/nav/RB+A cannot reset a real profile or open Practice in unflagged Demo")
}
