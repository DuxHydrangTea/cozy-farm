package cozy_farm_runtime

import "core:strings"

// Exactly four independent, memory-only cases. The matrix runner prints its own end marker.
test_replay_save_matrix :: proc() {
    test_require(matrix_save_order_chest(), "matrix/save/order-and-chest-commit-roundtrip")
    test_require(matrix_save_atomic_rejection(), "matrix/save/malformed-and-unknown-reject-atomically")
    test_require(matrix_save_runtime_excluded(), "matrix/save/options-language-focus-and-session-excluded")
    test_require(matrix_save_demo_read_only(), "matrix/save/demo-surfaces-stay-read-only")
}

matrix_save_order_chest :: proc() -> bool {
    origin := new_game()
    origin.save_profile = "matrix-orchard"
    origin.day = ORDER_OPEN_DAY; origin.clock = 230; origin.level = 4
    origin.coins = 337; origin.slot = 3
    origin.area = .Farm; origin.player = FARM_CHEST_POS
    if !give(&origin, .Berry_Tart, 9) || !storage_transfer(&origin, .Berry_Tart, 4, true) { return false }
    if origin.stash[.Berry_Tart] != 4 || origin.inv[.Berry_Tart] != 5 { return false }

    origin.area = .Town; origin.player = STALL_POS[3]+{0, 60}
    offer := order_offer(&origin)
    if offer.item == .None || offer.amount <= 0 || !give(&origin, offer.item, offer.amount*2) { return false }
    before_coins := origin.coins
    if !order_turn_in(&origin) || origin.order_claim_day != origin.day || origin.coins != before_coins+offer.reward { return false }

    bytes, status := save_payload(&origin)
    defer delete(bytes)
    if status != .OK || !strings.contains(string(bytes), `"version": 6`) { return false }
    other := new_game()
    other.save_profile = "matrix-greenhouse"
    other.stash[.Berry_Tart] = 99
    if save_apply(&other, bytes) != .OK || other.save_profile != "matrix-greenhouse" ||
       other.stash[.Berry_Tart] != 4 || other.inv[.Berry_Tart] != 5 ||
       other.inv[offer.item] != offer.amount || other.order_claim_day != origin.day ||
       other.coins != origin.coins || other.slot != 3 || other.area != .Town { return false }
    if order_offer(&other).status != .Claimed || order_turn_in(&other) ||
       !matrix_save_payload_matches(&other, bytes) || origin.save_profile != "matrix-orchard" { return false }
    // In-memory replay into another selection cannot alias its chest with the source.
    other.stash[.Berry_Tart] = 0
    return origin.stash[.Berry_Tart] == 4 && matrix_save_payload_matches(&origin, bytes)
}

matrix_save_atomic_rejection :: proc() -> bool {
    g := new_game()
    g.day = 4; g.order_claim_day = 3; g.coins = 337
    g.save_profile = "matrix-keep"; g.vi_ui = true; g.stash[.Moon_Preserve] = 12
    g.save_token = {known = true, present = true, bytes = 31, digest = 119}
    stamp := g.save_token
    before, status := save_payload(&g)
    defer delete(before)
    if status != .OK { return false }

    malformed :: `{"version":5,"farm":`
    unknown, owns_unknown := strings.replace_all(string(before), `"coins": 337`, `"coins": 337, "not_a_save_key": true`)
    defer if owns_unknown { delete(unknown) }
    invalid_stock, owns_stock := strings.replace_all(string(before), `"Moon_Preserve": 12`, `"Moon_Preserve": -1`)
    defer if owns_stock { delete(invalid_stock) }
    if !owns_unknown || !owns_stock { return false }
    bad := [3]string{string(malformed), unknown, invalid_stock}
    for text in bad {
        if save_apply(&g, transmute([]byte)text) != .Invalid || !matrix_save_payload_matches(&g, before) ||
           g.save_profile != "matrix-keep" || !g.vi_ui || g.save_token != stamp ||
           g.stash[.Moon_Preserve] != 12 || g.order_claim_day != 3 { return false }
    }
    return true
}

matrix_save_runtime_excluded :: proc() -> bool {
    g := new_game()
    g.player = (plot_pos(0)+plot_pos(1))*0.5
    g.stash[.Berry_Tart] = 2
    s := Session{game = g}
    before, status := save_payload(&s.game)
    defer delete(before)
    if status != .OK { return false }

    for i in 0..=4 { options_activate(&s, i) } // Toggle only; explicit Write is index 5.
    hotbar := TOOL_ITEMS
    hotbar[1], hotbar[2] = hotbar[2], hotbar[1]
    if !hotbar_set_layout(&s.game, hotbar) || focus_candidates(&s.game).count != 2 { return false }
    focus_select(&s, 1)
    focus_select(&s, 1)
    if !s.focus_active || s.focus_last != (Target{.Plot, 1}) { return false }
    s.care_index = 3; s.walk_line = true; s.control_index = 2
    s.game.panel = .Animal_Care
    prefs := options_from_session(&s)
    if !prefs.reduced_motion || !prefs.overview || !prefs.high_contrast || !prefs.diagnostics ||
       !prefs.vietnamese_ui || !prefs.bar_custom || prefs.bar_layout != hotbar ||
       !matrix_save_payload_matches(&s.game, before) { return false }

    focus_cancel(&s)
    s.game.panel = .None
    reopened := Session{game = new_game()}
    return matrix_save_payload_matches(&s.game, before) && save_apply(&reopened.game, before) == .OK &&
        reopened.game.stash[.Berry_Tart] == 2 && !reopened.game.vi_ui && !reopened.game.bar_custom &&
        !reopened.focus_active && !reopened.walk_line && reopened.care_index == 0 &&
        reopened.game.panel == .None && matrix_save_payload_matches(&reopened.game, before)
}

matrix_save_demo_read_only :: proc() -> bool {
    s := Session{game = practice_setup(.Care), practice_enabled = true}
    g := &s.game
    if !g.demo_mode || g.save_profile != "" || g.save_token.known { return false }
    before, status := save_payload(g)
    defer delete(before)
    if status != .OK { return false }

    s.save_health_checked = true
    summary := farm_profile_summary(g)
    show_save_health(&s)
    if summary.day != g.day || summary.animals_housed != 2 || g.panel != .Save_Health ||
       s.save_health_checked { return false }
    token := Progress_Stamp{known = true, present = true, bytes = 21, digest = 817}
    s.settings_token = token; s.settings_state = .Unsupported_Version
    previous_options := options_from_session(&s)
    load_session_options(&s, true)
    options_activate(&s, 5)
    if s.settings_saved || s.settings_token != token || s.settings_state != .Unsupported_Version ||
       options_from_session(&s) != previous_options { return false }

    reload_progress(g)
    if g.notice != "Load is disabled in demo mode." { return false }
    manual_save(g)
    if g.notice != "Saving is disabled in demo mode." { return false }
    manual_snapshot(g)
    if g.notice != "Snapshot export is disabled in demo mode." { return false }
    s.backup_until = 30
    backup_action(&s)
    return g.notice == "Backup access is disabled in demo mode." && save_after_exit(g) == .Protected &&
        g.save_profile == "" && !g.save_token.known && matrix_save_payload_matches(g, before)
}

matrix_save_payload_matches :: proc(g: ^Game, expected: []byte) -> bool {
    bytes, status := save_payload(g)
    defer delete(bytes)
    return status == .OK && string(bytes) == string(expected)
}
