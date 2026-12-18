package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

save_feedback_observe_health :: proc(s:^Session) {
    s.save_health={}
    s.save_health_checked=false
    if s.game.demo_mode {return}
    probe:=check_profile_read(&s.game)
    if probe!=.OK && probe!=.Missing {s.save_health={primary=.Unavailable,backup=.Unavailable}}
    else {s.save_health=inspect_save_health(profile_save_path(&s.game),s.game.save_token)}
    s.save_health_checked=true
    s.game.save_feedback.checks+=1
}

save_feedback_health_chips :: proc(compared:bool,w,h:i32)->(history,refresh:rl.Rectangle) {
    panel,_:=read_panel_bounds(.Save_Health,compared,w,h)
    right:=panel.x+panel.width
    if compared {return {right-352,panel.y+19,153,27},{right-183,panel.y+19,118,27}}
    return {right-316,panel.y+65,158,27},{right-145,panel.y+65,118,27}
}

save_feedback_health_chrome :: proc(s:^Session) {
    g:=&s.game
    w,h:=rl.GetScreenWidth(),rl.GetScreenHeight()
    history,refresh:=save_feedback_health_chips(s.save_review_open,w,h)
    panel,_:=read_panel_bounds(.Save_Health,s.save_review_open,w,h)
    y:=i32(panel.y)+(85 if s.save_review_open else 67)
    palette:=save_ui_palette(g.high_contrast)
    if s.save_health_checked {
        if g.save_feedback.manual_checked {
            locale_ui_text(g.vi_ui,"Status refreshed","Đã kiểm tra lại",i32(panel.x)+26,y,13,palette.muted)
        } else {
            locale_ui_text(g.vi_ui,"Status at last check","Kết quả lần kiểm tra trước",i32(panel.x)+26,y,13,palette.muted)
        }
    }
    save_ui_button(history,g.vi_ui,g.high_contrast,"Results V/LB","Kết quả V/LB")
    if g.demo_mode {
        label:="Chơi thử" if g.vi_ui else "Demo"
        art_round(refresh.x,refresh.y,refresh.width,refresh.height,0.25,palette.soft)
        art_rect_outline(refresh,1,palette.ink)
        save_feedback_text(g.vi_ui,label,i32(refresh.x)+11,i32(refresh.y)+4,14,palette.ink)
    } else {
        save_ui_button(refresh,g.vi_ui,g.high_contrast,"Check R/Y","Xem lại R/Y")
    }
}

save_feedback_view_rect :: proc(w,h:i32)->rl.Rectangle {
    return {f32(w-810)*0.5,f32(h-482)*0.5,810,482}
}

save_feedback_displayed :: proc(s:^Session)->bool {
    return s.game.panel==.Save_Health && s.game.save_feedback.history_open
}

save_feedback_health_input :: proc(s:^Session,viewport_changed:bool)->bool {
    g:=&s.game
    if g.panel!=.Save_Health {return false}
    // F12 retains its existing direct close semantics (including nested Profile behavior).
    if rl.IsKeyPressed(.F12) {
        g.save_feedback.history_open=false
        return false
    }
    pointer:=!viewport_changed && frame_mouse_pressed(.LEFT)
    point:=rl.GetMousePosition()
    w,h:=rl.GetScreenWidth(),rl.GetScreenHeight()
    if g.save_feedback.history_open {
        close:=read_panel_close_rect(save_feedback_view_rect(w,h))
        if ui_back() || rl.IsKeyPressed(.V) || pad_press(.LEFT_TRIGGER_1) ||
            (pointer && rl.CheckCollisionPointRec(point,close)) {g.save_feedback.history_open=false}
        return true
    }
    // Let the normal Health controller handle genuine Back independently.
    if ui_back() {return false}
    history,refresh:=save_feedback_health_chips(s.save_review_open,w,h)
    if rl.IsKeyPressed(.V) || pad_press(.LEFT_TRIGGER_1) ||
        (pointer && rl.CheckCollisionPointRec(point,history)) {
        g.save_feedback.history_open=true
        return true
    }
    if rl.IsKeyPressed(.R) || pad_press(.RIGHT_FACE_UP) ||
        (pointer && rl.CheckCollisionPointRec(point,refresh)) {
        if !g.demo_mode {save_feedback_observe_health(s);g.save_feedback.manual_checked=true}
        return true
    }
    return false
}

save_feedback_history_draw :: proc(s:^Session) {
    g:=&s.game
    vi:=g.vi_ui
    r:=save_feedback_view_rect(rl.GetScreenWidth(),rl.GetScreenHeight())
    x,y:=i32(r.x),i32(r.y)
    palette:=save_ui_palette(g.high_contrast)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,169})
    rl.DrawRectangleRounded(r,0.07,12,palette.paper)
    locale_ui_text(vi,"RECENT SAVE RESULTS","KẾT QUẢ LƯU GẦN ĐÂY",x+25,y+18,25,palette.ink)
    locale_ui_text(vi,"This session only. Reading the list does not change any file.",
        "Chỉ trong phiên này. Xem danh sách không đổi tệp.",x+26,y+54,16,palette.muted)
    if g.save_feedback.omitted {
        locale_ui_text(vi,"Oldest results are omitted after five entries.","Chỉ giữ tối đa năm kết quả mới nhất.",
            x+26,y+428,14,palette.muted)
    }
    if g.save_feedback.count==0 {
        locale_ui_text(vi,"No save results in this session yet.","Phiên này chưa có kết quả lưu.",
            x+26,y+132,18,palette.ink)
    }
    for i in 0..<g.save_feedback.count {
        row,ok:=save_feedback_recent(&g.save_feedback,i)
        if !ok {break}
        top:=y+90+i32(i)*65
        panel:=rl.Rectangle{r.x+24,f32(top),r.width-48,60}
        rl.DrawRectangleRounded(panel,0.17,10,palette.soft)
        if g.high_contrast {art_rect_outline({panel.x+1,panel.y+1,panel.width-2,panel.height-2},1,palette.ink)}
        day:=fmt.tprintf("Ngày %d" if vi else "Day %d",row.day)
        save_feedback_text(vi,day,x+40,top+8,13,palette.muted)
        label:=save_feedback_history_copy(row.kind,vi)
        filename:=save_feedback_basename(row)
        lines:=vi_guide_flatten({label,filename,"","","",""},581,15)
        for line in 0..<min(3,lines.count) {
            save_feedback_text(vi,lines.lines[line],x+179,top+4+18*i32(line),15,palette.ink)
        }
    }
    if s.save_review_open {
        locale_ui_text(vi,"Esc / B or V / LB: back to Compare",
            "Esc/B hoặc V/LB: về bảng so sánh",x+26,y+455,15,palette.ink)
    } else {
        locale_ui_text(vi,"Esc / B or V / LB: back to Health",
            "Esc/B hoặc V/LB: về bảng tình trạng",x+26,y+455,15,palette.ink)
    }
    read_panel_dismiss_art(read_panel_close_rect(r),rl.GetMousePosition(),g.high_contrast)
}
