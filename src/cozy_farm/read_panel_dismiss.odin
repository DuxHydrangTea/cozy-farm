package cozy_farm_runtime

import rl "vendor:raylib"

// Use the exact outer dimensions already used by each read-only panel renderer.
read_panel_bounds :: proc(panel:Panel,review:bool,w,h:i32)->(rl.Rectangle,bool) {
    width,height:i32
    rounded:=false
    #partial switch panel {
    case .Controls: width,height=878,488
    case .Calendar: width,height=858,482
    case .Festival: width,height=850,448;rounded=true
    case .Animal_Care: width,height=828,492
    case .Guide_VI: width,height=856,446
    case .Market_Outlook: width,height=799,421
    case .Save_Health:
        width,height=830,488
        if !review {width,height=652,353}
        rounded=true
    case: return {},false
    }
    // VM-injected test viewports may be odd; the two save UIs use integer centers.
    if rounded {return {f32((w-width)/2),f32((h-height)/2),f32(width),f32(height)},true}
    return {f32(w-width)*0.5,f32(h-height)*0.5,f32(width),f32(height)},true
}

read_panel_close_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+r.width-58,r.y+20,34,32}
}

read_panel_dismiss_rect :: proc(panel:Panel,review:bool,w,h:i32)->(rl.Rectangle,bool) {
    if w<=0 || h<=0 {return {},false}
    r,ok:=read_panel_bounds(panel,review,w,h)
    if !ok {return {},false}
    hit:=read_panel_close_rect(r)
    if hit.x<0 || hit.y<0 || hit.x+hit.width>f32(w) || hit.y+hit.height>f32(h) {return {},false}
    return hit,true
}

read_panel_dismiss_at :: proc(s:^Session,pressed:bool,at:rl.Vector2,w,h:i32)->bool {
    if !pressed || s==nil {return false}
    hit,ok:=read_panel_dismiss_rect(s.game.panel,s.save_review_open,w,h)
    if !ok || !rl.CheckCollisionPointRec(at,hit) {return false}
    if s.game.panel==.Market_Outlook {
        market_outlook_close(s)
        return true
    }
    if s.game.panel==.Save_Health {save_health_close(s);return true}
    if s.game.panel==.Guide_VI && pause_guide_return(s) {return true}
    s.game.panel=.None
    return true
}

read_panel_dismiss_handle :: proc(s:^Session)->bool {
    if s.fade>0 || !frame_mouse_pressed(.LEFT) {return false}
    return read_panel_dismiss_at(s,true,rl.GetMousePosition(),rl.GetScreenWidth(),rl.GetScreenHeight())
}

read_panel_dismiss_draw :: proc(s:^Session) {
    hit,ok:=read_panel_dismiss_rect(s.game.panel,s.save_review_open,rl.GetScreenWidth(),rl.GetScreenHeight())
    if ok {read_panel_dismiss_art(hit,rl.GetMousePosition(),s.game.high_contrast)}
}
