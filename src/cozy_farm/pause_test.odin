package cozy_farm_runtime
import rl "vendor:raylib"
import "core:fmt"
import "core:testing"

capture_pause_panel :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game()
    g.demo_mode=true;g.panel=.Pause
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=2}
    qa_render_panel(&s,"qa-pause.png")
}
test_pause_replay :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game()
    g.demo_mode=true;g.player=plot_pos(0);g.slot=1
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.Pause && s.pause_index==0,"Escape opens Pause at Resume from the farm")
    frozen,position:=s.game.clock,s.game.player
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.D),0,0,0}})
    for _ in 0..<9 {qa_tick(&s,0.05)}
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.D),0,0,0}})
    test_require(s.game.clock==frozen && s.game.player==position,"Pause freezes clock and does not move player")
    qa_press_key(&s,.ENTER)
    test_require(s.game.panel==.None,"Enter selects default Resume once")
    qa_press_key(&s,.E)
    test_require(s.game.plots[0].crop==.Wheat,"leaving Pause restores ordinary planting")
    original_borderless:=rl.IsWindowState({.BORDERLESS_WINDOWED_MODE})
    qa_press_key(&s,.F11)
    test_require(rl.IsWindowState({.BORDERLESS_WINDOWED_MODE})!=original_borderless,"F11 changes game borderless state")
    qa_press_key(&s,.F11)
    test_require(rl.IsWindowState({.BORDERLESS_WINDOWED_MODE})==original_borderless,"second F11 restores the original game window mode")
    pad_enabled=true;pad_mock=true
    defer {pad_mock=false;pad_frame={}}
    mock_button(&s,.RIGHT_FACE_RIGHT)
    test_require(s.game.panel==.Pause,"controller Back opens Pause from the world")
    mock_button(&s,.RIGHT_FACE_RIGHT)
    test_require(s.game.panel==.None,"controller Back dismisses Pause without reopening")
    qa_press_key(&s,.ESCAPE)
    qa_press_key(&s,.DOWN)
    qa_press_key(&s,.ENTER)
    test_require(s.game.panel==.Map && s.game.guide.show_help,"Pause offers actual Field Guide")
    guide_clock:=s.game.clock
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.Pause && s.pause_index==int(Pause_Choice.Guide) &&
        s.game.clock==guide_clock,"Escape returns from the Guide to its paused selection")
    qa_press_key(&s,.DOWN)
    qa_press_key(&s,.ENTER)
    test_require(s.game.panel==.Pause && s.game.demo_mode && !s.quit_requested &&
        s.commit_ui.receipt_visible && s.commit_ui.receipt==.Save_Demo,
        "disabled Save in Demo keeps the Pause panel and reports why nothing was written inline")
    qa_press_key(&s,.DOWN)
    qa_press_key(&s,.ENTER)
    test_require(s.reduced_motion && s.game.panel==.Pause,"Pause toggles reduced motion without resuming simulation")
    mock_button(&s,.LEFT_FACE_DOWN)
    mock_button(&s,.LEFT_FACE_DOWN)
    prefs_index:=int(Pause_Choice.Preferences)
    mock_button(&s,.RIGHT_FACE_DOWN)
    opened:=s.game.panel==.Options && s.options_index==0 && s.pause_index==prefs_index
    mock_button(&s,.RIGHT_FACE_RIGHT)
    pad_back:=s.game.panel==.Pause && s.pause_index==prefs_index
    r:=pause_choice_rect(pause_rect(),prefs_index)
    qa_click_screen(&s,{r.x+r.width*0.5,r.y+r.height*0.5})
    click_open:=s.game.panel==.Options && s.options_index==0
    x:=read_panel_close_rect(preferences_rect())
    qa_click_screen(&s,{x.x+x.width*0.5,x.y+x.height*0.5})
    click_back:=s.game.panel==.Pause && s.pause_index==prefs_index && !s.settings_saved
    test_require(opened && pad_back && click_open && click_back,
        "Options opens by mouse/pad and Back restores the exact Pause focus")
    tell(&s.game,"Synthetic test notice.")
    log_row:=pause_choice_rect(pause_rect(),int(Pause_Choice.Recent_Notices))
    qa_click_screen(&s,commit_center(log_row))
    log_clock,log_save_count:=s.game.clock,s.game.save_feedback.count
    test_require(s.commit_ui.notices_open && s.game.panel==.Pause,"Pause notices open by click")
    modal_keys(&s,.F5,.F2)
    test_require(s.commit_ui.notices_open && !s.photo_requested && s.game.clock==log_clock &&
        s.game.save_feedback.count==log_save_count,"read-only notices eat save and capture shortcuts without advancing time")
    mock_button(&s,.RIGHT_FACE_RIGHT)
    test_require(!s.commit_ui.notices_open && s.game.panel==.Pause &&
        s.pause_index==int(Pause_Choice.Recent_Notices),"B returns to the same Pause row")
    qa_press_key(&s,.ENTER)
    qa_press_key(&s,.ESCAPE)
    test_require(!s.commit_ui.notices_open && s.game.panel==.Pause && s.game.clock==log_clock,
        "keyboard open then Esc closes only the notice view")
    s.pause_index=int(Pause_Choice.Guide)
    s.commit_ui.receipt_visible=false
    modal_keys(&s,.DOWN,.ENTER)
    test_require(s.game.panel==.Pause && s.pause_index==int(Pause_Choice.Save) && !s.commit_ui.receipt_visible,
        "direction plus Enter selects a row without activating it")
    pad_frame={connected=true}
    pad_frame.pressed[.LEFT_FACE_DOWN]=true
    pad_frame.pressed[.RIGHT_FACE_DOWN]=true
    qa_tick(&s,0.017)
    pad_frame={connected=true}
    qa_tick(&s,0.017)
    test_require(s.reduced_motion && s.pause_index==int(Pause_Choice.Motion),
        "D-pad plus A selects Reduced motion without changing the preference")
    modal_keys(&s,.F5,.ENTER)
    test_require(s.reduced_motion && s.commit_ui.receipt_visible && s.commit_ui.receipt==.Save_Demo,
        "F5 has one effect and consumes Enter before Pause can toggle motion")
    s.pause_index=int(Pause_Choice.Quit)
    qa_press_key(&s,.ENTER)
    test_require(s.commit_ui.quit_open && !s.commit_ui.quit_confirm && !s.quit_requested,
        "Pause Quit opens a review at a safe Stay default instead of exiting")
    qa_press_key(&s,.ENTER)
    test_require(s.game.panel==.Pause && !s.commit_ui.quit_open && !s.quit_requested,
        "Enter on the safe Stay default returns to the Pause choices")
    qa_press_key(&s,.ENTER)
    modal_keys(&s,.RIGHT,.ENTER)
    test_require(s.commit_ui.quit_confirm && s.commit_ui.quit_open && !s.quit_requested,
        "direction and Enter on the same quit review frame cannot exit")
    modal_keys(&s,.ESCAPE,.ENTER)
    test_require(s.game.panel==.Pause && !s.commit_ui.quit_open && !s.quit_requested,
        "Back cancels the quit review before Enter, rather than closing Pause")
    qa_press_key(&s,.ENTER)
    qa_press_key(&s,.RIGHT)
    _=window_pause_guard(&s,true,false,false)
    test_require(!s.commit_ui.quit_open && !s.commit_ui.quit_confirm && !s.quit_requested,
        "focus loss clears the old Quit confirmation")
    s.window_pause={}
    qa_press_key(&s,.ENTER)
    qa_press_key(&s,.RIGHT)
    step(&s,0.017,true)
    test_require(!s.commit_ui.quit_open && !s.commit_ui.quit_confirm && !s.quit_requested,
        "viewport changes clear an old Quit confirmation")
    quit_row:=pause_choice_rect(pause_rect(),int(Pause_Choice.Quit))
    stay_row:=pause_choice_rect(pause_rect(),int(Pause_Choice.Resume))
    modal_pointer(&s,commit_center(quit_row),true)
    modal_pointer(&s,commit_center(stay_row),false)
    test_require(!s.commit_ui.quit_open && s.game.panel==.Pause,
        "a pointer dragged from Quit to Resume activates neither Pause row")
    qa_click_screen(&s,commit_center(quit_row))
    stay_btn,quit_btn:=pause_quit_buttons(pause_rect())
    modal_pointer(&s,commit_center(quit_btn),true)
    modal_pointer(&s,commit_center(stay_btn),false)
    test_require(s.commit_ui.quit_open && !s.quit_requested,
        "dragging across the explicit quit buttons activates neither action")
    mock_button(&s,.LEFT_FACE_RIGHT)
    mock_button(&s,.RIGHT_FACE_DOWN)
    test_require(s.quit_requested,"a fresh controller confirmation uses the existing app exit request")
    fmt.println("QA_TEST_PASS")
}



modal_keys :: proc(s:^Session,a,b:rl.KeyboardKey) {
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(a),0,0,0}})
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(b),0,0,0}})
    qa_tick(s,0.017)
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(a),0,0,0}})
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(b),0,0,0}})
    qa_tick(s,0.017)
}

commit_center :: proc(r:rl.Rectangle)->rl.Vector2 {return {r.x+r.width/2,r.y+r.height/2}}

modal_pointer :: proc(s:^Session,point:rl.Vector2,pressed:bool) {
    rl.PlayAutomationEvent({type=QA_MOUSE_POS,params={i32(point.x),i32(point.y),0,0}})
    rl.PlayAutomationEvent({type=QA_MOUSE_DOWN if pressed else QA_MOUSE_UP,params={0,0,0,0}})
    qa_tick(s,0.017)
}

test_modal_persistence :: proc(o:Options) {
    qa_verify_bed_marker()
    save_write_fixture_scope()
    g:=new_game()
    test_require(load_progress_guarded(&g,SAVE_FILE,&g.save_token)==.Missing,
        "modal persistence replay refuses any pre-existing progress in its synthetic fixture")
    init_screen(o,true)
    defer rl.CloseWindow()
    g.day=7;g.clock=DUSK;g.player=BED_POS
    g.plots[0]={.Wheat,1,false}
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.ESCAPE)
    s.pause_index=int(Pause_Choice.Save)
    modal_keys(&s,.F5,.ENTER)
    initial,status:=read_progress_signature(SAVE_FILE)
    _,bak_status:=read_progress_signature(SAVE_FILE+".bak")
    test_require(status==.OK && bak_status==.Missing && s.game.panel==.Pause &&
        s.commit_ui.receipt_visible && s.commit_ui.receipt==.Save_Succeeded,
        "F5 plus Pause Enter saves exactly once and shows a successful inline receipt")
    qa_press_key(&s,.ESCAPE)
    qa_press_key(&s,.E)
    test_require(s.game.panel==.Sleep_Check && s.game.day==7,"a ripe crop opens the real bedtime review")
    s.game.coins+=1 // Distinct synthetic progress makes real backup rotation observable.
    modal_keys(&s,.F5,.E)
    before,dusk_status:=read_progress_signature(SAVE_FILE)
    backup,backup_status:=read_progress_signature(SAVE_FILE+".bak")
    test_require(dusk_status==.OK && backup_status==.OK && backup==initial && s.game.panel==.Sleep_Check && s.game.day==7,
        "F5 plus bedtime E writes only the still-dusk save and leaves the review open")
    s.game.vi_ui=true
    qa_press_key(&s,.ENTER)
    dawn,read_status:=read_progress_signature(SAVE_FILE)
    yesterday,yesterday_status:=read_progress_signature(SAVE_FILE+".bak")
    test_require(read_status==.OK && dawn!=before && yesterday_status==.OK && yesterday==before &&
        s.game.day==8 && s.game.notice=="Mùa hè bắt đầu. Đã lưu tiến trình.",
        "a fresh bedtime confirmation alone writes dawn and reports the new season in Vietnamese")
    fmt.println("QA_TEST_PASS")
}

// root-odin-test: commit_gesture_rules_test
commit_gesture_rules_test :: proc(t:^testing.T) {
    arm:=0
    testing.expect(t,commit_pointer(&arm,2,false,true)==0 && arm==0)
    testing.expect(t,commit_pointer(&arm,2,true,false)==0 && arm==2)
    testing.expect(t,commit_pointer(&arm,1,false,true)==0 && arm==0)
    testing.expect(t,commit_pointer(&arm,2,true,false)==0 && commit_pointer(&arm,2,false,true)==2 && arm==0)
    testing.expect(t,commit_pointer(&arm,0,true,false)==0 && commit_pointer(&arm,2,false,true)==0 && arm==0)
}

// root-odin-test: commit_localized_outcomes_test
commit_localized_outcomes_test :: proc(t:^testing.T) {
    for result in Morning_Result {
        vi,en:=morning_copy(result,true),morning_copy(result,false)
        testing.expect(t,vi!="" && en!="" && vi!=en && locale_farm_glyphs_fit(vi,17,890))
    }
    notices:=[7]Save_UI_Notice{.Save_Demo,.Save_Locked,.Save_Protected,.Save_Busy,.Save_Conflict,.Save_Succeeded,.Save_Failed}
    for item in notices {
        vi,en:=pause_receipt_copy(item,true),pause_receipt_copy(item,false)
        testing.expect(t,vi!="" && en!="" && vi!=en && locale_farm_glyphs_fit(vi,14,568))
    }
    testing.expect(t,locale_farm_glyphs_fit("Mũi tên/D-pad: chọn | Enter/A: xác nhận | Esc/B: hủy",14,568))
    testing.expect(t,morning_copy(.Saved,false)=="A new morning. Progress saved.")
    testing.expect(t,morning_copy(.Busy,false)=="A new morning. Another game is saving; try F5 shortly.")
}
