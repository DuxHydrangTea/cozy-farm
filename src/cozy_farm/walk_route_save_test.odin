package cozy_farm_runtime

import "core:fmt"
import "core:reflect"
import "core:strings"

// Pure regression: in-memory Session, solver and JSON only. No window or file I/O.
test_walk_route_transient :: proc() {
    fields := [7]string{"walk_line", "walk_path", "walk_pin", "walk_area", "walk_origin", "walk_goal", "walk_cooldown"}
    for field in fields {
        test_require(reflect.struct_field_by_name(Session, field).type != nil &&
                     reflect.struct_field_by_name(Game, field).type == nil &&
                     reflect.struct_field_by_name(Save_Data, field).type == nil,
                     "walking display and cache fields belong only to Session")
    }
    g := new_game()
    g.day = 8; g.clock = 234; g.coins = 281; g.order_claim_day = 7
    g.area = .Farm; g.player = FARM_START; g.guide.pin = .Bed
    g.inv[.Moon_Preserve] = 2
    s := Session{game = g}
    baseline, first := save_payload(&s.game)
    defer delete(baseline)
    test_require(first == .OK && !s.walk_line && !s.walk_path.found, "starting V4 snapshot does not require a walking route")

    route_toggle(&s)
    test_require(s.walk_line && s.walk_path.found && s.walk_path.count > 0 && s.walk_goal == BED_POS,
                 "an actual farm route is computed without opening a window")
    test_require(route_save_matches(baseline, &s.game), "enabling the line leaves JSON bytes unchanged")

    s.game.guide.pin = .Farm_Gate
    route_refresh(&s, 0)
    test_require(s.walk_line && s.walk_path.found && s.walk_path.count > 0 && s.walk_goal == GATE_FARM,
                 "repinning immediately recalculates a different path")
    test_require(route_save_matches(baseline, &s.game), "recalculating from a different pin leaves JSON bytes unchanged")

    s.game.guide.pin = .None
    route_refresh(&s, 0)
    test_require(s.walk_line && !s.walk_path.found && s.walk_path.count == 0 && s.walk_pin == .None,
                 "clearing the runtime guide discards the cached path without toggling the line")
    test_require(route_save_matches(baseline, &s.game), "invalidating the line also leaves exact JSON bytes unchanged")

    reopened := Session{game = new_game()}
    test_require(save_apply(&reopened.game, baseline) == .OK, "V4 applies cleanly into a fresh Game without route repair")
    test_require(!reopened.walk_line && !reopened.walk_path.found && reopened.game.guide.pin == .None,
                 "reopened runtime has neither a route preference, pin nor cache from the save")
    test_require(reopened.game.order_claim_day == 7 && reopened.game.inv[.Moon_Preserve] == 2 &&
                 route_save_matches(baseline, &reopened.game),
                 "ordinary V4 claim and inventory round-trip exactly")
    test_route_reject_save_fields(baseline, &reopened.game)
    fmt.println("QA_TEST_PASS")
}

route_save_matches :: proc(original: []byte, g: ^Game) -> bool {
    current, status := save_payload(g)
    defer delete(current)
    return status == .OK && string(current) == string(original)
}

test_route_reject_save_fields :: proc(original: []byte, g: ^Game) {
    altered, owned := strings.replace_all(string(original), `"coins": 281`, `"coins": 281, "walk_line": true, "walk_path": []`)
    defer if owned { delete(altered) }
    test_require(owned && save_apply(g, transmute([]byte)altered) == .Invalid && route_save_matches(original, g),
                 "strict V4 rejects injected route fields without mutating otherwise valid progress")
}
