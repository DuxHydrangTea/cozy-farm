package cozy_farm_runtime
import rl "vendor:raylib"
import "core:fmt"

QA_DUSK_CONFLICT_MARKER :: "COZY QA SLEEP REVIEW CONFLICT\n"
test_dusk_guarded :: proc(o:Options) {
    mark,state:=save_read("qa-bed.marker")
    defer if mark!=nil {delete(mark)}
    test_require(state==.OK && string(mark)==QA_DUSK_CONFLICT_MARKER,"guarded dusk replay requires isolated fixture marker")
    g:=new_game()
    test_require(load_progress_guarded(&g,SAVE_FILE,&g.save_token)==.Missing,"guarded dusk refuses an existing primary")
    init_screen(o,true)
    defer rl.CloseWindow()
    g.day=7;g.clock=520;g.player=BED_POS;g.coins=205
    g.plots[0]={.Wheat,1,false}
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.E)
    test_require(s.game.panel==.Sleep_Check && !s.game.demo_mode,"normal non-demo bed opens real confirmation")
    newer:=new_game()
    newer.day=4;newer.coins=907
    test_require(save_game(&newer,SAVE_FILE)==.OK,"competing session writes a synthetic save before confirmation")
    before,st:=save_read(SAVE_FILE)
    defer if before!=nil {delete(before)}
    test_require(st==.OK,"fixture primary has readable bytes")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.day==7 && s.game.panel==.None,"canceling normal review leaves day unchanged")
    qa_press_key(&s,.E)
    qa_press_key(&s,.ENTER)
    test_require(s.game.day==8 && s.game.save_locked && s.game.save_conflict_pending,"confirmed sleep advances play but cannot replace competing save")
    after,result:=save_read(SAVE_FILE)
    defer if after!=nil {delete(after)}
    test_require(result==.OK && string(before)==string(after),"newer primary left byte-identical through cancel and confirmation")
    fmt.println("QA_TEST_PASS")
}
