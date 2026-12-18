package cozy_farm_runtime

import "core:strings"

// Pure tests for the actual pin command. The aggregate runner owns its pass
// marker; no file, graphics window, route stepping or merchant UI is used.
test_panel_pin_transient :: proc() {
    g := new_game()
    g.day = 9
    g.level = 4
    g.clock = 199
    g.slot = 4
    g.coins = 677
    g.order_claim_day = 6
    g.inv[.Wheat] = 14
    g.inv[.Berry] = 13
    g.inv[.Moon_Preserve] = 3
    g.stash[.Wool] = 10
    g.plots[0] = {crop = .Wheat, growth = 0.7}
    g.plots[3] = {crop = .Wheat, growth = 1}
    g.plots[8] = {crop = .Wheat, growth = 1}
    g.plots[12] = {crop = .Berry, growth = 1}
    g.animals[0] = {kind = .Sheep, progress = 1}
    g.animals[1] = {kind = .Bee, progress = 1}
    g.guide = {pin = .Bed, focus = .Bed, keyboard = true, show_help = true}
    g.save_profile = "pin-fixture"
    g.save_token = {known = true, present = true, bytes = 611, digest = 291}
    g.vi_ui = true
    npc_update(&g, 0)
    accepted := quest_accept(&g, 0, 0)
    s := Session{
        game = g, calendar_index = int(Crop.Wheat)-1, care_index = 3, order_armed = true,
        walk_line = true, walk_pin = .Bed, walk_path = {found = true, count = 1},
        walk_origin = g.player, walk_goal = BED_POS, walk_cooldown = 0.25,
        settings_token = {known = true, present = true, bytes = 111, digest = 313},
        settings_state = .Protected, overview = true, backup_until = 9,
    }
    s.walk_path.points[0] = BED_POS
    bytes, state := save_payload(&s.game)
    defer delete(bytes)
    test_require(accepted && s.game.quests.records[0][0].status == .Active &&
        s.game.quests.records[1][1].status == .Offered && state == .OK,
        "pin fixture has valid V5, an active neighbor order, and a separate offer")

    unrelated := [8]Panel{.None, .Inventory, .Chest, .Save_Health, .Options, .Compost, .Market_Outlook, .Practice}
    for panel in unrelated {
        s.game.panel = panel
        original := s
        test_require(panel_pin_route(&s).pin == .None && !panel_pin_apply(&s) &&
            s == original && panel_pin_payload_same(&s.game, bytes),
            "pin command on unrelated panel leaves the complete session and cached route untouched")
    }

    s.game.panel = .Orders
    original := panel_pin_notice_fixture(&s)
    order_route := panel_pin_route(&s)
    wrote_pin := panel_pin_apply(&s)
    target, _, visible := quest_waypoint_target(&s.game)
    test_require(wrote_pin && order_route.pin == .Market && order_route.plot == -1 && visible &&
        target == GATE_FARM && s.walk_line && panel_pin_only_runtime(&s, &original, order_route, bytes),
        "Orders pins Market through the correct Farm gate without delivering or restarting a walk")

    s.game.panel = .Pantry
    s.walk_line = false
    original = panel_pin_notice_fixture(&s)
    pantry_route := panel_pin_route(&s)
    wrote_pin = panel_pin_apply(&s)
    target,_,visible = quest_waypoint_target(&s.game)
    test_require(wrote_pin && pantry_route.pin == .Kitchen && visible && target == PROCESS_POS &&
        !s.walk_line && panel_pin_only_runtime(&s, &original, pantry_route, bytes),
        "Pantry pins the Workshop without crafting, spending, or turning on the walking line")

    s.game.panel = .Calendar
    original = panel_pin_notice_fixture(&s)
    field := panel_pin_route(&s)
    wrote_pin = panel_pin_apply(&s)
    target,_,visible = quest_waypoint_target(&s.game)
    test_require(wrote_pin && field.pin == .Field && field.plot == 3 && visible && target == plot_pos(3) &&
        panel_pin_only_runtime(&s, &original, field, bytes),
        "Calendar pins the most advanced selected crop, with the first plot winning a tie")
    s.calendar_index = int(Crop.Moon_Plum)-1
    original = panel_pin_notice_fixture(&s)
    fallback := panel_pin_route(&s)
    wrote_pin = panel_pin_apply(&s)
    test_require(wrote_pin && fallback.pin == .Field && fallback.plot == -1 &&
        panel_pin_only_runtime(&s, &original, fallback, bytes),
        "Calendar with no selected crop planted pins only the general field")

    s.game.panel = .Animal_Care
    original = panel_pin_notice_fixture(&s)
    sheep := panel_pin_route(&s)
    wrote_pin = panel_pin_apply(&s)
    target,_,visible = quest_waypoint_target(&s.game)
    test_require(wrote_pin && sheep.pin == .Pens && sheep.beast == .Sheep && visible && target == pen_pos(.Sheep) &&
        panel_pin_only_runtime(&s, &original, sheep, bytes),
        "Care pins the selected Sheep enclosure without collecting its ready product")
    care_select(&s, 1)
    original = panel_pin_notice_fixture(&s)
    bees := panel_pin_route(&s)
    wrote_pin = panel_pin_apply(&s)
    target,_,visible = quest_waypoint_target(&s.game)
    test_require(wrote_pin && bees.pin == .Hive && bees.beast == .Bee && visible && target == APIARY_POS &&
        panel_pin_only_runtime(&s, &original, bees, bytes),
        "Care pins the distinct Bee hive and does not spend or collect anything")

    fresh := new_game()
    loaded := save_apply(&fresh, bytes)
    test_require(loaded == .OK && fresh.guide.pin == .None && fresh.guide.roadmap_pin.pin == .None &&
        fresh.quests == g.quests && fresh.inv == g.inv && fresh.stash == g.stash &&
        panel_pin_payload_same(&fresh, bytes),
        "fresh V5 retains exact neighbor records and economy but cannot restore the panel pin")
    altered, owned := strings.replace_all(string(bytes), "\"coins\": 677",
        "\"coins\": 677, \"guide\": {\"pin\": \"Hive\"}")
    defer if owned { delete(altered) }
    test_require(owned && save_apply(&fresh, transmute([]byte)altered) == .Invalid &&
        panel_pin_payload_same(&fresh, bytes) && fresh.quests == g.quests,
        "strict V5 rejects an injected guide field without changing loaded quest state")
}

panel_pin_notice_fixture :: proc(s: ^Session) -> Session {
    // Separate consecutive pin notices so each action must append rather than
    // deduplicate, and exercise retaining older entries even as the ring wraps.
    recent_notice_record(&s.game, "QA: previous map feedback")
    return s^
}

panel_pin_only_runtime :: proc(s, original: ^Session, target: Quest_Milestone_Route, bytes: []byte) -> bool {
    wanted := original.game.guide
    wanted.pin, wanted.focus, wanted.keyboard, wanted.roadmap_pin = target.pin, target.pin, false, target
    notice := map_travel_notice(.Pin_Updated, original.game.vi_ui, pad_hint_ready())
    if s.game.guide != wanted || s.walk_pin != .None || s.walk_path.found || s.walk_path.count != 0 ||
        s.game.notice != notice || s.game.notice_t <= 0 || !panel_pin_matches(&s.game, target) {
        return false
    }
    // Check the exact one-entry append before normalizing its session history.
    prior := original.game.recent_notices
    history := s.game.recent_notices
    text := hud_notice_trim(notice)
    expected := prior.entries[prior.head]
    expected.long_input = {}
    expected.count = copy(expected.text[:], transmute([]u8)text)
    if history.count != min(prior.count+1, len(prior.entries)) ||
        history.head != (prior.head+1)%len(prior.entries) || history.entries[prior.head] != expected {
        return false
    }
    history.count, history.head, history.entries[prior.head] = prior.count, prior.head, prior.entries[prior.head]
    if history != prior do return false
    // An explicit pin gives transient feedback and invalidates only the stale
    // route cache. It must leave the walking preference (and all other state)
    // exactly as it was, so any new path is computed later by the normal loop.
    stable := s^
    stable.game.guide = original.game.guide
    stable.game.notice = original.game.notice
    stable.game.notice_t = original.game.notice_t
    stable.game.recent_notices = history
    stable.walk_path = original.walk_path
    stable.walk_pin = original.walk_pin
    return stable == original^ && s.game.quests == original.game.quests &&
        s.game.save_token == original.game.save_token && s.settings_token == original.settings_token &&
        panel_pin_payload_same(&s.game, bytes)
}

panel_pin_payload_same :: proc(g: ^Game, bytes: []byte) -> bool {
    actual, status := save_payload(g)
    defer delete(actual)
    return status == .OK && string(actual) == string(bytes)
}
