package cozy_farm_runtime

import rl "vendor:raylib"

// Raylib's native edge is valid, but its absolute coordinate refers to the
// last displayed GUI, not the frame where the window geometry changes.
@(private="package") frame_pointer_guard:bool
frame_mouse_pressed :: proc(button:rl.MouseButton)->bool {
    return !frame_pointer_guard && rl.IsMouseButtonPressed(button)
}

Presented_NPCs :: struct {points:[len(QUEST_NPCS)]rl.Vector2, day:int, known:bool}

record_presented_npcs :: proc(s:^Session)->(sample:Presented_NPCs) {
    g:=&s.game
    if g.area!=.Town || g.panel!=.None || s.focus_active || s.fade>0 ||
        s.window_pause.blocked {return}
    for _,i in QUEST_NPCS {sample.points[i]=npc_position(g,i)}
    sample.day=g.day
    sample.known=true
    return
}

presented_npc_points :: proc(sample:^Presented_NPCs,g:^Game)->^[len(QUEST_NPCS)]rl.Vector2 {
    return &sample.points if sample.known && g.area==.Town && sample.day==g.day else nil
}

begin_area_transition :: proc(s:^Session) {
    s.photo_requested=false
    if s.reduced_motion {
        s.fade=0
        perform_area_transition(s)
    } else {s.fade=0.48;s.swapped=false}
}

perform_area_transition :: proc(s:^Session) {
    g:=&s.game
    before:=log_probe(g)
    swap_area(g)
    fx_reset(s)
    s.walk_path={}
    s.walk_pin=.None
    clear_presented_world(s)
    log_change(s,before,.Travel)
    town_welcome_arrival(s,before.area,pad_hint_ready())
    s.camera=fit_camera(g.player,g.player,1,s.overview,s.reduced_motion)
    s.swapped=true
}

progress_replacement_frame :: proc(s:^Session) {
    trade_view.buyback={}
    fx_reset(s)
    clear_presented_world(s)
}

clear_presented_world :: proc(s:^Session) {
    s.presented_npcs={}
    s.presented_hud={}
    s.photo_requested=false
}
