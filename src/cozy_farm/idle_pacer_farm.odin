package cozy_farm_runtime

idle_pacer_farm_step :: proc(s:^Session,focused,resume:bool,dt:f32)->bool {
    if window_pause_guard(s,true,focused,resume) {
        world_step(&s.game,dt)
        return true
    }
    return false
}

idle_pacer_farm_frozen :: proc(g, snapshot:^Game)->bool {
    return g.day==snapshot.day && g.clock==snapshot.clock && g.plots==snapshot.plots &&
        g.animals==snapshot.animals && g.inv==snapshot.inv
}

test_idle_pacer_farm :: proc() {
    g:=new_game()
    g.clock=200
    farm_plot(&g,0,.Wheat_Seed)
    g.inv[.Wheat]=1
    housed:=add_animal(&g,.Chicken)
    farm_animals(&g,.Chicken,.Wheat)
    world_step(&g,25)
    s:=Session{game=g,window_pause={focused=true}}
    p:=Frame_Pacer{requested=true,period=FRAME_PACER_PERIOD,current=12,previous=11.98,deadline=12.01}

    idle:=frame_pacer_idle_requested(false,true,false)
    lowered:=frame_pacer_rate_changed(&p,idle)
    test_require(housed && idle && lowered && p.idle && p.period==FRAME_PACER_IDLE_PERIOD &&
        p.current==0 && p.previous==0 && p.deadline==0 &&
        !frame_pacer_idle_requested(false,false,false) && !frame_pacer_idle_requested(false,true,true),
        "idle pacer farm moves to 30 Hz only for an ordinary unfocused pause")

    p.current,p.previous,p.deadline=20,19.96,20.03
    no_tick,no_reset:=true,true
    for i in 0..<300 {
        if frame_pacer_rate_changed(&p,frame_pacer_idle_requested(false,true,false)) do no_reset=false
        if idle_pacer_farm_step(&s,false,i==0,f32(p.period)) do no_tick=false
    }
    test_require(no_tick && no_reset && s.window_pause.blocked &&
        p.current==20 && p.previous==19.96 && p.deadline==20.03 &&
        idle_pacer_farm_frozen(&s.game,&g),
        "idle pacer farm skips crop and ration time without restarting 30 Hz phase each frame")

    raised:=frame_pacer_rate_changed(&p,frame_pacer_idle_requested(true,true,false))
    stale_resume:=idle_pacer_farm_step(&s,true,true,f32(p.period))
    test_require(raised && !p.idle && p.period==FRAME_PACER_PERIOD &&
        p.current==0 && p.previous==0 && p.deadline==0 &&
        !stale_resume && s.window_pause.blocked && idle_pacer_farm_frozen(&s.game,&g),
        "idle pacer farm restores 60 Hz at refocus without spending a stale resume action")

    another_reset:=frame_pacer_rate_changed(&p,frame_pacer_idle_requested(true,true,false))
    deliberate:=idle_pacer_farm_step(&s,true,true,f32(p.period))
    skipped:=!deliberate && !s.window_pause.blocked && idle_pacer_farm_frozen(&s.game,&g)
    dt:=f32(p.period)
    played:=idle_pacer_farm_step(&s,true,false,dt)
    test_require(!another_reset && skipped && played && s.game.day==g.day &&
        s.game.clock==g.clock+dt && s.game.plots[0].growth>g.plots[0].growth &&
        s.game.animals[0].feed==g.animals[0].feed-dt && s.game.inv==g.inv,
        "idle pacer farm consumes the deliberate resume frame then advances exactly one 60 Hz step")
}

