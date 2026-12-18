package cozy_farm_runtime
import "core:fmt"

DEMO_QA_MARKER :: "COZY FARM ISOLATED DEMO SAVE FIXTURE\n"
test_demo_mode :: proc() {
    fixture,read_err:=save_read(SAVE_FILE)
    test_require(read_err==.OK && string(fixture)==DEMO_QA_MARKER,"isolated demo marker required; no live save accepted")
    defer delete(fixture)
    g:=new_game()
    g.demo_mode=true
    g.coins=125
    s:=Session{game=g}
    reload_progress(&s.game)
    test_require(s.game.coins==125 && s.game.notice=="Load is disabled in demo mode.","demo F9 never loads the primary")
    manual_save(&s.game)
    test_require(s.game.notice=="Saving is disabled in demo mode.","demo F5 skips save")
    manual_snapshot(&s.game)
    test_require(s.game.notice=="Snapshot export is disabled in demo mode.","demo F6 skips export")
    backup_action(&s)
    test_require(s.game.notice=="Backup access is disabled in demo mode." && s.backup_until==0,"demo F8 cannot recover a save")
    s.game.clock=DUSK
    _=interact(&s.game,{.Bed,0})
    test_require(s.game.day==2 && s.game.clock==0 && s.game.notice=="A new morning. Demo did not access your save.","demo sleeps without disk save")
    after,err:=save_read(SAVE_FILE)
    test_require(err==.OK && string(after)==DEMO_QA_MARKER,"demo primary fixture unchanged byte for byte")
    delete(after)
    fmt.println("QA_TEST_PASS")
}


