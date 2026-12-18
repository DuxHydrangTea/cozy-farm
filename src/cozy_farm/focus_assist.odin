package cozy_farm_runtime

import "core:fmt"
import "core:testing"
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

Focus_Key_Edges :: struct {back,tab,reverse_tab,key_previous,key_next,pad_previous,pad_next,use:bool}

focus_key_command :: proc(edges:Focus_Key_Edges)->Focus_Command {
    if edges.back {return .Close}
    previous:=edges.key_previous || edges.pad_previous || (edges.tab && edges.reverse_tab)
    next:=edges.key_next || edges.pad_next || (edges.tab && !edges.reverse_tab)
    if previous && next {return .None}
    if previous {return .Previous}
    if next {return .Next}
    if edges.use {return .Use}
    return .None
}

focus_tick :: proc(s:^Session)->bool {
    if ui_back() {return focus_execute(s,.Close)}
    if frame_mouse_pressed(.LEFT) {
        r:=focus_art_rect(f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()))
        return focus_execute(s,focus_mouse_command(r,rl.GetMousePosition()))
    }
    command:=focus_key_command({
        tab=rl.IsKeyPressed(.TAB),reverse_tab=shift_held(),
        key_previous=rl.IsKeyPressed(.LEFT),key_next=rl.IsKeyPressed(.RIGHT),
        pad_previous=pad_press(.LEFT_FACE_LEFT) || pad_press(.LEFT_TRIGGER_1),
        pad_next=pad_press(.LEFT_FACE_RIGHT) || pad_press(.RIGHT_TRIGGER_1),
        use=rl.IsKeyPressed(.E) || ui_accept(),
    })
    return focus_execute(s,command)
}

// root-odin-test: focus_opposed_input_test
focus_opposed_input_test :: proc(t:^testing.T) {
    g:=new_game();g.demo_mode=true;g.player=(plot_pos(0)+plot_pos(1))*0.5;g.slot=1;g.clock=167
    s:=Session{game=g}
    focus_select(&s,1)
    first:=s.focus_last
    keyboard:=focus_key_command({key_previous=true,key_next=true,use=true})
    mixed:=focus_key_command({key_previous=true,pad_next=true,use=true})
    pad:=focus_key_command({pad_previous=true,pad_next=true,use=true})
    testing.expect(t,first==Target{.Plot,0} && keyboard==.None && mixed==.None && pad==.None &&
        focus_key_command({tab=true,reverse_tab=true,pad_next=true})==.None &&
        focus_key_command({back=true,pad_previous=true,pad_next=true,use=true})==.Close)
    _=focus_execute(&s,keyboard);_=focus_execute(&s,mixed);_=focus_execute(&s,pad)
    testing.expect(t,s.focus_active && s.focus_last==first && s.game.inv==g.inv &&
        s.game.plots==g.plots && s.game.clock==g.clock,
        "opposed input neither moves selection nor confirms a planted plot")
    _=focus_execute(&s,focus_key_command({key_next=true,pad_next=true}))
    testing.expect(t,s.focus_last==Target{.Plot,1} && s.game.plots==g.plots,
        "same direction across devices advances one position only")
    _=focus_execute(&s,focus_key_command({use=true}))
    testing.expect(t,!s.focus_active && s.game.plots[0].crop==.None && s.game.plots[1].crop==.Wheat &&
        s.game.inv[.Wheat_Seed]==g.inv[.Wheat_Seed]-1 && s.game.clock==g.clock,
        "a fresh use acts once on the selected plot without advancing time")
}

test_focus_assist_ui :: proc(o:Options) {
    init_screen(o,true,o.qa_render_hidden)
    defer rl.CloseWindow()
    if o.qa_render_hidden {
        test_require(qa_window_is_hidden(),"isolated focus QA requires a hidden, unfocused viewport")
        fmt.println("QA_HIDDEN_WINDOW_CONFIRMED")
    }
    g:=new_game();g.player=(plot_pos(0)+plot_pos(1))*0.5
    g.demo_mode=o.qa_render_hidden
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.TAB)
    test_require(s.focus_active && s.focus_last.kind==.Plot && s.focus_last.index==0,"Tab selects nearest in-reach plot, stable tie")
    test_require(s.game.inv==g.inv && s.game.plots==g.plots && s.game.clock==g.clock,"opening selector performs no farm action or time advance")
    modal_keys(&s,.LEFT,.RIGHT)
    test_require(s.focus_last==Target{.Plot,0} && s.game.plots==g.plots,
        "opposed keyboard directions leave the selector on the current crop")
    pad_mock=true;pad_enabled=true
    pad_frame=Controller_Frame{connected=true}
    pad_frame.pressed[.RIGHT_TRIGGER_1]=true
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.LEFT),0,0,0}})
    qa_tick(&s,0.017)
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.LEFT),0,0,0}})
    pad_mock=false;pad_frame={}
    test_require(s.focus_last==Target{.Plot,0} && s.game.plots==g.plots,
        "mixed controller and keyboard directions cancel on the same frame")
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
    if o.qa_render_hidden {test_require(qa_window_is_hidden(),"focus QA stayed hidden and unfocused")}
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
