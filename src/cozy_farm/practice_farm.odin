package cozy_farm_runtime

import rl "vendor:raylib"

PRACTICE_FARM_EMPTY :: 0
PRACTICE_FARM_RIPE :: 1
PRACTICE_FARM_SEEDS :: 3
PRACTICE_FARM_GROWTH :: f32(0.95)

practice_farm_setup :: proc() -> Game {
    g := new_game()
    g.demo_mode = true
    g.slot = 1 // The original key 2 binding selects wheat seed.
    g.inv[.Wheat_Seed] = PRACTICE_FARM_SEEDS
    g.plots[PRACTICE_FARM_RIPE] = {crop=.Wheat,growth=PRACTICE_FARM_GROWTH}
    center := (plot_pos(PRACTICE_FARM_EMPTY)+plot_pos(PRACTICE_FARM_RIPE))*0.5
    // Both cells are in normal E reach. Default E ties go to the empty cell;
    // click the second cell or choose it with Focus Assist to harvest in place.
    g.player = center+rl.Vector2{0,12}
    return g
}

test_practice_farm :: proc() {
    g := practice_farm_setup()
    test_require(g.demo_mode && g.day==1 && g.clock==0 && g.level==0 && g.area==.Farm &&
        g.inv[.Wheat_Seed]==PRACTICE_FARM_SEEDS && selected_item(&g)==.Wheat_Seed &&
        g.inv[.Wheat]==0 && g.plots[PRACTICE_FARM_EMPTY].crop==.None &&
        g.plots[PRACTICE_FARM_RIPE].crop==.Wheat &&
        g.plots[PRACTICE_FARM_RIPE].growth==PRACTICE_FARM_GROWTH,
        "practice farm starts isolated with a real empty plot and near-ripe wheat")

    place := g.player
    empty := target_at(&g,place)
    near := target_at(&g,plot_pos(PRACTICE_FARM_RIPE),true)
    center, reach := target_reach(near,plot_pos(PRACTICE_FARM_RIPE),g.area)
    focus := focus_farm_candidates(&g)
    test_require(walk_route_open(.Farm,place) && empty==(Target{.Plot,PRACTICE_FARM_EMPTY}) &&
        near==(Target{.Plot,PRACTICE_FARM_RIPE}) && distance_sq(place,center)<=reach*reach &&
        focus.count==2 && focus.entries[0].target==empty && focus.entries[1].target==near,
        "practice farm can plant or select adjacent harvest without moving")
    farm_plot(&g,empty.index,selected_item(&g))
    farm_plot(&g,near.index,selected_item(&g))
    test_require(g.plots[empty.index].crop==.Wheat && g.plots[near.index].growth<1 &&
        g.inv[.Wheat_Seed]==PRACTICE_FARM_SEEDS-1 && g.inv[.Wheat]==0,
        "practice farm uses normal planting and rejects a premature harvest")
    world_step(&g,5)
    farm_plot(&g,near.index,selected_item(&g))
    test_require(g.player==place && g.inv[.Wheat]==1 && g.plots[near.index].crop==.None &&
        g.plots[empty.index].crop==.Wheat && g.plots[empty.index].growth>0 &&
        g.plots[empty.index].growth<1 && g.demo_mode,
        "practice farm earns exactly one wheat with normal daylight and manual harvest")
    reset := practice_farm_setup()
    test_require(reset.player==place && reset.day==1 && reset.clock==0 && reset.inv[.Wheat]==0 &&
        reset.inv[.Wheat_Seed]==PRACTICE_FARM_SEEDS &&
        reset.plots[PRACTICE_FARM_EMPTY].crop==.None &&
        reset.plots[PRACTICE_FARM_RIPE].growth==PRACTICE_FARM_GROWTH && reset.demo_mode,
        "practice farm is deterministic and restarts without carrying prior progress")
}

