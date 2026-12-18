package cozy_farm_runtime

test_replay_farm_matrix :: proc() {
    test_require(replay_farm_chest_seed(),
        "matrix/farm/chest and custom seed slot lead to real sowing")
    test_require(replay_farm_season_carry(),
        "matrix/farm/calendar gate closes sowing but preserves planted crop")
    test_require(replay_farm_compost_dusk(),
        "matrix/farm/compost and paid animal ration survive dusk")
    a, ok_a := replay_farm_cap_replant()
    b, ok_b := replay_farm_cap_replant()
    test_require(ok_a && ok_b && a.inv==b.inv && a.plots==b.plots && a.coins==b.coins && a.clock==b.clock,
        "matrix/farm/market makes safe batch harvest room and replant replay is exact")
}

replay_farm_chest_seed :: proc() -> bool {
    g := new_game()
    g.player=FARM_CHEST_POS
    stored := g.inv[.Wheat_Seed]
    if !storage_transfer(&g,.Wheat_Seed,stored,true) ||
       !hotbar_assign(&g,8,.Wheat_Seed) {
        return false
    }
    g.slot=8
    g.player=plot_pos(0)
    t := target_at(&g,g.player)
    if t.kind!=.Plot || t.index!=0 || selected_item(&g)!=.Wheat_Seed do return false
    farm_plot(&g,t.index,selected_item(&g))
    if g.plots[0].crop!=.None || g.stash[.Wheat_Seed]!=stored ||
       storage_transfer(&g,.Wheat_Seed,2,false) {
        return false
    }
    g.player=FARM_CHEST_POS
    if !storage_transfer(&g,.Wheat_Seed,2,false) do return false
    g.player=plot_pos(0)
    farm_plot(&g,target_at(&g,g.player).index,selected_item(&g))
    return g.plots[0].crop==.Wheat && g.inv[.Wheat_Seed]==1 &&
           g.stash[.Wheat_Seed]==stored-2 && g.slot==8 && g.clock==0
}

replay_farm_season_carry :: proc() -> bool {
    g := Game{day=2*DAYS_PER_SEASON,level=3,clock=DUSK-3,coins=40}
    g.inv[.Sunflower_Seed]=2
    expected := planting_calendar(&g).rows[.Sunflower]
    if expected.status!=.Plant_Now || expected.sow_day!=g.day ||
       expected.harvest_day!=g.day+1 || expected.harvest_clock_seconds!=97 {
        return false
    }
    farm_plot(&g,0,.Sunflower_Seed)
    world_step(&g,120)
    if g.plots[0].crop!=.Sunflower || g.plots[0].growth<=0 ||
       g.plots[0].growth>=0.1 || g.inv[.Sunflower_Seed]!=1 {
        return false
    }
    advance_day(&g)
    fall := planting_calendar(&g).rows[.Sunflower]
    farm_plot(&g,1,.Sunflower_Seed)
    if fall.status!=.Out_Of_Season || fall.days_until_season!=3*DAYS_PER_SEASON ||
       g.plots[1].crop!=.None || g.inv[.Sunflower_Seed]!=1 {
        return false
    }
    world_step(&g,f32(expected.harvest_clock_seconds)-0.25)
    farm_plot(&g,0,.None)
    if g.inv[.Sunflower]!=0 || g.plots[0].crop!=.Sunflower do return false
    world_step(&g,0.35)
    farm_plot(&g,0,.None)
    return g.plots[0].crop==.None && g.inv[.Sunflower]==1 &&
        g.inv[.Sunflower_Seed]==1 && season(g.day)==2
}

replay_farm_compost_dusk :: proc() -> bool {
    g := new_game()
    g.clock=DUSK-1;g.player=PROCESS_POS
    g.inv[.Wheat]=3;g.inv[.Berry]=1
    quote := compost_quote(&g,.Field_Mulch)
    if !near_compost(&g) || quote.status!=.OK || quote.fertilizer_out!=2 ||
       !compost_make(&g,.Field_Mulch) || !add_animal(&g,.Chicken) {
        return false
    }
    g.player=plot_pos(0)
    farm_plot(&g,0,.Wheat_Seed)
    farm_plot(&g,0,.Fertilizer)
    g.player=pen_pos(.Chicken)
    farm_animals(&g,.Chicken,.Wheat)
    world_step(&g,5)
    after_dark := farm_dusk_report(&g)
    care := care_summary(&g,.Chicken)
    if !g.plots[0].fertilized || after_dark.plots_ready!=0 || after_dark.animals_ready!=0 ||
       after_dark.next_crop_seconds!=57 || after_dark.next_animal_seconds!=63 ||
       care.working!=1 || care.can_work_today || g.inv[.Fertilizer]!=1 || g.inv[.Berry]!=0 {
        return false
    }
    advance_day(&g)
    world_step(&g,63)
    matured := farm_ledger(&g)
    farm_animals(&g,.Chicken)
    g.player=plot_pos(0)
    farm_plot(&g,0,.None)
    return matured.plots_ready==1 && matured.animals_ready==1 &&
           g.inv[.Egg]==1 && g.inv[.Wheat]==2 && g.inv[.Fertilizer]==2 &&
           g.plots[0].crop==.None && g.day==2
}

replay_farm_cap_replant :: proc() -> (g: Game, okay: bool) {
    g=new_game()
    initial_seeds := g.inv[.Wheat_Seed]
    g.inv[.Wheat]=INV_LIMIT-1
    g.player=plot_pos(0)
    farm_plot(&g,0,.Wheat_Seed,true)
    if g.inv[.Wheat_Seed]!=initial_seeds-2 || g.plots[0].crop!=.Wheat ||
       g.plots[1].crop!=.Wheat {
        return
    }
    world_step(&g,100)
    farm_plot(&g,0,.None,true)
    if g.inv[.Wheat]!=INV_LIMIT-1 || g.plots[0].growth!=1 || g.plots[1].growth!=1 do return
    old_coins := g.coins
    g.area=.Town;g.player=STALL_POS[3]
    unit := sell_price(&g,.Wheat)
    if !sell(&g,.Wheat,2) || g.coins!=old_coins+2*unit do return
    g.area=.Farm;g.player=plot_pos(0)
    farm_plot(&g,0,.None,true)
    if g.inv[.Wheat]!=INV_LIMIT-1 || g.plots[0].crop!=.None || g.plots[1].crop!=.None do return
    farm_plot(&g,0,.Wheat_Seed,true)
    okay = g.inv[.Wheat_Seed]==initial_seeds-4 && g.plots[0].crop==.Wheat &&
        g.plots[1].crop==.Wheat && g.plots[0].growth==0 && g.plots[1].growth==0
    return
}

