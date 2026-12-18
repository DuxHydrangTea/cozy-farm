package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Focus_Entry :: struct {target:Target, point:rl.Vector2, distance_sq:f32}
Focus_List :: struct {entries:[48]Focus_Entry,count:int}

focus_add :: proc(list:^Focus_List,g:^Game,t:Target,point:rl.Vector2,radius:f32) {
    if t.kind==.None || radius<=0 || list.count>=len(list.entries) {return}
    dist:=distance_sq(g.player,point)
    if !(dist>=0 && dist<=radius*radius) {return}
    i:=list.count
    for i>0 && list.entries[i-1].distance_sq>dist {
        list.entries[i]=list.entries[i-1]
        i-=1
    }
    list.entries[i]=Focus_Entry{t,point,dist}
    list.count+=1
}

focus_candidates :: proc(g:^Game)->Focus_List {
    if g.area==.Farm {return focus_farm_candidates(g)}
    return focus_town_candidates(g)
}

focus_select :: proc(s:^Session,delta:int) {
    list:=focus_candidates(&s.game)
    if list.count<1 {
        s.focus_active=false;s.focus_index=0;s.focus_last={}
        return
    }
    if !s.focus_active {
        s.focus_active=true
        s.focus_index=0
        if delta<0 {s.focus_index=list.count-1}
    } else {
        idx:=clamp(s.focus_index,0,list.count-1)
        for hit,i in list.entries[:list.count] {
            if hit.target==s.focus_last {idx=i;break}
        }
        s.focus_index=(idx+delta+list.count)%list.count
    }
    s.focus_last=list.entries[s.focus_index].target
}

focus_cancel :: proc(s:^Session) {
    s.focus_active=false;s.focus_index=0;s.focus_last={}
}

focus_choose :: proc(s:^Session)->Target {
    if !s.focus_active {return {}}
    list:=focus_candidates(&s.game)
    for hit in list.entries[:list.count] {
        if hit.target==s.focus_last {return hit.target}
    }
    return {}
}

focus_tick :: proc(s:^Session)->bool {
    if ui_back() {return focus_execute(s,.Close)}
    if frame_mouse_pressed(.LEFT) {
        r:=focus_art_rect(f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()))
        return focus_execute(s,focus_mouse_command(r,rl.GetMousePosition()))
    }
    if rl.IsKeyPressed(.TAB) {return focus_execute(s,.Previous if shift_held() else .Next)}
    if ui_left() || pad_press(.LEFT_TRIGGER_1) {return focus_execute(s,.Previous)}
    if ui_right() || pad_press(.RIGHT_TRIGGER_1) {return focus_execute(s,.Next)}
    if rl.IsKeyPressed(.E) || ui_accept() {return focus_execute(s,.Use)}
    return false
}

test_focus_assist_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.player=(plot_pos(0)+plot_pos(1))*0.5
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.TAB)
    test_require(s.focus_active && s.focus_last.kind==.Plot && s.focus_last.index==0,"Tab selects nearest in-reach plot, stable tie")
    test_require(s.game.inv==g.inv && s.game.plots==g.plots && s.game.clock==g.clock,"opening selector performs no farm action or time advance")
    qa_press_key(&s,.TAB)
    test_require(s.focus_last == Target{.Plot,1},"Tab cycles to second available plot")
    qa_press_key(&s,.ESCAPE)
    test_require(!s.focus_active && s.game.panel==.None && s.game.plots==g.plots,"Escape cancels without interacting")
    s.game.slot=1
    qa_press_key(&s,.TAB)
    qa_press_key(&s,.TAB)
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.LEFT_SHIFT),0,0,0}})
    qa_press_key(&s,.ENTER)
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.LEFT_SHIFT),0,0,0}})
    test_require(!s.focus_active && s.game.plots[0].crop==.None && s.game.plots[1].crop==.Wheat,"confirmed target alone receives selected seed even with Shift held")
    test_require(s.game.inv[.Wheat_Seed]==g.inv[.Wheat_Seed]-1,"exactly one seed moved")
    s.game.area=.Town;s.game.player={100,100}
    qa_press_key(&s,.TAB)
    test_require(!s.focus_active && profile_entry_status(SAVE_FILE,false)==.Missing,"empty reach stays in world and selection never saves")
    fmt.println("QA_TEST_PASS")
}

capture_focus_assist :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.player=(plot_pos(0)+plot_pos(1))*0.5;g.clock=155
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3.2}
    focus_select(&s,1)
    qa_render_panel(&s,"qa-focus-first.png")
    focus_select(&s,1)
    qa_render_panel(&s,"qa-focus-next.png")
    focus_cancel(&s)
    qa_render_panel(&s,"qa-focus-cancelled.png")
}
