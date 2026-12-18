package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Focus_Command :: enum {None,Previous,Next,Use,Close}

focus_action_preview :: proc(g:^Game,t:Target)->cstring {
    if g.area==.Farm {return focus_farm_action(g,t)}
    return focus_town_action(g,t)
}

focus_execute :: proc(s:^Session,command:Focus_Command)->bool {
    if !s.focus_active {return false}
    switch command {
    case .None: return false
    case .Previous: focus_select(s,-1)
    case .Next: focus_select(s,1)
    case .Close: focus_cancel(s)
    case .Use:
        chosen:=focus_choose(s)
        focus_cancel(s)
        if chosen.kind==.None {
            tell(&s.game,focus_stale_notice(s.game.vi_ui))
            return false
        }
        return apply_target(s,chosen,true)
    }
    return false
}
focus_mouse_command :: proc(r:rl.Rectangle,p:rl.Vector2)->Focus_Command {
    for i in 0..<4 {
        if rl.CheckCollisionPointRec(p,focus_art_button(r,i)) {return Focus_Command(i+1)}
    }
    return .None
}

test_focus_precision_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.player=(plot_pos(0)+plot_pos(1))*0.5;g.slot=1
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.TAB)
    test_require(s.focus_active && s.focus_last==Target{.Plot,0},"first focus card selects nearest plot")
    qa_click_world(&s,plot_pos(0))
    test_require(s.focus_active && s.game.plots==g.plots,"clicking the world cannot bypass focused action")
    card:=focus_art_rect(f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()))
    b:=focus_art_button(card,1)
    qa_click_screen(&s,{b.x+b.width/2,b.y+b.height/2})
    test_require(s.focus_last==Target{.Plot,1} && s.game.plots==g.plots,"click Next changes only selection")
    use:=focus_art_button(card,2)
    qa_click_screen(&s,{use.x+use.width/2,use.y+use.height/2})
    test_require(!s.focus_active && s.game.plots[0].crop==.None && s.game.plots[1].crop==.Wheat &&
        s.game.inv[.Wheat_Seed]==g.inv[.Wheat_Seed]-1,"click Use acts on only the selected plot")
    qa_press_key(&s,.TAB)
    close:=focus_art_button(card,3)
    qa_click_screen(&s,{close.x+close.width/2,close.y+close.height/2})
    test_require(!s.focus_active && s.game.plots[1].crop==.Wheat,"click Close cancels without acting again")
    s.game.demo_mode=true
    s.game.player=plot_pos(1)
    s.camera=fit_camera(s.game.player,s.game.player,1)
    s.game.plots[1]={crop=.Wheat,growth=1};s.game.inv[.Wheat]=INV_LIMIT
    qa_press_key(&s,.E)
    test_require(s.game.plots[1].growth==1 && s.game.inv[.Wheat]==INV_LIMIT,
        "real E preserves a ripe crop when the matching stack is full")
    qa_click_world(&s,plot_pos(1))
    test_require(s.game.plots[1].growth==1 && s.game.inv[.Wheat]==INV_LIMIT,
        "real mouse harvest also preserves a crop at capacity")
    s.game.inv[.Wheat]-=1
    qa_press_key(&s,.E)
    test_require(s.game.plots[1].crop==.None && s.game.inv[.Wheat]==INV_LIMIT,
        "freeing precisely one place lets E harvest again")
    test_require(profile_entry_status(SAVE_FILE,false)==.Missing,"focus controls never save progress")
    fmt.println("QA_TEST_PASS")
}

capture_focus_precision :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.player=(plot_pos(0)+plot_pos(1))*0.5;g.clock=155;g.slot=1
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3.2}
    p:=rl.GetWorldToScreen2D(plot_pos(0),s.camera)
    rl.PlayAutomationEvent({type=QA_MOUSE_POS,params={i32(p.x),i32(p.y),0,0}})
    focus_select(&s,1);focus_select(&s,1)
    qa_render_panel(&s,"qa-focus-precision-single.png")
    focus_cancel(&s)
    // Hidden-window polling may restore the host's real pointer between
    // frames at some viewport sizes. Reapply the synthetic hover before each
    // draw so the ordinary pointer marker, not the keyboard fallback, is tested.
    for _ in 0..<12 {
        if rl.WindowShouldClose() {return}
        rl.PlayAutomationEvent({type=QA_MOUSE_POS,params={i32(p.x),i32(p.y),0,0}})
        draw_frame(&s)
    }
    qa_write_png("qa-focus-precision-off.png")
    s.game.clock=DUSK-10;s.game.player=plot_pos(0)
    s.game.plots[0]={crop=.Wheat,growth=0.3};s.game.inv[.Fertilizer]=1;s.game.tool_pin=.Fertilizer
    focus_select(&s,1)
    qa_render_panel(&s,"qa-focus-fertilizer-eta.png")
    s.game.vi_ui=true
    s.game.clock=DUSK-50
    qa_render_panel(&s,"qa-focus-fertilizer-today-vi.png")
    s.game.inv[.Fertilizer]=0
    qa_render_panel(&s,"qa-focus-fertilizer-unavailable-vi.png")
    focus_cancel(&s)
    s.game.player=pen_pos(.Duck)
    s.game.level=1;s.game.animals[0]={kind=.Duck,progress=0.9999}
    s.game.tool_pin=.None;s.game.clock=DUSK
    s.camera=fit_camera(s.game.player,s.game.player,1)
    focus_select(&s,1)
    qa_render_panel(&s,"qa-focus-residue-vi.png")
}
