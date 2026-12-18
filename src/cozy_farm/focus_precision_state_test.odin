package cozy_farm_runtime

import rl "vendor:raylib"

// Pure command regression; all save comparisons use in-memory V5 payloads.
test_focus_precision_state :: proc() {
    s := focus_precision_fixture()
    before, status := save_payload(&s.game)
    defer delete(before)
    test_require(status == .OK && focus_candidates(&s.game).count == 2 && s.walk_path.found,
                 "focus precision fixture has overlapping plots, a route, and valid V5 state")
    reference := s

    test_require(!focus_execute(&s, .None) && !s.focus_active && focus_precision_unchanged(&s, &reference, before),
                 "no focus command leaves runtime navigation and progress untouched")
    test_require(!focus_execute(&s, .Next) && !s.focus_active && focus_precision_unchanged(&s, &reference, before),
                 "card command is ignored while Focus Assist is closed")
    focus_select(&s, 1)
    test_require(s.focus_active && s.focus_last == (Target{.Plot, 0}), "normal opening selects the first reachable plot")
    test_require(!focus_execute(&s, .Previous) && s.focus_active && s.focus_last == (Target{.Plot, 1}) &&
                 focus_precision_unchanged(&s, &reference, before),
                 "Previous wraps to the last reachable plot without touching route/guide or V5")
    test_require(!focus_execute(&s, .Next) && s.focus_last == (Target{.Plot, 0}) &&
                 focus_precision_unchanged(&s, &reference, before),
                 "Next wraps to the first reachable plot while preserving navigation and V5")
    test_require(!focus_execute(&s, .Close) && !s.focus_active && s.focus_last.kind == .None &&
                 focus_precision_unchanged(&s, &reference, before),
                 "Close removes only focus selection and leaves route/guide and exact save bytes")

    valid_elsewhere := (plot_pos(3) + plot_pos(4)) * 0.5
    test_focus_precision_stale(valid_elsewhere, 2, false)
    test_focus_precision_stale(FARM_START, 0, false)
    test_focus_precision_stale((plot_pos(0) + plot_pos(1)) * 0.5, 2, true)
}

focus_precision_fixture :: proc() -> Session {
    g := new_game()
    g.day=6; g.clock=203; g.coins=792; g.order_claim_day=4
    g.slot=1; g.stash[.Berry_Tart]=2
    g.area=.Farm; g.player=(plot_pos(0)+plot_pos(1))*0.5
    g.guide.pin=.Farm_Gate; g.guide.focus=.Field
    route := Walk_Route{found=true, count=2}
    route.points[0] = g.player + {60, 10}
    route.points[1] = GATE_FARM
    return Session{
        game=g, walk_line=true, walk_path=route, walk_pin=g.guide.pin, walk_area=g.area,
        walk_origin=g.player, walk_goal=GATE_FARM, walk_cooldown=0.25,
    }
}

test_focus_precision_stale :: proc(new_pos: rl.Vector2, expected_count: int, missing_identity: bool) {
    s := focus_precision_fixture()
    focus_select(&s, 1)
    test_require(s.focus_active && s.focus_last==(Target{.Plot,0}),
                 "stale-use fixture first selects an actually reachable plot")
    s.game.player = new_pos
    if missing_identity { s.focus_last = {} }
    candidates := focus_candidates(&s.game)
    old_available := false
    for hit in candidates.entries[:candidates.count] {
        if hit.target == s.focus_last { old_available = true; break }
    }
    test_require(candidates.count == expected_count && !old_available && s.focus_active &&
                 s.game.inv[.Wheat_Seed] > 0,
                 "use fixture rules out selected target, while any alternative could plant")
    before, status := save_payload(&s.game)
    defer delete(before)
    reference := s
    test_require(status == .OK && !focus_execute(&s, .Use) && !s.focus_active &&
                 s.focus_last.kind == .None && focus_precision_unchanged(&s, &reference, before),
                 "stale or missing selection closes safely without a fallback action")
}

focus_precision_unchanged :: proc(s, original: ^Session, expected: []byte) -> bool {
    if s.game.guide != original.game.guide || s.walk_line != original.walk_line ||
       s.walk_path != original.walk_path || s.walk_pin != original.walk_pin ||
       s.walk_area != original.walk_area || s.walk_origin != original.walk_origin ||
       s.walk_goal != original.walk_goal || s.walk_cooldown != original.walk_cooldown {
        return false
    }
    actual, status := save_payload(&s.game)
    defer delete(actual)
    return status == .OK && string(actual) == string(expected)
}
