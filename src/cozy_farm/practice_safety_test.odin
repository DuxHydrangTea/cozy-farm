package cozy_farm_runtime

import "core:fmt"
import "core:strings"

// Isolated command; exercises the action handlers directly, never the draw/update loop.
// No file or directory is created or read by these fixtures.
test_practice_safety :: proc() {
    all := [PRACTICE_ROWS]Practice_Scenario{.Field, .Market, .Rest, .Care, .Neighbors}
    for scenario in all { test_practice_scenario_safety(scenario) }
    test_practice_launch_reset()
    locales:=[2]bool{false,true}
    for scenario in all {
        for vi in locales {
            for device in Practice_Device {
                s:=Session{game=Game{demo_mode=true,vi_ui=vi},practice_enabled=true,practice={device=device}}
                practice_launch(&s,scenario)
                hint:=practice_first_action(scenario,vi,device)
                t:=target_at(&s.game,s.game.player)
                target_matches:=false
                switch scenario {
                case .Field: target_matches=t==Target{.Plot,PRACTICE_FARM_EMPTY}
                case .Market: target_matches=t==Target{.Stall,3}
                case .Rest: target_matches=t.kind==.Bed
                case .Care: target_matches=t.kind==.Pen
                case .Neighbors: target_matches=t==Target{.NPC,0}
                }
                action_word:="E " if device==.Keyboard else "A " if device==.Pad else "Nhấp" if vi else "Click"
                test_require(target_matches && s.game.notice==hint && strings.contains(hint,action_word) &&
                             hud_notice_practice(&s.game) && (!vi || practice_vi_fits(hint,16,850)),
                             "localized practice startup describes an in-reach action on the device used to start")
            }
        }
    }
    bg,fg:=practice_colors(true,false)
    selected_bg,selected_fg:=practice_colors(true,true)
    test_require(bg==SCENERY_HC_WHITE && fg==SCENERY_HC_INK && selected_bg==fg && selected_fg==bg,
                 "practice high contrast swaps real surface and ink, not just icons")
    fmt.println("QA_TEST_PASS")
}

test_practice_scenario_safety :: proc(scenario: Practice_Scenario) {
    s := Session{game = practice_setup(scenario), practice_enabled = true}
    g := &s.game
    test_require(g.demo_mode && g.save_profile == "" && g.save_token == {} && !g.save_conflict_pending,
                 "each practice lesson begins in demo with no attached profile or progress token")
    baseline, state := save_payload(g)
    defer delete(baseline)
    test_require(state == .OK, "practice lesson has valid dummy gameplay state for memory-only comparison")

    manual_save(g)
    test_require(g.notice == "Saving is disabled in demo mode.", "practice F5 blocks progress write")
    manual_snapshot(g)
    test_require(g.notice == "Snapshot export is disabled in demo mode.", "practice F6 blocks progress export")
    s.backup_until = s.elapsed + 30 // Even a pre-armed confirmation must not bypass demo.
    backup_action(&s)
    test_require(g.notice == "Backup access is disabled in demo mode.", "practice F8 blocks backup access before any recovery")
    reload_progress(g)
    test_require(g.notice == "Load is disabled in demo mode.", "practice F9 blocks progress load")
    test_require(save_after_exit(g) == .Protected, "practice exit does not save or create a snapshot")
    test_require(g.demo_mode && g.save_profile == "" && g.save_token == {} &&
                 practice_safety_matches(baseline, g),
                 "blocked actions leave identical practice progress bytes and no disk token")
    test_practice_options_guard(&s, baseline)
}

test_practice_options_guard :: proc(s: ^Session, baseline: []byte) {
    // If a settings read is attempted, the loader replaces this token/status, even
    // for a missing file. A guessed sentinel cannot match any fixture/write lease.
    token := Progress_Stamp{known = true, present = true, bytes = 17, digest = 0xc0ffee}
    s.settings_token = token
    s.settings_state = .Unsupported_Version
    s.settings_saved = false
    prior := options_from_session(s)
    load_session_options(s, true)
    test_require(s.settings_token == token && s.settings_state == .Unsupported_Version &&
                 options_from_session(s) == prior,
                 "loading preferences is skipped in practice, even with forced motion flag")
    options_activate(s, 5)
    test_require(!s.settings_saved && s.settings_token == token && s.settings_state == .Unsupported_Version &&
                 options_from_session(s) == prior,
                 "explicit preference Save action remains disabled in practice")
    options_activate(s, 4)
    test_require(s.game.vi_ui != prior.vietnamese_ui && s.settings_token == token && !s.settings_saved &&
                 practice_safety_matches(baseline, &s.game),
                 "local language switch is available for this visit without persisting settings or progress")
}

test_practice_launch_reset :: proc() {
    // The real launch guards camera setup on IsWindowReady; no window is created here.
    expected := practice_setup(.Market)
    g := new_game()
    g.coins = 98765; g.stash[.Wheat] = 42; g.save_profile = "old-qa-sentinel"
    g.save_token = {known = true, present = true, bytes = 19, digest = 103}
    g.save_locked = true; g.save_conflict_pending = true
    g.vi_ui = true; g.high_contrast = true
    g.bar_custom = true; g.bar_layout = TOOL_ITEMS
    s := Session{
        game = g, practice_enabled = true, reduced_motion = true, overview = true, diagnostics = true,
        settings_token = {known = true, present = true, bytes = 25, digest = 301},
        settings_state = .IO_Error, settings_saved = true, backup_until = 120,
    }
    practice_launch(&s, .Market)
    test_require(!s.game.demo_mode && s.game.coins == 98765 && s.game.save_profile == "old-qa-sentinel",
                 "normal play cannot be cleared by a practice launch")
    s.game.demo_mode = true
    practice_launch(&s, .Market)
    bytes, status := save_payload(&expected)
    defer delete(bytes)
    test_require(status == .OK && s.practice_enabled && s.practice_index == int(Practice_Scenario.Market) &&
                 practice_safety_matches(bytes, &s.game),
                 "starting another lesson replaces the whole dummy game with the new scenario")
    test_require(s.game.demo_mode && s.game.save_profile == "" && s.game.save_token == {} &&
                 !s.game.save_locked && !s.game.save_conflict_pending && s.backup_until == 0 &&
                 s.settings_token == {} && !s.settings_saved,
                 "switching lessons drops previous profile, progress/settings tokens and recovery confirmation")
    test_require(s.game.vi_ui && s.game.high_contrast && s.reduced_motion && s.overview && s.diagnostics &&
                 !s.game.bar_custom && s.game.stash[.Wheat] == 0,
                 "switching lessons retains visit-only display preferences but not old hotbar or chest")
}

practice_safety_matches :: proc(original: []byte, g: ^Game) -> bool {
    bytes, status := save_payload(g)
    defer delete(bytes)
    return status == .OK && string(bytes) == string(original)
}
