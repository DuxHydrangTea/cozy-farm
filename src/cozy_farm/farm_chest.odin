package cozy_farm_runtime

import rl "vendor:raylib"

// Stand beside the farmhouse, to the left of the front path and clear of crop plots.
FARM_CHEST_POS :: rl.Vector2{188,344}
FARM_CHEST_RADIUS :: f32(95)

farm_chest_near :: proc(g: ^Game) -> bool {
    return g.area==.Farm && distance_sq(g.player,FARM_CHEST_POS)<=FARM_CHEST_RADIUS*FARM_CHEST_RADIUS
}

test_farm_chest :: proc() {
    g := new_game()
    g.player=FARM_CHEST_POS+{FARM_CHEST_RADIUS,0}
    at_limit := farm_chest_near(&g)
    g.player.x+=0.25
    test_require(at_limit && !farm_chest_near(&g),
        "farm chest accepts the exact 95px boundary but nothing farther")
    g.player=FARM_CHEST_POS
    on_farm := farm_chest_near(&g)
    g.area=.Town
    test_require(on_farm && !farm_chest_near(&g),
        "farm chest cannot be reached in Town at identical coordinates")
    g.area=.Farm
    door := BED_POS+rl.Vector2{0,12}
    g.player=door
    door_remains := target_at(&g,g.player).kind==.Bed
    straight := walk_route_segment_clear(.Farm,door,FARM_CHEST_POS)
    slide_footstep(&g,FARM_CHEST_POS-door)
    plots_clear := true
    for i in 0..<len(g.plots) {
        if distance_sq(FARM_CHEST_POS,plot_pos(i))<=FARM_CHEST_RADIUS*FARM_CHEST_RADIUS {
            plots_clear=false
        }
    }
    test_require(door_remains && straight && walk_route_open(.Farm,FARM_CHEST_POS) &&
        distance_sq(g.player,FARM_CHEST_POS)<0.01 && farm_chest_near(&g) && plots_clear,
        "farm chest is reachable on foot without blocking door or crop plots")
}

