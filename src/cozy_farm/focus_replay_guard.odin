package cozy_farm_runtime

import "core:fmt"
import "core:reflect"
import "core:strings"

// Pure regression: focus selection, Session state, and in-memory JSON only.
test_focus_transient :: proc() {
    test_require(reflect.struct_field_by_name(Session, "focus_active").type != nil &&
                 reflect.struct_field_by_name(Session, "focus_index").type != nil &&
                 reflect.struct_field_by_name(Session, "focus_last").type != nil,
                 "focus selection is represented in Session")
    fields := [3]string{"focus_active", "focus_index", "focus_last"}
    for field in fields {
        test_require(reflect.struct_field_by_name(Game, field).type == nil &&
                     reflect.struct_field_by_name(Save_Data, field).type == nil,
                     "focus state is never a Game or persistence field")
    }

    g := new_game()
    g.day = 3; g.clock = 219; g.coins = 337; g.order_claim_day = 2
    g.area = .Farm; g.player = (plot_pos(0) + plot_pos(1))*0.5
    g.inv[.Berry_Tart] = 7; g.stash[.Berry_Tart] = 4
    baseline, status := save_payload(&g)
    defer delete(baseline)
    test_require(status == .OK && focus_candidates(&g).count == 2,
                 "pure fixture has valid save bytes and two overlapping focus targets")

    s := Session{game = g}
    focus_select(&s, 1)
    test_require(s.focus_active && s.focus_index == 0 && s.focus_last == Target{.Plot, 0} &&
                 focus_save_matches(baseline, &s.game), "opening focus on the first plot changes no V5 bytes")
    focus_select(&s, 1)
    test_require(s.focus_active && s.focus_index == 1 && s.focus_last == Target{.Plot, 1},
                 "focus selection moves between the two reachable plots")
    test_require(focus_save_matches(baseline, &s.game), "selecting a different target changes no V5 bytes")
    focus_cancel(&s)
    test_require(!s.focus_active && s.focus_last.kind == .None && focus_save_matches(baseline, &s.game), "closing focus changes no V5 bytes")

    reopened := Session{game = new_game()}
    test_require(save_apply(&reopened.game, baseline) == .OK && !reopened.focus_active && reopened.focus_index == 0 && reopened.focus_last.kind == .None,
                 "fresh Session opens valid progress without focus selection or a repair")
    test_require(reopened.game.stash[.Berry_Tart] == 4 && reopened.game.inv[.Berry_Tart] == 7 &&
                 reopened.game.order_claim_day == 2 && focus_save_matches(baseline, &reopened.game),
                 "real chest, bag and claim data round-trip during focus replay")
    test_focus_reject_payload(baseline, &reopened.game)
    fmt.println("QA_TEST_PASS")
}

focus_save_matches :: proc(original: []byte, g: ^Game) -> bool {
    payload, status := save_payload(g)
    defer delete(payload)
    return status == .OK && string(payload) == string(original)
}

test_focus_reject_payload :: proc(original: []byte, g: ^Game) {
    forged, owned := strings.replace_all(string(original), `"coins": 337`,
        `"coins": 337, "focus_active": true, "focus_index": 1, "focus_last": {"kind":4,"index":1}`)
    defer if owned { delete(forged) }
    test_require(owned && save_apply(g, transmute([]byte)forged) == .Invalid && focus_save_matches(original, g),
                 "strict V5 rejects injected focus fields without mutating real progress")
}
