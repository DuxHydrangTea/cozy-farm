package cozy_farm_runtime

import rl "vendor:raylib"

Persistence_Command :: enum {None,Save,Export,Restore,Reload,Conflict}
PERSISTENCE_KEYS :: [4]rl.KeyboardKey{.F5,.F6,.F8,.F9}

persistence_select :: proc(pressed,held:[4]bool)->Persistence_Command {
    chosen:=Persistence_Command.None
    active:=0
    for edge,i in pressed {
        if edge {chosen=Persistence_Command(i+1)}
        if edge || held[i] {active+=1}
    }
    if chosen!=.None && active>1 {return .Conflict}
    return chosen
}
persistence_frame :: proc()->Persistence_Command {
    pressed,held:[4]bool
    for key,i in PERSISTENCE_KEYS {pressed[i]=rl.IsKeyPressed(key);held[i]=rl.IsKeyDown(key)}
    return persistence_select(pressed,held)
}

transient_frame :: proc(s:^Session,dt:f32) {
    if !(dt>0 && dt<1e8) {return}
    fx_step(s,dt)
    s.game.notice_t=max(0,s.game.notice_t-dt)
    pause_window_notice_step(s,dt)
}

Capture_Viewport :: struct {w,h,rw,rh:i32}
Capture_Frame_State :: struct {latest:Capture_Viewport,seen,changed:bool}

capture_current_viewport :: proc()->Capture_Viewport {
    return {rl.GetScreenWidth(),rl.GetScreenHeight(),rl.GetRenderWidth(),rl.GetRenderHeight()}
}
capture_stable_frame :: proc(state:^Capture_Frame_State,v:Capture_Viewport,blocked,minimized:bool)->bool {
    if blocked || minimized {state.seen=false;return false}
    fresh:=photo_drawable(v.w,v.h,v.rw,v.rh,false)
    same:=!state.seen || state.latest==v
    state.latest=v;state.seen=fresh
    return fresh && same && !state.changed
}
capture_window_toggle :: proc(s:^Session)->bool {
    if !rl.IsWindowState({.BORDERLESS_WINDOWED_MODE}) {
        w,h:=borderless_display_units()
        if !borderless_layout_allowed(false,w,h) {
            tell(&s.game,borderless_refused_copy(s.game.vi_ui))
            pause_window_record_outcome(s,false)
            return false
        }
    }
    s.capture.changed=true
    pause_window_record_outcome(s,true)
    rl.ToggleBorderlessWindowed()
    return true
}

capture_draw_ready :: proc(s:^Session)->bool {
    minimized:=rl.IsWindowMinimized()
    if s.window_pause.blocked || minimized {s.photo_requested=false;s.studio.shot=false}
    return capture_stable_frame(&s.capture,capture_current_viewport(),s.window_pause.blocked,minimized)
}

frame_skip_minimized_scene :: proc(blocked,minimized:bool)->bool {
    return blocked && minimized
}
frame_pacer_poll_hidden :: proc(p:^Frame_Pacer) {
    // EndDrawing normally polls and throttles. Perform both pieces without a
    // graphics scene or swap when no drawable view is reachable.
    rl.PollInputEvents()
    if p.native {frame_pacer_finish(p)}
    else {rl.WaitTime(p.period)}
}
