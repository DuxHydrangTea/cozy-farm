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
    // Compare just before rotation. This guards sequential stale sessions;
    // simultaneous check/replace is not a cross-process lock.
    if !stamp.known {return .Protected}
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
    result:=save_progress_guarded(g,SAVE_FILE,&g.save_token)
    if result==.OK {tell(g,"A new morning. Progress saved.")}
    else if result==.Protected {g.save_locked=true;g.save_conflict_pending=progress_has_conflict(g);tell(g,"Save file changed. F6 exports this game; F9 reloads the file.")}
    else {tell(g,"A new morning. Save failed; try F5.")}
}


progress_has_conflict :: proc(g:^Game) -> bool {
    seen,status:=read_progress_signature(SAVE_FILE)
    return g.save_token.known && (status==.OK || status==.Missing) && seen!=g.save_token
}
