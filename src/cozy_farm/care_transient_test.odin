package cozy_farm_runtime

import "core:fmt"
import "core:reflect"
import "core:strings"

// Pure care-panel regression: constructs Session and V5 JSON in memory only.
test_care_transient :: proc() {
    test_require(reflect.struct_field_by_name(Session, "care_index").type != nil &&
                 reflect.struct_field_by_name(Game, "care_index").type == nil &&
                 reflect.struct_field_by_name(Save_Data, "care_index").type == nil &&
                 reflect.struct_field_by_name(Save_Data, "panel").type == nil &&
                 reflect.struct_field_by_name(Save_Data, "care_summary").type == nil,
                 "care choice exists only in Session and panel/projection stay outside the V5 DTO")

    g := new_game()
    g.day = 8; g.clock = 175; g.coins = 411; g.level = 4; g.order_claim_day = 5
    g.inv[.Wheat] = 7; g.stash[.Wheat] = 4
    g.animals[0] = {kind = .Chicken, progress = 1}
    g.animals[1] = {kind = .Chicken}
    g.animals[2] = {kind = .Chicken, feed = 32, progress = 0.5}
    g.animals[3] = {kind = .Sheep, feed = 54, progress = 0.5}
    baseline, status := save_payload(&g)
    defer delete(baseline)
    test_require(status == .OK, "care fixture has a valid V5 snapshot before browsing")

    s := Session{game = g}
    s.game.panel = .Animal_Care
    prior := care_summary(&s.game, .Chicken)
    test_require(prior.housed == 3 && prior.ready == 1 && prior.hungry == 1 && prior.working == 1 &&
                 prior.next_ready_work == 32 && prior.can_work_today,
                 "care derives ready, working and hungry groups directly from animal slots")
    test_require(care_save_matches(baseline, &s.game), "opening animal care writes no panel or forecast state to V5")
    care_select(&s, -1)
    test_require(s.care_index == 4 && care_summary(&s.game, .Bee).housed == 0, "browse wraps backward from Chicken to the empty Bee tab")
    care_select(&s, 1)
    test_require(s.care_index == 0, "browse wraps forward back to Chicken")
    care_select(&s, 3)
    sheep := care_summary(&s.game, .Sheep)
    test_require(s.care_index == 3 && sheep.housed == 1 && sheep.working == 1 && sheep.next_ready_work == 54,
                 "browsing to Sheep reads that species' distinct ration")
    test_require(care_save_matches(baseline, &s.game), "browsing through five-species care controls leaves exact V5 bytes unchanged")
    s.game.panel = .None
    test_require(care_save_matches(baseline, &s.game), "closing animal care also leaves exact V5 bytes unchanged")

    reopened := Session{game = new_game()}
    test_require(save_apply(&reopened.game, baseline) == .OK && reopened.game.panel == .None && reopened.care_index == 0,
                 "fresh progress opens without any saved care panel or chosen species")
    test_require(reopened.game.animals == g.animals && care_summary(&reopened.game, .Chicken) == prior &&
                 reopened.game.stash[.Wheat] == 4 && reopened.game.inv[.Wheat] == 7 &&
                 reopened.game.order_claim_day == 5 && care_save_matches(baseline, &reopened.game),
                 "reopened care summary derives from exact restored animals and unrelated progress round-trips")
    changed := reopened.game
    changed.animals[0] = {kind = .Chicken, feed = 64}
    after := care_summary(&changed, .Chicken)
    test_require(after.housed == 3 && after.ready == 0 && after.working == 2 && after.hungry == 1 &&
                 after.next_ready_work == 32 && care_summary(&reopened.game, .Chicken) == prior,
                 "care recomputes from changed animal state instead of reusing a serialized summary")
    test_care_reject_payload(baseline, &reopened.game)
    fmt.println("QA_TEST_PASS")
}

care_save_matches :: proc(original: []byte, g: ^Game) -> bool {
    bytes, status := save_payload(g)
    defer delete(bytes)
    return status == .OK && string(bytes) == string(original)
}

test_care_reject_payload :: proc(original: []byte, g: ^Game) {
    forged, owned := strings.replace_all(string(original), `"coins": 411`,
        `"coins": 411, "care_index": 3, "panel": "Animal_Care", "care_summary": {"ready": 99}`)
    defer if owned { delete(forged) }
    test_require(owned && save_apply(g, transmute([]byte)forged) == .Invalid && care_save_matches(original, g),
                 "strict V5 rejects forged care choice, panel, and forecast without mutating progress")
}
