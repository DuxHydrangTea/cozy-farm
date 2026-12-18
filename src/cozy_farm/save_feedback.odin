package cozy_farm_runtime

import "core:fmt"
import "core:os"
import "core:strings"
import rl "vendor:raylib"

SAVE_FEEDBACK_COUNT :: 5

Save_Feedback_Entry :: struct {
    kind:Save_UI_Notice,
    day:int,
    file:[84]u8,
    file_bytes:int,
}

Save_Feedback :: struct {
    rows:[SAVE_FEEDBACK_COUNT]Save_Feedback_Entry,
    head,count:int,
    omitted, active, preview_live, history_open, manual_checked:bool,
    checks:int,
}

save_feedback_filename :: proc(entry:^Save_Feedback_Entry,export_path:string) {
    name:=os.base(export_path)
    if name=="" || len(name)>len(entry.file) || !strings.contains(name,".snapshot-") ||
        !strings.has_suffix(name,".json") {return}
    for ch in name {
        if !(('a'<=ch && ch<='z') || ('A'<=ch && ch<='Z') || ('0'<=ch && ch<='9') ||
            ch=='.' || ch=='-' || ch=='_') {return}
    }
    entry.file_bytes=copy(entry.file[:],transmute([]u8)name)
}

save_feedback_add :: proc(g:^Game,kind:Save_UI_Notice,bare_snapshot_path:string="") {
    history:=&g.save_feedback
    entry:=Save_Feedback_Entry{kind=kind,day=g.day}
    if kind==.Snapshot_Succeeded {save_feedback_filename(&entry,bare_snapshot_path)}
    history.rows[history.head]=entry
    history.head=(history.head+1)%len(history.rows)
    if history.count==len(history.rows) {history.omitted=true}
    else {history.count+=1}
    history.active=true
    history.preview_live=kind==.Backup_Confirm
}

save_feedback_recent :: proc(history:^Save_Feedback,offset:int)->(^Save_Feedback_Entry,bool) {
    if offset<0 || offset>=history.count || history.count>len(history.rows) ||
        history.head<0 || history.head>=len(history.rows) {return nil,false}
    return &history.rows[(history.head+len(history.rows)-1-offset)%len(history.rows)],true
}

save_feedback_basename :: proc(entry:^Save_Feedback_Entry)->string {
    if entry==nil || entry.file_bytes<=0 || entry.file_bytes>len(entry.file) {return ""}
    return string(entry.file[:entry.file_bytes])
}

save_feedback_history_copy :: proc(kind:Save_UI_Notice,vi:bool)->string {
    if kind==.Backup_Confirm {
        return "Đã kiểm tra bản dự phòng. Không ghi tệp." if vi else "Backup reviewed. No file was written."
    }
    return save_ui_notice(kind,vi)
}

save_feedback_display_text :: proc(g:^Game)->string {
    if !g.save_feedback.active {return g.notice}
    latest,ok:=save_feedback_recent(&g.save_feedback,0)
    if !ok {return g.notice}
    if latest.kind==.Backup_Confirm && !g.save_feedback.preview_live {
        return save_feedback_history_copy(latest.kind,g.vi_ui)
    }
    copy:=save_ui_notice(latest.kind,g.vi_ui)
    if file:=save_feedback_basename(latest); file!="" {return fmt.tprintf("%s\n%s",copy,file)}
    return copy
}

// Only synchronize the label. The original review command still owns every
// deadline, fingerprint check and decision to write.
save_feedback_preview_reconcile :: proc(s:^Session) {
    if s.game.save_feedback.preview_live &&
        !backup_recent(s,backup_clock_now()) {s.game.save_feedback.preview_live=false}
}

Save_Feedback_Badge :: enum {None, Demo, Protected, Conflict}

save_feedback_badge :: proc(g:^Game)->Save_Feedback_Badge {
    if g.demo_mode {return .Demo}
    if !g.save_locked {return .None}
    return .Conflict if g.save_conflict_pending else .Protected
}

save_feedback_badge_copy :: proc(kind:Save_Feedback_Badge,vi:bool)->string {
    switch kind {
    case .None: return ""
    case .Demo: return "CHƠI THỬ | Không lưu tiến trình" if vi else "DEMO  |  progress not saved"
    case .Protected: return "BẢN LƯU ĐƯỢC BẢO VỆ" if vi else "SAVE PROTECTED"
    case .Conflict: return "BẢN LƯU ĐÃ ĐỔI | Xem F12" if vi else "SAVE CHANGED  |  Review with F12"
    }
    return ""
}

save_feedback_badge_bounds :: proc(g:^Game)->rl.Rectangle {
    if g.panel!=.None {return {}}
    text:=save_feedback_badge_copy(save_feedback_badge(g),g.vi_ui)
    if text=="" {return {}}
    return {16,112,f32(hud_notice_text_width(text,15,g.vi_ui)+35),30}
}

save_feedback_text :: proc(vi:bool,text:string,x,y,size:i32,ink:rl.Color) {
    if vi {vi_draw(text,x,y,size,ink)}
    else {rl.DrawText(fmt.ctprintf("%s",text),x,y+3,size,ink)}
}

save_feedback_draw_badge :: proc(g:^Game) {
    r:=save_feedback_badge_bounds(g)
    if r.width==0 {return}
    kind:=save_feedback_badge(g)
    fill,ink:=rl.Color{43,58,46,239},rl.Color{244,235,211,255}
    signal:=rl.Color{232,163,61,255} if kind==.Demo else rl.Color{237,145,129,255}
    if g.high_contrast {fill,ink,signal=SCENERY_HC_INK,SCENERY_HC_WHITE,SCENERY_HC_WHITE}
    rl.DrawRectangleRounded(r,0.43,7,fill)
    if kind==.Demo {rl.DrawCircle(28,127,4,signal)}
    else {
        rl.DrawRectangle(27,121,2,7,signal)
        rl.DrawRectangle(27,130,2,2,signal)
    }
    save_feedback_text(g.vi_ui,save_feedback_badge_copy(kind,g.vi_ui),39,117,15,ink)
}

save_feedback_snapshot_failure :: proc(status:Save_Status)->Save_UI_Notice {
    if status==.Protected {return .Snapshot_Protected}
    if status==.Invalid || status==.Unsupported_Version {return .Snapshot_Invalid}
    return .Snapshot_Failed
}
