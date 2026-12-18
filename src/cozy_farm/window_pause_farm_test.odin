package cozy_farm_runtime

window_pause_farm_step :: proc(s: ^Session, focused, resume: bool, dt: f32) -> bool {
    if window_pause_guard(s,true,focused,resume) {
        world_step(&s.game,dt)
        return true
    }
    return false
}

window_pause_farm_unchanged :: proc(actual, expected: ^Game) -> bool {
    return actual.day==expected.day && actual.clock==expected.clock &&
           actual.plots==expected.plots && actual.animals==expected.animals &&
           actual.inv==expected.inv && actual.player==expected.player
}

test_window_pause_farm :: proc() {
    g := new_game()
    farm_plot(&g,0,.Wheat_Seed)
    world_step(&g,20)
    g.inv[.Wheat]=1
    housed := add_animal(&g,.Chicken)
    farm_animals(&g,.Chicken,.Wheat)
    world_step(&g,63.9375)
    g.clock=DUSK-0.25
    seeded := housed && g.plots[0].crop==.Wheat && g.plots[0].growth<1 &&
        g.plots[0].growth>0.99 && g.animals[0].feed==0.0625 && g.inv[.Wheat]==0
    s := Session{game=g,window_pause={focused=true}}
    no_tick := true
    for i in 0..<8 {
        // An attempted 360 seconds of background work, including stale accept.
        if window_pause_farm_step(&s,false,i==0,45) do no_tick=false
    }
    test_require(seeded && no_tick && s.window_pause.blocked &&
        window_pause_farm_unchanged(&s.game,&g),
        "window pause farm holds near-ripe crop and paid ration through 360s away")

    reunion := window_pause_farm_step(&s,true,true,420)
    held := s.window_pause.blocked
    waiting := window_pause_farm_step(&s,true,false,60)
    resumed := window_pause_farm_step(&s,true,true,600)
    test_require(!reunion && held && !waiting && !resumed && !s.window_pause.blocked &&
        window_pause_farm_unchanged(&s.game,&g),
        "window pause farm discards stale focus and deliberate resume frames")

    advanced := window_pause_farm_step(&s,true,false,0.09375)
    before_collect := s.game.clock==g.clock+0.09375 && s.game.day==g.day &&
        s.game.plots[0].growth==1 && s.game.animals[0].progress==1 &&
        s.game.inv[.Wheat]==0 && s.game.inv[.Egg]==0 && s.game.inv[.Fertilizer]==0
    farm_plot(&s.game,0,.None)
    farm_animals(&s.game,.Chicken)
    test_require(advanced && before_collect && s.game.plots[0].crop==.None &&
        s.game.animals[0].progress==0 && s.game.animals[0].feed==0 &&
        s.game.inv[.Wheat]==1 && s.game.inv[.Egg]==1 && s.game.inv[.Fertilizer]==1,
        "window pause farm resumes one real step and normal manual collection")
}

