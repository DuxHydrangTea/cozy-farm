package cozy_farm

backup_action :: proc(s:^Session) {
    g:=&s.game
    if g.demo_mode {tell(g,"Backup access is disabled in demo mode.");return}
    if s.backup_until>s.elapsed {
        s.backup_until=0
        status:=restore_backup(g,SAVE_FILE)
        switch status {
        case .OK: g.save_token,_=read_progress_signature(SAVE_FILE);g.save_locked=!g.save_token.known;g.save_conflict_pending=false;g.panel=.None;g.npc_selected=-1;g.tool_pin=.None;g.guide={};s.camera=fit_camera(g.player,g.player,1,s.overview);tell(g,"Earlier progress restored from backup.")
        case .Protected: tell(g,"The primary file is protected. No data changed.")
        case .Unsupported_Version: tell(g,"A newer save version was left untouched.")
        case .Invalid: tell(g,"Backup invalid. No data changed.")
        case .Missing: tell(g,"No backup found. No data changed.")
        case .IO_Error: tell(g,"Could not restore backup. Check the game directory.")
        }
        return
    }
    preview:=new_game()
    primary_status:=load_game(&preview,SAVE_FILE)
    if primary_status==.OK {tell(g,"Primary save is healthy. Backup stays unchanged.");return}
    if primary_status==.Unsupported_Version {tell(g,"A newer primary save was left untouched.");return}
    if primary_status==.IO_Error {tell(g,"Primary save could not be read. Files were not changed.");return}
    status:=load_backup(&preview,SAVE_FILE)
    if status==.OK {
        s.backup_until=s.elapsed+3.3
        tell(g,"Press F8 again to restore the validated backup.")
    } else {tell(g,"No readable backup is available. Files were not changed.")}
}







