package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

test_town_civic_input :: proc(o:Options) {
    init_screen(o,true,true)
    test_require(qa_window_is_hidden(),"native Town civic input stays hidden and never steals focus")
    defer rl.CloseWindow()
    pad_enabled,pad_mock=true,true
    g:=new_game();g.demo_mode=true;g.area=.Town;g.day=7;g.clock=FESTIVAL_OPEN
    g.player=festival_neighbor_point(0)
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.E)
    test_require(s.game.panel==.NPC && s.game.npc_selected==0,"the existing action opens a real plaza neighbor at the fair")
    before:=s.game
    qa_press_key(&s,.H)
    test_require(s.game.guide.show_neighbor_story && festival_greet_marks(&s)=={},
        "the Stories view makes the greeting available but never records it on open")
    qa_press_key(&s,.ENTER)
    test_require(festival_greet_marks(&s)=={true,false} && s.game.quests==before.quests &&
        s.game.coins==before.coins && s.game.inv==before.inv && s.game.clock==before.clock,
        "native Enter greets Mira without changing any quest, time or balance")
    qa_press_key(&s,.ENTER)
    test_require(festival_greet_marks(&s)=={true,false},"extra Enter during the same story cannot greet twice")
    qa_press_key(&s,.ESCAPE)
    s.game.player=festival_neighbor_point(1)
    qa_press_key(&s,.E)
    qa_press_key(&s,.H)
    greeting:=festival_greet_rect(quest_panel_rect(false))
    qa_click_screen(&s,{greeting.x+30,greeting.y+13})
    test_require(festival_greet_marks(&s)=={true,true} && s.game.npc_selected==1,
        "native clicking the distinct Stories button greets Theo and completes the pair")
    qa_press_key(&s,.ESCAPE)
    s.game.day=14;s.game.clock=FESTIVAL_OPEN;s.game.player=festival_neighbor_point(1)
    qa_press_key(&s,.E)
    qa_pad_simultaneous(&s,.LEFT_TRIGGER_1,.RIGHT_FACE_DOWN)
    test_require(s.game.guide.show_neighbor_story && festival_greet_marks(&s)=={},
        "controller Stories evades simultaneous A; no greeting before a separate press")
    qa_pad_simultaneous(&s,.RIGHT_FACE_DOWN)
    test_require(festival_greet_marks(&s)=={false,true} && s.game.clock>=FESTIVAL_OPEN &&
        qa_window_is_hidden(),"native virtual A greets one neighbor in the next fair without a window handoff")
    // Also exercise the prior bench timing implementation through the real input router.
    bench:=new_game();bench.demo_mode=true;bench.area=.Town;bench.day=7
    bench.clock=FESTIVAL_OPEN-6;bench.player=TOWN_BENCH_POINT
    rest:=Session{game=bench,camera=fit_camera(bench.player,bench.player,1)}
    qa_press_key(&rest,.E)
    test_require(rest.game.panel==.Town_Bench && rest.game.clock<FESTIVAL_OPEN,
        "native bench panel opens before the fair without executing a wait")
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.ENTER),0,0,0}})
    qa_tick(&rest,0.017)
    test_require(rest.game.panel==.None && rest.game.clock==FESTIVAL_OPEN && festival_active(&rest.game),
        "native Enter at the bench stops on the opening frame, not after it")
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.ENTER),0,0,0}})
    qa_tick(&rest,0.017)
    test_town_corner_pin_native()
    fmt.println("QA_TEST_PASS")
}
