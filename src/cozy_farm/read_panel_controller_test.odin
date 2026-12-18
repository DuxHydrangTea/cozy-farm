package cozy_farm_runtime

import rl "vendor:raylib"

qa_pad_simultaneous :: proc(s:^Session,buttons:..rl.GamepadButton) {
    pad_frame={connected=true}
    for b in buttons {pad_frame.down[b]=true;pad_frame.pressed[b]=true}
    qa_tick(s,0.017)
    pad_frame={connected=true}
    controller_begin() // Observe the neutral device frame without advancing a farm just exposed by B.
}

test_read_panel_controller :: proc() {
    old_enabled,old_mock,old_frame,old_hint,old_prior:=pad_enabled,pad_mock,pad_frame,pad_last_hint,pad_previous
    defer {pad_enabled,pad_mock,pad_frame,pad_last_hint,pad_previous=old_enabled,old_mock,old_frame,old_hint,old_prior}
    pad_enabled,pad_mock=true,true
    g:=new_game();g.demo_mode=true;g.day=2;g.level=2;g.clock=122
    g.plots[0]={.Berry,0.45,false};g.plots[1]={.Berry,0.9,false}
    g.player=GATE_FARM
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    before,stat:=save_payload(&g);defer delete(before)

    // One sampling frame, including an overlapping A at a real gate, uses
    // the controller shortcut only. No step, fast travel, or live clock tick.
    qa_pad_simultaneous(&s,READ_PANEL_PAD_MOD,.LEFT_FACE_UP,.RIGHT_FACE_DOWN)
    test_require(s.game.panel==.Calendar && s.game.player==g.player &&
        s.game.area==g.area && s.game.clock==g.clock && s.fade==0 &&
        s.game.slot==g.slot,"LT+D-pad Up opens Calendar without walking, activating the gate or changing tools")
    qa_pad_simultaneous(&s,.LEFT_FACE_DOWN)
    qa_pad_simultaneous(&s,READ_PANEL_PAD_MOD)
    p,_,ok:=quest_waypoint_target(&s.game)
    test_require(s.game.panel==.Calendar && s.game.guide.pin==.Field && ok && p==plot_pos(1) &&
        s.game.guide.roadmap_pin.plot==1 && !s.walk_line,"Controller Calendar pin points to the best selected Berry plot without walking")
    qa_pad_simultaneous(&s,.RIGHT_TRIGGER_1)
    test_require(s.game.panel==.Field_Draft,"RB still opens Field Draft instead of changing a pin")
    qa_pad_simultaneous(&s,.RIGHT_FACE_RIGHT)
    qa_pad_simultaneous(&s,.RIGHT_FACE_RIGHT)
    qa_pad_simultaneous(&s,READ_PANEL_PAD_MOD,.LEFT_FACE_DOWN,.RIGHT_FACE_DOWN)
    test_require(s.game.panel==.Pantry,"LT+D-pad Down opens read-only Pantry while A is consumed")
    qa_pad_simultaneous(&s,.RIGHT_TRIGGER_2,.LEFT_FACE_RIGHT)
    qa_pad_simultaneous(&s,READ_PANEL_PAD_MOD)
    test_require(pantry_preview_count(&s)==6 && s.game.guide.pin==.Kitchen &&
        s.game.clock==g.clock && s.game.inv==g.inv,"Pantry keeps RT fast preview, and LT pins the workshop without crafting")
    qa_pad_simultaneous(&s,.RIGHT_FACE_RIGHT)
    qa_pad_simultaneous(&s,.RIGHT_TRIGGER_1,.RIGHT_FACE_UP)
    qa_pad_simultaneous(&s,.LEFT_FACE_DOWN)
    qa_pad_simultaneous(&s,READ_PANEL_PAD_MOD)
    qa_pad_simultaneous(&s,.RIGHT_FACE_DOWN)
    test_require(s.game.panel==.Animal_Care && s.game.guide.roadmap_pin.beast==.Duck &&
        s.game.animals==g.animals,"Care D-pad and LT pin the chosen species; A never feeds")
    qa_pad_simultaneous(&s,.RIGHT_FACE_RIGHT)
    after,current:=save_payload(&s.game);defer delete(after)
    test_require(s.game.panel==.None && stat==.OK && current==.OK && string(after)==string(before) &&
        profile_entry_status(SAVE_FILE,false)==.Missing,"Controller-only Calendar, Pantry and Care can close without changing V5 or creating files")

    // Ready and close enough to deliver: pin+A must not pay out an armed row.
    g.area=.Town;g.player=STALL_POS[3]+{0,49}
    for crop in Crop {if crop!=.None {g.inv[crop_produce(crop)]=10}}
    s={game=g,camera=fit_camera(g.player,g.player,1)}
    qa_pad_simultaneous(&s,.LEFT_TRIGGER_1,.RIGHT_FACE_UP)
    qa_pad_simultaneous(&s,.RIGHT_FACE_DOWN)
    test_require(s.game.panel==.Orders && order_at_market(&s.game) && order_offer(&s.game).status==.Ready &&
        s.order_armed,"Courier regression fixture really arms a ready delivery on the first A")
    qa_pad_simultaneous(&s,READ_PANEL_PAD_MOD,.RIGHT_FACE_DOWN)
    test_require(!s.order_armed && s.game.guide.pin==.Market && s.game.inv==g.inv &&
        s.game.coins==g.coins && s.game.order_claim_day==g.order_claim_day && s.journey.count==0,
        "Courier consumes pin plus A, clears the stale arm and cannot deliver")
    qa_pad_simultaneous(&s,.RIGHT_FACE_DOWN)
    test_require(s.order_armed && s.game.inv==g.inv && s.game.coins==g.coins,
        "The next explicit A arms afresh without paying out the order")

    s={game=g,camera=fit_camera(g.player,g.player,1)}
    // Avoid release-loop movement in the ambiguity test by checking the
    // production first frame directly, as a true same-sample input event.
    pad_frame={connected=true}
    ambiguous:=[3]rl.GamepadButton{READ_PANEL_PAD_MOD,.LEFT_FACE_UP,.LEFT_FACE_DOWN}
    for b in ambiguous {
        pad_frame.down[b]=true;pad_frame.pressed[b]=true
    }
    qa_tick(&s,0.017)
    test_require(s.game==g,"An ambiguous LT+D-pad sample opens nothing and freezes world state")
}
