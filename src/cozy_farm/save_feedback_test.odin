package cozy_farm_runtime

import "core:fmt"
import "core:os"
import "core:strings"
import "core:testing"
import rl "vendor:raylib"

SAVE_FEEDBACK_FIXTURE_OWNER :: "COZY FARM ISOLATED SAVE FEEDBACK"

save_feedback_latest_kind :: proc(g:^Game)->Save_UI_Notice {
    entry,ok:=save_feedback_recent(&g.save_feedback,0)
    return entry.kind if ok else .Load_Initial
}

// root-odin-test: save_feedback_ring_test
save_feedback_ring_test :: proc(t:^testing.T) {
    g:=new_game()
    before,bs:=save_payload(&g)
    defer delete(before)
    saved_path:="C:/synthetic-parent/profiles/cozy-abcdefghijklmnopqrstuvwx.snapshot-0123456789.json"
    save_ui_tell(&g,.Snapshot_Succeeded,saved_path)
    last,ok:=save_feedback_recent(&g.save_feedback,0)
    safe:=save_feedback_basename(last)
    testing.expect(t,ok && safe==os.base(saved_path) && !strings.contains(safe,"synthetic-parent"))
    en:=save_feedback_display_text(&g)
    g.vi_ui=true
    vi:=save_feedback_display_text(&g)
    testing.expect(t,strings.contains(en,safe) && strings.contains(vi,safe) && vi!=en)
    tell(&g,"ordinary farm feedback")
    testing.expect(t,save_feedback_display_text(&g)=="ordinary farm feedback" &&
        save_feedback_latest_kind(&g)==.Snapshot_Succeeded)
    for day in 1..=9 {
        g.day=day
        save_ui_tell(&g,.Save_Busy)
    }
    testing.expect(t,g.save_feedback.count==SAVE_FEEDBACK_COUNT && g.save_feedback.omitted)
    for offset in 0..<SAVE_FEEDBACK_COUNT {
        row,present:=save_feedback_recent(&g.save_feedback,offset)
        testing.expect(t,present && row.day==9-offset && row.file_bytes==0)
    }
    g.day=1
    after,as:=save_payload(&g)
    defer delete(after)
    testing.expect(t,bs==.OK && as==.OK && string(before)==string(after))
    g=new_game()
    save_ui_tell(&g,.Snapshot_Succeeded,"/synthetic/cozy.snapshot-unsafe path.json")
    invalid,_:=save_feedback_recent(&g.save_feedback,0)
    testing.expect(t,invalid.file_bytes==0)
    testing.expect(t,save_feedback_snapshot_failure(.IO_Error)==.Snapshot_Failed &&
        save_feedback_snapshot_failure(.Protected)==.Snapshot_Protected &&
        save_feedback_snapshot_failure(.Invalid)==.Snapshot_Invalid)
}

// root-odin-test: save_feedback_copy_test
save_feedback_copy_test :: proc(t:^testing.T) {
    g:=new_game()
    g.save_locked=true
    testing.expect(t,save_feedback_badge(&g)==.Protected)
    g.save_conflict_pending=true
    testing.expect(t,save_feedback_badge(&g)==.Conflict)
    g.demo_mode=true
    testing.expect(t,save_feedback_badge(&g)==.Demo)
    for i in Save_Feedback_Badge {
        if i!=.None {
            text:=save_feedback_badge_copy(i,true)
            testing.expect(t,vi_supported(text) && vi_width(text,15)<340 && text!=save_feedback_badge_copy(i,false))
        }
    }
    testing.expect(t,save_feedback_history_copy(.Backup_Confirm,false)=="Backup reviewed. No file was written.")
    testing.expect(t,save_ui_notice(.Load_Initial,false)=="Welcome! Select 2, then plant in a plot." &&
        save_ui_notice(.Load_Succeeded,false)=="Welcome back to Cozy Hollow." &&
        save_ui_notice(.Reload_Succeeded,false)!=save_ui_notice(.Load_Succeeded,false))
}

test_save_feedback_native :: proc(o:Options) {
    test_require(read_same_save_health("qa-save-feedback.marker",transmute([]byte)string(SAVE_FEEDBACK_FIXTURE_OWNER)) &&
        profile_entry_status(SAVE_FILE,false)==.Missing &&
        profile_entry_status(SAVE_FILE+".bak",false)==.Missing &&
        profile_entry_status(PROFILE_DIRECTORY,true)==.Missing,
        "save-feedback requires a fresh, explicitly marked synthetic work directory")
    save_write_fixture_scope()
    init_screen(o,true)
    defer rl.CloseWindow()
    test_save_feedback_reload_and_export()
    test_save_feedback_preview_and_health()
    fmt.println("QA_TEST_PASS")
}

test_save_feedback_reload_and_export :: proc() {
    g:=new_game()
    g.vi_ui=true;g.coins=167
    test_require(!reload_progress(&g) && g.coins==167 && save_feedback_latest_kind(&g)==.Reload_Missing,
        "F9 missing keeps the session and reports distinctly from first launch")
    g.save_profile="feedback-backup"
    path:=profile_save_path(&g)
    bak:=fmt.tprintf("%s.bak",path)
    test_require(prepare_profile_save(&g)==.OK && save_game(&g,bak)==.OK &&
        !reload_progress(&g) && g.coins==167 && g.save_locked && save_feedback_latest_kind(&g)==.Reload_Missing_Backup,
        "F9 missing with a legitimate backup retains play and names the read-only review option")
    g.save_profile="feedback-newer"
    path=profile_save_path(&g)
    bak=fmt.tprintf("%s.bak",path)
    too_new:=transmute([]byte)string("{\"version\":999}")
    test_require(save_write_atomic(bak,too_new)==.OK &&
        !reload_progress(&g) && g.coins==167 && g.save_locked &&
        save_feedback_latest_kind(&g)==.Reload_Missing_Protected && read_same_save_health(bak,too_new),
        "F9 missing with a newer backup reports protection and leaves its bytes untouched")
    invalid:=transmute([]byte)string("{broken")
    g.save_profile="feedback-invalid-backup"
    path=profile_save_path(&g)
    bak=fmt.tprintf("%s.bak",path)
    test_require(save_write_atomic(bak,invalid)==.OK &&
        !reload_progress(&g) && g.coins==167 && !g.save_locked &&
        save_feedback_latest_kind(&g)==.Reload_Missing_Invalid_Backup && read_same_save_health(bak,invalid),
        "F9 missing with an invalid backup explains it without changing the underlying protection policy")
    g.save_profile="feedback-invalid"
    path=profile_save_path(&g)
    test_require(save_write_atomic(path,invalid)==.OK && !reload_progress(&g) && g.coins==167 &&
        save_feedback_latest_kind(&g)==.Reload_Invalid && read_same_save_health(path,invalid),
        "F9 distinguishes malformed primary, protects its exact bytes, and keeps the session")
    g.save_profile="feedback-unsupported"
    path=profile_save_path(&g)
    test_require(save_write_atomic(path,too_new)==.OK && !reload_progress(&g) && g.coins==167 &&
        save_feedback_latest_kind(&g)==.Reload_Unsupported && read_same_save_health(path,too_new),
        "F9 distinguishes an unsupported primary without overwriting or replacing live progress")
    g.save_profile="";g.save_locked=false
    old:=new_game();old.day=3;old.coins=99
    test_require(save_game(&old,SAVE_FILE)==.OK && reload_progress(&g) && g.day==3 && g.coins==99 &&
        save_feedback_latest_kind(&g)==.Reload_Succeeded && !g.save_locked &&
        profile_entry_status(SAVE_FILE+".bak",false)==.Missing,
        "F9 reports an actual reload, and does not write or create a backup")
    original,st:=read_progress_signature(SAVE_FILE)
    test_require(st==.OK,"synthetic primary fingerprint is available")
    manual_snapshot(&g)
    row,ok:=save_feedback_recent(&g.save_feedback,0)
    filename:=save_feedback_basename(row)
    disk,disk_status:=read_progress_signature(filename)
    after,after_status:=read_progress_signature(SAVE_FILE)
    test_require(ok && row.kind==.Snapshot_Succeeded && disk_status==.OK && disk==original &&
        after_status==.OK && after==original && profile_entry_status(SAVE_FILE+".bak",false)==.Missing &&
        strings.contains(save_feedback_display_text(&g),filename),
        "F6 receipt gives the actual local basename without changing primary or backup")
    g.save_profile="abcdefghijklmnopqrstuvwx"
    manual_snapshot(&g)
    row,ok=save_feedback_recent(&g.save_feedback,0)
    filename=save_feedback_basename(row)
    test_require(ok && filename!="" && strings.has_prefix(filename,"cozy-abcdefghijklmnopqrstuvwx.snapshot-") &&
        profile_entry_status(fmt.tprintf("%s/%s",PROFILE_DIRECTORY,filename),false)==.OK &&
        profile_entry_status(profile_save_path(&g),false)==.Missing,
        "long named profile exports a real scoped file and reveals no parent path")
    g.save_profile="r14-blocked"
    path=profile_save_path(&g)
    test_require(os.make_directory(path)==nil,"generated directory-instead-of-file fixture created")
    sentinel:=fmt.tprintf("%s/held.txt",path)
    test_require(save_write_atomic(sentinel,invalid)==.OK,"protected fixture sentinel written")
    manual_snapshot(&g)
    row,ok=save_feedback_recent(&g.save_feedback,0)
    test_require(ok && row.kind==.Snapshot_Protected && save_feedback_basename(row)=="" &&
        read_same_save_health(sentinel,invalid),"protected F6 leaves the fixture intact and leaks no previous basename")
    g.save_profile="";g.coins=-1
    manual_snapshot(&g)
    test_require(save_feedback_latest_kind(&g)==.Snapshot_Invalid,"invalid current progress reports a distinct export failure")
}

test_save_feedback_preview_and_health :: proc() {
    g:=new_game()
    g.save_profile="feedback-backup"
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=1}
    backup_action(&s)
    test_require(s.backup_review.valid && save_feedback_latest_kind(&s.game)==.Backup_Confirm &&
        strings.contains(save_feedback_display_text(&s.game),"Press F8 again"),
        "actual R8 preview advertises F8 only while its existing authorization is active")
    s.backup_review.wall_deadline=backup_clock_now()-1
    before:=s.backup_review
    until:=s.backup_until
    save_feedback_preview_reconcile(&s)
    test_require(s.backup_review==before && s.backup_until==until && !s.game.save_feedback.preview_live &&
        !strings.contains(save_feedback_display_text(&s.game),"Press F8 again"),
        "wall expiry hides the instruction without changing the actual recovery deadline or fingerprint")
    backup_action(&s)
    _=window_pause_guard(&s,true,false,false)
    test_require(!s.backup_review.valid && !strings.contains(save_feedback_display_text(&s.game),"Press F8 again") &&
        profile_entry_status(profile_save_path(&s.game),false)==.Missing,
        "focus disarm clears the prompt without creating a primary")
    s.window_pause={}
    g=new_game()
    test_require(load_progress_guarded(&g,SAVE_FILE,&g.save_token)==.OK,"fixture loads known primary")
    s.game=g
    qa_press_key(&s,.F12)
    old:=s.save_health
    checks:=s.game.save_feedback.checks
    newer:=new_game();newer.day=6;newer.coins=759
    test_require(save_game(&newer,SAVE_FILE)==.OK,"competing synthetic writer updates the fixture after observation")
    qa_press_key(&s,.TAB)
    test_require(s.save_review_open && s.save_health==old && s.game.save_feedback.checks==checks,
       "Compare uses the captured snapshot without another read")
    qa_press_key(&s,.V)
    history:=s.game.save_feedback
    qa_press_key(&s,.F5)
    qa_press_key(&s,.F6)
    qa_press_key(&s,.F8)
    qa_press_key(&s,.F9)
    test_require(save_feedback_displayed(&s) && s.save_health==old && s.game.save_feedback==history &&
        !s.backup_review.valid && s.game.day==3,"read-only Recent Results never executes persistence shortcuts")
    qa_press_key(&s,.ESCAPE)
    test_require(!save_feedback_displayed(&s) && s.game.panel==.Save_Health && s.save_review_open &&
        s.game.save_feedback.checks==checks,"History Back restores Compare exactly, with no extra reads")
    _,refresh:=save_feedback_health_chips(true,rl.GetScreenWidth(),rl.GetScreenHeight())
    cursor:=rl.Vector2{refresh.x+refresh.width/2,refresh.y+refresh.height/2}
    runtime_pointer_event(cursor,true)
    step(&s,0.017,true)
    runtime_pointer_event(cursor,false)
    qa_tick(&s,0.017)
    test_require(s.save_health==old && s.game.save_feedback.checks==checks && s.save_review_open,
        "stale Refresh pointer leaves the health snapshot and check count untouched")
    qa_press_key(&s,.R)
    test_require(s.game.save_feedback.checks==checks+1 && s.game.save_feedback.manual_checked && s.save_health.primary_detail.day==6 &&
        s.save_health.conflict && s.save_review_open && s.game.day==3 && !s.backup_review.valid,
        "explicit Refresh observes one changed snapshot, does not replace gameplay or arm recovery")
    pad_enabled=true;pad_mock=true
    defer {pad_mock=false;pad_frame={}}
    mock_button(&s,.LEFT_TRIGGER_1)
    pad_history:=save_feedback_displayed(&s)
    mock_button(&s,.RIGHT_FACE_RIGHT)
    history_rect,_:=save_feedback_health_chips(true,rl.GetScreenWidth(),rl.GetScreenHeight())
    qa_click_screen(&s,{history_rect.x+20,history_rect.y+10})
    click_history:=save_feedback_displayed(&s)
    hr:=read_panel_close_rect(save_feedback_view_rect(rl.GetScreenWidth(),rl.GetScreenHeight()))
    qa_click_screen(&s,{hr.x+12,hr.y+12})
    test_require(pad_history && click_history && !save_feedback_displayed(&s) && s.save_review_open,
        "gamepad and pointer reach History and return to the same Compare tab")
    g=new_game();g.demo_mode=true
    s.game=g
    show_save_health(&s)
    qa_press_key(&s,.R)
    mock_button(&s,.RIGHT_FACE_UP)
    test_require(!s.save_health_checked && s.game.save_feedback.checks==0 && !s.save_health.primary_detail.valid,
        "Demo Refresh never probes a real or fixture profile")
}
