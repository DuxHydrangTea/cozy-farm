package cozy_farm_runtime

import "core:strings"

// Actual Bag Search helpers driven directly with typed rune input, without a
// window or filesystem. Only the aggregate logic runner emits the pass marker.
test_bag_search_transient :: proc() {
    previous_market := trade_view
    defer { trade_view = previous_market }

    g := new_game()
    g.day = 10
    g.level = 4
    g.clock = 217
    g.slot = 2
    g.coins = 695
    g.order_claim_day = 8
    g.inv[.Berry] = 9
    g.inv[.Moon_Plum_Seed] = 6
    g.stash[.Moon_Plum_Seed] = 4
    g.stash[.Egg] = 17
    g.save_profile = "bag-search-fixture"
    g.save_token = {known = true, present = true, bytes = 316, digest = 755}
    g.vi_ui = true
    assigned := hotbar_assign(&g, 5, .Moon_Plum_Seed)
    g.tool_pin = .Melon
    g.area, g.panel, g.player = .Town, .Market, STALL_POS[3]+{0, 50}
    receipt := trade_activate_receipt(&g, {item = .Berry, count = 2})
    trade_view = {
        panel = .Market, filter = .Harvest, focus = 1, offset = 1,
        key = {kind = .Item, item = .Berry}, receipt = receipt,
    }
    market := trade_view
    g.area, g.panel, g.player = .Farm, .Inventory, FARM_CHEST_POS

    s := Session{
        game = g, bag_focus = .Berry, bag_search_index = 2,
        bag_query = bag_search_normalize("stale input"),
        settings_token = {known = true, present = true, bytes = 135, digest = 817},
        settings_state = .Protected, reduced_motion = true, overview = true,
    }
    log_entry(&s.journey, {kind = .Coins, source = .Trade, delta = receipt.total, day = g.day, minute = 525})
    original := s
    payload, status := save_payload(&s.game)
    defer delete(payload)
    test_require(assigned && bag_slot(&s.game, .Moon_Plum_Seed) == 5 && g.slot != 5 &&
        selected_item(&s.game) == .Melon && receipt.kind == .Sell && status == .OK,
        "Bag search fixture has an actual prior receipt, independent chest goods and a distinguishable equipped tool")

    wrong := s
    wrong.game.panel = .Options
    wrong_before := wrong
    bag_search_open(&wrong)
    applied_wrong := bag_search_apply(&wrong)
    bag_search_close(&wrong)
    test_require(!applied_wrong && wrong == wrong_before && bag_search_payload_same(&wrong.game, payload),
        "search open, apply and close do not repurpose an unrelated panel or stale query")

    bag_search_open(&s)
    test_require(s.game.panel == .Bag_Search && s.bag_focus == .Berry && s.bag_query.count == 0 &&
        s.bag_search_index == 0 && bag_search_transient_unchanged(&s, &original, market, payload),
        "opening from Bag clears stale query/index without affecting focus, hotbar, chest or V6")

    typed := bag_search_transient_type(&s, "MoOn pLuM sEeD")
    list := bag_search_list(&s.game, bag_search_value(&s.bag_query))
    query := s.bag_query
    bag_search_open(&s)
    test_require(typed && s.game.panel == .Bag_Search && s.bag_query == query &&
        list.count == 1 && list.items[0] == .Moon_Plum_Seed &&
        bag_search_transient_unchanged(&s, &original, market, payload),
        "typed mixed-case search finds stocked seed and opening twice does not erase the query")

    s.bag_search_index = max(int)
    bad_high := !bag_search_apply(&s)
    s.bag_search_index = min(int)
    bad_low := !bag_search_apply(&s)
    test_require(bad_high && bad_low && s.game.panel == .Bag_Search && s.bag_focus == .Berry &&
        s.bag_query == query && bag_search_transient_unchanged(&s, &original, market, payload),
        "stale out-of-range search entries cannot equip, select a fallback, or close instead of applying")

    s.bag_search_index = 0
    selected := bag_search_apply(&s)
    test_require(selected && s.game.panel == .Inventory && s.bag_focus == .Moon_Plum_Seed &&
        s.bag_query.count == 0 && s.bag_search_index == 0 && selected_item(&s.game) == .Melon &&
        s.game.slot == g.slot && bag_search_transient_unchanged(&s, &original, market, payload),
        "applying a hit highlights it in Bag and clears search without equipping its bound hotbar slot")

    bag_search_open(&s)
    typed = bag_search_transient_type(&s, "egg")
    result := bag_search_list(&s.game, bag_search_value(&s.bag_query))
    selected = bag_search_apply(&s)
    test_require(typed && result.count == 0 && !selected && s.game.panel == .Bag_Search &&
        s.bag_focus == .Moon_Plum_Seed && s.game.stash[.Egg] == 17 &&
        bag_search_transient_unchanged(&s, &original, market, payload),
        "a chest-only result cannot change Bag focus or access chest stock through search")
    bag_search_close(&s)
    test_require(s.game.panel == .Inventory && s.bag_focus == .Moon_Plum_Seed &&
        s.bag_query.count == 0 && s.bag_search_index == 0 && bag_search_transient_unchanged(&s, &original, market, payload),
        "canceling back to Bag preserves the previous highlight, receipt, options, and both stamps")

    fresh := Session{game = new_game()}
    test_require(save_apply(&fresh.game, payload) == .OK && fresh.bag_focus == .None && fresh.game.panel == .None &&
        fresh.bag_query.count == 0 && fresh.bag_search_index == 0 && fresh.game.stash == g.stash &&
        fresh.game.inv == g.inv && fresh.game.slot == g.slot && bag_search_payload_same(&fresh.game, payload),
        "fresh V6 round-trip can restore stocks and equipped slot, but not a pending or applied search")
    forged, owned := strings.replace_all(string(payload), "\"version\": 6",
        "\"version\": 6, \"bag_query\": {\"count\": 3}, \"bag_search_index\": 0")
    defer if owned { delete(forged) }
    test_require(owned && save_apply(&fresh.game, transmute([]byte)forged) == .Invalid &&
        bag_search_payload_same(&fresh.game, payload),
        "strict V6 rejects a forged Bag search state without changing the destination")
}

bag_search_transient_type :: proc(s: ^Session, input: string) -> bool {
    for r in input {
        if !bag_search_push(&s.bag_query, i32(r)) { return false }
    }
    return true
}

bag_search_transient_unchanged :: proc(s, origin: ^Session, market: Trade_View, expected: []byte) -> bool {
    stable := s^
    stable.game.panel = origin.game.panel
    stable.bag_focus = origin.bag_focus
    stable.bag_query = origin.bag_query
    stable.bag_search_index = origin.bag_search_index
    return stable == origin^ && trade_view == market &&
        s.game.save_token == origin.game.save_token && s.settings_token == origin.settings_token &&
        options_from_session(s) == options_from_session(origin) && bag_search_payload_same(&s.game, expected)
}

bag_search_payload_same :: proc(g: ^Game, expected: []byte) -> bool {
    actual, status := save_payload(g)
    defer delete(actual)
    return status == .OK && string(actual) == string(expected)
}
