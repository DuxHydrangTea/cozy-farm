package cozy_farm_runtime
import rl "vendor:raylib"
import "core:fmt"

QA_EXIT_MARKER :: "qa-normal-exit.marker"
QA_EXIT_MISSING :: "COZY QA NORMAL EXIT MISSING\n"
QA_EXIT_PROTECTED :: "COZY QA NORMAL EXIT PROTECTED\n"
QA_EXIT_CORRUPT :: "NOT A SAVE, ISOLATED QA FIXTURE\n"

qa_exit_inputs :: proc(frame:int) {
    switch frame {
    case 0: rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.TWO),0,0,0}})
    case 1:
        rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.TWO),0,0,0}})
        rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.D),0,0,0}})
    case 4: rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.D),0,0,0}})
    }
}
test_normal_exit :: proc(o:Options) {
    marked,st:=save_read(QA_EXIT_MARKER)
    test_require(st==.OK,"requires isolated normal-exit marker")
    defer delete(marked)
    negative:=string(marked)==QA_EXIT_PROTECTED
    test_require(negative || string(marked)==QA_EXIT_MISSING,"normal-exit marker exact")
    data,exists:=save_read(SAVE_FILE)
    defer if data!=nil {delete(data)}
    if negative {
        test_require(exists==.OK && string(data)==QA_EXIT_CORRUPT,"refuse any file other than isolated corrupt fixture")
    } else {
        test_require(exists==.Missing,"refuse populated directory for new normal-exit fixture")
    }
    qa:=o
    qa.demo_mode=false
    qa.qa_frames=5
    result:=run_game(qa)
    if negative {
        after,res:=save_read(SAVE_FILE)
        defer if after!=nil {delete(after)}
        test_require(result==.Protected && res==.OK && string(after)==QA_EXIT_CORRUPT,"normal protected exit cannot replace existing corrupt primary")
    } else {
        test_require(result==.OK,"real run_game loop uses normal exit autosave")
    }
    fmt.println("QA_TEST_PASS")
}
test_normal_exit_read :: proc() {
    marker,st:=save_read(QA_EXIT_MARKER)
    defer if marker!=nil {delete(marker)}
    test_require(st==.OK && string(marker)==QA_EXIT_MISSING,"accept only the isolated positive exit fixture")
    g:=new_game()
    test_require(load_progress_guarded(&g,SAVE_FILE,&g.save_token)==.OK,"fresh process reopens main-loop exit save")
    test_require(g.slot==1 && g.day==1 && g.clock>0,"real hotbar key and elapsed time survive normal close")
    test_require(g.player.x>FARM_START.x && g.player.y==FARM_START.y,"real character motion survives normal close")
    fmt.println("QA_TEST_PASS")
}

QA_EXIT_CONFLICT :: "COZY QA EXIT CONFLICT COPY\n"
QA_EXIT_MANUAL_COPY :: "COZY QA EXIT MANUAL COPY\n"
test_exit_conflict_copy :: proc() {
    marked,st:=save_read(QA_EXIT_MARKER)
    defer if marked!=nil {delete(marked)}
    mode_manual:=string(marked)==QA_EXIT_MANUAL_COPY
    test_require(st==.OK && (string(marked)==QA_EXIT_CONFLICT || mode_manual),"isolated conflict-copy marker")
    existing,old_st:=save_read(SAVE_FILE)
    defer if existing!=nil {delete(existing)}
    test_require(old_st==.Missing,"real exit-conflict test refuses existing primary")
    stale:=new_game()
    test_require(load_progress_guarded(&stale,SAVE_FILE,&stale.save_token)==.Missing,"older window starts without a primary")
    newer:=new_game()
    newer.coins=808
    test_require(save_game(&newer,SAVE_FILE)==.OK,"newer window saves first")
    stale.coins=405
    manual_save(&stale)
    test_require(stale.save_locked && stale.save_conflict_pending,"old window is locked after manual stale attempt")
    if mode_manual {
        manual_snapshot(&stale)
        test_require(!stale.save_conflict_pending,"explicit F6 clears auto-export for this conflict")
    }
    test_require(save_after_exit(&stale)==.Protected,"normal close cannot overwrite newer primary")
    readback:=new_game()
    test_require(load_game(&readback,SAVE_FILE)==.OK && readback.coins==808,"newer primary kept exact after stale exit")
    fmt.println("QA_TEST_PASS")
}

