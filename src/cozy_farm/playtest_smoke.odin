package cozy_farm_runtime

import "core:fmt"
import "core:os"
import rl "vendor:raylib"

// Test launches must use fixture-only child working directories from tools/qa.py.
PLAYTEST_MARKER :: "qa-playtest-synthetic.marker"
PLAYTEST_MARKER_CONTENT :: "cozy-fixture-playtest-v1"
PLAYTEST_NAMED_PATH :: "profiles/cozy-qa-orchard.json"
PLAYTEST_NAMED_COINS :: 617

playtest_scope :: proc() {
    test_require(read_same_save_health(PLAYTEST_MARKER,transmute([]byte)string(PLAYTEST_MARKER_CONTENT)),
                 "playtest requires a generated fixture workspace")
}

playtest_stage :: proc(s:^Session,id,mode:string) {
    fmt.printfln("PLAYTEST_STAGE id=%s mode=%s area=%v day=%d elapsed=%.2f viewport=%dx%d",
                 id,mode,s.game.area,s.game.day,s.elapsed,rl.GetScreenWidth(),rl.GetScreenHeight())
}

playtest_key :: proc(key:rl.KeyboardKey,down:bool) {
    rl.PlayAutomationEvent({type=QA_KEY_DOWN if down else QA_KEY_UP,params={i32(key),0,0,0}})
}

@(rodata) PLAYTEST_WASD := [4]rl.KeyboardKey{.A,.D,.W,.S}

playtest_walk_keyboard :: proc(s:^Session,goal:rl.Vector2)->bool {
    keys:[4]bool
    steps,presented:=0,0
    defer {
        for active,i in keys {if active {playtest_key(PLAYTEST_WASD[i],false)}}
        // Always draw the final real state before the next checkpoint image.
        qa_tick(s,0.017);steps+=1;presented+=1
        fmt.printfln("PLAYTEST_WALK_TICKS=%d PLAYTEST_WALK_PRESENTS=%d",steps,presented)
    }
    for _ in 0..<280 {
        delta:=goal-s.game.player
        if distance_sq(goal,s.game.player)<=64 {return true}
        next:=[4]bool{delta.x < -4.5,delta.x > 4.5,delta.y < -4.5,delta.y > 4.5}
        for pressed,i in next {if pressed!=keys[i] {playtest_key(PLAYTEST_WASD[i],pressed)}}
        keys=next
        axis:=max(abs(delta.x),abs(delta.y))
        dt:=clamp(axis/WALKING_SPEED,0.012,0.052)
        steps+=1
        if steps%12==0 {
            qa_tick(s,dt);presented+=1
        } else {
            // EndDrawing ordinarily polls inputs. Headless iterations in an
            // otherwise native replay process the same queue after real step().
            if rl.WindowShouldClose() {return false}
            step(s,dt)
            s.camera=fit_camera(s.camera.target,s.game.player,dt,s.overview)
            rl.PollInputEvents()
        }
    }
    return false
}

playtest_keyboard_fade :: proc(s:^Session) {
    for _ in 0..<14 {qa_tick(s,0.05)}
}

playtest_expect_no_global_game_files :: proc() {
    test_require(profile_entry_status(SAVE_FILE,false)==.Missing &&
                 profile_entry_status(SETTINGS_FILE,false)==.Missing &&
                 profile_entry_status(PROFILE_DIRECTORY,true)==.Missing,
                 "playtest/demo-does-not-touch-progress-profiles-or-options")
}

test_playtest_keyboard :: proc(o:Options) {
    playtest_scope()
    playtest_expect_no_global_game_files()
    init_screen(o,true)
    defer rl.CloseWindow()
    pad_enabled=false
    g:=new_game();g.demo_mode=true
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=2}
    qa_tick(&s,0.017)
    playtest_stage(&s,"keyboard-spawn","keyboard")
    test_require(s.game.player==FARM_START && s.game.inv[.Wheat_Seed]==6 && s.game.coins==24,
                 "playtest/keyboard-normal-spawn-and-starter-budget")
    qa_press_key(&s,.TWO)
    test_require(selected_item(&s.game)==.Wheat_Seed,"playtest/number-row-equips-wheat")
    playtest_stage(&s,"keyboard-plant","keyboard")
    for i in 0..<6 {
        test_require(playtest_walk_keyboard(&s,plot_pos(i)),"playtest/wasd-reaches-starter-plot")
        qa_press_key(&s,.E)
        test_require(s.game.plots[i].crop==.Wheat,"playtest/e-sows-the-nearby-plot")
    }
    test_require(s.game.inv[.Wheat_Seed]==0,"playtest/starter-sowing-consumes-exactly-six-seeds")
    qa_write_png("qa-playtest-sown-en.png")
    playtest_stage(&s,"keyboard-harvest","keyboard")
    // Skip only crop wait, never movement, interaction, portal fade, or menu rules.
    world_step(&s.game,86)
    for i in 0..<6 {
        test_require(playtest_walk_keyboard(&s,plot_pos(i)),"playtest/wasd-returns-to-each-crop")
        qa_press_key(&s,.E)
    }
    test_require(s.game.inv[.Wheat]==6,"playtest/e-harvests-six-wheat")
    playtest_stage(&s,"keyboard-market","keyboard")
    test_require(playtest_walk_keyboard(&s,GATE_FARM),"playtest/wasd-reaches-town-gate")
    qa_press_key(&s,.E)
    test_require(s.fade>0,"playtest/keyboard-triggers-production-gate-fade")
    playtest_keyboard_fade(&s)
    test_require(s.game.area==.Town,"playtest/keyboard-arrival-is-in-town")
    market:=STALL_POS[3]
    test_require(playtest_walk_keyboard(&s,market+{-70,34}) && playtest_walk_keyboard(&s,market+{0,28}),
                 "playtest/wasd-walks-around-counter-to-existing-market-approach")
    qa_press_key(&s,.E)
    test_require(s.game.panel==.Market,"playtest/e-opens-actual-market")
    qa_press_key(&s,.DOWN)
    quote,coins:=sell_price(&s.game,.Wheat),s.game.coins
    playtest_key(.LEFT_SHIFT,true)
    qa_tick(&s,0.017) // Review the native five-unit quote before confirming.
    qa_press_key(&s,.ENTER)
    playtest_key(.LEFT_SHIFT,false)
    qa_tick(&s,0.017)
    test_require(s.game.inv[.Wheat]==1 && s.game.coins==coins+5*quote,
                 "playtest/keyboard-shift-enter-sells-exactly-five-and-keeps-feed")
    qa_write_png("qa-playtest-market-en.png")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.None,"playtest/escape-closes-market-without-opening-pause")
    playtest_stage(&s,"keyboard-return","keyboard")
    test_require(playtest_walk_keyboard(&s,GATE_TOWN),"playtest/wasd-reaches-town-return-gate")
    qa_press_key(&s,.E)
    playtest_keyboard_fade(&s)
    test_require(s.game.area==.Farm && s.game.inv[.Wheat]==1,"playtest/return-keeps-the-unsold-wheat")
    playtest_stage(&s,"keyboard-walk-home","keyboard")
    test_require(playtest_walk_keyboard(&s,{FARM_START.x,GATE_FARM.y}) &&
                 playtest_walk_keyboard(&s,FARM_START) && playtest_walk_keyboard(&s,BED_POS),
                 "playtest/wasd-follows-farm-paths-back-to-farmhouse")
    playtest_stage(&s,"keyboard-dawn","keyboard")
    world_step(&s.game,max(0,DUSK-s.game.clock)+1)
    qa_press_key(&s,.E)
    test_require(s.game.day==2 && s.game.panel==.None,"playtest/e-at-farmhouse-advances-one-day")
    s.game.vi_ui=true;s.game.high_contrast=true
    qa_tick(&s,0.017)
    qa_write_png("qa-playtest-dawn-vi-hc.png")
    playtest_expect_no_global_game_files()
    fmt.println("QA_TEST_PASS")
}

test_playtest_pad :: proc(o:Options) {
    playtest_scope()
    playtest_expect_no_global_game_files()
    init_screen(o,true)
    defer rl.CloseWindow()
    pad_enabled=true;pad_mock=true
    defer {pad_mock=false;pad_frame={}}
    g:=practice_town_setup()
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=2}
    pad_frame={connected=true}
    playtest_stage(&s,"handover-market-open","keyboard")
    qa_press_key(&s,.E)
    test_require(s.game.panel==.Market,"playtest/desktop-keyboard-opens-market-before-handover")
    when #defined(pad_hint_ready) {
        test_require(!pad_hint_ready(),"playtest/r6-market-uses-keyboard-hints-after-the-opening-key")
    }
    playtest_stage(&s,"handover-pad-trade","virtual-pad")
    mock_button(&s,.LEFT_FACE_DOWN)
    old,quote:=s.game.coins,sell_price(&s.game,.Wheat)
    mock_button(&s,.RIGHT_FACE_DOWN)
    test_require(s.game.inv[.Wheat]==5 && s.game.coins==old+quote,
                 "playtest/simulated-pad-selects-and-sells-one-in-keyboard-opened-menu")
    when #defined(pad_hint_ready) {
        test_require(pad_hint_ready(),"playtest/r6-market-uses-pad-hints-after-a-virtual-pad-press")
    }
    // Disconnect while the accept action is notionally still held.
    held:=Controller_Frame{connected=true}
    held.down[.RIGHT_FACE_DOWN]=true
    pad_frame=held
    qa_tick(&s,0.05)
    pad_frame=held;pad_frame.connected=false
    for _ in 0..<10 {qa_tick(&s,0.05)}
    test_require(s.game.inv[.Wheat]==5 && s.game.coins==old+quote,
                 "playtest/simulated-disconnect-cannot-repeat-the-held-sale")
    playtest_stage(&s,"handover-reconnect","virtual-pad")
    when #defined(controller_mask_handoff) {
        mask:Pad_Handoff
        held.pressed[.RIGHT_FACE_DOWN]=true
        held.stick={0.9,0}
        pad_frame=held
        controller_mask_handoff(&pad_frame,&mask,true)
        for _ in 0..<10 {
            qa_tick(&s,0.05)
            pad_frame=held
            controller_mask_handoff(&pad_frame,&mask,false)
        }
        test_require(s.game.inv[.Wheat]==5 && s.game.coins==old+quote &&
                     !pad_frame.pressed[.RIGHT_FACE_DOWN] && !pad_frame.down[.RIGHT_FACE_DOWN] &&
                     pad_frame.stick=={0,0},
                     "playtest/r6-reconnect-mask-blocks-initially-held-stick-and-action")
        pad_frame={connected=true}
        controller_mask_handoff(&pad_frame,&mask,false)
        qa_tick(&s,0.017)
        desktop,virtual:=false,true
        quiet:=Controller_Frame{connected=true}
        using_pad:=controller_hint_mode(desktop,quiet,held,false)
        test_require(using_pad==virtual && controller_hint_mode(using_pad,held,quiet,true)==desktop,
                     "playtest/r6-device-hint-policy-recognizes-desktop-edge-and-virtual-frame")
        fmt.println("PLAYTEST_CAPABILITY r6-handoff=verified")
    } else {
        pad_frame={connected=true}
        for _ in 0..<3 {qa_tick(&s,0.017)}
        fmt.println("PLAYTEST_CAPABILITY r6-handoff=not-present")
    }
    test_require(s.game.inv[.Wheat]==5,"playtest/neutral-reconnect-does-not-sell")
    mock_button(&s,.RIGHT_FACE_DOWN)
    test_require(s.game.inv[.Wheat]==4 && s.game.coins==old+2*quote,
                 "playtest/fresh-virtual-press-after-neutral-reconnect-sells-exactly-one")
    qa_write_png("qa-playtest-market-handover.png")
    playtest_stage(&s,"handover-keyboard-close","keyboard")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.None && s.game.inv[.Wheat]==4,
                 "playtest/keyboard-escape-closes-pad-used-market-without-ghost-sale")
    when #defined(pad_hint_ready) {
        test_require(!pad_hint_ready(),"playtest/r6-keyboard-escape-switches-prompts-back-immediately")
    }
    playtest_expect_no_global_game_files()
    fmt.println("QA_TEST_PASS")
}

playtest_picker_key :: proc(p:^Profile_Picker,key:rl.KeyboardKey) {
    playtest_key(key,true)
    profile_picker_step(p)
    profile_picker_draw(p)
    playtest_key(key,false)
    if !p.accepted && !p.closed {profile_picker_step(p)}
    profile_picker_draw(p)
}

playtest_fixture_progress :: proc(path:string,amount:int) {
    g:=new_game();g.coins=amount
    payload,status:=save_payload(&g)
    defer delete(payload)
    test_require(status==.OK && os.write_entire_file(path,payload)==nil,"playtest/write-generated-profile-revision")
}

test_playtest_profile :: proc(o:Options) {
    playtest_scope()
    playtest_expect_no_global_game_files()
    test_require(os.make_directory(PROFILE_DIRECTORY)==nil,"playtest/create-only-fixture-profile-directory")
    playtest_fixture_progress(SAVE_FILE,321)
    playtest_fixture_progress(PLAYTEST_NAMED_PATH,PLAYTEST_NAMED_COINS)
    original,read:=save_read(SAVE_FILE)
    defer delete(original)
    test_require(read==.OK,"playtest/fingerprint-only-the-generated-main-sentinel")
    init_screen(o,true)
    defer rl.CloseWindow()
    pad_enabled=false
    preview:=Session{game=new_game()}
    playtest_stage(&preview,"profile-picker","keyboard")
    picker:=Profile_Picker{catalog=profile_catalog_read()}
    test_require(picker.catalog.count==1 && picker.row==0,"playtest/picker-lists-main-and-one-generated-profile")
    playtest_picker_key(&picker,.DOWN)
    candidate,found:=profile_picker_select(&picker)
    test_require(found && candidate=="qa-orchard" && !picker.accepted &&
                 read_same_save_health(SAVE_FILE,original),"playtest/selection-does-not-open-or-rewrite-either-farm")
    qa_write_png("qa-playtest-picker.png")
    playtest_picker_key(&picker,.ENTER)
    selected,valid:=profile_picker_select(&picker)
    test_require(picker.accepted && valid && selected=="qa-orchard","playtest/enter-confirms-only-the-selected-profile")
    g:=new_game();g.save_profile=selected
    reload_progress(&g)
    test_require(g.coins==PLAYTEST_NAMED_COINS && g.save_token.known && !g.save_locked,
                 "playtest/production-load-follows-the-keyboard-picker-handoff")
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=2}
    playtest_stage(&s,"profile-walk-save","keyboard")
    test_require(playtest_walk_keyboard(&s,FARM_START+{40,0}),"playtest/wasd-plays-in-the-selected-profile")
    qa_press_key(&s,.F5)
    saved,read_named:=save_read(PLAYTEST_NAMED_PATH)
    defer delete(saved)
    check:=new_game()
    test_require(read_named==.OK && save_apply(&check,saved)==.OK && check.coins==PLAYTEST_NAMED_COINS &&
                 check.player.x>=FARM_START.x+30 && s.game.notice=="Progress saved.",
                 "playtest/keyboard-f5-writes-named-farm-position-without-main")
    test_require(save_after_exit(&s.game)==.OK && read_same_save_health(SAVE_FILE,original) &&
                 profile_entry_status(SETTINGS_FILE,false)==.Missing,
                 "playtest/normal-close-preserves-generated-main-byte-for-byte-and-no-preferences")
    fmt.println("QA_TEST_PASS")
}

test_playtest_profile_reopen :: proc() {
    playtest_scope()
    g:=new_game();g.save_profile="qa-orchard"
    reload_progress(&g)
    s:=Session{game=g}
    playtest_stage(&s,"profile-reopen","headless-reload")
    test_require(g.coins==PLAYTEST_NAMED_COINS && g.player.x>=FARM_START.x+30 && !g.save_locked &&
                 g.save_token.known,"playtest/separate-process-reloads-exactly-the-saved-named-farm")
    initial:=new_game()
    test_require(load_game(&initial,SAVE_FILE)==.OK && initial.coins==321 && initial.player==FARM_START,
                 "playtest/reopen-leaves-the-generated-main-sentinel-unchanged")
    fmt.println("QA_TEST_PASS")
}
