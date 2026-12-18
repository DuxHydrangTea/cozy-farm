package cozy_farm_runtime

import rl "vendor:raylib"

FRAME_PACER_PERIOD :: f64(1.0/60.0)
FRAME_PACER_IDLE_PERIOD :: f64(1.0/30.0)

Frame_Pacer :: struct {
    timer:Frame_Wait_Timer,
    requested,native,idle:bool,
    current,previous,deadline,period:f64,
}

frame_delta_clamped :: proc(previous,current:f64)->f32 {
    return min(frame_measured(current-previous,FRAME_PACER_PERIOD),0.1)
}

// Validate both clock backends identically; only simulation is capped.
frame_measured :: proc(delta,nominal:f64)->f32 {
    if !(delta>0 && delta<1e8) {return f32(nominal)}
    return f32(delta)
}

frame_pacer_open :: proc(requested:bool)->Frame_Pacer {
    p:=Frame_Pacer{requested=requested,period=FRAME_PACER_PERIOD}
    if !requested {return p}
    p.timer=frame_wait_open()
    p.native=frame_wait_ready(p.timer)
    if p.native {rl.SetTargetFPS(0)}
    else {rl.SetTargetFPS(60)}
    return p
}

frame_pacer_idle_requested :: proc(focused,pause_enabled,qa:bool)->bool {
    return !focused && pause_enabled && !qa
}

frame_pacer_rate_changed :: proc(p:^Frame_Pacer,idle:bool)->bool {
    if !p.requested || p.idle==idle {return false}
    p.idle=idle
    p.period=FRAME_PACER_IDLE_PERIOD if idle else FRAME_PACER_PERIOD
    p.current=0;p.previous=0;p.deadline=0
    return true
}

frame_pacer_set_idle :: proc(p:^Frame_Pacer,idle:bool) {
    if frame_pacer_rate_changed(p,idle) && !p.native {
        rl.SetTargetFPS(30 if p.idle else 60)
    }
}

frame_pacer_frame :: proc(p:^Frame_Pacer)->f32 {
    if !p.native {return frame_measured(f64(rl.GetFrameTime()),p.period)}
    p.current=rl.GetTime()
    dt:=f32(p.period)
    if p.previous>0 {dt=frame_measured(p.current-p.previous,p.period)}
    p.previous=p.current
    if p.deadline<=0 {p.deadline=p.current+p.period}
    return dt
}

frame_pacer_finish :: proc(p:^Frame_Pacer) {
    if !p.native {return}
    now:=rl.GetTime()
    delay,next:=frame_deadline_plan(p.deadline,now,p.period)
    p.deadline=next
    if delay>0 && !frame_wait_for(p.timer,delay) {
        // An unsupported or interrupted backend must not leave the app uncapped.
        frame_wait_close(&p.timer)
        p.native=false
        p.deadline=0
        rl.SetTargetFPS(30 if p.idle else 60)
    }
}
frame_pacer_close :: proc(p:^Frame_Pacer) {
    frame_wait_close(&p.timer)
    p.native=false
}
frame_pacer_backend :: proc(p:^Frame_Pacer)->cstring {
    if p.native {return "win32-highres"}
    if p.requested {return "raylib-cap"}
    return "uncapped"
}
