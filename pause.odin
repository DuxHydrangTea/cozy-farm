package cozy_farm

import rl "vendor:raylib"

Pause_Choice :: enum {Resume, Guide, Save, Motion, Photo, Preferences, Quit}
PAUSE_COUNT :: 7
pause_rect :: proc() -> rl.Rectangle {
    return {f32(rl.GetScreenWidth()-620)/2,f32(rl.GetScreenHeight()-474)/2,620,474}
}
pause_choice_rect :: proc(p:rl.Rectangle,i:int) -> rl.Rectangle {
    return {p.x+26,p.y+95+f32(i)*45,568,40}
}
pause_save_allowed :: proc(s:^Session) -> bool {
    return !s.game.demo_mode && !s.game.save_locked
}
pause_action :: proc(s:^Session,which:Pause_Choice) {
    g:=&s.game
    switch which {
    case .Resume: g.panel=.None
    case .Guide:
        if g.vi_ui {g.panel=.Guide_VI} else {quest_open_help(g)}
    case .Save:
        if pause_save_allowed(s) {manual_save(g)}
    case .Motion: s.reduced_motion=!s.reduced_motion
    case .Photo: g.panel=.None; s.photo_requested=true
    case .Preferences: options_open(s,true)
    case .Quit: s.quit_requested=true
    }
}
pause_update :: proc(s:^Session) {
    dir:=int(ui_down())-int(ui_up())
    s.pause_index=(clamp(s.pause_index,0,PAUSE_COUNT-1)+dir+PAUSE_COUNT)%PAUSE_COUNT
    if rl.IsMouseButtonPressed(.LEFT) {
        r:=pause_rect()
        cursor:=rl.GetMousePosition()
        for i in 0..<PAUSE_COUNT {
            if rl.CheckCollisionPointRec(cursor,pause_choice_rect(r,i)) {
                s.pause_index=i
                pause_action(s,Pause_Choice(i))
                return
            }
        }
        return
    }
    if ui_accept() {pause_action(s,Pause_Choice(s.pause_index))}
}
pause_labels :: proc(s:^Session) -> [PAUSE_COUNT]cstring {
    labels:=[PAUSE_COUNT]cstring{"Resume","Field Guide","Save progress","Reduced motion: off","Take local photo","Options","Save and quit"}
    if s.reduced_motion {labels[3]="Reduced motion: on"}
    if s.game.demo_mode {labels[2]="Save unavailable"; labels[6]="Quit demo"}
    else if s.game.save_locked {labels[2]="Save protected"; labels[6]="Quit without replacing the save"}
    return labels
}
pause_details :: proc(s:^Session) -> [PAUSE_COUNT]cstring {
    text:=[PAUSE_COUNT]cstring{
        "Return to your farm at the same time of day.",
        "Review controls, first steps and destinations.",
        "Keep your current progress and stay paused.",
        "Tone down effects and animated transitions.",
        "Close this panel and keep a local game image.",
        "Adjust display and accessibility settings.",
        "Write progress and close the game.",
    }
    if s.game.demo_mode {
        text[2]="Demo progress is never written."
        text[6]="Close the demo without creating a save."
    } else if s.game.save_locked {
        text[2]="The original save will not be overwritten."
        text[6]="Keep the protected file unchanged and close the game."
    }
    return text
}
pause_draw_choice :: proc(s:^Session,row:rl.Rectangle,i:int,label,details:cstring,vi_label: string="",vi_detail: string="") {
    focus:=i==s.pause_index
    hover:=rl.CheckCollisionPointRec(rl.GetMousePosition(),row)
    enabled:=i!=int(Pause_Choice.Save) || pause_save_allowed(s)
    selected:=(focus || hover) && enabled
    fill:=BAG_DEEP if selected else BAG_SOFT
    ink:=BAG_CREAM if selected else BAG_INK
    edge:=rl.Color{232,163,61,255}
    if !enabled {edge={196,87,75,255}}
    rl.DrawRectangleRounded(row,0.23,8,fill)
    if focus || hover {
        rl.DrawRectangleRounded({row.x+4,row.y+5,4,row.height-10},0.68,5,edge)
    }
    x,y:=i32(row.x),i32(row.y)
    if s.game.vi_ui {
        vi_draw(vi_label,x+PAUSE_VI_LABEL_X,y+7,PAUSE_VI_LABEL_SIZE,ink)
        vi_draw(vi_detail,x+PAUSE_VI_DETAIL_X,y+9,PAUSE_VI_DETAIL_SIZE,ink)
        if !enabled do vi_draw(PAUSE_VI_UNAVAILABLE,x+PAUSE_VI_BADGE_X,y+9,PAUSE_VI_BADGE_SIZE,BAG_INK)
        return
    }
    rl.DrawText(label,x+17,y+4,19,ink)
    rl.DrawText(details,x+17,y+25,14,ink)
    if !enabled {rl.DrawText("UNAVAILABLE",x+447,y+14,14,BAG_INK)}
}
pause_draw :: proc(s:^Session) {
    r:=pause_rect()
    x,y:=i32(r.x),i32(r.y)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,166})
    rl.DrawRectangleRounded(r,0.08,12,BAG_CREAM)
    if s.game.vi_ui {pause_draw_vi_text(s,r);return}
    rl.DrawText("COZY HOLLOW IS PAUSED",x+26,y+21,28,BAG_INK)
    subtitle:cstring="The farm clock waits here."
    if s.game.demo_mode {subtitle="Demo mode: progress is not written."}
    else if s.game.save_locked {subtitle="The primary save is protected. F6 can export a copy."}
    rl.DrawText(subtitle,x+26,y+63,16,BAG_INK)
    labels,details:=pause_labels(s),pause_details(s)
    for i in 0..<PAUSE_COUNT {
        pause_draw_choice(s,pause_choice_rect(r,i),i,labels[i],details[i])
    }
    rl.DrawText("Arrows / D-pad   |   Enter / A   |   Esc / B to resume",x+26,y+431,16,BAG_INK)
}



PAUSE_VI_TITLE :: "ĐANG TẠM DỪNG"
PAUSE_VI_FOOTER :: "Mũi tên/D-pad | Enter/A: chọn | Esc/B: chơi tiếp"
PAUSE_VI_UNAVAILABLE :: "Không lưu"
PAUSE_VI_LABEL_X :: 17
PAUSE_VI_DETAIL_X :: 226
PAUSE_VI_BADGE_X :: 448
PAUSE_VI_LABEL_SIZE :: 16
PAUSE_VI_DETAIL_SIZE :: 14
PAUSE_VI_BADGE_SIZE :: 13

Pause_VI_Copy :: struct {
    subtitle: string,
    labels, details: [PAUSE_COUNT]string,
}

pause_vi_copy :: proc(s: ^Session) -> (copy: Pause_VI_Copy) {
    copy.subtitle="Đồng hồ nông trại đang dừng."
    copy.labels={"Chơi tiếp","Hướng dẫn Việt","Lưu tiến trình","Giảm chuyển động","Chụp ảnh trên máy","Tùy chọn","Lưu và thoát"}
    copy.details={
        "Về trại, không đổi giờ.",
        "Mở hướng dẫn tiếng Việt.",
        "Lưu tiến trình, vẫn tạm dừng.",
        "Đang tắt. Bật để giảm hiệu ứng.",
        "Chụp ảnh và lưu trên máy.",
        "Đổi hiển thị và trợ năng.",
        "Lưu tiến trình rồi đóng trò chơi.",
    }
    if s.reduced_motion do copy.details[3]="Đang bật. Tắt để hiện đủ hiệu ứng."
    if s.game.demo_mode {
        copy.subtitle="Chế độ chơi thử: không lưu tiến trình."
        copy.labels[2],copy.labels[6]="Không thể lưu","Thoát chơi thử"
        copy.details[2],copy.details[6]="Chơi thử không lưu.","Đóng mà không tạo bản lưu."
    } else if s.game.save_locked {
        copy.subtitle="Bản lưu gốc được bảo vệ. F6 xuất bản sao."
        copy.labels[2],copy.labels[6]="Không ghi đè","Thoát không ghi đè"
        copy.details[2],copy.details[6]="Không ghi đè bản gốc.","Bản lưu được giữ nguyên."
    }
    return
}

pause_draw_vi_text :: proc(s:^Session,r:rl.Rectangle) {
    x,y:=i32(r.x),i32(r.y)
    copy:=pause_vi_copy(s)
    vi_draw(PAUSE_VI_TITLE,x+26,y+11,25,BAG_INK)
    vi_draw(copy.subtitle,x+26,y+55,15,BAG_INK)
    for i in 0..<PAUSE_COUNT {
        pause_draw_choice(s,pause_choice_rect(r,i),i,nil,nil,copy.labels[i],copy.details[i])
    }
    vi_draw(PAUSE_VI_FOOTER,x+26,y+425,16,BAG_INK)
}

pause_vi_fits :: proc(copy: Pause_VI_Copy, save_allowed: bool) -> bool {
    if !vi_supported(PAUSE_VI_TITLE) || !vi_supported(PAUSE_VI_FOOTER) ||
        !vi_supported(copy.subtitle) || !vi_supported(PAUSE_VI_UNAVAILABLE) {return false}
    if vi_width(PAUSE_VI_TITLE,25)>568 || vi_width(copy.subtitle,15)>568 ||
        vi_width(PAUSE_VI_FOOTER,16)>568 ||
        vi_width(PAUSE_VI_UNAVAILABLE,PAUSE_VI_BADGE_SIZE)>568-PAUSE_VI_BADGE_X-15 {return false}
    for label,i in copy.labels {
        detail:=copy.details[i]
        right:=i32(553)
        if !save_allowed && i==int(Pause_Choice.Save) do right=PAUSE_VI_BADGE_X-9
        if !vi_supported(label) || !vi_supported(detail) ||
            vi_width(label,PAUSE_VI_LABEL_SIZE)>PAUSE_VI_DETAIL_X-PAUSE_VI_LABEL_X-9 ||
            vi_width(detail,PAUSE_VI_DETAIL_SIZE)>right-PAUSE_VI_DETAIL_X {return false}
    }
    return true
}

test_locale_pause :: proc() {
    s:=Session{game=new_game(),pause_index=2}
    en:=pause_labels(&s)
    test_require(!s.game.vi_ui && string(en[0])=="Resume" && string(en[6])=="Save and quit",
        "pause keeps the existing English labels by default")
    s.game.vi_ui=true
    before_stock,before_clock:=s.game.inv,s.game.clock
    copy:=pause_vi_copy(&s)
    test_require(copy.labels[0]=="Chơi tiếp" && copy.labels[5]=="Tùy chọn" && copy.labels[6]=="Lưu và thoát" &&
        copy.subtitle=="Đồng hồ nông trại đang dừng." && pause_vi_fits(copy,true),
        "Vietnamese Pause normal labels, accents and two text columns fit the existing panel")
    s.reduced_motion=true
    copy=pause_vi_copy(&s)
    test_require(copy.details[3]=="Đang bật. Tắt để hiện đủ hiệu ứng." && pause_vi_fits(copy,true),
        "Vietnamese Pause reports active reduced motion without clipping")
    s.game.save_locked=true
    copy=pause_vi_copy(&s)
    test_require(copy.labels[2]=="Không ghi đè" && copy.labels[6]=="Thoát không ghi đè" &&
        copy.subtitle=="Bản lưu gốc được bảo vệ. F6 xuất bản sao." && pause_vi_fits(copy,false),
        "Vietnamese Pause protected-save copy and disabled badge stay within their row")
    s.game.demo_mode=true
    copy=pause_vi_copy(&s)
    test_require(copy.labels[6]=="Thoát chơi thử" && copy.details[2]=="Chơi thử không lưu." &&
        copy.subtitle=="Chế độ chơi thử: không lưu tiến trình." && pause_vi_fits(copy,false),
        "Vietnamese Pause explains demo takes precedence and never promises a save")
    test_require(s.game.inv==before_stock && s.game.clock==before_clock && s.pause_index==2,
        "localized Pause labels leave all gameplay and selection unchanged")
}




