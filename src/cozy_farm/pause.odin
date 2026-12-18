package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Pause_Choice :: enum {Resume, Guide, Save, Motion, Photo, Preferences, Quit, Recent_Notices}
PAUSE_COUNT :: 8
pause_rect :: proc() -> rl.Rectangle {
    return {f32(rl.GetScreenWidth()-620)/2,f32(rl.GetScreenHeight()-519)/2,620,519}
}
pause_choice_rect :: proc(p:rl.Rectangle,i:int) -> rl.Rectangle {
    return {p.x+26,p.y+95+f32(i)*45,568,40}
}
pause_save_allowed :: proc(s:^Session) -> bool {
    return !s.game.demo_mode && !s.game.save_locked
}
// Pointer actions commit only on a matching press and release in the same modal.
In_Game_Quit :: enum {OS_Close,Save_Complete,Without_Saving}
Quit_Save_Attempt :: proc(g:^Game)->Save_UI_Notice
Quit_Exit_Write :: proc(g:^Game)->Save_Status

finish_game_exit :: proc(s:^Session,normal_exit:Quit_Exit_Write=save_after_exit)->Save_Status {
    switch s.quit_handled {
    case .Save_Complete: return .OK
    case .Without_Saving: return .Protected
    case .OS_Close: return normal_exit(&s.game)
    }
    return .IO_Error
}

Commit_Modal_State :: struct {
    pointer:int,
    quit_failed,quit_discard_armed:bool,
    quit_choice:int,
    quit_open, quit_confirm, receipt_visible, notices_open:bool,
    receipt:Save_UI_Notice,
}

commit_pointer :: proc(armed:^int,target:int,pressed,released:bool)->int {
    if pressed {armed^=target;return 0}
    if !released {return 0}
    captured:=armed^
    armed^=0
    return target if captured==target else 0
}

commit_pointer_now :: proc(s:^Session,target:int)->int {
    return commit_pointer(&s.commit_ui.pointer,target,rl.IsMouseButtonPressed(.LEFT),rl.IsMouseButtonReleased(.LEFT))
}

commit_cancel_intent :: proc(s:^Session) {
    s.commit_ui.pointer=0
    s.commit_ui.quit_open=false
    s.commit_ui.quit_confirm=false
    s.commit_ui.quit_failed=false
    s.commit_ui.quit_discard_armed=false
    s.commit_ui.quit_choice=0
}

pause_action :: proc(s:^Session,which:Pause_Choice) {
    g:=&s.game
    switch which {
    case .Resume: g.panel=.None
    case .Guide: pause_guide_open(s,g.vi_ui)
    case .Save:
        s.commit_ui.receipt=manual_save(g)
        s.commit_ui.receipt_visible=true
    case .Motion: s.reduced_motion=!s.reduced_motion
    case .Photo: g.panel=.None; s.photo_requested=true
    case .Preferences: options_open(s,true)
    case .Quit: commit_cancel_intent(s);s.commit_ui.quit_open=true
    case .Recent_Notices: recent_notices_open(s)
    }
}

pause_quit_buttons :: proc(r:rl.Rectangle)->(rl.Rectangle,rl.Rectangle) {
    return {r.x+26,r.y+234,264,58},{r.x+312,r.y+234,282,58}
}

modal_pair_hit :: proc(left,right:rl.Rectangle,point:rl.Vector2)->int {
    if rl.CheckCollisionPointRec(point,left) {return 1}
    if rl.CheckCollisionPointRec(point,right) {return 2}
    return 0
}

pause_quit_failure_button :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {
    return {r.x+26+f32(i)*192,r.y+235,182,58}
}

pause_finish_quit :: proc(s:^Session,outcome:In_Game_Quit) {
    s.quit_handled=outcome
    s.quit_requested=true
    commit_cancel_intent(s)
}

pause_try_save_and_quit :: proc(s:^Session,attempt:Quit_Save_Attempt=manual_save) {
    if s.quit_requested {return}
    outcome:=attempt(&s.game) // One guarded write attempt; close does not run the writer again.
    s.commit_ui.receipt=outcome
    s.commit_ui.receipt_visible=true
    if outcome==.Save_Succeeded {pause_finish_quit(s,.Save_Complete);return}
    s.commit_ui.quit_open=true
    s.commit_ui.quit_failed=true
    s.commit_ui.quit_choice=0
    s.commit_ui.quit_discard_armed=false
}

pause_quit_failure_action :: proc(s:^Session,which:int) {
    switch which {
    case 1: commit_cancel_intent(s)
    case 2: pause_try_save_and_quit(s)
    case 3:
        if s.commit_ui.quit_discard_armed {pause_finish_quit(s,.Without_Saving)}
        else {s.commit_ui.quit_choice=2;s.commit_ui.quit_discard_armed=true}
    }
}

pause_update :: proc(s:^Session,geometry_changed:bool) {
    if geometry_changed {commit_cancel_intent(s);return}
    if ui_back() {
        if s.commit_ui.quit_open {commit_cancel_intent(s)}
        else {s.game.panel=.None}
        return
    }
    move_up,move_down:=ui_up(),ui_down()
    if s.commit_ui.quit_open {
        move_up=move_up || rl.IsKeyPressed(.LEFT) || pad_press(.LEFT_FACE_LEFT)
        move_down=move_down || rl.IsKeyPressed(.RIGHT) || pad_press(.LEFT_FACE_RIGHT)
    }
    dir:=int(move_down)-int(move_up)
    if move_up || move_down {
        s.commit_ui.pointer=0
        if s.commit_ui.quit_open {
            s.commit_ui.quit_discard_armed=false
            if dir!=0 {
                if s.commit_ui.quit_failed {s.commit_ui.quit_choice=clamp(s.commit_ui.quit_choice+dir,0,2)}
                else {s.commit_ui.quit_confirm=dir>0}
            }
        } else {
            s.pause_index=(clamp(s.pause_index,0,PAUSE_COUNT-1)+dir+PAUSE_COUNT)%PAUSE_COUNT
        }
        return
    }
    r:=pause_rect()
    cursor:=rl.GetMousePosition()
    accept:=ui_accept()
    // Treat simultaneous mouse and keyboard accepts as ambiguous, never two actions.
    if accept && (rl.IsMouseButtonPressed(.LEFT) || rl.IsMouseButtonReleased(.LEFT)) {
        s.commit_ui.pointer=0
        return
    }
    if s.commit_ui.quit_failed {
        target:=0
        for i in 0..<3 {if rl.CheckCollisionPointRec(cursor,pause_quit_failure_button(r,i)) {target=i+1;break}}
        clicked:=commit_pointer_now(s,target)
        if accept {s.commit_ui.pointer=0;clicked=clamp(s.commit_ui.quit_choice,0,2)+1}
        if clicked>0 {pause_quit_failure_action(s,clicked)}
        return
    }
    if s.commit_ui.quit_open {
        stay,quit:=pause_quit_buttons(r)
        clicked:=commit_pointer_now(s,modal_pair_hit(stay,quit,cursor))
        if accept {
            s.commit_ui.pointer=0
            clicked=2 if s.commit_ui.quit_confirm else 1
        }
        if clicked==1 {commit_cancel_intent(s)}
        else if clicked==2 {
            if s.game.demo_mode || s.game.save_locked {pause_finish_quit(s,.Without_Saving)}
            else {pause_try_save_and_quit(s)}
        }
        return
    }
    target:=0
    for i in 0..<PAUSE_COUNT {
        if rl.CheckCollisionPointRec(cursor,pause_choice_rect(r,i)) {target=i+1;break}
    }
    clicked:=commit_pointer_now(s,target)
    if accept {s.commit_ui.pointer=0;clicked=clamp(s.pause_index,0,PAUSE_COUNT-1)+1}
    if clicked>0 {
        s.pause_index=clicked-1
        pause_action(s,Pause_Choice(s.pause_index))
    }
}
pause_labels :: proc(s:^Session) -> [PAUSE_COUNT]cstring {
    labels:=[PAUSE_COUNT]cstring{"Resume","Field Guide","Save progress","Reduced motion: off","Take local photo","Options","Save and quit","Recent notices"}
    if s.reduced_motion {labels[3]="Reduced motion: on"}
    if s.game.demo_mode {labels[2]="Save unavailable"; labels[6]="Quit demo"}
    else if s.game.save_locked {labels[2]="Save protected"; labels[6]="Quit without saving"}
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
        "Read the latest five notices while paused.",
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
commit_chevron :: proc(x,y:f32,ink:rl.Color) {
    art_line(x,y-4,x+4,y,1.6,ink)
    art_line(x+4,y,x,y+4,1.6,ink)
}

commit_button :: proc(b:rl.Rectangle,vi,contrast,focused,hover,held:bool,label:string,focus_marker:=true,font_size:=i32(16)) {
    fill,ink:=options_row_palette(focused || held,contrast)
    rl.DrawRectangleRounded(b,0.23,8,fill)
    if hover || contrast {
        weight:=f32(2) if hover else 1
        art_rect_outline({b.x+2,b.y+2,b.width-4,b.height-4},weight,ink)
    }
    if focused && focus_marker {commit_chevron(b.x+12,b.y+0.5*b.height,ink)}
    label_y:=i32(b.y+b.height*0.5)-12+(16-font_size)/2
    bedtime_draw_text(vi,label,i32(b.x)+24,label_y,font_size,ink)
}

pause_draw_choice :: proc(s:^Session,row:rl.Rectangle,i:int,label,details:cstring,vi_label: string="",vi_detail: string="") {
    focus:=i==s.pause_index
    hover:=rl.CheckCollisionPointRec(rl.GetMousePosition(),row)
    enabled:=i!=int(Pause_Choice.Save) || pause_save_allowed(s)
    contrast:=s.game.high_contrast
    fill,ink:=options_row_palette((focus && enabled) || s.commit_ui.pointer==i+1,contrast)
    rl.DrawRectangleRounded(row,0.23,8,fill)
    if hover {art_rect_outline({row.x+2,row.y+2,row.width-4,row.height-4},2,ink)}
    if focus {commit_chevron(row.x+7,row.y+20,ink)}
    x,y:=i32(row.x),i32(row.y)
    if s.game.vi_ui {
        vi_draw(vi_label,x+PAUSE_VI_LABEL_X,y+7,PAUSE_VI_LABEL_SIZE,ink)
        vi_draw(vi_detail,x+PAUSE_VI_DETAIL_X,y+9,PAUSE_VI_DETAIL_SIZE,ink)
        if !enabled do vi_draw(PAUSE_VI_UNAVAILABLE,x+PAUSE_VI_BADGE_X,y+9,PAUSE_VI_BADGE_SIZE,ink)
        return
    }
    rl.DrawText(label,x+17,y+4,19,ink)
    rl.DrawText(details,x+17,y+22,14,ink)
    if !enabled {rl.DrawText("UNAVAILABLE",x+447,y+14,14,ink)}
}

pause_receipt_copy :: proc(kind:Save_UI_Notice,vi:bool)->string {
    #partial switch kind {
    case .Save_Demo: return "Chơi thử không lưu." if vi else "Demo progress was not saved."
    case .Save_Locked,.Save_Protected: return "Bản lưu được bảo vệ. Không ghi đè." if vi else "Save protected. Nothing was overwritten."
    case .Save_Conflict: return "Bản lưu đã đổi. Không ghi đè." if vi else "Save changed. Nothing was overwritten."
    case .Save_Busy: return "Cửa sổ khác đang ghi. Hãy thử F5 lại." if vi else "Another window is saving. Try F5 again shortly."
    case .Save_Failed: return "Không lưu được. Hãy thử F5." if vi else "Save failed. Try F5 again."
    case .Save_Succeeded: return save_ui_notice(kind,vi)
    case: return ""
    }
}

pause_receipt_draw :: proc(s:^Session,r:rl.Rectangle,ink:rl.Color) {
    if !s.commit_ui.receipt_visible {return}
    copy:=pause_receipt_copy(s.commit_ui.receipt,s.game.vi_ui)
    bedtime_draw_text(s.game.vi_ui,copy,i32(r.x)+26,i32(r.y)+455,14,ink)
}

pause_failed_quit_size :: proc(vi:bool,label:string,available:i32)->i32 {
    for size:=i32(16);size>12;size-=1 {
        width:=vi_width(label,size) if vi else rl.MeasureText(fmt.ctprintf("%s",label),size)
        if width<=available {return size}
    }
    return 12
}

pause_quit_failed_draw :: proc(s:^Session,r:rl.Rectangle,ink:rl.Color) {
    vi,contrast:=s.game.vi_ui,s.game.high_contrast
    title,remain,discard:="COULD NOT SAVE","The game is still open. Retry or stay to resolve the save.",
        "Leaving without saving loses unsaved changes."
    labels:=[3]string{"Stay","Retry Save","Quit Without Saving"}
    if vi {
        title="Không lưu được"
        remain="Trò chơi vẫn mở. Hãy thử lại hoặc ở lại để xử lý bản lưu."
        discard="Thoát mà không lưu sẽ mất thay đổi chưa lưu."
        labels={"Ở lại","Thử lưu lại","Thoát không lưu"}
    }
    if s.commit_ui.quit_discard_armed {labels[2]="Xác nhận thoát" if vi else "Confirm Quit"}
    x,y:=i32(r.x)+26,i32(r.y)
    bedtime_draw_text(vi,title,x,y+32,28,ink)
    bedtime_draw_text(vi,pause_receipt_copy(s.commit_ui.receipt,vi),x,y+99,16,ink)
    bedtime_draw_text(vi,remain,x,y+141,15,ink)
    bedtime_draw_text(vi,discard,x,y+174,16,ink)
    point:=rl.GetMousePosition()
    for label,i in labels {
        b:=pause_quit_failure_button(r,i)
        commit_button(b,vi,contrast,s.commit_ui.quit_choice==i,rl.CheckCollisionPointRec(point,b),
                      s.commit_ui.pointer==i+1,label,font_size=pause_failed_quit_size(vi,label,i32(b.width)-34))
    }
}

pause_quit_draw :: proc(s:^Session,r:rl.Rectangle,ink:rl.Color) {
    if s.commit_ui.quit_failed {pause_quit_failed_draw(s,r,ink);return}
    x,y:=i32(r.x),i32(r.y)
    vi,contrast:=s.game.vi_ui,s.game.high_contrast
    locale_ui_text(vi,"LEAVE THE FARM?","RỜI NÔNG TRẠI?",x+26,y+30,29,ink)
    subtitle:="The game will try to save before closing."
    detail:="If the save is busy or protected, it will not be overwritten."
    yes:="Save and quit"
    if s.game.demo_mode {
        subtitle="Demo progress will be lost when you close the game."
        detail="No save will be written."
        yes="Quit demo"
    } else if s.game.save_locked {
        subtitle="The protected save will not be overwritten."
        detail="Stay and use F6 if you want a separate copy."
        yes="Quit without saving"
    }
    if vi {
        subtitle="Trò chơi sẽ thử lưu trước khi đóng."
        detail="Nếu bản lưu đang bận hoặc được bảo vệ, trò chơi không ghi đè."
        yes="Lưu và thoát"
        if s.game.demo_mode {
            subtitle="Tiến trình chơi thử sẽ mất khi bạn thoát."
            detail="Không ghi bản lưu."
            yes="Thoát chơi thử"
        } else if s.game.save_locked {
            subtitle="Không ghi đè bản lưu được bảo vệ."
            detail="Ở lại và dùng F6 nếu muốn giữ bản sao."
            yes="Thoát không lưu"
        }
    }
    bedtime_draw_text(vi,subtitle,x+26,y+101,18,ink)
    bedtime_draw_text(vi,detail,x+26,y+147,16,ink)
    stay,quit:=pause_quit_buttons(r)
    hovered:=modal_pair_hit(stay,quit,rl.GetMousePosition())
    commit_button(stay,vi,contrast,!s.commit_ui.quit_confirm,hovered==1,s.commit_ui.pointer==1,"Ở lại" if vi else "Stay")
    commit_button(quit,vi,contrast,s.commit_ui.quit_confirm,hovered==2,s.commit_ui.pointer==2,yes)
    locale_ui_text(vi,"Arrows / D-pad: select   Enter / A: confirm   Esc / B: back",
        "Mũi tên/D-pad: chọn | Enter/A: xác nhận | Esc/B: hủy",x+26,y+325,14,ink)
}

pause_draw :: proc(s:^Session) {
    r:=pause_rect()
    defer pause_window_notice_draw(s,r)
    x,y:=i32(r.x),i32(r.y)
    paper,ink:=options_palette(s.game.high_contrast)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,166})
    rl.DrawRectangleRounded(r,0.08,12,paper)
    if s.commit_ui.quit_open {pause_quit_draw(s,r,ink);return}
    if s.commit_ui.notices_open {recent_notices_draw(s,r,ink);return}
    if s.game.vi_ui {pause_draw_vi_text(s,r,ink);return}
    rl.DrawText("COZY HOLLOW IS PAUSED",x+26,y+21,28,ink)
    subtitle:cstring="The farm clock waits here."
    if s.game.demo_mode {subtitle="Demo mode: progress is not written."}
    else if s.game.save_locked {subtitle="The primary save is protected. F6 can export a copy."}
    rl.DrawText(subtitle,x+26,y+63,16,ink)
    labels,details:=pause_labels(s),pause_details(s)
    for i in 0..<PAUSE_COUNT {pause_draw_choice(s,pause_choice_rect(r,i),i,labels[i],details[i])}
    pause_receipt_draw(s,r,ink)
    rl.DrawText("Arrows / D-pad   |   Enter / A   |   Esc / B to resume",x+26,y+480,16,ink)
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
    copy.labels={"Chơi tiếp","Hướng dẫn Việt","Lưu tiến trình","Giảm chuyển động","Chụp ảnh trên máy","Tùy chọn","Lưu và thoát","Thông báo gần đây"}
    copy.details={
        "Về trại, không đổi giờ.",
        "Mở hướng dẫn tiếng Việt.",
        "Lưu tiến trình, vẫn tạm dừng.",
        "Đang tắt. Bật để giảm hiệu ứng.",
        "Chụp ảnh và lưu trên máy.",
        "Đổi hiển thị và trợ năng.",
        "Lưu tiến trình rồi đóng trò chơi.",
        "Xem lại 5 thông báo mới nhất.",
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

pause_draw_vi_text :: proc(s:^Session,r:rl.Rectangle,ink:rl.Color) {
    x,y:=i32(r.x),i32(r.y)
    copy:=pause_vi_copy(s)
    vi_draw(PAUSE_VI_TITLE,x+26,y+11,25,ink)
    vi_draw(copy.subtitle,x+26,y+55,15,ink)
    for i in 0..<PAUSE_COUNT {
        pause_draw_choice(s,pause_choice_rect(r,i),i,nil,nil,copy.labels[i],copy.details[i])
    }
    pause_receipt_draw(s,r,ink)
    vi_draw(PAUSE_VI_FOOTER,x+26,y+480,16,ink)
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




