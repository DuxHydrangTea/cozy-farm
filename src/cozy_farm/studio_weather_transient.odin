package cozy_farm_runtime

import "core:strings"
import rl "vendor:raylib"

// Runtime-only Photo Studio weather regression. Commands use explicit flags;
// no camera fit, window, screenshot, filesystem or timer is needed.
test_studio_weather_transient :: proc() {
    g := new_game()
    g.day = 3*DAYS_PER_SEASON+3
    g.level = 4
    g.clock = 423
    g.slot = 3
    g.coins = 791
    g.order_claim_day = g.day-1
    g.inv[.Wheat] = 11
    g.stash[.Moon_Preserve] = 19
    g.plots[4] = {crop = .Snow_Turnip, growth = 0.6, fertilized = true}
    g.animals[0] = {kind = .Bee, feed = 22, progress = 0.71}
    g.guide = {pin = .Field, focus = .Field, show_help = true}
    g.save_profile = "studio-weather-fixture"
    g.save_token = {known = true, present = true, bytes = 597, digest = 800}
    g.save_locked = true
    g.vi_ui = true
    g.high_contrast = true
    npc_update(&g, 0)
    accepted := quest_accept(&g, 0, 0)
    game_camera := rl.Camera2D{target = g.player, zoom = 1}
    studio_camera := rl.Camera2D{target = g.player+{70, 45}, offset = {50, 50}, zoom = 1.5}
    s := Session{
        game = g, camera = game_camera, elapsed = 14, diagnostics = true, reduced_motion = true, overview = true,
        studio = {active = false, overlay = true, shot = false, camera = studio_camera, light = 3, anchor = 2, sky = .Cloudy, feedback = 1.25},
        settings_token = {known = true, present = true, bytes = 229, digest = 313}, settings_state = .Protected,
    }
    original := s
    before, encoded := save_payload(&s.game)
    defer delete(before)
    test_require(encoded == .OK && accepted && weather(g.day) == .Flurries &&
        s.game.save_token.known && s.settings_token.known,
        "studio weather fixture has real winter weather, active orders, both stamps and V6 bytes")

    studio_weather_cycle(&s, max(int))
    studio_weather_cycle(&s, min(int))
    test_require(s == original && studio_weather_transient_equal(&s, &original, before),
        "weather cycling completely ignores inactive Studio, even with the largest signed deltas")

    s.studio.active = true
    s.studio.sky = .Live
    active := s
    modes := [5]Studio_Weather{.Clear, .Cloudy, .Rain, .Flurries, .Live}
    expected := [5]Weather{.Clear, .Cloudy, .Rain, .Flurries, .Flurries}
    matched := true
    for mode, i in modes {
        studio_weather_cycle(&s, 1)
        if s.studio.sky != mode || studio_weather_resolve(s.game.day, s.studio.sky) != expected[i] ||
            weather(s.game.day) != .Flurries || !studio_weather_transient_equal(&s, &active, before) {
            matched = false
        }
    }
    test_require(matched, "all five Studio selections wrap in order and never change the game's actual winter sky or progress")

    studio_weather_cycle(&s, 0)
    zero_stable := s.studio.sky == .Live && studio_weather_transient_equal(&s, &active, before)
    studio_weather_cycle(&s, min(int))
    backwards := s.studio.sky == .Flurries && studio_weather_transient_equal(&s, &active, before)
    studio_weather_cycle(&s, max(int))
    forwarded := s.studio.sky == .Live && studio_weather_transient_equal(&s, &active, before)
    studio_weather_cycle(&s, max(int))
    test_require(zero_stable && backwards && forwarded && s.studio.sky == .Clear &&
        studio_weather_transient_equal(&s, &active, before),
        "zero and full-range signed inputs leave cycling bounded to a single wrap step")

    s.studio.sky = Studio_Weather(99)
    studio_weather_cycle(&s, min(int))
    high := s.studio.sky == .Rain && studio_weather_transient_equal(&s, &active, before)
    s.studio.sky = Studio_Weather(-99)
    studio_weather_cycle(&s, max(int))
    low := s.studio.sky == .Clear && studio_weather_transient_equal(&s, &active, before)
    test_require(high && low, "out-of-range transient weather modes cannot change camera, settings, save stamps, or gameplay")

    fresh := Session{game = new_game()}
    test_require(save_apply(&fresh.game, before) == .OK && !fresh.studio.active && fresh.studio.sky == .Live &&
        weather(fresh.game.day) == .Flurries && fresh.game.quests == g.quests && studio_weather_payload_same(&fresh.game, before),
        "V6 replay derives gameplay weather from day and cannot replay a Studio preview")

    injected, owned := strings.replace_all(string(before), "\"version\": 6",
        "\"version\": 6, \"studio_weather\": \"Rain\"")
    defer if owned { delete(injected) }
    test_require(owned && save_apply(&fresh.game, transmute([]byte)injected) == .Invalid &&
        weather(fresh.game.day) == .Flurries && studio_weather_payload_same(&fresh.game, before),
        "strict V6 rejects a forged Studio weather key without changing the destination")
}

studio_weather_transient_equal :: proc(s, baseline: ^Session, expected: []byte) -> bool {
    stable := s^
    stable.studio.sky = baseline.studio.sky
    return stable == baseline^ && s.game == baseline.game &&
        options_from_session(s) == options_from_session(baseline) &&
        s.game.save_token == baseline.game.save_token && s.settings_token == baseline.settings_token &&
        studio_weather_payload_same(&s.game, expected)
}

studio_weather_payload_same :: proc(g: ^Game, expected: []byte) -> bool {
    actual, status := save_payload(g)
    defer delete(actual)
    return status == .OK && string(actual) == string(expected)
}
