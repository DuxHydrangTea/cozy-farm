package cozy_farm_runtime

import "core:strings"

// Real impact/approval procedures with a fully in-memory chest, two due
// deliveries, and an independent market receipt. Never opens a window or file.
test_chest_review_transient :: proc() {
    previous_trade := trade_view
    defer { trade_view = previous_trade }

    g := new_game()
    g.day = 2
    g.clock = 203
    g.level = 4
    g.coins = 733
    g.slot = 2
    g.inv[.Berry] = 10
    g.stash[.Wheat] = 9
    g.save_profile = "chest-review-fixture"
    g.save_token = {known = true, present = true, bytes = 531, digest = 867}
    g.vi_ui = true
    npc_update(&g, 0)
    accepted := quest_accept(&g, 0, 0)
    g.day = 3
    npc_update(&g, 0)
    g.area, g.panel, g.player = .Town, .Market, STALL_POS[3]+{0, 48}
    receipt := trade_activate_receipt(&g, {item = .Berry, count = 1})
    trade_view = {
        panel = .Market, filter = .Harvest, focus = 2,
        key = {kind = .Item, item = .Berry}, receipt = receipt,
    }
    market := trade_view

    g.area, g.panel, g.player = .Farm, .Chest, FARM_CHEST_POS
    order := order_offer(&g)
    g.inv[.Wheat] = order.amount+2
    s := Session{
        game = g, chest_filter = .Crops, chest_deposit = true, chest_qty = 1, order_armed = true,
        settings_token = {known = true, present = true, bytes = 211, digest = 615},
        settings_state = .Protected, overview = true,
    }
    log_entry(&s.journey, {kind = .Coins, source = .Trade, delta = receipt.total, day = g.day, minute = 510})
    origin := s
    payload, status := save_payload(&s.game)
    defer delete(payload)
    test_require(accepted && g.quests.records[0][0].status == .Active && quest_due_reserve(&g).ready == 1 &&
        order.item == .Wheat && order.amount == 4 && order_offer(&g).status == .Ready &&
        receipt.kind == .Sell && status == .OK, "chest review fixture has real ready neighbor/Courier orders, a prior receipt, and V6 bytes")

    small := chest_units(&s, .Wheat)
    impact := chest_transfer_impact(&s.game, .Wheat, small, true)
    large := s.game.inv[.Wheat]
    large_impact := chest_transfer_impact(&s.game, .Wheat, large, true)
    spare:=s.game;spare.inv[.Wheat]+=2
    test_require(small == 5 && large == 6 && impact == (Chest_Impact{quest_loss = 1, courier_loss = true}) &&
        large_impact == impact && chest_transfer_impact(&s.game, .Wheat, 2, true) == {joint_loss=1} &&
        chest_transfer_impact(&spare, .Wheat, 2, true) == {} &&
        chest_transfer_impact(&s.game, .Wheat, 1, false) == {} &&
        chest_review_transient_unchanged(&s, &origin, market, payload),
        "individual and joint risk warnings leave true surplus and withdrawal safe")

    first := chest_review_request(&s, .Wheat, small)
    test_require(!first && s.chest_review.armed && chest_review_matches(&s, .Wheat, small, impact) &&
        !chest_review_matches(&s, .Berry, small, impact) &&
        chest_review_transient_unchanged(&s, &origin, market, payload),
        "first hazardous press arms exact item and quantity without touching saved progress or an old receipt")

    s.chest_qty = 2
    current := chest_units(&s, .Wheat)
    stale := !chest_review_matches(&s, .Wheat, current, large_impact)
    requested := chest_review_request(&s, .Wheat, current)
    test_require(current == large && stale && !requested && chest_review_matches(&s, .Wheat, current, large_impact) &&
        chest_review_transient_unchanged(&s, &origin, market, payload),
        "changing from Up to 5 to Max cannot approve the old review even when both losses look identical")

    newer := s
    newer.game.inv[.Wheat] += 1
    prior_impact := chest_transfer_impact(&newer.game, .Wheat, large, true)
    older := s
    older.game.day += 1
    test_require(prior_impact == large_impact &&
        !chest_review_matches(&newer, .Wheat, large, prior_impact) &&
        !chest_review_matches(&older, .Wheat, large, large_impact),
        "an unchanged warning cannot reuse an approval from another bag revision or day")

    s.game.panel = .None
    test_require(!chest_review_matches(&s, .Wheat, large, large_impact) &&
        !chest_review_request(&s, .Wheat, large) && s.chest_review == {},
        "closing the chest makes its stale review ineligible and an invalid request discards it")
    chest_open(&s)
    s.chest_qty = 2
    test_require(!chest_review_request(&s, .Wheat, large) && s.chest_review.armed &&
        chest_review_transient_unchanged(&s, &origin, market, payload),
        "reopening requires a new first review, with prior quest state and purse intact")

    fresh := Session{game = new_game()}
    test_require(save_apply(&fresh.game, payload) == .OK && fresh.chest_review == {} &&
        fresh.game.quests == g.quests && chest_review_payload_same(&fresh.game, payload),
        "V6 round-trip while a review is armed cannot replay transient transfer permission")
    forged, owned := strings.replace_all(string(payload), "\"version\": 6", "\"version\": 6, \"chest_review\": {}")
    defer if owned { delete(forged) }
    test_require(owned && save_apply(&fresh.game, transmute([]byte)forged) == .Invalid &&
        chest_review_payload_same(&fresh.game, payload),
        "invalid V6 with a forged review field cannot change a freshly loaded game")

    authorized := chest_review_request(&s, .Wheat, large)
    test_require(authorized && s.chest_review == {} &&
        chest_review_transient_unchanged(&s, &origin, market, payload),
        "the second exact request consumes the stage but is permission only, not a transfer or save")
    committed := storage_transfer(&s.game, .Wheat, large, true)
    test_require(committed && s.game.inv[.Wheat] == 0 && s.game.stash[.Wheat] == g.stash[.Wheat]+large &&
        s.game.coins == g.coins && s.game.order_claim_day == g.order_claim_day && s.game.quests == g.quests &&
        order_offer(&s.game).status == .Missing_Stock && quest_due_reserve(&s.game).ready == 0 &&
        trade_view == market && s.game.save_token == g.save_token && s.settings_token == origin.settings_token &&
        !chest_review_payload_same(&s.game, payload),
        "only the separate transfer changes saved bag/chest units and readiness, without canceling quests or paying rewards")
}

chest_review_transient_unchanged :: proc(s, baseline: ^Session, market: Trade_View, expected: []byte) -> bool {
    return s.game == baseline.game && s.journey == baseline.journey &&
        s.order_armed == baseline.order_armed && trade_view == market &&
        s.settings_token == baseline.settings_token && options_from_session(s) == options_from_session(baseline) &&
        chest_review_payload_same(&s.game, expected)
}

chest_review_payload_same :: proc(g: ^Game, expected: []byte) -> bool {
    actual, status := save_payload(g)
    defer delete(actual)
    return status == .OK && string(actual) == string(expected)
}
