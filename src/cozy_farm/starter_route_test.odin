package cozy_farm_runtime
import rl "vendor:raylib"
import "core:fmt"
import "core:math"

route_leg_seconds :: proc(a,b:rl.Vector2)->f32 {
    // Add room for a player walking around decor, not a stopwatch playtest.
    return math.sqrt(distance_sq(a,b))/WALKING_SPEED*1.12
}
route_town_lap :: proc(first:rl.Vector2,market_then_seeds:bool)->f32 {
    edge:=route_leg_seconds(first,GATE_FARM)+0.48
    if !market_then_seeds {
        return edge+route_leg_seconds(TOWN_START,STALL_POS[3])+route_leg_seconds(STALL_POS[3],STALL_POS[1])
    }
    town_cost:=route_leg_seconds(TOWN_START,STALL_POS[3])+route_leg_seconds(STALL_POS[3],STALL_POS[0])+route_leg_seconds(STALL_POS[0],GATE_TOWN)
    return edge+town_cost+0.48+route_leg_seconds(rl.Vector2{1355,510},plot_pos(0))
}
test_starter_route_budget :: proc() {
    g:=new_game()
    seconds:=route_leg_seconds(FARM_START,plot_pos(0))
    first_and_seeds:=animal_price(.Chicken)+6*seed_price(.Wheat_Seed)
    cycles:=0
    for cycles<12 {
        walking:=route_leg_seconds(plot_pos(0),plot_pos(5))
        needs:=88+walking*2
        if g.clock+needs>DUSK {
            // If dusk has not started, spend the remaining daylight before sleep.
            extra:=max(0,DUSK-g.clock)+2*route_leg_seconds(plot_pos(0),BED_POS)
            seconds+=extra
            advance_day(&g)
        }
        if !sim_wheat(&g,0) {break}
        seconds+=85+walking*2
        cycles+=1
        if g.coins>=first_and_seeds {
            seconds+=route_town_lap(plot_pos(5),false)
            break
        }
        lap:=route_town_lap(plot_pos(5),true)
        seconds+=lap
        world_step(&g,lap)
    }
    test_require(g.coins>=first_and_seeds && cycles>0,"modeled starter route funds chicken plus replacement seeds")
    test_require(seconds>=450 && seconds<=780,"modeled starter walking/growth route stays near ten minutes")
    fmt.printf("NOTE first-chicken route: %.0f s across %d harvests, estimated walking, no menu/hesitation time\n",seconds,cycles)
}


