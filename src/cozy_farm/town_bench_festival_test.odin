package cozy_farm_runtime

test_town_bench_festival_wait :: proc() {
    s:=Session{game=new_game()}
    g:=&s.game;g.area=.Town;g.player=TOWN_BENCH_POINT;g.day=7
    g.clock=FESTIVAL_OPEN-TOWN_BENCH_SKIP-2
    test_require(town_bench_wait(g)=={seconds=f64(TOWN_BENCH_SKIP)},
        "bench keeps a regular short wait farther than 15 simulation seconds from opening")
    g.clock=FESTIVAL_OPEN-TOWN_BENCH_SKIP
    test_require(town_bench_wait(g)=={seconds=f64(TOWN_BENCH_SKIP),opens=true},
        "the full 15-second boundary advertises the fair opening, not an overshoot")
    g.clock=timing_publish(&g.timing.clock,f64(FESTIVAL_OPEN)-7.182449381)
    g.plots[0]={.Wheat,0.1,false};g.animals[0]={.Chicken,60,0}
    npc_update(g,0)
    wait:=town_bench_wait(g)
    en,vi:=town_bench_clock_copy(g)
    test_require(wait.opens && wait.seconds>0 && wait.seconds<15 &&
        string(en)=="Clock: 09:17 to 09:30" && vi=="Giờ: 09:17 đến 09:30",
        "a fractional bench wait previews the exact opening clock")
    before:=g^
    test_require(town_bench_open(&s,true) && g.clock==before.clock &&
        !town_bench_apply(&s,true,true,false,false) && !town_bench_apply(&s,false,false,false,false) &&
        g.timing==before.timing && !festival_active(g),
        "viewing, no action and simultaneous inputs cannot open the fair")
    s.window_pause.blocked=true
    test_require(!town_bench_apply(&s,false,true,false,false) && g.clock==before.clock,
        "losing window focus cannot confirm the special bench action")
    s.window_pause.blocked=false
    test_require(town_bench_apply(&s,false,false,false,true) && g.panel==.None &&
        g.clock==before.clock && g.timing==before.timing,"cancelling a fair wait advances nothing")
    _=town_bench_open(&s,true)
    expected:=before
    world_step_precise(&expected,wait.seconds)
    test_require(town_bench_apply(&s,false,true,false,false) && g.clock==FESTIVAL_OPEN &&
        timing_exact(&g.timing.clock,g.clock)==f64(FESTIVAL_OPEN) && festival_active(g) &&
        npc_position(g,0)==festival_neighbor_point(0) && npc_position(g,1)==festival_neighbor_point(1) &&
        g.plots==expected.plots && g.animals==expected.animals && g.quests==expected.quests &&
        g.day==before.day && g.inv==before.inv && g.coins==before.coins && g.save_token==before.save_token &&
        !town_bench_apply(&s,true,false,false,false),
        "a single explicit fair wait hits the precise opening, advances ordinary farm simulation, and can never replay")
    test_require(town_bench_wait(g)=={seconds=f64(TOWN_BENCH_SKIP)},
        "after opening the bench reverts to the ordinary short wait")
    g.day=6;g.clock=FESTIVAL_OPEN-2
    test_require(town_bench_wait(g)=={seconds=f64(TOWN_BENCH_SKIP)},
        "off days cannot enable a special fair wait")
    g.day=LAST_PLAYABLE_DAY
    test_require(town_bench_wait(g)==Town_Bench_Wait{},"the final-day guard still wins over the opening window")
}
