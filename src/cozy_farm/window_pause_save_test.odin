package cozy_farm_runtime

import "core:encoding/json"
import "core:reflect"
import "core:strings"

// Uses the real guard only with explicit booleans; no window, file, or settings-store access.
test_window_pause_save :: proc() {
    g := new_game()
    g.day = 11; g.clock = 321; g.order_claim_day = 9; g.coins = 763
    g.save_profile = "pause-memory-fixture"
    g.save_token = {known = true, present = true, bytes = 700, digest = 643}
    g.save_locked = true; g.save_conflict_pending = true
    g.vi_ui = true; g.high_contrast = true
    g.inv[.Berry_Tart] = 6; g.stash[.Berry_Tart] = 3
    layout := TOOL_ITEMS
    layout[1], layout[2] = layout[2], layout[1]
    test_require(hotbar_set_layout(&g, layout), "pause regression begins with independent custom options")
    s := Session{
        game = g, elapsed = 111, backup_until = 118, order_armed = true, photo_requested = true,
        reduced_motion = true, overview = true, diagnostics = true,
        settings_state = .Busy, settings_saved = true,
        settings_token = {known = true, present = true, bytes = 101, digest = 773},
        focus_active = true, focus_index = 1, focus_last = {.Plot, 1},
        window_pause = {focused = true},
    }
    s.studio.shot = true
    before, status := save_payload(&s.game)
    defer delete(before)
    test_require(status == .OK, "focus-pause regression holds a valid nontrivial V5 save in memory")
    prefs := options_from_session(&s)
    token := s.settings_token

    test_require(!window_pause_guard(&s, true, false, true) && s.window_pause.blocked && !s.window_pause.focused,
                 "lost focus blocks despite a pending resume input")
    test_require(s.backup_until == 0 && !s.order_armed && !s.photo_requested && !s.studio.shot,
                 "focus loss cancels old backup, delivery and photo confirmations before resume")
    test_require(!window_pause_guard(&s, true, true, true) && s.window_pause.blocked,
                 "focus return does not replay the stale resume or a confirmation")
    test_require(!window_pause_guard(&s, true, true, true) && !s.window_pause.blocked &&
                 window_pause_guard(&s, true, true, false),
                 "deliberate resume consumes its own frame and the next frame may advance")
    test_require(s.focus_active && s.focus_index == 1 && s.focus_last == (Target{.Plot, 1}) && s.elapsed == 111,
                 "pause itself does not advance time or rewrite the current runtime selection")

    test_require(window_pause_payload_equal(before, &s.game) && s.game.save_token == g.save_token &&
                 s.game.save_profile == g.save_profile && s.game.save_locked && s.game.save_conflict_pending,
                 "focus loss/resume leaves byte-identical V5 and original profile/stamp/protection state")
    test_require(options_from_session(&s) == prefs && s.settings_token == token &&
                 s.settings_state == .Busy && s.settings_saved,
                 "focus loss/resume leaves independent options and options token exactly unchanged")
    test_window_pause_save_schema(before, &s.game, prefs)
}

window_pause_payload_equal :: proc(expected: []byte, g: ^Game) -> bool {
    payload, status := save_payload(g)
    defer delete(payload)
    return status == .OK && string(payload) == string(expected)
}

test_window_pause_save_schema :: proc(before: []byte, g: ^Game, prefs: Game_Settings) {
    test_require(reflect.struct_field_by_name(Session, "window_pause").type != nil &&
                 reflect.struct_field_by_name(Game, "window_pause").type == nil &&
                 reflect.struct_field_by_name(Save_Data, "window_pause").type == nil &&
                 reflect.struct_field_by_name(Game_Settings, "window_pause").type == nil,
                 "window focus state is Session-only, not game progress or preferences")
    fresh := Session{game = new_game()}
    test_require(save_apply(&fresh.game, before) == .OK && !fresh.window_pause.blocked &&
                 !fresh.focus_active && fresh.game.stash[.Berry_Tart] == 3 &&
                 window_pause_payload_equal(before, &fresh.game),
                 "fresh V5 apply preserves progress but cannot replay a pause or focus choice")

    forged, owned := strings.replace_all(string(before), `"coins": 763`,
        `"coins": 763, "window_pause":{"blocked":true,"focused":false}, "focus_active":true`)
    defer if owned { delete(forged) }
    test_require(owned && save_apply(g, transmute([]byte)forged) == .Invalid &&
                 window_pause_payload_equal(before, g),
                 "strict V5 rejects forged pause/focus fields without mutating progress")

    envelope := Settings_Envelope{version = SETTINGS_VERSION, preferences = prefs}
    raw_settings, marshal_error := json.marshal(envelope, {spec = .JSON, pretty = true})
    defer delete(raw_settings)
    decoded, settings_status := decode_settings(raw_settings)
    test_require(marshal_error == nil && settings_status == .OK && decoded == prefs,
                 "independent options still decode from its own unchanged intent")
    forged_settings, settings_owned := strings.replace_all(string(raw_settings), `"vietnamese_ui": true`,
        `"vietnamese_ui": true, "window_pause":{"blocked":true},"focus_active":true`)
    defer if settings_owned { delete(forged_settings) }
    _, forged_status := decode_settings(transmute([]byte)forged_settings)
    test_require(settings_owned && forged_status == .Invalid, "strict options schema rejects forged pause/focus fields")
}
