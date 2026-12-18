package cozy_farm_runtime
import "core:fmt"
import rl "vendor:raylib"

test_guide_shortcuts :: proc() {
    init_screen(Options{w=960,h=600},true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    s.game.guide.pin=.Field
    qa_press_key(&s,.M)
    test_require(s.game.panel==.Map && s.game.guide.pin==.Field,"M opens map with current pin intact")
    qa_press_key(&s,.C)
    test_require(s.game.panel==.Map && s.game.guide.pin==.None,"C clears a map pin instead of opening the calendar")
    qa_press_key(&s,.ESCAPE)
    qa_press_key(&s,.C)
    test_require(s.game.panel==.Calendar,"C from the world still opens the calendar")
    test_require(profile_entry_status(SAVE_FILE,false)==.Missing,"shortcut navigation wrote no progress")
    fmt.println("QA_TEST_PASS")
}
