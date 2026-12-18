package cozy_farm_runtime

import rl "vendor:raylib"

// Real dismiss geometry and press dispatch with explicit inputs only. No
// window, file, save-health probe, or transfer is performed by this test.
test_read_panel_save :: proc() {
    original_trade := trade_view
    defer { trade_view = original_trade }

    g := new_game()
    g.day = 12
    g.level = 4
    g.clock = 267
    g.slot = 4
    g.coins = 723
    g.order_claim_day = 9
    g.inv[.Wheat] = 9
    g.stash[.Egg] = 16
    g.area, g.panel, g.player = .Town, .Market, STALL_POS[3]+{0, 48}
    g.save_profile = "read-panel-fixture"
    g.save_token = {known = true, present = true, bytes = 713, digest = 190}
    g.save_locked = true
    g.save_conflict_pending = true
    g.high_contrast = true
    g.vi_ui = true
    assigned := hotbar_assign(&g, 5, .Moon_Plum_Seed)
    receipt := trade_activate_receipt(&g, {item = .Wheat, count = 2})
    trade_view = {
        panel = .Market, focus = 2, offset = 1, filter = .Harvest,
        key = {kind = .Item, item = .Wheat}, receipt = receipt,
    }
    market := trade_view
    g.panel = .Save_Health

    base := Session{
        game = g, save_health_checked = true, backup_until = 38, elapsed = 19,
        settings_token = {known = true, present = true, bytes = 319, digest = 406},
        settings_state = .Protected, settings_saved = true, reduced_motion = true, overview = true,
        save_health = {
            primary = .Valid_V6, backup = .Valid_V4, comparable = true, conflict = true,
            primary_detail = {valid = true, day = 11, level = 4, coins = 310, planted = 8,
                              animals = 2, bag_total = 31, chest_total = 16, claim_day = 9},
            backup_detail = {valid = true, day = 10, level = 2, coins = 275, planted = 3,
                             animals = 1, bag_total = 19, chest_total = 0, claim_day = 8},
        },
    }
    log_entry(&base.journey, {kind = .Coins, source = .Trade, day = g.day, delta = receipt.total})
    before, status := save_payload(&base.game)
    defer delete(before)
    test_require(status == .OK && assigned && receipt.kind == .Sell && receipt.count == 2 &&
        base.save_health.primary_detail.day > base.save_health.backup_detail.day,
        "read-panel/save fixture has current V6 progress, cached comparison metrics, and a real prior sale")

    w,h := i32(1365),i32(767)
    summary, has_summary := read_panel_dismiss_rect(.Save_Health, false, w, h)
    compare, has_compare := read_panel_dismiss_rect(.Save_Health, true, w, h)
    _, invalid := read_panel_dismiss_rect(.Save_Health, true, 1, 1)
    test_require(has_summary && has_compare && !invalid &&
        summary == (rl.Rectangle{950, 227, 34, 32}) && compare == (rl.Rectangle{1039, 159, 34, 32}),
        "read-panel/save summary and comparison X match their distinct integer-centered positions on an odd viewport")

    summary_hit := rl.Vector2{summary.x+summary.width*0.5, summary.y+summary.height*0.5}
    compare_hit := rl.Vector2{compare.x+compare.width*0.5, compare.y+compare.height*0.5}
    body := rl.Vector2{f32(w)*0.5, f32(h)*0.5}
    short := base
    test_require(!read_panel_dismiss_at(&short, false, summary_hit, w, h) &&
        !read_panel_dismiss_at(&short, true, compare_hit, w, h) &&
        !read_panel_dismiss_at(&short, true, body, w, h) &&
        short == base && read_panel_save_unchanged(&short, &base, market, before),
        "read-panel/save hovering X, clicking comparison's X, or clicking inside summary content is inert")

    expected := base
    expected.game.panel = .None
    test_require(read_panel_dismiss_at(&short, true, summary_hit, w, h) &&
        short == expected && !read_panel_dismiss_at(&short, true, summary_hit, w, h) &&
        read_panel_save_unchanged(&short, &base, market, before),
        "read-panel/save summary's X returns to world once without reading, writing or altering progress and receipts")

    comparison := base
    comparison.save_review_open = true
    opened := comparison
    test_require(!read_panel_dismiss_at(&comparison, false, compare_hit, w, h) &&
        !read_panel_dismiss_at(&comparison, true, summary_hit, w, h) &&
        !read_panel_dismiss_at(&comparison, true, {compare.x-0.25, compare_hit.y}, w, h) &&
        comparison == opened && read_panel_save_unchanged(&comparison, &opened, market, before),
        "read-panel/save active comparison ignores hover, summary's X and a point just outside its own hitbox")
    expected = opened
    expected.game.panel = .None
    expected.save_review_open = false
    test_require(read_panel_dismiss_at(&comparison, true, compare_hit, w, h) &&
        comparison == expected && !comparison.save_review_open && comparison.save_health == base.save_health &&
        comparison.backup_until == base.backup_until && read_panel_save_unchanged(&comparison, &opened, market, before),
        "read-panel/save comparison's X clears only the review selection and retains all metrics, stamps, options and receipts")

    other := base
    other.game.panel = .Seeds
    other.save_review_open = true
    other_before := other
    _, irrelevant := read_panel_dismiss_rect(.Seeds, true, w, h)
    test_require(!irrelevant && !read_panel_dismiss_at(&other, true, compare_hit, w, h) &&
        !read_panel_dismiss_at(nil, true, compare_hit, w, h) && other == other_before &&
        read_panel_save_unchanged(&other, &other_before, market, before),
        "read-panel/save a stale review flag and an unrelated action panel never dispatch an additional click")
}

read_panel_save_unchanged :: proc(s, original: ^Session, market: Trade_View, before: []byte) -> bool {
    actual, status := save_payload(&s.game)
    defer delete(actual)
    return status == .OK && string(actual) == string(before) &&
        s.save_health == original.save_health && s.save_health_checked == original.save_health_checked &&
        s.game.save_token == original.game.save_token && s.settings_token == original.settings_token &&
        options_from_session(s) == options_from_session(original) && trade_view == market
}
