package cozy_farm_runtime

import "core:fmt"
import "core:os"
import "core:strings"
import rl "vendor:raylib"

// For QA-provisioned synthetic workspaces only. A direct invocation in a farm folder
// cannot create or restore any of these files without a dedicated fixture marker.
ROUND5_MARKER :: "qa-round5-synthetic.marker"
ROUND5_BACKUP :: "cozy-save.json.bak"
ROUND5_OWNER :: "synthetic-round5-fixtures"

round5_fixture_scope :: proc() {
    test_require(read_same_save_health(ROUND5_MARKER, transmute([]byte)string(ROUND5_OWNER)),
                 "save QA requires an explicit isolated fixture workspace")
}

round5_write_game :: proc(path:string,coins:int) {
    g:=new_game();g.coins=coins
    bytes,state:=save_payload(&g)
    defer delete(bytes)
    test_require(state==.OK && os.write_entire_file(path,bytes)==nil,"write a generated progress revision")
}

round5_read_game :: proc(path:string,coins:int)->bool {
    probe:=new_game()
    return load_game(&probe,path)==.OK && probe.coins==coins
}

round5_existing_archives :: proc(pattern:string)->[]string {
    paths,err:=os.glob(pattern)
    test_require(err==nil,"enumerate only the synthetic recovery archives")
    return paths
}

round5_drop_archive_names :: proc(paths:[]string) {
    for path in paths {delete(path)}
    delete(paths)
}

round5_poke :: proc(s:^Session,native:bool) {
    if native {qa_press_key(s,.F8)} else {backup_action(s)}
}

round5_save_confirm :: proc(s:^Session,native:bool) {
    test_require(check_profile_read(&s.game)==.OK && profile_entry_status(SAVE_FILE,false)==.Missing &&
                 profile_entry_status(ROUND5_BACKUP,false)==.Missing,"recovery begins with no primary or backup in the fixture")
    round5_write_game(ROUND5_BACKUP,511)
    round5_poke(s,native)
    test_require(s.backup_until>s.elapsed && s.backup_review.valid &&
                 !s.backup_review.primary.present && s.backup_review.backup.present,
                 "first F8 fingerprints missing primary and validates exact backup without writing")
    if native {qa_render_panel(s,"qa-recovery-preview.png")}
    round5_write_game(ROUND5_BACKUP,522)
    round5_poke(s,native)
    test_require(!s.backup_review.valid && s.game.coins==24 && profile_entry_status(SAVE_FILE,false)==.Missing &&
                 round5_read_game(ROUND5_BACKUP,522),"expired backup evidence cannot restore newer validated bytes")
    round5_poke(s,native)
    external :: "{synthetic-different-primary"
    test_require(os.write_entire_file(SAVE_FILE,external)==nil,"simulate new malformed bytes after the review")
    round5_poke(s,native)
    test_require(!s.backup_review.valid && s.game.coins==24 && read_same_save_health(SAVE_FILE,transmute([]byte)string(external)),
                 "changed primary after first F8 is preserved; prior approval is disarmed")
    before:=round5_existing_archives("cozy-save.json.corrupt-*.json")
    defer round5_drop_archive_names(before)
    test_require(len(before)==0,"stale confirmations never archive or replace a file")
    round5_poke(s,native)
    s.elapsed=s.backup_until+0.1
    round5_poke(s,native)
    test_require(s.backup_review.valid && s.backup_until>s.elapsed && s.game.coins==24 &&
                 read_same_save_health(SAVE_FILE,transmute([]byte)string(external)),
                 "expired F8 only starts a new preview, without writing")
    round5_poke(s,native)
    after:=round5_existing_archives("cozy-save.json.corrupt-*.json")
    defer round5_drop_archive_names(after)
    test_require(!s.backup_review.valid && s.game.coins==522 && round5_read_game(SAVE_FILE,522) &&
                 round5_read_game(ROUND5_BACKUP,522),"matching confirmation restores only the reviewed revision")
    test_require(len(after)==1 && read_same_save_health(after[0],transmute([]byte)string(external)),
                 "successful restore archives exactly the previous malformed bytes")
    round5_poke(s,native)
    test_require(!s.backup_review.valid && round5_read_game(SAVE_FILE,522),"healthy primary cannot arm F8 restore")
}

round5_snapshot_later :: proc() {
    g:=new_game()
    g.save_locked=true;g.save_conflict_pending=true;g.coins=887
    manual_snapshot(&g)
    test_require(g.last_protected_export.known && !g.save_conflict_pending,
                 "F6 records the exact conflict snapshot without unlocking progress")
    initial:=round5_existing_archives("cozy-save.snapshot-*.json")
    defer round5_drop_archive_names(initial)
    test_require(len(initial)==1 && round5_read_game(initial[0],887),"first conflict export is the generated farm state")
    test_require(save_after_exit(&g)==.Protected,"unchanged exported session exits without touching primary")
    repeat:=round5_existing_archives("cozy-save.snapshot-*.json")
    defer round5_drop_archive_names(repeat)
    test_require(len(repeat)==len(initial),"exit does not duplicate an identical F6 export")
    g.coins=998
    test_require(save_after_exit(&g)==.Protected && round5_read_game(SAVE_FILE,522) && round5_read_game(ROUND5_BACKUP,522),
                 "edits after F6 remain separate and leave primary and backup intact")
    updated:=round5_existing_archives("cozy-save.snapshot-*.json")
    defer round5_drop_archive_names(updated)
    newer:=false
    for path in updated { if path!=initial[0] && round5_read_game(path,998) {newer=true} }
    test_require(len(updated)==2 && newer && round5_read_game(initial[0],887),
                 "close preserves newer edits while the old conflict snapshot still loads independently")
}

round5_snapshot_nonconflict :: proc() {
    g:=new_game();g.save_locked=true;g.coins=712
    manual_snapshot(&g)
    test_require(g.last_protected_export.known && !g.save_conflict_pending,
                 "F6 tracks a protected session even without a pending multi-window conflict")
    g.coins=713
    _=save_after_exit(&g)
    snapshots:=round5_existing_archives("cozy-save.snapshot-*.json")
    defer round5_drop_archive_names(snapshots)
    found:=false
    for name in snapshots {if round5_read_game(name,713) {found=true}}
    test_require(found && len(snapshots)==4 && round5_read_game(SAVE_FILE,522),
                 "a later edit to any protected session survives exit only as a separate snapshot")
}

round5_preferences_bound :: proc() {
    fixture :: "qa-round5-options.json"
    base :: `{"version":1,"preferences":{"reduced_motion":false,"overview":true,"high_contrast":false,"diagnostics":false}}`
    padding:=strings.repeat(" ",SETTINGS_MAX_BYTES-len(base))
    defer delete(padding)
    exact:=fmt.aprintf("%s%s",base,padding)
    defer delete(exact)
    above:=fmt.aprintf("%s ",exact)
    defer delete(above)
    test_require(os.write_entire_file(fixture,exact)==nil,"create exactly 4096 bytes of generated preferences")
    chosen, key, valid:=load_settings(fixture)
    test_require(valid==.OK && chosen.overview && key.bytes==SETTINGS_MAX_BYTES,"read valid preferences exactly at the file limit")
    test_require(os.write_entire_file(fixture,above)==nil,"create one byte beyond the preference cap")
    _, unknown, refused:=load_settings(fixture)
    test_require(refused==.Invalid && !unknown.known && save_settings(chosen,fixture,&key)==.Invalid &&
                 read_same_save_health(fixture,transmute([]byte)above),
                 "oversized preferences are rejected before decoding and never rewritten")
}

test_round5_save_safety :: proc() {
    round5_fixture_scope()
    s:=Session{game=new_game(),elapsed=10}
    round5_save_confirm(&s,false)
    round5_snapshot_later()
    round5_snapshot_nonconflict()
    round5_preferences_bound()
    fmt.println("QA_TEST_PASS")
}

test_round5_save_ui :: proc(o:Options) {
    round5_fixture_scope()
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game()
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=10}
    round5_save_confirm(&s,true)
    fmt.println("QA_TEST_PASS")
}

test_round5_save_path_guards :: proc() {
    round5_fixture_scope()
    g:=new_game();g.save_token={known=true}
    test_require(progress_files_status(SAVE_FILE)==.Protected &&
                 save_current_profile(&g)==.Protected && save_after_exit(&g)==.Protected,
                 "Main refuses a redirect to an isolated directory before a progress write")
    reload_progress(&g)
    test_require(g.save_locked && g.coins==24 && strings.contains(g.notice,"not safe"),
                 "Main reload also stops before reading a redirected file")
    test_require(progress_files_status("qa-good-primary.json")==.Protected,
                 "a redirect on the backup alone protects an otherwise regular primary")
    key:=Progress_Stamp{known=true}
    _,_,read:=load_settings(SETTINGS_FILE)
    test_require(read==.Protected && save_settings({},SETTINGS_FILE,&key)==.Protected,
                 "global preferences cannot read or write a redirected file")
    fmt.println("QA_TEST_PASS")
}
