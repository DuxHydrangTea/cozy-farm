package cozy_farm_runtime

import "core:fmt"
import "core:os"
import "core:time"

LEASE_QA_SAVE :: "qa-lease-primary.json"
LEASE_QA_OPTIONS :: "qa-lease-options.json"
LEASE_QA_SIGNAL :: "qa-write-lease.release"

test_write_lease_prepare :: proc() {
    save_write_fixture_scope()
    test_require(profile_entry_status(LEASE_QA_SAVE,false)==.Missing &&
        profile_entry_status(LEASE_QA_OPTIONS,false)==.Missing,"isolated lease fixtures start empty")
    g:=new_game();g.coins=37;stamp:=Progress_Stamp{known=true}
    test_require(save_progress_guarded(&g,LEASE_QA_SAVE,&stamp)==.OK,"first noncontended progress write works")
    options:=Game_Settings{vietnamese_ui=true}
    setup:=Progress_Stamp{known=true}
    test_require(save_settings(options,LEASE_QA_OPTIONS,&setup)==.OK,"first noncontended options write works")
    fmt.println("QA_TEST_PASS")
}

test_write_lease_hold :: proc() {
    save_write_fixture_scope()
    test_require(profile_entry_status(LEASE_QA_SIGNAL,false)==.Missing,"isolated release signal starts absent")
    lease,state:=save_write_enter()
    test_require(state==.OK,"holder acquired native save lease")
    defer save_write_leave(lease)
    fmt.println("QA_WRITE_LEASE_HELD")
    for _ in 0..<480 {
        if profile_entry_status(LEASE_QA_SIGNAL,false)==.OK {break}
        time.sleep(25*time.Millisecond)
    }
    fmt.println("QA_TEST_PASS")
}

test_write_lease_busy :: proc() {
    save_write_fixture_scope()
    g:=new_game();stamp:Progress_Stamp
    prev, status:=save_read(LEASE_QA_SAVE)
    defer delete(prev)
    test_require(status==.OK && load_progress_guarded(&g,LEASE_QA_SAVE,&stamp)==.OK && g.coins==37,
        "existing progress can still be read while another process writes")
    before:=stamp
    g.coins=81
    test_require(save_progress_guarded(&g,LEASE_QA_SAVE,&stamp)==.Busy && stamp==before,
        "simultaneous guarded writer refuses without touching current stamp")
    test_require(save_game(&g,LEASE_QA_SAVE)==.Busy,"public direct writer cannot bypass lease")
    test_require(restore_backup(&g,LEASE_QA_SAVE)==.Busy,"confirmed recovery cannot bypass lease")
    opt,key,read_state:=load_settings(LEASE_QA_OPTIONS)
    test_require(read_state==.OK && opt.vietnamese_ui,"busy lease permits read-only preferences")
    stored:=key;opt.overview=true
    test_require(save_settings(opt,LEASE_QA_OPTIONS,&key)==.Busy && key==stored,"option writer shares the same protection")
    final,after:=save_read(LEASE_QA_SAVE)
    defer delete(final)
    test_require(after==.OK && string(prev)==string(final) && profile_entry_status(LEASE_QA_SAVE+".bak",false)==.Missing,
        "rejecting competing writes preserves exact bytes and creates no backup")
    test_require(profile_entry_status(SAVE_FILE,false)==.Missing && profile_entry_status(SETTINGS_FILE,false)==.Missing,
        "lease validation uses only synthetic paths")
    fmt.println("QA_TEST_PASS")
}

test_write_lease_after :: proc() {
    save_write_fixture_scope()
    g:=new_game();stamp:Progress_Stamp
    old, status:=save_read(LEASE_QA_SAVE)
    defer delete(old)
    test_require(status==.OK && load_progress_guarded(&g,LEASE_QA_SAVE,&stamp)==.OK && g.coins==37,
        "after release prior revision is still the only primary")
    g.coins=81
    stale:=stamp
    test_require(save_progress_guarded(&g,LEASE_QA_SAVE,&stamp)==.OK,"fresh writer can acquire released lease")
    test_require(save_progress_guarded(&g,LEASE_QA_SAVE,&stale)==.Protected,"old observer is still rejected after another save")
    backup, after:=save_read(LEASE_QA_SAVE+".bak")
    defer delete(backup)
    test_require(after==.OK && string(backup)==string(old),"fresh write keeps exact previous backup")
    settings,token,state:=load_settings(LEASE_QA_OPTIONS)
    settings.overview=true
    test_require(state==.OK && save_settings(settings,LEASE_QA_OPTIONS,&token)==.OK,"options can update after release")
    test_require(profile_entry_status(SAVE_FILE,false)==.Missing && profile_entry_status(SETTINGS_FILE,false)==.Missing,
        "post-release tests still do not touch gameplay paths")
    fmt.println("QA_TEST_PASS")
}
