package cozy_farm_runtime

// The controller matrix runner owns input mocks/its optional window. These cases
// only drive its frame helper, compare in-memory V5 bytes, and never access files.
test_controller_save_matrix :: proc() {
    test_require(controller_save_chord_case(), "pad-matrix/save/rb-b-controls-beats-pause")
    test_require(controller_save_reference_case(), "pad-matrix/save/save-tab-a-is-read-only")
    test_require(controller_save_close_case(), "pad-matrix/save/b-closes-controls-not-pause")
    test_require(controller_save_pause_case(), "pad-matrix/save/plain-b-pause-a-resume-keeps-progress")
}

controller_save_fixture :: proc() -> Session {
    g := new_game()
    // Demo is a second no-I/O guard even if a command is accidentally dispatched.
    g.demo_mode = true
    // qa_chord_frame includes a neutral frame after a panel closes. At the
    // day cap that legitimate frame cannot change clock/crops/animals.
    g.day = 5; g.clock = DAY_LENGTH; g.order_claim_day = 4; g.coins = 457
    npc_update(&g, 0) // Seed this day's offers before recording the byte baseline.
    g.inv[.Berry_Tart] = 7; g.stash[.Berry_Tart] = 3
    g.save_profile = "matrix-save-fixture"
    g.save_token = {known = true, present = true, bytes = 311, digest = 771}
    g.notice = "controller reference sentinel"
    g.notice_t = 120
    return {
        game = g, elapsed = 30, backup_until = 80,
        pause_index = int(Pause_Choice.Save), options_index = 5,
        settings_token = {known = true, present = true, bytes = 131, digest = 711},
        settings_state = .Unsupported_Version,
    }
}

controller_save_chord_case :: proc() -> bool {
    s := controller_save_fixture()
    original := s
    bytes, status := save_payload(&s.game)
    defer delete(bytes)
    if status != .OK { return false }
    qa_chord_frame(&s, .RIGHT_FACE_RIGHT, .RIGHT_TRIGGER_1)
    return s.game.panel == .Controls && s.control_index == 0 &&
        s.pause_index == int(Pause_Choice.Save) && controller_save_matrix_unchanged(&s, &original, bytes)
}

controller_save_reference_case :: proc() -> bool {
    s := controller_save_fixture()
    s.game.panel = .Controls
    original := s
    bytes, status := save_payload(&s.game)
    defer delete(bytes)
    if status != .OK { return false }
    qa_chord_frame(&s, .LEFT_FACE_LEFT)
    if s.game.panel != .Controls || s.control_index != 3 ||
       !controller_save_matrix_unchanged(&s, &original, bytes) { return false }
    qa_chord_frame(&s, .RIGHT_FACE_DOWN)
    return s.game.panel == .Controls && s.control_index == 3 &&
        controller_save_matrix_unchanged(&s, &original, bytes)
}

controller_save_close_case :: proc() -> bool {
    s := controller_save_fixture()
    s.game.panel = .Controls
    s.control_index = 3
    original := s
    bytes, status := save_payload(&s.game)
    defer delete(bytes)
    if status != .OK { return false }
    qa_chord_frame(&s, .RIGHT_FACE_RIGHT)
    return s.game.panel == .None && s.pause_index == int(Pause_Choice.Save) &&
        controller_save_matrix_unchanged(&s, &original, bytes)
}

controller_save_pause_case :: proc() -> bool {
    s := controller_save_fixture()
    original := s
    bytes, status := save_payload(&s.game)
    defer delete(bytes)
    if status != .OK { return false }
    qa_chord_frame(&s, .RIGHT_FACE_RIGHT)
    if s.game.panel != .Pause || s.pause_index != int(Pause_Choice.Resume) ||
       !controller_save_matrix_unchanged(&s, &original, bytes) { return false }
    qa_chord_frame(&s, .RIGHT_FACE_DOWN)
    return s.game.panel == .None && !s.quit_requested &&
        controller_save_matrix_unchanged(&s, &original, bytes)
}

controller_save_matrix_unchanged :: proc(s, original: ^Session, expected: []byte) -> bool {
    if s.game.save_profile != original.game.save_profile || s.game.save_token != original.game.save_token ||
       s.settings_token != original.settings_token || s.settings_state != original.settings_state ||
       s.settings_saved != original.settings_saved || s.backup_until != original.backup_until ||
       s.game.notice != original.game.notice || s.game.save_locked != original.game.save_locked ||
       s.game.save_conflict_pending != original.game.save_conflict_pending ||
       !s.game.demo_mode || options_from_session(s) != options_from_session(original) {
        return false
    }
    bytes, status := save_payload(&s.game)
    defer delete(bytes)
    return status == .OK && string(bytes) == string(expected)
}
