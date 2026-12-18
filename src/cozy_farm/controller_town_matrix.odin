package cozy_farm_runtime

controller_town_matrix_unchanged :: proc(g:^Game,before:^Game) -> bool {
    return g.area==before.area && g.player==before.player && g.day==before.day &&
        g.clock==before.clock && g.coins==before.coins && g.inv==before.inv &&
        g.stash==before.stash && g.animals==before.animals && g.plots==before.plots &&
        g.slot==before.slot && g.tool_pin==before.tool_pin && g.bar_layout==before.bar_layout &&
        g.order_claim_day==before.order_claim_day && g.save_token==before.save_token
}

controller_town_matrix_courier :: proc() {
    g:=practice_town_setup()
    g.day=ORDER_OPEN_DAY
    g.slot=3
    s:=Session{game=g}
    qa_chord_frame(&s,.RIGHT_FACE_UP,.LEFT_TRIGGER_1)
    test_require(s.game.panel==.Orders && order_offer(&s.game).status==.Ready &&
        !s.order_armed && controller_town_matrix_unchanged(&s.game,&g),
        "pad-matrix/town/LB+Y opens Courier before Y can open Bag")
}

controller_town_matrix_care :: proc() {
    g:=practice_town_setup()
    g.slot=2
    has_hen:=add_animal(&g,.Chicken)
    s:=Session{game=g}
    qa_chord_frame(&s,.RIGHT_FACE_UP,.RIGHT_TRIGGER_1)
    test_require(has_hen && s.game.panel==.Animal_Care && controller_town_matrix_unchanged(&s.game,&g),
        "pad-matrix/town/RB+Y opens Care before Y can open Bag")
}

controller_town_matrix_festival :: proc() {
    g:=practice_town_setup()
    g.day=DAYS_PER_SEASON
    g.clock=FESTIVAL_OPEN
    g.slot=5
    s:=Session{game=g}
    qa_chord_frame(&s,.RIGHT_TRIGGER_1,.LEFT_TRIGGER_1)
    test_require(s.game.panel==.Festival && festival_active(&s.game) &&
        selected_item(&s.game)==selected_item(&g) && controller_town_matrix_unchanged(&s.game,&g),
        "pad-matrix/town/LB+RB opens a read-only Festival without changing the hotbar")
}

controller_town_matrix_bag :: proc() {
    g:=practice_town_setup()
    g.slot=8
    s:=Session{game=g}
    qa_chord_frame(&s,.RIGHT_FACE_UP)
    test_require(s.game.panel==.Inventory && !s.order_armed && controller_town_matrix_unchanged(&s.game,&g),
        "pad-matrix/town/plain Y still opens Bag without a trade")
}

test_controller_town_matrix :: proc() {
    controller_town_matrix_courier()
    controller_town_matrix_care()
    controller_town_matrix_festival()
    controller_town_matrix_bag()
}

