package cozy_farm_runtime
import rl "vendor:raylib"

HUD_TOOLBAR_WIDTH :: f32(465)
HUD_TOOLBAR_SLOT_W :: f32(49)

hud_hotbar_left :: proc(w:f32) -> f32 {return (w-HUD_TOOLBAR_WIDTH)*0.5}
hud_hotbar_slot :: proc(w,h:f32,i:int) -> rl.Rectangle {
    return {hud_hotbar_left(w)+12+f32(i)*HUD_TOOLBAR_SLOT_W,hud_bottom_top(h)+9,44,38}
}
hud_save_status_rect :: proc(g:^Game)->rl.Rectangle {return save_feedback_badge_bounds(g)}
hud_intercepts :: proc(g:^Game,p:rl.Vector2,shown_notice:^rl.Rectangle=nil) -> bool {
    w,h:=f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight())
    left:=hud_hotbar_left(w);top:=hud_bottom_top(h)
    if rl.CheckCollisionPointRec(p,{left,top,HUD_TOOLBAR_WIDTH,h-top-16}) {return true}
    if rl.CheckCollisionPointRec(p,{16,16,258,87}) || rl.CheckCollisionPointRec(p,{w-231,16,215,87}) {return true}
    chip:=hud_profile_rect(g)
    if chip.width>0 && rl.CheckCollisionPointRec(p,chip) {return true}
    if g.area==.Farm && rl.CheckCollisionPointRec(p,{(w-342)/2,16,342,47}) {return true}
    status:=hud_save_status_rect(g)
    if status.width>0 && rl.CheckCollisionPointRec(p,status) {return true}
    notice:=shown_notice^ if shown_notice!=nil else hud_active_notice_rect(g,w,h)
    if notice.width>0 && notice.height>0 && rl.CheckCollisionPointRec(p,notice) {return true}
    if rl.CheckCollisionPointRec(p,hud_action_strip(w,h)) || rl.CheckCollisionPointRec(p,guide_badge_rect(g,h)) {return true}
    return false
}
hud_consumes_click :: proc(g:^Game,p:rl.Vector2,shown_notice:^rl.Rectangle=nil) -> bool {
    w,h:=f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight())
    if g.panel==.None && rl.CheckCollisionPointRec(p,guide_badge_rect(g,h)) {
        _,_,pinned:=quest_waypoint_target(g)
        if pinned {quest_open_map(g)} else {quest_open_help(g)}
        return true
    }
    for i in 0..<len(TOOL_ITEMS) {
        if rl.CheckCollisionPointRec(p,hud_hotbar_slot(w,h,i)) {
            g.slot=i;g.tool_pin=.None;return true
        }
    }
    return hud_intercepts(g,p,shown_notice)
}
world_pointer_ok :: proc(camera:rl.Camera2D,p:rl.Vector2,w,h:f32)->bool {
    return p.x>=0 && p.y>=0 && p.x<w && p.y<h && draw_view(camera,w,h).valid
}

inspect_world_pointer :: proc(g:^Game,camera:rl.Camera2D,screen:rl.Vector2,npcs:^[len(QUEST_NPCS)]rl.Vector2=nil,shown_notice:^rl.Rectangle=nil) -> (Target,rl.Vector2,bool) {
    if g.panel!=.None || !world_pointer_ok(camera,screen,f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight())) || hud_intercepts(g,screen,shown_notice) {return {},{},false}
    point:=rl.GetScreenToWorld2D(screen,camera)
    t:=target_at(g,point,true,npcs)
    if t.kind==.None {return t,point,false}
    center,reach:=target_reach(t,point,g.area)
    if t.kind==.NPC {center=npc_position(g,t.index)}
    return t,center,distance_sq(center,g.player)<=reach*reach
}




guide_badge_rect :: proc(g:^Game,h:f32) -> rl.Rectangle {
    _,_,pinned:=quest_waypoint_target(g)
    if pinned {return {16,h-51,216,36}}
    return {16,h-51,105,31}
}

