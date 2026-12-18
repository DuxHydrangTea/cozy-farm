package cozy_farm
import rl "vendor:raylib"
import "core:fmt"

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
    qa_press_key(&s,.ESCAPE)
    qa_press_key(&s,.ESCAPE)
    qa_press_key(&s,.DOWN)
    qa_press_key(&s,.DOWN)
    qa_press_key(&s,.ENTER)
    test_require(s.game.panel==.Pause && s.game.demo_mode && !s.quit_requested,"trying Save in Demo keeps the Pause panel and does not quit")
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
    qa_press_key(&s,.DOWN)
    qa_press_key(&s,.ENTER)
    test_require(opened && pad_back && click_open && click_back && s.quit_requested,
        "Pause Quit uses the main loop's normal exit request; Options opens by mouse/pad and Back restores Pause focus")
    fmt.println("QA_TEST_PASS")
}


