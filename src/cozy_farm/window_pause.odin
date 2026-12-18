package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

WINDOW_PAUSE_VI_TITLE :: "ĐÃ TẠM DỪNG"
WINDOW_PAUSE_VI_RESUME :: "Enter / A hoặc nhấp chuột để tiếp tục"
WINDOW_PAUSE_VI_AWAY :: "Quay lại cửa sổ này trước"
WINDOW_PAUSE_VI_BODY :: "Rời cửa sổ: giờ và thao tác tạm dừng."

Window_Pause_State :: struct {blocked, focused:bool, resume_view:[2]i32}

// False means skip the whole current frame, including the frame consuming Resume.
// A button held across a focus change cannot apply a world action in that frame.
window_pause_update :: proc(state:^Window_Pause_State,enabled,focused,resume:bool)->bool {
    if !enabled {state^={focused=focused};return true}
    previously_focused:=state.focused
    state.focused=focused
    if !focused {state.blocked=true;state.resume_view={};return false}
    if !state.blocked {return true}
    if previously_focused && resume {state.blocked=false}
    return false
}

window_pause_guard :: proc(s:^Session,enabled,focused,resume:bool)->bool {
    was_blocked:=s.window_pause.blocked
    proceed:=window_pause_update(&s.window_pause,enabled,focused,resume)
    if !focused && s.rehome.consent.armed {care_rehome_disarm(s)}
    if !was_blocked && s.window_pause.blocked {
        // Destructive confirmations and pending capture are never carried across an app switch.
        backup_disarm(s)
        s.hotbar_scroll={}
        s.order_armed=false
        s.pantry_withdraw_review={}
        commit_cancel_intent(s)
        s.practice.pointer=0;s.practice.offer_pointer=0;s.practice.preview=false
        s.town_bench_pointer=0
        s.photo_requested=false
        s.studio.shot=false
    }
    return proceed
}

window_pause_accept :: proc(s:^Session)->bool {
    if rl.IsKeyDown(.W) || rl.IsKeyDown(.A) || rl.IsKeyDown(.S) || rl.IsKeyDown(.D) ||
       rl.IsKeyDown(.UP) || rl.IsKeyDown(.DOWN) || rl.IsKeyDown(.LEFT) || rl.IsKeyDown(.RIGHT) ||
       shift_held() || pad_hold(.RIGHT_TRIGGER_2) || pad_motion()!={0,0} {return false}
    return rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER) || pad_press(.RIGHT_FACE_DOWN) ||
        window_pause_shown_pointer(&s.window_pause,rl.IsMouseButtonPressed(.LEFT),rl.GetMousePosition(),
            rl.GetScreenWidth(),rl.GetScreenHeight())
}

window_pause_rect :: proc(w,h:i32)->rl.Rectangle {
    return {f32((w-580)/2),f32((h-208)/2),580,208}
}

window_pause_resume_rect :: proc(box:rl.Rectangle)->rl.Rectangle {
    return {box.x+34,box.y+131,512,47}
}

window_pause_shown_pointer :: proc(state:^Window_Pause_State,pressed:bool,point:rl.Vector2,w,h:i32)->bool {
    return state.blocked && state.focused && state.resume_view==[2]i32{w,h} &&
        window_pause_pointer_accept(pressed,point,w,h)
}

window_pause_pointer_accept :: proc(pressed:bool,point:rl.Vector2,w,h:i32)->bool {
    return pressed && w>0 && h>0 &&
        rl.CheckCollisionPointRec(point,window_pause_resume_rect(window_pause_rect(w,h)))
}

window_pause_draw :: proc(s:^Session) {
    if !s.window_pause.blocked {return}
    w,h:=rl.GetScreenWidth(),rl.GetScreenHeight()
    box:=window_pause_rect(w,h)
    x,y:=i32(box.x),i32(box.y)
    vi,contrast:=s.game.vi_ui,s.game.high_contrast
    paper,ink:=options_palette(contrast)
    detail:=ink if contrast else BAG_DEEP
    rl.DrawRectangle(0,0,w,h,{22,30,23,170})
    art_round(box.x,box.y,box.width,box.height,0.12,paper)
    locale_ui_text(vi,"FARM PAUSED",WINDOW_PAUSE_VI_TITLE,x+34,y+23,27,ink)
    locale_ui_text(vi,"The game lost focus. Farm, time and inputs are paused.",WINDOW_PAUSE_VI_BODY,x+34,y+73,16,detail)
    if s.real_frame_dt>0 {
        label:=idle_pacer_mode_label(s.pacer_idle,vi)
        if vi {vi_draw(label,x+34,y+99,14,detail)}
        else {rl.DrawText(fmt.ctprintf("%s",label),x+34,y+99,14,detail)}
    }
    b:=window_pause_resume_rect(box)
    if s.window_pause.focused {
        s.window_pause.resume_view={w,h}
        fill,chip_ink:=options_row_palette(true,contrast)
        art_round(b.x,b.y,b.width,b.height,0.24,fill)
        art_line(b.x+12,b.y+18,b.x+18,b.y+23,2,chip_ink)
        art_line(b.x+18,b.y+23,b.x+12,b.y+28,2,chip_ink)
        locale_ui_text(vi,"Enter / A or click to continue",WINDOW_PAUSE_VI_RESUME,x+65,y+141,18,chip_ink)
    } else {
        fill,chip_ink:=options_row_palette(true,contrast)
        // Outline and the literal X signal that Resume is not actionable.
        // Keep fill stable across focus so this critical prompt cannot flash.
        art_round(b.x,b.y,b.width,b.height,0.24,fill)
        art_round(b.x+2,b.y+2,b.width-4,b.height-4,0.24,chip_ink)
        art_round(b.x+4,b.y+4,b.width-8,b.height-8,0.24,fill)
        locale_ui_text(vi,"[X] Return to this window first","[X] "+WINDOW_PAUSE_VI_AWAY,x+50,y+141,18,chip_ink)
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
