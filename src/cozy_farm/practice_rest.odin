
package cozy_farm_runtime

PRACTICE_REST_DAY :: 1
PRACTICE_REST_CLOCK :: DUSK + 25

practice_rest_setup :: proc() -> Game {
    g := new_game()
    g.demo_mode=true
    g.area=.Farm
    g.player=BED_POS
    g.day=PRACTICE_REST_DAY
    g.clock=PRACTICE_REST_CLOCK
    // One unfinished chore is enough to teach the normal bedtime review.
    g.plots[0]={crop=.Wheat,growth=1}
    return g
}

practice_rest_lines :: proc() -> [2]cstring {
    return {
        "Press E by the Farmhouse to review bedtime.",
        "Stay tonight or confirm for morning. Practice never saves.",
    }
}

test_practice_rest :: proc() {
    g:=practice_rest_setup()
    if !g.demo_mode {
        test_require(false,"rest practice must be in demo mode before any sleep action")
        return
    }
    test_require(g.area==.Farm && g.player==BED_POS && g.day==1 && g.clock==505 &&
        night(g.clock) && g.panel==.None && target_at(&g,g.player).kind==.Bed,
        "rest practice starts beside the farmhouse at a fixed dusk without automatic sleep")
    tally:=farm_ledger(&g)
    test_require(tally.plots_ready==1 && tally.plots_growing==0 && tally.animals_ready==0 &&
        g.plots[0].crop==.Wheat && g.plots[0].growth==1 && sleep_review_needed(&g),
        "one ripe wheat crop triggers the normal bedtime review")

    stock:=g.inv
    start_sleep(&g)
    test_require(g.panel==.Sleep_Check && g.day==1 && g.clock==505,
        "bedtime interaction opens review and leaves day and clock unchanged")
    g.panel=.None // Same state change as choosing Keep playing or Back.
    test_require(g.day==1 && g.clock==505 && g.plots[0].growth==1 && g.inv==stock,
        "cancelled practice review keeps the crop and progress as they were")
    start_sleep(&g)

    // Never call the confirmation path for a real farm.
    if !g.demo_mode {
        test_require(false,"refusing to confirm sleep on a non-demo farm")
        return
    }
    finish_sleep(&g)
    test_require(g.demo_mode && g.panel==.None && g.day==2 && g.clock==0 &&
        g.plots[0].crop==.Wheat && g.plots[0].growth==1 && g.inv==stock &&
        g.notice=="A new morning. Demo did not access your save.",
        "confirm advances exactly one morning, preserving the crop without accessing a save")
}


