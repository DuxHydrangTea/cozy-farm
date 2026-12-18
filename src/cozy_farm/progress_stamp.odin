package cozy_farm_runtime

import "core:hash"

Progress_Stamp :: struct {
    known,present:bool,
    bytes:int,
    digest:u64,
}
progress_stamp :: proc(payload:[]byte) -> Progress_Stamp {
    return {true,true,len(payload),hash.fnv64a(payload)}
}
read_progress_signature :: proc(path:string) -> (Progress_Stamp,Save_Status) {
    payload,status:=save_read(path)
    if status==.Missing {return {known=true},.Missing}
    if status!=.OK {return {},status}
    defer delete(payload)
    return progress_stamp(payload),.OK
}
load_progress_guarded :: proc(g:^Game,path:string,stamp:^Progress_Stamp) -> Save_Status {
    payload,status:=save_read(path)
    if status==.Missing {stamp^={known=true};return .Missing}
    if status!=.OK {stamp^={};return status}
    defer delete(payload)
    status=save_apply(g,payload)
    stamp^=progress_stamp(payload) if status==.OK else {}
    return status
}
save_progress_guarded :: proc(g:^Game,path:string,stamp:^Progress_Stamp) -> Save_Status {
    if !stamp.known {return .Protected}
    // Serialize the fingerprint read and replacement for cooperating game writers.
    lease,lease_status:=save_write_enter()
    if lease_status!=.OK {return lease_status}
    defer save_write_leave(lease)
    actual,status:=read_progress_signature(path)
    if status!=.OK && status!=.Missing {return status}
    if actual!=stamp^ {return .Protected}
    payload,state:=save_payload(g)
    if state!=.OK {return state}
    defer delete(payload)
    result:=save_rotate_primary(path,payload)
    if result==.OK {stamp^=progress_stamp(payload)}
    return result
}


Morning_Result :: enum {Demo, Saved, Locked, Busy, Conflict, Protected, Failed}

morning_copy :: proc(result:Morning_Result,vi:bool)->string {
    switch result {
    case .Demo: return "Sáng mới. Chơi thử không dùng bản lưu." if vi else "A new morning. Demo did not access your save."
    case .Saved: return "Sáng mới. Đã lưu tiến trình." if vi else "A new morning. Progress saved."
    case .Locked: return "Sáng mới. Bản lưu gốc được bảo vệ." if vi else "A new morning. Original save protected."
    case .Busy: return "Sáng mới. Cửa sổ khác đang lưu; thử lại bằng F5." if vi else "A new morning. Another game is saving; try F5 shortly."
    case .Conflict: return save_ui_notice(.Save_Conflict,vi)
    case .Protected: return save_ui_notice(.Save_Protected,vi)
    case .Failed: return "Sáng mới. Không lưu được; thử lại bằng F5." if vi else "A new morning. Save failed; try F5."
    }
    return ""
}

save_morning :: proc(g:^Game)->Morning_Result {
    outcome:=Morning_Result.Failed
    if g.save_locked {outcome=.Locked}
    else {
        result:=save_current_profile(g)
        if result==.Busy {outcome=.Busy}
        else if result==.OK {outcome=.Saved}
        else if result==.Protected {
            g.save_locked=true
            g.save_conflict_pending=progress_has_conflict(g)
            outcome=.Conflict if g.save_conflict_pending else .Protected
        }
    }
    tell(g,morning_copy(outcome,g.vi_ui))
    return outcome
}


progress_has_conflict :: proc(g:^Game) -> bool {
    probe:=check_profile_read(g)
    if probe!=.OK && probe!=.Missing {return false}
    seen,status:=read_progress_signature(profile_save_path(g))
    return g.save_token.known && (status==.OK || status==.Missing) && seen!=g.save_token
}


save_current_profile :: proc(g:^Game)->Save_Status {
    ready:=prepare_profile_save(g)
    if ready!=.OK {return ready}
    return save_progress_guarded(g,profile_save_path(g),&g.save_token)
}
snapshot_current_profile :: proc(g:^Game,written:^Progress_Stamp=nil)->(string,Save_Status) {
    ready:=prepare_profile_save(g)
    if ready!=.OK {return "",ready}
    return export_save_snapshot(g,profile_save_path(g),written)
}


