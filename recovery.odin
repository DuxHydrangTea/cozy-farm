package cozy_farm

import "core:fmt"
import rl "vendor:raylib"

Backup_Review :: struct {
    valid:bool,
    primary,backup:Progress_Stamp,
}

backup_disarm :: proc(s:^Session) {
    s.backup_until=0
    s.backup_review={}
}

backup_action :: proc(s:^Session) {
    g:=&s.game
    if g.demo_mode {save_ui_tell(g,.Backup_Demo);return}
    probe:=check_profile_read(g)
    if probe!=.OK && probe!=.Missing {backup_disarm(s);save_ui_tell(g,.Backup_Path_Protected);return}
    if s.backup_until>s.elapsed && s.backup_review.valid {
        expected:=s.backup_review
        backup_disarm(s)
        stale:bool
        status:=restore_backup(g,profile_save_path(g),expected,&stale)
        if stale {save_ui_tell(g,.Backup_Changed);return}
        switch status {
        case .OK: fx_reset(s);g.save_token,_=read_progress_signature(profile_save_path(g));g.save_locked=!g.save_token.known;g.save_conflict_pending=false;g.last_protected_export={};g.panel=.None;g.npc_selected=-1;g.tool_pin=.None;g.guide={};if rl.IsWindowReady() {s.camera=fit_camera(g.player,g.player,1,s.overview)};save_ui_tell(g,.Backup_Restored)
        case .Protected: save_ui_tell(g,.Backup_Primary_Protected)
        case .Unsupported_Version: save_ui_tell(g,.Backup_Newer)
        case .Invalid: save_ui_tell(g,.Backup_Invalid)
        case .Missing: save_ui_tell(g,.Backup_Missing)
        case .Busy: backup_restore_busy(s)
        case .IO_Error: save_ui_tell(g,.Backup_IO)
        }
        return
    }
    backup_disarm(s)
    path:=profile_save_path(g)
    primary:=inspect_save_entry(path)
    if save_health_usable(primary.health) {save_ui_tell(g,.Backup_Healthy_Primary);return}
    if primary.health==.Unsupported {save_ui_tell(g,.Backup_Newer_Primary);return}
    if !primary.restorable || !primary.signature.known {save_ui_tell(g,.Backup_Unsafe);return}
    related:=fmt.aprintf("%s.bak",path)
    defer delete(related)
    backup:=inspect_save_entry(related)
    if save_health_usable(backup.health) && backup.signature.known {
        s.backup_review={true,primary.signature,backup.signature}
        s.backup_until=s.elapsed+3.3
        save_ui_tell(g,.Backup_Confirm)
    } else {save_ui_tell(g,.Backup_None_Readable)}

}











backup_restore_busy :: proc(s: ^Session) {
    // Require a fresh read-only preview on the next F8; never keep the old confirmation armed.
    backup_disarm(s)
    save_ui_tell(&s.game,.Backup_Busy)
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

