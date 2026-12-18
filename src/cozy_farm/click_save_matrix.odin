package cozy_farm_runtime

import rl "vendor:raylib"

// The click-matrix runner owns the QA window and isolated working directory.
// These four cases exercise normal input dispatch; the runner prints the marker.
test_click_save_matrix :: proc() {
    test_require(click_save_demo_locale(), "click-matrix/save/demo-locale-is-session-only")
    test_require(click_save_demo_options(), "click-matrix/save/demo-save-options-creates-nothing")
    test_require(click_save_compare_barrier(), "click-matrix/save/compare-eats-world-click")
    test_require(click_save_picker_selection(), "click-matrix/save/profile-row-and-escape-are-read-only")
}

click_save_fixture :: proc() -> Session {
    g := new_game()
    g.demo_mode = true
    g.day = 5
    g.clock = DAY_LENGTH
    g.coins = 397
    g.order_claim_day = 4
    g.slot = 1
    g.player = plot_pos(0)
    g.inv[.Berry_Tart] = 8
    g.stash[.Egg] = 20
    npc_update(&g, 0)
    return {game = g, camera = fit_camera(g.player, g.player, 1)}
}

click_save_centre :: proc(r: rl.Rectangle) -> rl.Vector2 {
    return {r.x+r.width*0.5, r.y+r.height*0.5}
}

click_save_equal_payload :: proc(g: ^Game, expected: []byte) -> bool {
    actual, status := save_payload(g)
    defer delete(actual)
    return status == .OK && string(actual) == string(expected)
}

click_save_demo_locale :: proc() -> bool {
    s := click_save_fixture()
    bytes, status := save_payload(&s.game)
    defer delete(bytes)
    if status != .OK || s.game.vi_ui || s.settings_token.known { return false }
    qa_press_key(&s, .F4)
    if s.game.panel != .Options { return false }
    qa_click_screen(&s, click_save_centre(options_row(preferences_rect(), 4)))
    prefs := options_from_session(&s)
    return s.game.panel == .Options && s.options_index == 4 && s.game.vi_ui && prefs.vietnamese_ui &&
        !s.settings_token.known && !s.settings_saved && s.settings_state == .OK &&
        click_save_equal_payload(&s.game, bytes)
}

click_save_demo_options :: proc() -> bool {
    // Test fixture only, metadata not contents. Refuse to exercise this negative
    // file-presence check if the runner was launched in a populated directory.
    if profile_entry_status(SETTINGS_FILE, false) != .Missing { return false }
    s := click_save_fixture()
    s.game.vi_ui = true
    s.settings_state = .Protected
    // A known absent stamp would allow a normal game to create the file; Demo
    // must prevent even that attempted explicit write.
    s.settings_token = {known = true}
    before := s.settings_token
    qa_press_key(&s, .F4)
    qa_click_screen(&s, click_save_centre(options_row(preferences_rect(), 5)))
    return s.game.panel == .Options && s.options_index == 5 &&
        s.game.vi_ui && !s.settings_saved && s.settings_state == .Protected &&
        s.settings_token == before && profile_entry_status(SETTINGS_FILE, false) == .Missing
}

click_save_compare_barrier :: proc() -> bool {
    s := click_save_fixture()
    s.game.save_token = {known = true, present = true, bytes = 230, digest = 310}
    token := s.game.save_token
    seed := s.game.inv[.Wheat_Seed]
    bytes, status := save_payload(&s.game)
    defer delete(bytes)
    if status != .OK || seed < 1 || selected_item(&s.game) != .Wheat_Seed { return false }
    qa_press_key(&s, .F12)
    qa_press_key(&s, .TAB)
    if s.game.panel != .Save_Health || !s.save_review_open { return false }
    qa_click_world(&s, plot_pos(0))
    if !s.save_review_open || s.game.panel != .Save_Health || s.save_health_checked ||
        s.game.inv[.Wheat_Seed] != seed || s.game.plots[0].crop != .None ||
        s.game.save_token != token || !click_save_equal_payload(&s.game, bytes) {
        return false
    }
    // Positive control: after leaving Compare, the same pointer coordinate
    // reaches the underlying plot and plants, so the blocked click was real.
    qa_press_key(&s, .F12)
    if s.save_review_open || s.game.panel != .None { return false }
    qa_click_world(&s, plot_pos(0))
    return s.game.plots[0].crop == .Wheat && s.game.inv[.Wheat_Seed] == seed-1 && s.game.save_token == token
}

// The chooser is independent of Session. Drive the same raylib QA mouse events
// against its real input procedure, never its live catalogue or launch routine.
click_save_picker_pointer :: proc(p: ^Profile_Picker, point: rl.Vector2) {
    rl.PlayAutomationEvent({type = QA_MOUSE_POS, params = {i32(point.x), i32(point.y), 0, 0}})
    rl.PlayAutomationEvent({type = QA_MOUSE_DOWN, params = {0, 0, 0, 0}})
    profile_picker_step(p)
    profile_picker_draw(p)
    rl.PlayAutomationEvent({type = QA_MOUSE_UP, params = {0, 0, 0, 0}})
    profile_picker_step(p)
    profile_picker_draw(p)
}

click_save_picker_selection :: proc() -> bool {
    p := Profile_Picker{catalog = {status = .OK}, typed = true}
    profile_catalog_insert(&p.catalog, "orchard")
    profile_catalog_insert(&p.catalog, "garden")
    for ch in "new-draft" { _ = profile_slug_append(&p.field, i32(ch)) }
    original := p.catalog
    profile_picker_draw(&p)
    click_save_picker_pointer(&p, click_save_centre(profile_picker_row(profile_picker_rect(), 1)))
    selected, valid := profile_picker_select(&p)
    if !valid || selected != "garden" || p.row != 1 || p.typed || p.accepted || p.closed ||
        p.catalog != original || profile_slug_value(&p.field) != "new-draft" { return false }

    rl.PlayAutomationEvent({type = QA_KEY_DOWN, params = {i32(rl.KeyboardKey.ESCAPE), 0, 0, 0}})
    profile_picker_step(&p)
    profile_picker_draw(&p)
    rl.PlayAutomationEvent({type = QA_KEY_UP, params = {i32(rl.KeyboardKey.ESCAPE), 0, 0, 0}})
    profile_picker_draw(&p)
    return p.closed && !p.accepted && p.catalog == original
}
