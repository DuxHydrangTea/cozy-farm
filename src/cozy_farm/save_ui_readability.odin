package cozy_farm_runtime

import rl "vendor:raylib"

Save_UI_Palette :: struct {paper,soft,ink,muted:rl.Color}

save_ui_palette :: proc(contrast:bool)->Save_UI_Palette {
    if contrast {return {SCENERY_HC_WHITE,SCENERY_HC_WHITE,SCENERY_HC_INK,SCENERY_HC_INK}}
    return {BAG_CREAM,BAG_SOFT,BAG_INK,BAG_DEEP}
}

save_ui_button :: proc(b:rl.Rectangle,vi,contrast:bool,en:cstring,localized:string) {
    fill,text:=BAG_DEEP,BAG_CREAM
    if contrast {fill,text=SCENERY_HC_INK,SCENERY_HC_WHITE}
    art_round(b.x,b.y,b.width,b.height,0.27,fill)
    x,y:=i32(b.x)+13,i32(b.y)+5
    n:=i32(15)
    if vi {
        for n>12 && vi_width(localized,n)>i32(b.width)-25 {n-=1}
        vi_draw(localized,x,y,n,text)
    } else {rl.DrawText(en,x,y+3,n,text)}
}

save_health_toggle_rect :: proc(compared:bool,w,h:i32)->rl.Rectangle {
    r,_:=read_panel_bounds(.Save_Health,compared,w,h)
    return {r.x+r.width-224,r.y+r.height-44,199,34}
}

save_health_toggle_draw :: proc(s:^Session) {
    r:=save_health_toggle_rect(s.save_review_open,rl.GetScreenWidth(),rl.GetScreenHeight())
    en:cstring="Compare (Tab/RB)"
    vi:="So sánh (Tab/RB)"
    if s.save_review_open {en="Health (Tab/RB)";vi="Tình trạng (Tab/RB)"}
    if pad_hint_ready() {
        if s.save_review_open {en,vi="RB: Health","RB: Tình trạng"}
        else {en,vi="RB: Compare","RB: So sánh"}
    }
    save_ui_button(r,s.game.vi_ui,s.game.high_contrast,en,vi)
}

save_health_toggle_snapshot :: proc(s:^Session) {
    if s.game.panel==.Save_Health {s.save_review_open=!s.save_review_open}
}

save_health_close :: proc(s:^Session,return_to_parent:=true) {
    s.game.panel=.Farm_Profile if s.save_health_from_profile && return_to_parent else .None
    s.save_health_from_profile=false
    s.save_review_open=false
}

save_health_back_copy :: proc(s:^Session)->(cstring,string) {
    if s.save_health_from_profile {
        if pad_hint_ready() {return "B: back to profile","B: về hồ sơ"}
        return "Esc: back to profile","Esc: về hồ sơ"
    }
    if pad_hint_ready() {return "B: close","B: đóng"}
    return "F12 or Esc: close","F12 hoặc Esc: đóng"
}

save_health_update :: proc(s:^Session) {
    if rl.IsKeyPressed(.F12) {save_health_close(s,false);return}
    if ui_back() {save_health_close(s);return}
    click:=frame_mouse_pressed(.LEFT) && rl.CheckCollisionPointRec(rl.GetMousePosition(),
        save_health_toggle_rect(s.save_review_open,rl.GetScreenWidth(),rl.GetScreenHeight()))
    if click || rl.IsKeyPressed(.TAB) || pad_press(.RIGHT_TRIGGER_1) {
        // Both views share the exact snapshot captured when F12 was opened.
        save_health_toggle_snapshot(s)
    }
}
