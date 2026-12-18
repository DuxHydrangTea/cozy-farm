package cozy_farm_runtime

// Pure rate transition and focus-pause regression; no timer, window, or save
// files are opened. The aggregate logic runner prints its own pass marker.
test_idle_pacer_state :: proc() {
    g := new_game()
    g.day = 9
    g.level = 3
    g.clock = 313
    g.coins = 671
    g.slot = 4
    g.order_claim_day = 7
    g.inv[.Sunflower] = 6
    g.stash[.Wool] = 11
    g.save_profile = "idle-pacer-fixture"
    g.save_token = {known = true, present = true, bytes = 541, digest = 426}
    g.vi_ui = true
    g.high_contrast = true
    s := Session{
        game = g, window_pause = {focused = true}, backup_until = 50,
        reduced_motion = true, overview = true, diagnostics = true, settings_state = .Protected,
        settings_token = {known = true, present = true, bytes = 183, digest = 217},
    }
    prefs := options_from_session(&s)
    options_stamp := s.settings_token
    before, save_status := save_payload(&s.game)
    defer delete(before)

    off := Frame_Pacer{period = FRAME_PACER_PERIOD, current = 210, previous = 209, deadline = 211}
    off_initial := off
    p := Frame_Pacer{
        requested = true, native = true, period = FRAME_PACER_PERIOD,
        current = 210, previous = 209, deadline = 211,
    }
    active := p
    test_require(!frame_pacer_rate_changed(&off, true) && !frame_pacer_rate_changed(&off, false) &&
        off == off_initial && !frame_pacer_rate_changed(&p, false) && p == active,
        "idle pacer leaves inactive and already-active timing state untouched")

    away := !window_pause_guard(&s, true, false, true)
    slowed := frame_pacer_rate_changed(&p, !s.window_pause.focused)
    test_require(away && slowed && s.window_pause.blocked && s.backup_until == 0 &&
        p.idle && p.period == FRAME_PACER_IDLE_PERIOD && abs(p.period-f64(1.0/30.0)) < 1e-10 &&
        p.current == 0 && p.previous == 0 && p.deadline == 0 &&
        p.requested == active.requested && p.native == active.native && p.timer == active.timer,
        "focus loss disarms confirmation and switches to fresh 30 FPS timing without touching backend")

    p.current, p.previous, p.deadline = 220, 219, 221
    idle := p
    unchanged_idle := !frame_pacer_rate_changed(&p, true) && p == idle
    blocked_return := !window_pause_guard(&s, true, true, true) && s.window_pause.blocked
    sped_up := frame_pacer_rate_changed(&p, !s.window_pause.focused)
    test_require(unchanged_idle && blocked_return && sped_up && !p.idle &&
        p.period == FRAME_PACER_PERIOD && p.current == 0 && p.previous == 0 && p.deadline == 0 &&
        p.requested && p.native && p.timer == active.timer,
        "focus return reseeds 60 FPS even while the pause guard rejects stale resume input")

    p.current, p.previous, p.deadline = 230, 229, 231
    active_again := p
    consumed := !window_pause_guard(&s, true, true, true) && !s.window_pause.blocked
    next_frame := window_pause_guard(&s, true, true, false)
    no_slowdown := !frame_pacer_rate_changed(&p, !s.window_pause.focused) && p == active_again
    after, after_status := save_payload(&s.game)
    defer delete(after)
    test_require(consumed && next_frame && no_slowdown &&
        save_status == .OK && after_status == .OK && string(after) == string(before) &&
        s.game.save_token == g.save_token && s.game.save_profile == g.save_profile &&
        s.settings_token == options_stamp && s.settings_state == .Protected && options_from_session(&s) == prefs,
        "deliberate resume cannot carry old timing, alter V5 bytes/options, or replace either stamp")
}
