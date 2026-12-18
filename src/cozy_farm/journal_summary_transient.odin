package cozy_farm_runtime

import "core:strings"

// Pure Daybook summary regression with a wrapped ring and a real market sale.
// The aggregate logic runner emits the pass marker; no window/files are used.
test_journal_summary_transient :: proc() {
    previous_market := trade_view
    defer { trade_view = previous_market }

    g := new_game()
    g.day = 12
    g.level = 4
    g.clock = 253
    g.slot = 4
    g.coins = 709
    g.order_claim_day = 9
    g.inv[.Wheat] = 12
    g.stash[.Egg] = 14
    g.save_profile = "journal-summary-fixture"
    g.save_token = {known = true, present = true, bytes = 418, digest = 319}
    g.vi_ui = true
    g.area, g.panel, g.player = .Town, .Market, STALL_POS[3]+{0, 48}
    npc_update(&g, 0)
    accepted := quest_accept(&g, 0, 0)
    s := Session{
        game = g, journal_yesterday = true, reduced_motion = true, overview = true,
        settings_token = {known = true, present = true, bytes = 159, digest = 616},
        settings_state = .Protected,
    }

    day, yesterday := g.day, g.day-1
    log_entry(&s.journey, {kind = .Coins, source = .Trade, day = yesterday, minute = 366, delta = 9999})
    for i in 0..<39 {
        log_entry(&s.journey, {kind = .Item, source = .Farm, item = .Wheat, day = yesterday, minute = 380+i, delta = 1})
    }
    log_entry(&s.journey, {kind = .Coins, source = .Trade, day = yesterday, minute = 442, delta = -7})
    log_entry(&s.journey, {kind = .Gate, source = .Travel, day = yesterday, minute = 516, delta = 1})
    log_entry(&s.journey, {kind = .Item, source = .Quest, item = .Berry, day = yesterday, minute = 530, delta = -3})
    log_entry(&s.journey, {kind = .Item, source = .Farm, item = .Egg, day = day, minute = 402, delta = 4})
    log_entry(&s.journey, {kind = .Coins, source = .Quest, day = day, minute = 433, delta = 13})

    probe := log_probe(&s.game)
    receipt := trade_activate_receipt(&s.game, {item = .Wheat, count = 2})
    log_change(&s, probe, .Trade)
    trade_view = {
        panel = .Market, filter = .Harvest, focus = 1, key = {kind = .Item, item = .Wheat},
        show_quotes = true, receipt = receipt,
    }
    market := trade_view

    s.game.panel = .Ledger
    s.journey.filter = .Quest
    s.journey.offset = 3
    original := s
    before, status := save_payload(&s.game)
    defer delete(before)
    test_require(accepted && status == .OK && receipt.kind == .Sell && receipt.count == 2 &&
        s.game.coins == g.coins+receipt.total && s.game.inv[.Wheat] == 10 &&
        s.journey.truncated && s.journey.head == 11 && s.journey.count == len(s.journey.rows),
        "Daybook fixture uses a wrapped recent journal, real sale receipt, and valid V6 bytes")

    other := s
    other.game.panel = .Inventory
    outside := other
    journal_summary_open(&other)
    journal_summary_pick(&other, false)
    journal_summary_close(&other)
    test_require(other == outside && journal_summary_payload_same(&other.game, before),
        "daily summary commands are inert outside the Daybook and its summary")

    journal_summary_open(&s)
    test_require(s.game.panel == .Ledger_Summary && !s.journal_yesterday &&
        journal_summary_transient_unchanged(&s, &original, market, before),
        "opening the Daybook summary selects Today without refreshing or changing the old ledger view")
    current := journal_day_summary(&s.journey, s.game.day-int(s.journal_yesterday))
    _, scope := journal_summary_caption(&current, false)
    test_require(current.day == day && current.events == 4 && current.coin_in == 13+receipt.total &&
        current.coin_out == 0 && current.items.units_in == 4 && current.items.units_out == 2 &&
        current.items.top == .Egg && current.items.top_delta == 4 && current.limited &&
        current.sources[.Trade] == 2 && current.sources[.Farm] == 1 && current.sources[.Quest] == 1 &&
        strings.contains(scope, "may omit earlier entries") &&
        journal_summary_transient_unchanged(&s, &original, market, before),
        "Today includes the retained real sale even with a Quest filter and identifies the bounded session history")

    journal_summary_pick(&s, true)
    prev := journal_day_summary(&s.journey, s.game.day-int(s.journal_yesterday))
    test_require(s.journal_yesterday && prev.day == yesterday && prev.events == 32 &&
        prev.coin_in == 0 && prev.coin_out == 7 && prev.gates == 1 && prev.limited &&
        prev.items.units_in == 29 && prev.items.units_out == 3 && prev.items.top == .Wheat &&
        prev.items.top_delta == 29 && prev.sources[.Farm] == 29 && prev.sources[.Travel] == 1 &&
        journal_summary_transient_unchanged(&s, &original, market, before),
        "Yesterday skips the overwritten coin sentinel and shows exact retained flows without changing ledger or save")

    journal_summary_pick(&s, false)
    unchanged_today := !s.journal_yesterday && journal_day_summary(&s.journey, s.game.day) == current
    journal_summary_pick(&s, true)
    journal_summary_close(&s)
    journal_summary_pick(&s, true)
    test_require(unchanged_today && s.game.panel == .Ledger && !s.journal_yesterday &&
        s.journey.filter == .Quest && s.journey.offset == 3 &&
        journal_summary_transient_unchanged(&s, &original, market, before),
        "switching dates is reversible and closing restores the original Daybook filter and scroll position")

    first := Session{game = new_game()}
    first.game.panel = .Ledger
    journal_summary_open(&first)
    journal_summary_pick(&first, true)
    day_one := journal_day_summary(&first.journey, first.game.day-int(first.journal_yesterday))
    test_require(first.game.panel == .Ledger_Summary && !first.journal_yesterday &&
        day_one.day == 1 && day_one.events == 0 && !day_one.limited,
        "day one cannot browse yesterday or fabricate earlier journal activity")

    fresh := Session{game = new_game()}
    test_require(save_apply(&fresh.game, before) == .OK && !fresh.journal_yesterday && fresh.journey.count == 0 &&
        fresh.game.panel == .None && fresh.game.coins == g.coins+receipt.total &&
        fresh.game.inv == s.game.inv && fresh.game.stash == g.stash &&
        journal_summary_payload_same(&fresh.game, before),
        "fresh V6 restores sale proceeds and actual progress but not a visit's journal or selection")
    forged, owned := strings.replace_all(string(before), "\"version\": 6",
        "\"version\": 6, \"journal_yesterday\": true, \"journey\": {}")
    defer if owned { delete(forged) }
    test_require(owned && save_apply(&fresh.game, transmute([]byte)forged) == .Invalid &&
        journal_summary_payload_same(&fresh.game, before),
        "strict V6 rejects forged journal UI state without changing the destination")
}

journal_summary_transient_unchanged :: proc(s, origin: ^Session, market: Trade_View, expected: []byte) -> bool {
    stable := s^
    stable.game.panel = origin.game.panel
    stable.journal_yesterday = origin.journal_yesterday
    return stable == origin^ && s.journey == origin.journey && trade_view == market &&
        s.game.save_token == origin.game.save_token && s.settings_token == origin.settings_token &&
        options_from_session(s) == options_from_session(origin) && journal_summary_payload_same(&s.game, expected)
}

journal_summary_payload_same :: proc(g: ^Game, expected: []byte) -> bool {
    actual, status := save_payload(g)
    defer delete(actual)
    return status == .OK && string(actual) == string(expected)
}
