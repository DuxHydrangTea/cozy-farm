package cozy_farm_runtime

import "core:fmt"
import "core:strings"
import rl "vendor:raylib"

practice_test_click_point :: proc(r:rl.Rectangle)->rl.Vector2 {
    return {r.x+r.width/2,r.y+r.height/2}
}
practice_test_mouse_edge :: proc(s:^Session,p:rl.Vector2,pressed:bool,changed:bool=false) {
    rl.PlayAutomationEvent({type=QA_MOUSE_POS,params={i32(p.x),i32(p.y),0,0}})
    rl.PlayAutomationEvent({type=QA_MOUSE_DOWN if pressed else QA_MOUSE_UP,params={0,0,0,0}})
    if changed {step(s,0.017,true);draw_frame(s)}
    else {qa_tick(s,0.017)}
}
practice_test_keys :: proc(s:^Session,keys:..rl.KeyboardKey) {
    for key in keys {rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(key),0,0,0}})}
    qa_tick(s,0.017)
    for key in keys {rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(key),0,0,0}})}
    qa_tick(s,0.017)
}
test_practice_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    old_enabled,old_mock,old_frame,old_hint,old_prior:=pad_enabled,pad_mock,pad_frame,pad_last_hint,pad_previous
    defer {pad_enabled,pad_mock,pad_frame,pad_last_hint,pad_previous=old_enabled,old_mock,old_frame,old_hint,old_prior}
    pad_enabled,pad_mock,pad_frame=true,true,{}
    g:=new_game();g.demo_mode=true
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),practice_enabled=true}
    draw_frame(&s)
    button:=practice_test_click_point(s.practice.offer)
    practice_test_mouse_edge(&s,button,true)
    test_require(s.game.panel==.None && !s.practice.active,"Practice badge press cannot open or begin a lesson")
    practice_test_mouse_edge(&s,button,false)
    test_require(s.game.panel==.Practice && !s.practice.active,"matching badge release opens Demo board; no lesson starts")
    r:=practice_rect()
    qa_click_screen(&s,practice_test_click_point(practice_button(r,0)))
    test_require(s.game.panel==.None && !s.practice.active && s.game.notice=="","free play does not publish a first-lesson task")
    qa_press_key(&s,.P)
    test_require(s.game.panel==.Practice,"P opens the separate practice board")
    qa_press_key(&s,.ENTER)
    test_require(s.practice.preview && !s.practice.active && s.game.panel==.Practice,"first Enter previews and does not start")
    qa_press_key(&s,.ENTER)
    test_require(s.practice.active && s.game.demo_mode && s.game.area==.Farm && s.game.panel==.None &&
        s.game.notice==practice_first_action(.Field,false), "fresh confirmation starts Field and gives the keyboard task")
    qa_press_key(&s,.E)
    test_require(s.game.plots[PRACTICE_FARM_EMPTY].crop==.Wheat,"keyboard first task plants the actual left plot")
    world_step(&s.game,5)
    qa_press_key(&s,.TAB);qa_press_key(&s,.TAB)
    test_require(s.focus_last==Target{.Plot,PRACTICE_FARM_RIPE},"two Tab presses select the exact right-hand crop")
    qa_press_key(&s,.ENTER)
    test_require(s.game.inv[.Wheat]==1 && s.game.plots[PRACTICE_FARM_EMPTY].crop==.Wheat,
        "following the Field preview's keyboard steps harvests exactly the second crop")
    s.game.coins+=77
    progress:=s.game.coins
    qa_press_key(&s,.P)
    qa_press_key(&s,.ENTER)
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.Practice && !s.practice.preview && s.game.coins==progress,
        "Escape backs out of preview without discarding practice progress")
    qa_click_screen(&s,practice_test_click_point(practice_button(r,0)))
    test_require(s.game.panel==.None && s.game.coins==progress && s.game.inv[.Wheat]==1,
        "Continue returns to the same live dummy game")
    qa_press_key(&s,.P)
    qa_press_key(&s,.ENTER)
    qa_press_key(&s,.ENTER)
    test_require(s.game.coins==practice_farm_setup().coins,"second deliberate confirmation resets only dummy coins")

    qa_press_key(&s,.P)
    qa_press_key(&s,.ENTER)
    qa_press_key(&s,.F4)
    test_require(s.game.panel==.Options && s.practice.settings_return && !s.practice.preview,"Practice can reach Preferences without keeping a pending reset")
    qa_click_screen(&s,practice_test_click_point(options_row(preferences_rect(),4)))
    qa_click_screen(&s,practice_test_click_point(read_panel_close_rect(preferences_rect())))
    test_require(s.game.panel==.Practice && !s.practice.preview && s.game.vi_ui && s.practice_index==0,
        "closing Preferences returns to the same Practice selection with visit-only language")
    practice_test_keys(&s,.DOWN,.ENTER)
    test_require(s.game.panel==.Practice && s.practice_index==1 && !s.practice.preview && s.practice.scene==.Field,
        "simultaneous keyboard navigation and confirmation only moves focus")
    qa_pad_simultaneous(&s,.LEFT_FACE_DOWN,.RIGHT_FACE_DOWN)
    test_require(s.game.panel==.Practice && s.practice_index==2 && !s.practice.preview && s.practice.scene==.Field,
        "simultaneous D-pad and A only moves focus")
    rl.PlayAutomationEvent({type=QA_MOUSE_POS,params={213,42,0,0}})
    qa_pad_simultaneous(&s,.RIGHT_FACE_DOWN)
    test_require(s.practice.preview && s.practice.device==.Pad && s.practice.scene==.Field,
        "controller A first previews Rest and owns the advice even on a mouse-movement frame")
    qa_pad_simultaneous(&s,.RIGHT_FACE_DOWN)
    test_require(s.game.area==.Farm && s.game.clock>=DUSK && s.game.panel==.None &&
        s.game.notice==practice_first_action(.Rest,true,.Pad),"Rest starts after dusk with a Vietnamese controller task")
    qa_pad_simultaneous(&s,.RIGHT_TRIGGER_1,.RIGHT_FACE_DOWN)
    test_require(s.game.panel==.Practice && !s.practice.preview && s.practice.device==.Pad,"RB+A revisits the board without restarting the lesson")

    market:=practice_test_click_point(practice_row(r,1))
    care:=practice_test_click_point(practice_row(r,3))
    start:=practice_test_click_point(practice_button(r,2))
    practice_test_mouse_edge(&s,market,true)
    practice_test_mouse_edge(&s,care,false)
    test_require(s.practice_index==2 && !s.practice.preview,"dragging off a row does not select a neighboring lesson")
    qa_click_screen(&s,market)
    qa_click_screen(&s,market)
    test_require(s.game.panel==.Practice && s.practice.preview && s.practice_index==1 && s.practice.scene==.Rest,
        "even a double-click on a lesson only previews it")
    practice_test_mouse_edge(&s,start,true)
    practice_test_mouse_edge(&s,start,false,true)
    test_require(s.game.panel==.Practice && s.practice.preview && s.practice.scene==.Rest,"viewport invalidation cancels a captured confirmation release")
    practice_test_mouse_edge(&s,start,true)
    _=window_pause_guard(&s,true,false,false)
    _=window_pause_guard(&s,true,true,false)
    _=window_pause_guard(&s,true,true,true)
    practice_test_mouse_edge(&s,start,false)
    test_require(s.game.panel==.Practice && !s.practice.preview && s.practice.scene==.Rest,
        "focus loss drops the captured pointer and preview before resuming")
    qa_click_screen(&s,market)
    qa_click_screen(&s,start)
    test_require(s.game.demo_mode && s.game.area==.Town && s.game.save_profile=="" &&
        s.game.notice==practice_first_action(.Market,true,.Pointer), "mouse Start loads the real Market and describes the pointer task")
    qa_press_key(&s,.F5)
    qa_press_key(&s,.F9)
    test_require(profile_entry_status(SAVE_FILE,false)==.Missing && profile_entry_status(SETTINGS_FILE,false)==.Missing,
        "practice F5/F9 and visit preferences make no progress/preferences files")
    qa_press_key(&s,.P);qa_click_screen(&s,care);qa_click_screen(&s,start)
    test_require(s.game.animals[0].kind==.Chicken && s.game.animals[0].progress==1,"Care begins with real ready product")
    qa_press_key(&s,.P)
    neighbors:=practice_test_click_point(practice_row(r,int(Practice_Scenario.Neighbors)))
    qa_click_screen(&s,neighbors)
    test_require(s.practice.preview && s.practice.scene==.Care,"new practice row previews without discarding Care")
    qa_press_key(&s,.ESCAPE)
    test_require(!s.practice.preview && s.practice.scene==.Care,"leaving the new preview preserves Care")
    qa_click_screen(&s,neighbors);qa_click_screen(&s,start)
    test_require(s.practice.scene==.Neighbors && s.game.demo_mode && s.game.area==.Town &&
        s.game.notice==practice_first_action(.Neighbors,true,.Pointer),"neighbor practice starts in Town as an isolated pointer lesson")
    qa_press_key(&s,.E)
    test_require(s.game.panel==.NPC && s.game.npc_selected==0 && s.game.guide.quest_slot==0,"E opens the real Mira conversation")
    qa_press_key(&s,.ENTER)
    test_require(s.game.quests.records[0][0].status==.Active && !s.practice.neighbor_complete,"Enter takes the real request without awarding the delivery")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.None && s.practice.neighbor_complete && s.game.notice==PRACTICE_NEIGHBOR_COMPLETE_VI,
        "Esc completes the lesson only after accepting the sample")
    qa_press_key(&s,.P);qa_pad_simultaneous(&s,.RIGHT_FACE_DOWN);qa_pad_simultaneous(&s,.RIGHT_FACE_DOWN)
    test_require(s.game.panel==.None && !s.practice.neighbor_complete && s.practice.device==.Pad &&
        s.game.quests.records[0][0].status==.Offered && s.game.save_profile=="" && s.game.save_token=={},
        "controller restart re-creates only the fresh sample and never connects to a profile")
    s.practice_enabled=false;s.game.demo_mode=false
    draw_frame(&s)
    test_require(s.practice.offer=={},"no mouse Practice badge in ordinary play")
    qa_press_key(&s,.P)
    test_require(s.game.panel==.None,"normal play does not start or reset a practice session")
    test_practice_alternate_field_inputs(&s)
    test_practice_guide_native(&s)
    fmt.println("QA_TEST_PASS")
}
test_practice_guide_native :: proc(s:^Session) {
    qa_press_key(s,.P)
    qa_press_key(s,.ENTER)
    if !s.practice.preview {qa_press_key(s,.ENTER)}
    test_require(s.practice.preview && s.practice.device==.Keyboard &&
        practice_guide_device(&s.practice)==.Keyboard,"keyboard preview starts with keyboard guidance")
    qa_press_key(s,.H)
    test_require(s.practice.preview && practice_guide_device(&s.practice)==.Pad &&
        s.practice.device==.Keyboard,"H changes only the preview from keyboard to gamepad")
    qa_pad_simultaneous(s,.LEFT_THUMB)
    test_require(practice_guide_device(&s.practice)==.Pointer && s.practice.preview,
        "gamepad L3 changes the advice sample without starting the lesson")
    qa_click_screen(s,practice_test_click_point(practice_guide_rect(practice_rect())))
    test_require(practice_guide_device(&s.practice)==.Keyboard && s.practice.preview,
        "the preview-only button cycles the same device choices with the mouse")
    qa_press_key(s,.H)
    qa_press_key(s,.ENTER)
    test_require(s.game.panel==.None && s.practice.active && s.practice.device==.Keyboard &&
        practice_guide_device(&s.practice)==.Keyboard &&
        s.game.notice==practice_first_action(.Field,s.game.vi_ui,.Keyboard),
        "real practice dispatch uses Enter device even when Preview shows gamepad")
}

test_practice_alternate_field_inputs :: proc(s:^Session) {
    s.game.demo_mode=true;s.practice_enabled=true
    s.practice.device=.Pointer
    practice_launch(s,.Field)
    draw_frame(s)
    qa_click_world(s,plot_pos(PRACTICE_FARM_EMPTY))
    world_step(&s.game,5)
    qa_click_world(s,plot_pos(PRACTICE_FARM_RIPE))
    test_require(s.game.inv[.Wheat]==1 && s.game.plots[PRACTICE_FARM_EMPTY].crop==.Wheat,
        "clicking the two visible Field plots plants left and harvests exactly the right crop")
    s.practice.device=.Pad
    practice_launch(s,.Field)
    qa_pad_simultaneous(s,.RIGHT_FACE_DOWN)
    world_step(&s.game,5)
    qa_pad_simultaneous(s,.LEFT_TRIGGER_1,.RIGHT_FACE_DOWN)
    qa_pad_simultaneous(s,.LEFT_FACE_RIGHT)
    test_require(s.focus_last==Target{.Plot,PRACTICE_FARM_RIPE},"LB+A then D-pad right selects the right Field crop")
    qa_pad_simultaneous(s,.RIGHT_FACE_DOWN)
    test_require(s.game.inv[.Wheat]==1 && s.game.plots[PRACTICE_FARM_EMPTY].crop==.Wheat,
        "controller A harvests exactly the indicated crop")
}

capture_practice :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),practice_enabled=true}
    practice_open(&s)
    qa_render_panel(&s,"qa-practice-board.png")
    practice_launch(&s,.Field)
    qa_render_panel(&s,"qa-practice-field.png")
    practice_launch(&s,.Market)
    qa_render_panel(&s,"qa-practice-market.png")
    practice_launch(&s,.Rest)
    qa_render_panel(&s,"qa-practice-rest.png")
    s.game.vi_ui=true;s.game.high_contrast=true
    practice_launch(&s,.Care)
    qa_render_panel(&s,"qa-practice-care.png")
    practice_open(&s)
    s.practice_index=0;s.practice.preview=true;s.practice.device=.Pad
    qa_render_panel(&s,"qa-practice-preview-vi.png")
    practice_settings(&s)
    qa_render_panel(&s,"qa-practice-preferences-vi.png")
}

practice_vi_fits :: proc(text:string,size,available:i32)->bool {
    if vi_width(text,size)>available do return false
    for r in text {
        if !vi_decode(r).supported do return false
    }
    return true
}

test_locale_practice :: proc() {
    test_require(practice_vi_fits(PRACTICE_VI_TITLE,22,724) && vi_line_height(22)<=38 &&
        practice_vi_fits(PRACTICE_VI_SUBTITLE,14,724) && vi_line_height(14)<=47 &&
        strings.contains(PRACTICE_VI_SUBTITLE,"Không đọc hay ghi bản lưu"),
        "localized practice heading and Demo disclaimer fit with full glyph support")
    rows_fit:=vi_line_height(16)<=29 && vi_line_height(12)<=25
    demos:=true
    for name,i in PRACTICE_VI_NAMES {
        if !practice_vi_fits(name,16,630) || !practice_vi_fits(PRACTICE_VI_HINTS[i],12,630) do rows_fit=false
        lesson:=practice_setup(Practice_Scenario(i))
        if !lesson.demo_mode do demos=false
    }
    test_require(rows_fit && demos,"localized practice all five lesson rows fit and use Demo fixtures")
    field:=practice_farm_setup()
    test_require(field.plots[PRACTICE_FARM_RIPE].growth>0 && field.plots[PRACTICE_FARM_RIPE].growth<1 &&
        strings.contains(PRACTICE_VI_HINTS[0],"chờ ô lúa bên cạnh chín"),
        "localized practice directs waiting for the nearly ripe crop instead of promising an instant harvest")
    test_require(practice_vi_fits(PRACTICE_VI_NAV,15,724) && practice_vi_fits(PRACTICE_VI_NAV_PAD,15,724) &&
        practice_vi_fits(PRACTICE_VI_RESET,14,724) &&
        vi_line_height(15)<=28 && strings.contains(PRACTICE_VI_NAV,"Enter") &&
        strings.contains(PRACTICE_VI_NAV,"Esc") && strings.contains(PRACTICE_VI_NAV,"P:") &&
        strings.contains(PRACTICE_VI_NAV_PAD,"RB+A") && strings.contains(PRACTICE_VI_RESET,"không đổi bản lưu thật") &&
        practice_vi_fits(practice_harvest_copy(.Pad,true),13,630),
        "localized practice footer fits, names genuine controls, and limits reset to Demo")
}
