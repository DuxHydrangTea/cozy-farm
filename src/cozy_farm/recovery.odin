package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Backup_Review :: struct {
    valid:bool,
    primary,backup:Progress_Stamp,
    wall_deadline:f64,
}

backup_disarm :: proc(s:^Session) {
    s.backup_until=0
    s.backup_review={}
    s.game.save_feedback.preview_live=false
}

backup_clock_now :: proc()->f64 {
    return rl.GetTime() if rl.IsWindowReady() else 0
}
backup_recent :: proc(s:^Session,now:f64)->bool {
    return s.backup_review.valid && s.backup_until>s.elapsed &&
        (s.backup_review.wall_deadline==0 || (now>=0 && now<s.backup_review.wall_deadline))
}

backup_action :: proc(s:^Session) -> (restored:bool) {
    g:=&s.game
    if g.demo_mode {save_ui_tell(g,.Backup_Demo);return}
    probe:=check_profile_read(g)
    if probe!=.OK && probe!=.Missing {backup_disarm(s);save_ui_tell(g,.Backup_Path_Protected);return}
    if backup_recent(s,backup_clock_now()) {
        expected:=s.backup_review
        backup_disarm(s)
        stale:bool
        status:=restore_backup(g,profile_save_path(g),expected,&stale)
        if stale {save_ui_tell(g,.Backup_Changed);return}
        switch status {
        case .OK: fx_reset(s);g.save_token,_=read_progress_signature(profile_save_path(g));g.save_locked=!g.save_token.known;g.save_conflict_pending=false;g.last_protected_export={};g.panel=.None;g.npc_selected=-1;g.tool_pin=.None;g.guide={};if rl.IsWindowReady() {s.camera=fit_camera(g.player,g.player,1,s.overview)};save_ui_tell(g,.Backup_Restored);return true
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
        wall:=backup_clock_now()
        s.backup_review={valid=true,primary=primary.signature,backup=backup.signature,
                         wall_deadline=wall+3.3 if rl.IsWindowReady() else 0}
        s.backup_until=s.elapsed+3.3
        save_ui_tell(g,.Backup_Confirm)
    } else {save_ui_tell(g,.Backup_None_Readable)}
    return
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

