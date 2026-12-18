package cozy_farm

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


save_morning :: proc(g:^Game) {
    if g.save_locked {tell(g,"A new morning. Original save protected.");return}
    result:=save_current_profile(g)
    if result==.Busy {tell(g,"A new morning. Another game is saving; try F5 shortly.");return}
    if result==.OK {tell(g,"A new morning. Progress saved.")}
    else if result==.Protected {g.save_locked=true;g.save_conflict_pending=progress_has_conflict(g);tell(g,"Save file changed. F6 exports this game; F9 reloads the file." if g.save_conflict_pending else "Save or profile is protected. Nothing was overwritten.")}
    else {tell(g,"A new morning. Save failed; try F5.")}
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


