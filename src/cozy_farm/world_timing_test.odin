package cozy_farm_runtime

import "core:fmt"
import "core:strings"

timing_tick_for :: proc(g:^Game,seconds,rate:int) {
    if rate>0 {
        for _ in 0..<seconds*rate {world_step(g,1/f32(rate))}
    } else {
        // Three unequal binary-exact steps sum to one eighth of a second.
        for _ in 0..<seconds*8 {
            world_step(g,0.015625);world_step(g,0.03125);world_step(g,0.078125)
        }
    }
}

test_world_timing :: proc() {
    rates:=[5]int{30,60,120,240,0}
    for rate in rates {
        g:=new_game();g.day=7;g.clock=FESTIVAL_OPEN-30
        timing_tick_for(&g,29,rate)
        prior:=!festival_active(&g)
        timing_tick_for(&g,1,rate)
        label:=fmt.tprintf("world timing/%d Hz (0 is irregular)",rate)
        test_require(prior && festival_active(&g) && abs(g.clock-FESTIVAL_OPEN)<0.00002,
            fmt.tprintf("%s exact same festival opening boundary",label))
        g.clock=DUSK-84
        g.plots[0]={crop=.Wheat}
        g.animals[0]={kind=.Chicken,feed=64}
        timing_tick_for(&g,63,rate)
        a_before:=g.animals[0].feed>0 && g.animals[0].progress<1
        timing_tick_for(&g,1,rate)
        a_ready:=g.animals[0].feed==0 && g.animals[0].progress==1
        timing_tick_for(&g,19,rate)
        p_before:=!night(g.clock) && g.plots[0].growth<1
        timing_tick_for(&g,1,rate)
        test_require(a_before && a_ready && p_before && g.plots[0].growth==1 && night(g.clock) &&
            abs(g.clock-DUSK)<0.00002,
            fmt.tprintf("%s exact ration, wheat, and dusk boundaries",label))
        g.plots[1]={crop=.Wheat};g.animals[1]={kind=.Chicken,feed=64}
        timing_tick_for(&g,2,rate)
        test_require(g.plots[1].growth==0 && g.animals[1].feed==64,
            fmt.tprintf("%s night adds no crop or animal work",label))
    }
    g:=new_game();g.plots[0]={crop=.Wheat};g.animals[0]={kind=.Chicken,feed=64}
    timing_tick_for(&g,10,240)
    advance_day(&g)
    g.plots[0]={crop=.Wheat};g.animals[0]={kind=.Chicken,feed=64}
    timing_tick_for(&g,1,240)
    test_require(g.day==2 && g.clock==1 && abs(g.plots[0].growth-1.0/84.0)<0.000001 && g.animals[0].feed==63,
        "world timing/day advance and replant/refeed rebase only the appropriate progress")
    bytes,status:=save_payload(&g)
    defer delete(bytes)
    test_require(status==.OK && !strings.contains(string(bytes),"timing") && !strings.contains(string(bytes),"shown"),
        "world timing/runtime precision never enters the existing portable save schema")
}
