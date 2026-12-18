package cozy_farm_runtime
import rl "vendor:raylib"
import "core:fmt"

capture_hotbar_options :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.level=4;g.day=22;g.demo_mode=true
    g.inv[.Moon_Plum_Seed]=4;g.inv[.Sunflower_Seed]=7;g.inv[.Fertilizer]=6
    _=hotbar_assign(&g,1,.Moon_Plum_Seed)
    _=hotbar_assign(&g,2,.Sunflower_Seed)
    _=hotbar_assign(&g,3,.Fertilizer)
    g.slot=2
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3,bag_focus=.Sunflower_Seed}
    s.game.panel=.Inventory
    qa_render_panel(&s,"qa-custom-hotbar.png")
    _=hotbar_assign(&s.game,8,.Sunflower_Seed);s.game.slot=8;s.bag_bind_slot=8
    pad_mock=true;pad_enabled=true;pad_frame={connected=true};pad_last_hint=true
    defer {pad_mock=false;pad_frame={};pad_last_hint=false}
    qa_render_panel(&s,"qa-hotbar-controller-target.png")
}
test_hotbar_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true
    g.inv[.Moon_Plum_Seed]=4;g.inv[.Fertilizer]=3
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),bag_focus=.Moon_Plum_Seed}
    qa_press_key(&s,.I)
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.LEFT_SHIFT),0,0,0}})
    qa_press_key(&s,.FOUR)
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.LEFT_SHIFT),0,0,0}})
    test_require(s.game.panel==.Inventory && hotbar_at(&s.game,3)==.Moon_Plum_Seed,"Shift+4 assigns focused rare seed, keeping bag open")
    test_require(s.game.inv[.Moon_Plum_Seed]==4 && selected_item(&s.game)==.Moon_Plum_Seed,"assignment selects without consumption")
    s.bag_focus=.Fertilizer
    pad_enabled=true;pad_mock=true
    defer {pad_mock=false;pad_frame={}}
    pad_frame={connected=true}
    pad_frame.down[.RIGHT_TRIGGER_2]=true
    pad_frame.pressed[.RIGHT_FACE_DOWN]=true
    pad_frame.down[.RIGHT_FACE_DOWN]=true
    qa_tick(&s,0.02)
    pad_frame={connected=true}
    test_require(hotbar_at(&s.game,3)==.Fertilizer && s.game.inv[.Fertilizer]==3,"RT and confirm bind current slot without use")
    qa_press_key(&s,.BACKSPACE)
    test_require(!s.game.bar_custom && hotbar_at(&s.game,0)==.None,"Backspace restores defaults and fixed Hands")
    qa_press_key(&s,.ESCAPE);qa_press_key(&s,.TWO)
    test_require(selected_item(&s.game)==.Wheat_Seed,"default hotbar remains available after reset")
    s.game.slot=0;s.bag_focus=.Sunflower_Seed;s.game.inv[.Sunflower_Seed]=2
    qa_press_key(&s,.I)
    before:=hotbar_layout(&s.game)
    pad_frame={connected=true};pad_frame.down[.RIGHT_TRIGGER_2]=true;pad_frame.pressed[.RIGHT_TRIGGER_1]=true
    qa_tick(&s,0.017)
    test_require(s.bag_bind_slot==2 && hotbar_layout(&s.game)==before && s.game.slot==0,
        "RT+RB selects slot 3 from Hands without assigning or equipping")
    pad_frame={connected=true};pad_frame.down[.RIGHT_TRIGGER_2]=true;pad_frame.pressed[.RIGHT_FACE_DOWN]=true
    qa_tick(&s,0.017)
    test_require(hotbar_at(&s.game,0)==.None && hotbar_at(&s.game,2)==.Sunflower_Seed &&
        s.game.slot==2 && s.game.inv[.Sunflower_Seed]==2,
        "controller confirm assigns only the chosen editable slot without spending seed")
    fmt.println("QA_TEST_PASS")
}
