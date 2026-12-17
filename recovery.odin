package cozy_farm

backup_action :: proc(s:^Session) {
    g:=&s.game
    if g.demo_mode {tell(g,"Backup access is disabled in demo mode.");return}
    probe:=check_profile_read(g)
    if probe!=.OK && probe!=.Missing {tell(g,"Named profile path is protected.");return}
    if s.backup_until>s.elapsed {
        s.backup_until=0
        status:=restore_backup(g,profile_save_path(g))
        switch status {
        case .OK: g.save_token,_=read_progress_signature(profile_save_path(g));g.save_locked=!g.save_token.known;g.save_conflict_pending=false;g.panel=.None;g.npc_selected=-1;g.tool_pin=.None;g.guide={};s.camera=fit_camera(g.player,g.player,1,s.overview);tell(g,"Earlier progress restored from backup.")
        case .Protected: tell(g,"The primary file is protected. No data changed.")
        case .Unsupported_Version: tell(g,"A newer save version was left untouched.")
        case .Invalid: tell(g,"Backup invalid. No data changed.")
        case .Missing: tell(g,"No backup found. No data changed.")
        case .Busy: backup_restore_busy(s)
        case .IO_Error: tell(g,"Could not restore backup. Check the game directory.")
        }
        return
    }
    preview:=new_game()
    primary_status:=load_game(&preview,profile_save_path(g))
    if primary_status==.OK {tell(g,"Primary save is healthy. Backup stays unchanged.");return}
    if primary_status==.Unsupported_Version {tell(g,"A newer primary save was left untouched.");return}
    if primary_status==.IO_Error {tell(g,"Primary save could not be read. Files were not changed.");return}
    status:=load_backup(&preview,profile_save_path(g))
    if status==.OK {
        s.backup_until=s.elapsed+3.3
        tell(g,"Press F8 again to restore the validated backup.")
    } else {tell(g,"No readable backup is available. Files were not changed.")}
}











backup_restore_busy :: proc(s: ^Session) {
    // Require a fresh read-only preview on the next F8; never keep the old confirmation armed.
    s.backup_until=0
    tell(&s.game,"Another Cozy Farm is writing. No data changed. Press F8 to recheck the backup.")
}

test_backup_restore_busy :: proc() {
    s:=Session{game=new_game(),elapsed=20,backup_until=22}
    s.game.save_locked=true
    s.game.save_conflict_pending=true
    s.game.save_profile="orchard"
    before:=s.game
    backup_restore_busy(&s)
    test_require(s.backup_until==0 && s.backup_until<=s.elapsed &&
        s.game.notice=="Another Cozy Farm is writing. No data changed. Press F8 to recheck the backup.",
        "busy backup restore disarms the stale confirmation and offers a fresh F8 review")
    test_require(s.game.save_locked && s.game.save_conflict_pending &&
        s.game.save_token==before.save_token && s.game.save_profile==before.save_profile &&
        s.game.inv==before.inv && s.game.coins==before.coins && s.game.day==before.day &&
        s.game.clock==before.clock && s.game.player==before.player,
        "busy backup status leaves progress and save protection unchanged")
}

