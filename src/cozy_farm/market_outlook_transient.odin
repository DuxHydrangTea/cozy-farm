package cozy_farm_runtime

import "core:strings"

// Pure save/economy regression. No file, graphics, or price changes are requested
// by the outlook commands; the surrounding aggregate runner prints the marker.
test_market_outlook_transient :: proc() {
    previous_trade := trade_view
    defer { trade_view = previous_trade }

    g := new_game()
    g.day = 12
    g.clock = 227
    g.level = 4
    g.coins = 609
    g.slot = 3
    g.order_claim_day = 10
    g.area = .Town
    g.panel = .Market
    g.player = STALL_POS[3] + {0, 52}
    g.inv[.Wheat] = 8
    g.inv[.Berry_Tart] = 4
    g.inv[.Moon_Preserve] = 9
    g.stash[.Egg] = 20
    g.save_profile = "outlook-fixture"
    g.save_token = {known = true, present = true, bytes = 219, digest = 177}
    g.vi_ui = true
    g.guide.pin = .Market

    unit := sell_price(&g, .Moon_Preserve)
    receipt := trade_activate_receipt(&g, {item = .Moon_Preserve, count = 2})
    test_require(unit > 0 && receipt.kind == .Sell && receipt.item == .Moon_Preserve && receipt.count == 2 &&
        receipt.unit == unit && receipt.total == 2*unit && receipt.stock == 7 && g.coins == 609+2*unit,
        "market outlook fixture preserves an actual recent two-unit sale receipt")

    trade_view = {
        panel = .Market, filter = .Prepared, show_quotes = true, offset = 1, focus = 1,
        key = {kind = .Item, item = .Moon_Preserve}, enter_held = true, receipt = receipt,
    }
    s := Session{
        game = g, outlook_item = .Egg, focus_active = false, focus_index = 2,
        focus_last = {kind = .Stall, index = 3},
        settings_token = {known = true, present = true, bytes = 319, digest = 288},
        settings_state = .Protected, backup_until = 11, bag_focus = .Berry_Tart,
    }
    log_entry(&s.journey, {kind = .Coins, source = .Trade, delta = receipt.total, day = g.day, minute = 550})
    reference := s
    market := trade_view
    before, status := save_payload(&s.game)
    defer delete(before)
    test_require(status == .OK, "market outlook fixture serializes valid V6 progress before any preview command")

    market_outlook_cycle(&s, 1)
    market_outlook_close(&s)
    test_require(s.game.panel == .Market && s.outlook_item == .Egg &&
        market_outlook_transient_unchanged(&s, &reference, market, before),
        "outlook browsing and closing commands do nothing outside the outlook panel")

    market_outlook_open(&s)
    first := s.outlook_item
    test_require(s.game.panel == .Market_Outlook && first == .Moon_Preserve &&
        market_outlook_transient_unchanged(&s, &reference, market, before),
        "opening outlook takes the market focus without changing receipt, slot, stamps, or save bytes")

    market_outlook_cycle(&s, 1)
    second := s.outlook_item
    test_require(second != first && market_quote(second, s.game.day) > 0 &&
        market_outlook_transient_unchanged(&s, &reference, market, before),
        "forward browsing changes only the outlook item, not the actual market or progress")
    market_outlook_open(&s)
    market_outlook_cycle(&s, 0)
    test_require(s.game.panel == .Market_Outlook && s.outlook_item == second &&
        market_outlook_transient_unchanged(&s, &reference, market, before),
        "opening an already visible outlook or cycling zero does not change the preview")
    market_outlook_cycle(&s, -1)
    test_require(s.outlook_item == first && market_outlook_transient_unchanged(&s, &reference, market, before),
        "a reverse step returns to the starting item with identical economy, focus, and V6 bytes")

    market_outlook_cycle(&s, 1)
    market_outlook_close(&s)
    test_require(s.game.panel == .Market && s.outlook_item == second &&
        market_outlook_transient_unchanged(&s, &reference, market, before),
        "returning to Market leaves the preview runtime-only and preserves trade focus and receipt")
    market_outlook_open(&s)
    test_require(s.game.panel == .Market_Outlook && s.outlook_item == first &&
        market_outlook_transient_unchanged(&s, &reference, market, before),
        "reopening uses the still-focused sale row rather than the old preview")
    market_outlook_close(&s)

    reloaded := Session{game = new_game()}
    applied := save_apply(&reloaded.game, before)
    test_require(applied == .OK && reloaded.game.panel == .None && reloaded.outlook_item == .None &&
        reloaded.game.coins == g.coins && reloaded.game.inv == g.inv && reloaded.game.slot == g.slot &&
        market_outlook_transient_payload_equal(&reloaded.game, before),
        "V6 replay preserves actual sale results but cannot restore the preview panel or selection")
    forged, owned := strings.replace_all(string(before), "\"version\": 6", "\"version\": 6, \"outlook_item\": 18")
    defer if owned { delete(forged) }
    test_require(owned && save_apply(&reloaded.game, transmute([]byte)forged) == .Invalid &&
        market_outlook_transient_payload_equal(&reloaded.game, before),
        "strict V6 rejects an injected outlook field without changing the destination")
}

market_outlook_transient_unchanged :: proc(s, reference: ^Session, market: Trade_View, expected: []byte) -> bool {
    stable := s^
    stable.game.panel = reference.game.panel
    stable.outlook_item = reference.outlook_item
    return stable == reference^ && trade_view == market && market_outlook_transient_payload_equal(&s.game, expected)
}

market_outlook_transient_payload_equal :: proc(g: ^Game, expected: []byte) -> bool {
    actual, status := save_payload(g)
    defer delete(actual)
    return status == .OK && string(actual) == string(expected)
}
