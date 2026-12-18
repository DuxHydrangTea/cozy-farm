package cozy_farm_runtime
import rl "vendor:raylib"
import "core:fmt"

mock_button :: proc(s:^Session,button:rl.GamepadButton,held_frames:=0) {
    pad_frame={connected=true}
    pad_frame.pressed[button]=true
    pad_frame.down[button]=true
    qa_tick(s,0.017)
    pad_frame.pressed[button]=false
    for _ in 0..<held_frames {qa_tick(s,0.017)}
    pad_frame={connected=true}
    qa_tick(s,0.017)
}
test_virtual_controller :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    pad_enabled=true;pad_mock=true
    defer {pad_mock=false;pad_frame={}}
    g:=new_game()
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    pad_frame={connected=true,stick={0.7,0}}
    qa_tick(&s,0.05)
    test_require(s.game.player.x>FARM_START.x && s.game.avatar_dir==.East,"left stick moves through real game loop")
    s.game.player=plot_pos(0)
    mock_button(&s,.RIGHT_TRIGGER_1)
    test_require(s.game.slot==1,"right bumper selects wheat slot")
    mock_button(&s,.RIGHT_FACE_DOWN)
    test_require(s.game.plots[0].crop==.Wheat,"controller confirm plants via E-equivalent")
    mock_button(&s,.RIGHT_FACE_UP)
    test_require(s.game.panel==.Inventory,"north face opens satchel")
    mock_button(&s,.LEFT_FACE_RIGHT)
    mock_button(&s,.RIGHT_FACE_DOWN)
    test_require(s.game.panel==.None && selected_item(&s.game)==.Berry_Seed,"D-pad and confirm equip through bag")
    mock_button(&s,.RIGHT_FACE_LEFT)
    test_require(s.game.panel==.Map,"west face opens map")
    mock_button(&s,.RIGHT_FACE_RIGHT)
    test_require(s.game.panel==.None,"east face closes modal without world action")
    mock_button(&s,.MIDDLE_RIGHT)
    test_require(s.game.panel==.Map && s.game.guide.show_help,"Start-equivalent opens Field Guide")
    mock_button(&s,.RIGHT_FACE_RIGHT)
    mock_button(&s,.MIDDLE_LEFT)
    test_require(s.game.panel==.Ledger,"Back-equivalent opens Daybook")
    mock_button(&s,.RIGHT_FACE_RIGHT)
    s.game.area=.Town
    s.game.player=STALL_POS[0]
    mock_button(&s,.RIGHT_FACE_DOWN)
    test_require(s.game.panel==.Seeds,"controller reaches normal Shop Town menu")
    gold:=s.game.coins
    mock_button(&s,.RIGHT_FACE_DOWN)
    test_require(s.game.coins==gold,"controller confirm on unarmed shop protects funds")
    mock_button(&s,.LEFT_FACE_DOWN)
    mock_button(&s,.RIGHT_FACE_DOWN,4)
    test_require(s.game.coins==gold-seed_price(.Wheat_Seed),"controller navigation buys exact one even when confirm held")
    mock_button(&s,.RIGHT_FACE_RIGHT)
    old_zoom:=s.camera.zoom
    mock_button(&s,.RIGHT_THUMB)
    test_require(s.overview && s.camera.zoom<old_zoom,"overview toggle widens the live camera")
    mock_button(&s,.RIGHT_FACE_UP)
    mock_button(&s,.RIGHT_TRIGGER_1)
    test_require(int(s.bag_focus)>BAG_ROWS_PER_PAGE,"bumper reaches rare items on bag page two")
    mock_button(&s,.RIGHT_FACE_DOWN)
    test_require(s.game.tool_pin!=.None && seed_crop(s.game.tool_pin)!=.None,"controller can equip rare seed outside the hotbar")
    s.game.area=.Farm;s.game.player=plot_pos(3);s.game.slot=1;s.game.tool_pin=.None
    s.camera=fit_camera(s.game.player,s.game.player,1,s.overview)
    pad_frame={connected=true}
    pad_frame.down[.RIGHT_TRIGGER_2]=true
    pad_frame.pressed[.RIGHT_FACE_DOWN]=true
    pad_frame.down[.RIGHT_FACE_DOWN]=true
    qa_tick(&s,0.017)
    test_require(s.game.plots[2].crop==.Wheat && s.game.plots[3].crop==.Wheat && s.game.plots[4].crop==.Wheat,"trigger plus confirm performs one atomic neighbor batch")
    fmt.println("QA_TEST_PASS")
}
test_player_capture :: proc(o:Options) {
    qa_require_photo_fixture()
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game()
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.F2)
    test_require(s.game.notice=="Photo saved to the screenshots folder.","F2 captures the real drawn viewport and writes a named PNG")
    fmt.println("QA_TEST_PASS")
}

