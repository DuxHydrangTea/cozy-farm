package cozy_farm_runtime

import "core:math"

FRAME_DEADLINE_MAX_PERIOD :: f64(0.1)

frame_deadline_valid_clock :: proc(value: f64) -> bool {
    // Ordered comparisons fail for NaN as well as both infinities.
    return value>=0 && value<=math.F64_MAX
}

// Call after a draw. The returned delay is only a plan; sleeping is a caller concern.
// A zero next deadline means a valid clock/period must be sampled again.
frame_deadline_plan :: proc(deadline, now, period: f64) -> (delay, next_deadline: f64) {
    if !frame_deadline_valid_clock(now) || !(period>0 && period<=math.F64_MAX) do return
    step := min(period,FRAME_DEADLINE_MAX_PERIOD)
    reset := now+step
    if !frame_deadline_valid_clock(reset) || reset<=now do return
    if !frame_deadline_valid_clock(deadline) || deadline<=0 do return 0,reset

    gap := deadline-now
    // A one-period advance may round a little beyond the original period.
    rounding := min(step*1e-4,max(step*1e-8,1e-9))
    if gap>step+rounding || gap<=-step*0.5 do return 0,reset
    next := deadline+step
    if !frame_deadline_valid_clock(next) || next<=now do return 0,reset
    return clamp(gap,0,step),next
}

test_frame_deadline :: proc() {
    period := f64(0.0625)
    delay, next := frame_deadline_plan(1.03125,1,period)
    test_require(delay==0.03125 && next==1.09375,
        "frame deadline waits only the remainder then advances the original phase")
    delay,next=frame_deadline_plan(1.0625,1.078125,period)
    test_require(delay==0 && next==1.125,
        "frame deadline accepts a slight overrun without sleeping or shifting phase")
    delay,next=frame_deadline_plan(1.0625,1.09375,period)
    too_late := delay==0 && next==1.15625
    delay,next=frame_deadline_plan(3,400,period)
    test_require(too_late && delay==0 && next==400.0625,
        "frame deadline resets at the half-period boundary and after a long stall")
    delay,next=frame_deadline_plan(3,1,period)
    backwards := delay==0 && next==1.0625
    delay,next=frame_deadline_plan(0,1,period)
    test_require(backwards && delay==0 && next==1.0625,
        "frame deadline reseeds after a backward clock jump or first frame")
    delay,next=frame_deadline_plan(0.1,0,0.5)
    test_require(delay==FRAME_DEADLINE_MAX_PERIOD && next==0.2,
        "frame deadline clamps requested wait periods to 100 milliseconds")
    test_frame_deadline_bad_inputs()
    test_frame_deadline_drift()
}

test_frame_deadline_bad_inputs :: proc() {
    nan := transmute(f64)u64(0x7ff8000000000000)
    inf := transmute(f64)u64(0x7ff0000000000000)
    delay, next := frame_deadline_plan(nan,3,0.0625)
    bad_phase := delay==0 && next==3.0625
    delay,next=frame_deadline_plan(inf,3,0.0625)
    test_require(bad_phase && delay==0 && next==3.0625,
        "frame deadline ignores nonfinite phase and starts from a valid clock")
    invalid := true
    periods := [4]f64{0,-1,nan,inf}
    for period in periods {
        delay,next=frame_deadline_plan(1,1,period)
        if delay!=0 || next!=0 do invalid=false
    }
    clocks := [4]f64{-1,nan,inf,math.F64_MAX}
    for now in clocks {
        delay,next=frame_deadline_plan(1,now,0.0625)
        if delay!=0 || next!=0 do invalid=false
    }
    test_require(invalid,
        "frame deadline returns safe zero state for invalid or unrepresentable timing")
}

test_frame_deadline_drift :: proc() {
    period := f64(1.0/60.0)
    initial := f64(1000)
    deadline := initial+period
    waking := initial
    steady := true
    for frame in 0..<3600 {
        now := waking+period*0.27
        if frame%23==0 do now=deadline+period*0.125
        delay, next := frame_deadline_plan(deadline,now,period)
        reference := initial+f64(frame+2)*period
        if delay<0 || delay>period || next<=now || abs(next-reference)>1e-8 {
            steady=false
        }
        waking=now+delay
        deadline=next
    }
    test_require(steady,"frame deadline keeps its phase through 3600 synthetic frames with small overruns")
}

