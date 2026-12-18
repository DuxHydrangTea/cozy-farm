package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

panel_calendar_plot :: proc(g:^Game,index:int)->int {
    crop:=Crop(clamp(index+1,1,int(Crop.Moon_Plum)))
    best:=-1; growth:=f32(-1)
    for i in 0..<plot_capacity(g.level) {
        cell:=g.plots[i]
        if cell.crop==crop && cell.growth>growth {best=i;growth=cell.growth}
    }
    return best
}
panel_pin_route :: proc(s:^Session)->Quest_Milestone_Route {
    #partial switch s.game.panel {
    case .Orders: return {pin=.Market,plot=-1}
    case .Pantry: return {pin=.Kitchen,plot=-1}
    case .Calendar: return {pin=.Field,plot=panel_calendar_plot(&s.game,s.calendar_index)}
    case .Animal_Care:
        b:=Beast(clamp(s.care_index,0,4)+1)
        return {pin=.Hive if b==.Bee else .Pens,beast=b,plot=-1}
    case: return {}
    }
}
panel_pin_matches :: proc(g:^Game,r:Quest_Milestone_Route)->bool {
    if r.pin==.None || g.guide.pin!=r.pin {return false}
    if r.pin==.Pens {return g.guide.roadmap_pin.beast==r.beast}
    if r.pin==.Field && r.plot>=0 {return g.guide.roadmap_pin.plot==r.plot}
    return true
}
panel_pin_apply :: proc(s:^Session)->bool {
    route:=panel_pin_route(s)
    if route.pin==.None {return false}
    quest_pin_roadmap(&s.game,route)
    s.walk_pin=.None
    s.walk_path={}
    tell(&s.game,map_travel_notice(.Pin_Updated,s.game.vi_ui,pad_hint_ready()))
    return true
}
panel_pin_reserve_close :: proc(panel:Panel)->bool {
    return panel==.Calendar || panel==.Animal_Care
}
panel_pin_rect :: proc(r:rl.Rectangle,reserve_close:=false)->rl.Rectangle {
    inset:=f32(218 if reserve_close else 175)
    return {r.x+r.width-inset,r.y+20,149,32}
}
panel_pin_current_rect :: proc(s:^Session)->rl.Rectangle {
    #partial switch s.game.panel {
    case .Orders: return order_rect()
    case .Pantry: return pantry_panel_rect()
    case .Calendar: return calendar_window()
    case .Animal_Care: return care_rect()
    case: return {}
    }
}
panel_pin_handle :: proc(s:^Session)->bool {
    if panel_pin_route(s).pin==.None {return false}
    clicked:=frame_mouse_pressed(.LEFT) &&
        rl.CheckCollisionPointRec(rl.GetMousePosition(),panel_pin_rect(panel_pin_current_rect(s),panel_pin_reserve_close(s.game.panel)))
    if !rl.IsKeyPressed(.P) && !clicked && !pad_press(READ_PANEL_PAD_MOD) {return false}
    // A pin is navigation only. In Courier this consumes the whole frame,
    // including an overlapping A/click, and clears any prior delivery arm.
    if s.game.panel==.Orders {s.order_armed=false}
    return panel_pin_apply(s)
}
panel_pin_draw :: proc(s:^Session,panel:rl.Rectangle) {
    route:=panel_pin_route(s)
    if route.pin==.None {return}
    b:=panel_pin_rect(panel,panel_pin_reserve_close(s.game.panel))
    active:=panel_pin_matches(&s.game,route)
    ink,fill:=map_pin_palette(active,s.game.high_contrast)
    rl.DrawRectangleRounded(b,0.35,7,fill)
    panel_pin_mark(b.x+17,b.y+16,19,active,s.game.high_contrast)
    en,vi:=map_pin_action_caption(active)
    if !active && pad_hint_ready() {en,vi="LT: Pin on Map","LT: Ghim"}
    locale_ui_text(s.game.vi_ui,en,vi,i32(b.x)+34,i32(b.y)+7,14,ink)
}

test_panel_pins_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.day=2;g.level=2;g.clock=505
    g.plots[0]={.Wheat,0.45,false};g.plots[1]={.Wheat,1,false}
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.G)
    qa_press_key(&s,.P)
    p,_,ok:=quest_waypoint_target(&s.game)
    test_require(s.game.panel==.Orders && s.game.guide.pin==.Market && ok && p==GATE_FARM,
        "Courier pin routes through Farm gateway without delivering")
    qa_press_key(&s,.ESCAPE)
    qa_press_key(&s,.J)
    b:=panel_pin_rect(panel_pin_current_rect(&s))
    qa_click_screen(&s,{b.x+b.width*0.5,b.y+b.height*0.5})
    p,_,ok=quest_waypoint_target(&s.game)
    test_require(s.game.panel==.Pantry && s.game.guide.pin==.Kitchen && ok && p==PROCESS_POS,
        "mouse pin in Pantry selects actual Workshop")
    qa_press_key(&s,.ESCAPE)
    qa_press_key(&s,.Y)
    qa_press_key(&s,.DOWN)
    qa_press_key(&s,.P)
    p,_,ok=quest_waypoint_target(&s.game)
    test_require(s.game.guide.pin==.Pens && s.game.guide.roadmap_pin.beast==.Duck && ok && p==pen_pos(.Duck),
        "Care pin matches selected Duck enclosure")
    qa_press_key(&s,.ESCAPE)
    qa_press_key(&s,.C)
    qa_press_key(&s,.P)
    p,_,ok=quest_waypoint_target(&s.game)
    test_require(s.game.guide.pin==.Field && s.game.guide.roadmap_pin.plot==1 && ok && p==plot_pos(1),
        "Calendar pins most advanced existing crop of the selected type")
    test_require(s.game.inv==g.inv && s.game.plots==g.plots && s.game.coins==g.coins && !s.walk_line &&
        profile_entry_status(SAVE_FILE,false)==.Missing,"pinning never automatically walks, sells or saves")
    test_read_panel_controller()
    fmt.println("QA_TEST_PASS")
}

capture_panel_pins :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.level=3;g.day=6;g.clock=179
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=2.2}
    s.game.panel=.Orders
    _=panel_pin_apply(&s)
    qa_render_panel(&s,"qa-pin-orders.png")
    s.game.panel=.Animal_Care;s.care_index=1
    _=panel_pin_apply(&s)
    qa_render_panel(&s,"qa-pin-care.png")
    s.game.panel=.Pantry
    _=panel_pin_apply(&s)
    qa_render_panel(&s,"qa-pin-pantry.png")
    pad_enabled,pad_mock,pad_last_hint=true,true,true
    pad_frame={connected=true}
    s.game.guide={}
    s.game.panel=.Calendar
    qa_render_panel(&s,"qa-pin-calendar-controller.png")
    s.game.panel=.Animal_Care;s.game.vi_ui=true;s.game.high_contrast=true
    qa_render_panel(&s,"qa-pin-care-controller-vi.png")
    s.game.panel=.Pantry
    qa_render_panel(&s,"qa-pin-pantry-controller-vi.png")
}
