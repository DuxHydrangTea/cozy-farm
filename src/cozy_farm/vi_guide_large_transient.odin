package cozy_farm_runtime

import "core:strings"

// Exercise the actual Guide size, tab and sub-page commands without drawing
// or reading a file. The aggregate logic runner owns its pass marker.
test_vi_guide_large_transient :: proc() {
    g := new_game()
    g.day = 13
    g.level = 4
    g.clock = 314
    g.slot = 3
    g.coins = 679
    g.order_claim_day = 11
    g.inv[.Sunflower_Seed] = 7
    g.stash[.Berry_Tart] = 18
    g.save_profile = "large-reading-fixture"
    g.save_token = {known = true, present = true, bytes = 541, digest = 827}
    g.save_locked = true
    g.save_conflict_pending = true
    g.high_contrast = true
    g.panel = .Guide_VI
    assigned := hotbar_assign(&g, 5, .Moon_Plum_Seed)
    npc_update(&g, 0)
    accepted := quest_accept(&g, 0, 0)
    s := Session{
        game = g, vi_page = 2, vi_large = false, vi_chunk = 4, elapsed = 38,
        reduced_motion = true, overview = true, diagnostics = true,
        settings_token = {known = true, present = true, bytes = 193, digest = 413},
        settings_state = .Protected,
    }
    original := s
    before, status := save_payload(&s.game)
    defer delete(before)
    test_require(assigned && accepted && status == .OK && !s.game.vi_ui,
        "Vietnamese Guide fixture has settings and active orders without changing the separate UI language")

    outside := s
    outside.game.panel = .Inventory
    outside.vi_large = true
    outside_before := outside
    vi_guide_scale_toggle(&outside)
    vi_guide_move_chunk(&outside, 1)
    vi_guide_set_tab(&outside, 1)
    test_require(outside == outside_before && vi_guide_large_payload_same(&outside.game, before),
        "Guide size, tab and page commands are inert outside the Vietnamese Guide")

    vi_guide_scale_toggle(&s)
    rows := vi_guide_flatten(vi_guide_content(&s), VI_GUIDE_LARGE_WIDTH, VI_GUIDE_LARGE_SIZE)
    _, _, pages := vi_guide_chunk_span(rows.count, 0)
    test_require(s.vi_large && s.vi_page == 2 && s.vi_chunk == 0 && pages >= 1 &&
        vi_guide_large_transient_unchanged(&s, &original, before),
        "large text starts its first sub-page, preserving the current Save and Profiles tab")

    vi_guide_move_chunk(&s, 1)
    first_step := s.vi_chunk == min(1, pages-1)
    // Save tips currently fit on one large page. A stale sub-page can still
    // exist after content changes; the same tab must not reset it implicitly.
    s.vi_chunk = pages+2
    vi_guide_set_tab(&s, 2)
    test_require(first_step && s.vi_chunk == pages+2 && s.vi_page == 2 && vi_guide_large_transient_unchanged(&s, &original, before),
        "paging uses actual bounds and reselecting the current tab does not reset a staged sub-page")
    s.vi_chunk = 0
    bounded := true
    for _ in 0..<(pages+1) {
        vi_guide_move_chunk(&s, 1)
        bounded = bounded && s.vi_chunk >= 0 && s.vi_chunk < pages
    }
    upper := s.vi_chunk == pages-1
    for _ in 0..<(pages+1) { vi_guide_move_chunk(&s, -1) }
    test_require(bounded && upper && s.vi_chunk == 0 && s.vi_page == 2 &&
        vi_guide_large_transient_unchanged(&s, &original, before),
        "large text navigation clamps at both real chunk boundaries, never moving to another tab")

    s.vi_chunk = 3
    vi_guide_set_tab(&s, 1)
    test_require(s.vi_large && s.vi_page == 1 && s.vi_chunk == 0 &&
        vi_guide_large_transient_unchanged(&s, &original, before),
        "changing to a different topic resets only the large reader sub-page")
    vi_guide_set_tab(&s, 2)
    s.vi_chunk = 3
    vi_guide_scale_toggle(&s)
    vi_guide_move_chunk(&s, 1)
    test_require(!s.vi_large && s.vi_page == 2 && s.vi_chunk == 0 &&
        vi_guide_large_transient_unchanged(&s, &original, before),
        "compact mode starts at sub-page zero, ignores paging and keeps the chosen topic")

    fresh := Session{game = new_game()}
    test_require(save_apply(&fresh.game, before) == .OK && !fresh.vi_large && fresh.vi_page == 0 && fresh.vi_chunk == 0 &&
        fresh.game.quests == g.quests && fresh.game.inv == g.inv && fresh.game.stash == g.stash &&
        vi_guide_large_payload_same(&fresh.game, before),
        "fresh V6 restores progress and quest records, but not reader size, topic, or sub-page")
    forged, owned := strings.replace_all(string(before), "\"version\": 6",
        "\"version\": 6, \"vi_large\": true, \"vi_chunk\": 3")
    defer if owned { delete(forged) }
    test_require(owned && save_apply(&fresh.game, transmute([]byte)forged) == .Invalid &&
        vi_guide_large_payload_same(&fresh.game, before),
        "strict V6 rejects a forged large-reader field, atomically preserving progress")
}

vi_guide_large_transient_unchanged :: proc(s, original: ^Session, expected: []byte) -> bool {
    stable := s^
    stable.vi_large = original.vi_large
    stable.vi_chunk = original.vi_chunk
    stable.vi_page = original.vi_page
    return stable == original^ && s.game == original.game &&
        options_from_session(s) == options_from_session(original) &&
        s.game.save_token == original.game.save_token && s.settings_token == original.settings_token &&
        vi_guide_large_payload_same(&s.game, expected)
}

vi_guide_large_payload_same :: proc(g: ^Game, expected: []byte) -> bool {
    actual, status := save_payload(g)
    defer delete(actual)
    return status == .OK && string(actual) == string(expected)
}
