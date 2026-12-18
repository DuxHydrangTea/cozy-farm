package cozy_farm_runtime
import rl "vendor:raylib"
import "core:fmt"

 // Internal event IDs are stable across the bundled raylib 5.x source.
QA_KEY_UP :: 1
QA_KEY_DOWN :: 2
QA_MOUSE_UP :: 5
QA_MOUSE_DOWN :: 6
QA_MOUSE_POS :: 7

qa_press_key :: proc(s:^Session,key:rl.KeyboardKey) {
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(key),0,0,0}})
    qa_tick(s,0.017)
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(key),0,0,0}})
    qa_tick(s,0.017)
}
qa_click_world :: proc(s:^Session,point:rl.Vector2) {
    qa_click_screen(s,rl.GetWorldToScreen2D(point,s.camera))
}
qa_click_screen :: proc(s:^Session,pixel:rl.Vector2) {
    rl.PlayAutomationEvent({type=QA_MOUSE_POS,params={i32(pixel.x),i32(pixel.y),0,0}})
    rl.PlayAutomationEvent({type=QA_MOUSE_DOWN,params={0,0,0,0}})
    qa_tick(s,0.017)
    rl.PlayAutomationEvent({type=QA_MOUSE_UP,params={0,0,0,0}})
    qa_tick(s,0.017)
}
qa_tick :: proc(s:^Session,dt:f32) {
    step(s,dt)
    s.camera=fit_camera(s.camera.target,s.game.player,dt,s.overview)
    draw_frame(s)
}
test_input_replay :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game()
    g.player=plot_pos(0)
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    draw_frame(&s)
    qa_press_key(&s,.TWO)
    test_require(s.game.slot==1,"number key selects wheat")
    qa_press_key(&s,.E)
    test_require(s.game.plots[0].crop==.Wheat,"E plants the selected seed")
    s.game.player=plot_pos(1)
    s.camera=fit_camera(s.game.player,s.game.player,1)
    qa_click_world(&s,s.game.player+rl.Vector2{0,-50})
    test_require(s.game.plots[1].crop==.None,"click on bare path does not plant")
    qa_click_world(&s,s.game.player)
    test_require(s.game.plots[1].crop==.Wheat,"click on plot plants")
    qa_press_key(&s,.I)
    test_require(s.game.panel==.Inventory,"I opens inventory")
    qa_press_key(&s,.RIGHT)
    test_require(s.bag_focus==.Berry_Seed,"inventory arrow moves focus to next row")
    qa_press_key(&s,.ENTER)
    test_require(s.game.panel==.None && selected_item(&s.game)==.Berry_Seed,"inventory equips a seed through Enter")
    qa_press_key(&s,.I)
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.None,"Esc closes inventory")
    slot:=hud_hotbar_slot(f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()),1)
    before:=s.game.inv[.Wheat_Seed]
    qa_click_screen(&s,{slot.x+20,slot.y+14})
    test_require(s.game.slot==1 && s.game.inv[.Wheat_Seed]==before,"hotbar click equips without triggering world action")
    s.game.player=GATE_FARM
    qa_press_key(&s,.E)
    for _ in 0..<8 {qa_tick(&s,0.08)}
    test_require(s.game.area==.Town && s.fade==0,"E transitions through the gate")
    s.game.player=STALL_POS[0]
    qa_press_key(&s,.E)
    test_require(s.game.panel==.Seeds,"E opens seed stall")
    start_gold:=s.game.coins
    start_stock:=s.game.inv[.Wheat_Seed]
    qa_press_key(&s,.ENTER)
    test_require(s.game.coins==start_gold && s.game.inv[.Wheat_Seed]==start_stock,"unfocused Enter does not buy on shop entry")
    qa_press_key(&s,.DOWN)
    qa_press_key(&s,.ENTER)
    test_require(s.game.coins==start_gold-seed_price(.Wheat_Seed) && s.game.inv[.Wheat_Seed]==start_stock+1,"native keyboard focus and Enter buy exactly one seed")
    rect:=trade_rect()
    row:=trade_row_rect(rect,0)
    gold:=s.game.coins
    stock:=s.game.inv[.Wheat_Seed]
    qa_click_screen(&s,{row.x+20,row.y+16})
    test_require(s.game.coins==gold-seed_price(.Wheat_Seed) && s.game.inv[.Wheat_Seed]==stock+1,"actual mouse row buys seed and pays exact quote")
    close:=trade_close_rect(rect)
    qa_click_screen(&s,{close.x+12,close.y+12})
    test_require(s.game.panel==.None,"mouse close works on shop")
    qa_press_key(&s,.M)
    test_require(s.game.panel==.Map,"M opens journal-map from normal input")
    qa_press_key(&s,.ESCAPE)
    badge:=guide_badge_rect(&s.game,f32(rl.GetScreenHeight()))
    qa_click_screen(&s,{badge.x+21,badge.y+14})
    test_require(s.game.panel==.Map && s.game.guide.show_help,"mouse Help badge opens guide without world action")
    fmt.println("QA_TEST_PASS")
}






