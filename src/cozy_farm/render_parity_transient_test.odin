package cozy_farm_runtime

import "core:strings"
import rl "vendor:raylib"

// Only the real animal render-setup pass is exercised here. Positions are not
// compared to a second algorithm; the Grow parity tests own exact geometry.
test_render_parity_transient :: proc() {
    prior_trade := trade_view
    defer { trade_view = prior_trade }

    g := new_game()
    g.day = 12
    g.level = 4
    g.clock = DUSK-18
    g.slot = 4
    g.coins = 731
    g.order_claim_day = 9
    g.inv[.Berry] = 9
    g.stash[.Honey] = 17
    g.plots[3] = {crop = .Wheat, growth = 0.6, fertilized = true}
    g.animals[0] = {kind = .Chicken, feed = 18, progress = 0.4}
    g.animals[2] = {kind = .Cow, progress = 1}
    g.animals[4] = {kind = .Chicken}
    g.animals[8] = {kind = .Sheep, feed = 13, progress = 0.52}
    g.animals[19] = {kind = .Bee, feed = 17, progress = 0.63}
    g.save_profile = "render-scratch-fixture"
    g.high_contrast = true
    g.vi_ui = true
    g.guide = {pin = .Pens, focus = .Pens, show_roadmap = true,
              roadmap_pin = {pin = .Pens, beast = .Cow, plot = -1}}
    assigned := hotbar_assign(&g, 4, .Moon_Plum_Seed)
    npc_update(&g, 0)
    accepted := quest_accept(&g, 0, 0)

    g.area, g.panel, g.player = .Town, .Market, STALL_POS[3]+{0, 48}
    s := Session{
        game = g, elapsed = 71, diagnostics = true, overview = true, reduced_motion = true,
        walk_line = true, walk_pin = .Pens, walk_area = .Farm, walk_cooldown = 0.25,
        settings_token = {known = true, present = true, bytes = 277, digest = 408},
        settings_state = .Protected,
    }
    probe := log_probe(&s.game)
    receipt := trade_activate_receipt(&s.game, {item = .Berry, count = 2})
    log_change(&s, probe, .Trade)
    trade_view = {
        panel = .Market, filter = .Harvest, focus = 1, offset = 1,
        key = {kind = .Item, item = .Berry}, receipt = receipt,
    }
    market := trade_view
    s.game.area, s.game.panel, s.game.player = .Farm, .None, FARM_START
    s.walk_origin, s.walk_goal = s.game.player, pen_pos(.Cow)
    s.walk_path = {found = true, count = 2}
    s.walk_path.points[0], s.walk_path.points[1] = s.walk_origin+{20, 20}, s.walk_goal
    s.journey.filter, s.journey.offset = .Trade, 1
    mark, _, visible := quest_waypoint_target(&s.game)
    actual_weather := weather(s.game.day)
    payload, status := save_payload(&s.game)
    defer delete(payload)
    s.game.save_token = progress_stamp(payload)
    original := s
    prefs := options_from_session(&s)
    test_require(status == .OK && assigned && accepted && receipt.kind == .Sell && s.journey.count == 2 &&
        visible && mark == pen_pos(.Cow) && s.game.save_token.bytes == len(payload),
        "render parity fixture has an active quest, real sale and ledger, marked pen and fingerprinted V5")

    a := render_animal_places(&s.game, 0)
    b := render_animal_places(&s.game, 13.25)
    test_require(a != b && a[0] != (rl.Vector2{}) && b[19] != (rl.Vector2{}),
        "distinct render phases actually animate populated animal scratch rather than checking an empty farm")

    preview := s.game
    preview.clock = DAY_LENGTH-5
    preview.animals[2] = {}
    preview_before := preview
    preview_payload, preview_status := save_payload(&preview)
    defer delete(preview_payload)
    _ = render_animal_places(&preview, 3.5)
    again := render_animal_places(&s.game, 0)
    test_require(preview_status == .OK && preview == preview_before &&
        render_parity_payload_same(&preview, preview_payload) && again == a,
        "night preview scratch for a different Game does not mutate that copy or pollute the next live frame")

    all_stable := true
    marks_stable := true
    phases := [5]f32{0.125, 2.75, 17, 71, 4096}
    for elapsed in phases {
        _ = render_animal_places(&s.game, elapsed)
        latest, _, active := quest_waypoint_target(&s.game)
        marks_stable = marks_stable && active && latest == mark && s.walk_pin == .Pens &&
            s.walk_goal == mark && s.walk_path == original.walk_path
        all_stable = all_stable && s == original && render_parity_payload_same(&s.game, payload)
    }
    test_require(all_stable && s.game.clock == original.game.clock && s.elapsed == original.elapsed &&
        weather(s.game.day) == actual_weather && s.game.save_token == progress_stamp(payload),
        "successive position passes preserve exact V5, live game and elapsed clocks, weather and progress stamp")
    test_require(marks_stable && trade_view == market && s.journey == original.journey &&
        s.settings_token == original.settings_token && options_from_session(&s) == prefs,
        "the render pass leaves marked pen, path cache, actual receipt, ledger and independent options untouched")

    fresh := Session{game = new_game()}
    test_require(save_apply(&fresh.game, payload) == .OK && fresh.game.animals == original.game.animals &&
        fresh.game.quests == original.game.quests && fresh.game.guide.pin == .None &&
        render_parity_payload_same(&fresh.game, payload),
        "V5 reopens only actual livestock and quest progress, never viewport scratch or session markers")
    forged, owned := strings.replace_all(string(payload), "\"version\": 5",
        "\"version\": 5, \"render_animal_places\": [[0,0]]")
    defer if owned { delete(forged) }
    test_require(owned && save_apply(&fresh.game, transmute([]byte)forged) == .Invalid &&
        render_parity_payload_same(&fresh.game, payload),
        "strict V5 refuses injected animal render scratch without changing the opened progress")
}

render_parity_payload_same :: proc(g: ^Game, expected: []byte) -> bool {
    current, status := save_payload(g)
    defer delete(current)
    return status == .OK && string(current) == string(expected)
}
