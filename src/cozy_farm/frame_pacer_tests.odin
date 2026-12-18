package cozy_farm_runtime

// Replays synthetic timestamps through the pacer and real farm update. These
// scenarios do not measure performance, sleep, open a window, or use saves.
test_frame_pacer_simulation :: proc() {
    pacer_sim_steady()
    pacer_sim_jitter()
    pacer_sim_slow()
    pacer_sim_resume()
    pacer_sim_clock_fault()
}

PACER_SIM_PERIOD :: f64(1.0/60.0)
PACER_SIM_EPS :: f64(0.0000001)

pacer_sim_steady :: proc() {
    g:=new_game()
    first_clock,day:=g.clock,g.day
    start:=f64(20)
    previous,deadline:=start,start+PACER_SIM_PERIOD
    exact:=true
    for n in 1..=120 {
        finished:=previous+0.004
        delay,next:=frame_deadline_plan(deadline,finished,PACER_SIM_PERIOD)
        current:=finished+delay
        dt:=frame_delta_clamped(previous,current)
        exact=exact && delay>=0 && abs(delay-(PACER_SIM_PERIOD-0.004))<PACER_SIM_EPS &&
            abs(next-(start+f64(n+1)*PACER_SIM_PERIOD))<PACER_SIM_EPS &&
            abs(dt-f32(PACER_SIM_PERIOD))<0.000001
        world_step(&g,dt)
        previous,deadline=current,next
    }
    test_require(exact && abs(g.clock-first_clock-2)<0.001 && g.day==day,
        "pacer/sim/steady rendering waits only the remainder and advances two game-clock seconds")
}

pacer_sim_jitter :: proc() {
    g:=new_game()
    first_clock,day:=g.clock,g.day
    offsets:=[8]f64{-0.58,0.13,-0.15,-0.42,0.27,-0.10,0.08,-0.20}
    start:=f64(31)
    previous,deadline:=start,start+PACER_SIM_PERIOD
    tracked:=true
    for offset,i in offsets {
        finished:=deadline+offset*PACER_SIM_PERIOD
        delay,next:=frame_deadline_plan(deadline,finished,PACER_SIM_PERIOD)
        current:=finished+delay
        tracked=tracked && abs(delay-max(0,-offset*PACER_SIM_PERIOD))<PACER_SIM_EPS &&
            abs(next-(start+f64(i+2)*PACER_SIM_PERIOD))<PACER_SIM_EPS && current>previous
        world_step(&g,frame_delta_clamped(previous,current))
        previous,deadline=current,next
    }
    test_require(tracked && abs(g.clock-first_clock-f32(len(offsets))*f32(PACER_SIM_PERIOD))<0.001 && g.day==day,
        "pacer/sim/jitter mild early and late renders preserve the scheduled phase")
}

pacer_sim_slow :: proc() {
    g:=new_game()
    first_clock,day:=g.clock,g.day
    previous:=f64(50)
    deadline:=previous+PACER_SIM_PERIOD
    bounded:=true
    for _ in 0..<20 {
        finished:=previous+0.24
        delay,next:=frame_deadline_plan(deadline,finished,PACER_SIM_PERIOD)
        dt:=frame_delta_clamped(previous,finished)
        bounded=bounded && delay==0 && abs(next-(finished+PACER_SIM_PERIOD))<PACER_SIM_EPS &&
            abs(dt-0.1)<0.000001
        world_step(&g,dt)
        previous,deadline=finished,next
    }
    test_require(bounded && abs(g.clock-first_clock-2)<0.001 && g.day==day,
        "pacer/sim/slow repeated overruns rebase once each and do not replay missed updates")
}

pacer_sim_resume :: proc() {
    g:=new_game()
    g.clock=DUSK-0.025
    g.plots[0]={crop=.Wheat,growth=0.31}
    first_clock,day:=g.clock,g.day
    previous:=f64(66)
    prior_deadline:=previous+PACER_SIM_PERIOD
    resumed:=previous+8*60*60
    delay,next:=frame_deadline_plan(prior_deadline,resumed,PACER_SIM_PERIOD)
    first_dt:=frame_delta_clamped(previous,resumed)
    world_step(&g,first_dt)
    crop:=g.plots[0]
    finish:=resumed+0.004
    second_delay,following:=frame_deadline_plan(next,finish,PACER_SIM_PERIOD)
    next_dt:=frame_delta_clamped(resumed,finish+second_delay)
    world_step(&g,next_dt)
    test_require(delay==0 && abs(next-(resumed+PACER_SIM_PERIOD))<PACER_SIM_EPS &&
        abs(following-(resumed+2*PACER_SIM_PERIOD))<PACER_SIM_EPS &&
        abs(first_dt-0.1)<0.000001 && abs(next_dt-f32(PACER_SIM_PERIOD))<0.000001 &&
        abs(g.clock-first_clock-(0.1+f32(PACER_SIM_PERIOD)))<0.001 &&
        night(g.clock) && g.day==day && crop.growth>=0.31 && crop.growth<0.32 && g.plots[0]==crop,
        "pacer/sim/resume a long suspension cannot advance a new day or grow a plot past dusk")
}

pacer_sim_clock_fault :: proc() {
    g:=new_game()
    first_clock,day:=g.clock,g.day
    nan:=transmute(f64)u64(0x7ff8000000000000)
    inf:=transmute(f64)u64(0x7ff0000000000000)
    backwards:=frame_delta_clamped(101,100)
    invalid_previous:=frame_delta_clamped(nan,100)
    invalid_current:=frame_delta_clamped(100,inf)
    steps:=[3]f32{backwards,invalid_previous,invalid_current}
    for dt in steps {
        world_step(&g,dt)
    }
    test_require(abs(backwards-f32(PACER_SIM_PERIOD))<0.000001 &&
        abs(invalid_previous-f32(PACER_SIM_PERIOD))<0.000001 &&
        abs(invalid_current-f32(PACER_SIM_PERIOD))<0.000001 &&
        abs(g.clock-first_clock-3*f32(PACER_SIM_PERIOD))<0.001 && g.day==day,
        "pacer/sim/clock faults use a nominal frame instead of reversing or jumping the farm clock")
}
