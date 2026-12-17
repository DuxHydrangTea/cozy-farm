package cozy_farm

import "core:fmt"
import rl "vendor:raylib"

WINDOW_PAUSE_VI_TITLE :: "ĐÃ TẠM DỪNG"
WINDOW_PAUSE_VI_RESUME :: "Enter / A hoặc nhấp chuột để tiếp tục"
WINDOW_PAUSE_VI_AWAY :: "Quay lại cửa sổ này trước"
WINDOW_PAUSE_VI_BODY :: "Rời cửa sổ: giờ và thao tác tạm dừng."

Window_Pause_State :: struct {blocked, focused:bool}

// False means skip the whole current frame, including the frame consuming Resume.
// A button held across a focus change cannot apply a world action in that frame.
window_pause_update :: proc(state:^Window_Pause_State,enabled,focused,resume:bool)->bool {
    if !enabled {state^={focused=focused};return true}
    previously_focused:=state.focused
    state.focused=focused
    if !focused {state.blocked=true;return false}
    if !state.blocked {return true}
    if previously_focused && resume {state.blocked=false}
    return false
}

window_pause_guard :: proc(s:^Session,enabled,focused,resume:bool)->bool {
    was_blocked:=s.window_pause.blocked
    proceed:=window_pause_update(&s.window_pause,enabled,focused,resume)
    if !was_blocked && s.window_pause.blocked {
        // Destructive confirmations and pending capture are never carried across an app switch.
        s.backup_until=0
        s.order_armed=false
        s.photo_requested=false
        s.studio.shot=false
    }
    return proceed
}

window_pause_accept :: proc()->bool {
    if rl.IsKeyDown(.W) || rl.IsKeyDown(.A) || rl.IsKeyDown(.S) || rl.IsKeyDown(.D) ||
       rl.IsKeyDown(.UP) || rl.IsKeyDown(.DOWN) || rl.IsKeyDown(.LEFT) || rl.IsKeyDown(.RIGHT) ||
       shift_held() || pad_hold(.RIGHT_TRIGGER_2) || pad_motion()!={0,0} {return false}
    return rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER) ||
        rl.IsMouseButtonPressed(.LEFT) || pad_press(.RIGHT_FACE_DOWN)
}

window_pause_rect :: proc(w,h:i32)->rl.Rectangle {
    return {f32((w-580)/2),f32((h-208)/2),580,208}
}

window_pause_draw :: proc(s:^Session) {
    if !s.window_pause.blocked {return}
    w,h:=rl.GetScreenWidth(),rl.GetScreenHeight()
    box:=window_pause_rect(w,h)
    x,y:=i32(box.x),i32(box.y)
    vi:=s.game.vi_ui
    rl.DrawRectangle(0,0,w,h,{22,30,23,170})
    rl.DrawRectangleRounded(box,0.12,10,BAG_CREAM)
    locale_ui_text(vi,"FARM PAUSED",WINDOW_PAUSE_VI_TITLE,x+34,y+23,27,BAG_INK)
    locale_ui_text(vi,"The game lost focus. Farm, time and inputs are paused.",WINDOW_PAUSE_VI_BODY,x+34,y+73,16,BAG_DEEP)
    if s.real_frame_dt>0 {
        label:=idle_pacer_mode_label(s.pacer_idle,vi)
        if vi {vi_draw(label,x+34,y+99,14,BAG_DEEP)}
        else {rl.DrawText(fmt.ctprintf("%s",label),x+34,y+99,14,BAG_DEEP)}
    }
    rl.DrawRectangleRounded({f32(x+34),f32(y+131),512,47},0.24,10,BAG_DEEP)
    if s.window_pause.focused {
        locale_ui_text(vi,"Enter / A or click to continue",WINDOW_PAUSE_VI_RESUME,x+52,y+141,18,BAG_CREAM)
    } else {
        locale_ui_text(vi,"Return to this window first",WINDOW_PAUSE_VI_AWAY,x+52,y+141,18,BAG_CREAM)
    }
}

test_window_pause :: proc() {
    test_window_pause_farm()
    test_window_pause_trade()
    test_window_pause_guide()
    test_window_pause_save()
    test_window_pause_layout()
    g:=new_game();g.clock=319;g.coins=33;g.inv[.Wheat]=4
    s:=Session{game=g,elapsed=15,backup_until=19,order_armed=true,photo_requested=true}
    test_require(window_pause_guard(&s,true,true,false) && !s.window_pause.blocked,"normal focus allows live play")
    test_require(!window_pause_guard(&s,true,false,true) && s.window_pause.blocked,"focus loss immediately blocks even with accept input")
    test_require(!s.order_armed && s.backup_until==0 && !s.photo_requested,"loss disarms old confirmations and pending screenshots")
    test_require(!window_pause_guard(&s,true,true,true) && s.window_pause.blocked,"regaining focus consumes its stale activation")
    test_require(!window_pause_guard(&s,true,true,false) && s.window_pause.blocked,"focused window remains paused until deliberate action")
    test_require(!window_pause_guard(&s,true,true,true) && !s.window_pause.blocked,"deliberate resume consumes input frame without playing")
    test_require(window_pause_guard(&s,true,true,false),"next focused frame plays")
    test_require(s.game.clock==319 && s.game.inv==g.inv && s.game.coins==33 && s.elapsed==15,"guard itself cannot run simulation or mutate resources")
    test_require(window_pause_guard(&s,false,false,false) && !s.window_pause.blocked,"explicit bypass disables background pause")
    fmt.println("QA_TEST_PASS")
}

capture_window_pause :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.clock=259
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3.4}
    _=window_pause_guard(&s,true,false,false)
    qa_render_panel(&s,"qa-window-away.png")
    _=window_pause_guard(&s,true,true,false)
    qa_render_panel(&s,"qa-window-ready.png")
    _=window_pause_guard(&s,true,true,true)
    qa_render_panel(&s,"qa-window-resumed.png")
}
