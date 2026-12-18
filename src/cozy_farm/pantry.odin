package cozy_farm_runtime

Pantry_Status :: enum { Unknown_Recipe, Invalid_Count, Locked, Output_Full, Short, Ready }
Pantry_Source :: enum {
    Unknown, Bag, Harvest, Growing, Sow, Wait_Season, Buy_Seed, Free_Plot,
    Recovery_Seed, Collect, Producing, Feed, Buy_Animal, Unlock,
    Sow_With_Fertilizer, Find_Feed, Animal_Coins, Animal_Space, Too_Late,
}

Pantry_Ingredient :: struct {
    item: Item,
    needed, held, missing, in_chest, chest_cover, remaining_after_chest, ready, working: int,
    collectible, product_space, fertilizer_space: int,
    working_reachable, collect_needed, new_plots, animal_cost, animal_coin_gap: int,
    amend_needed, hungry_reachable, feed_needed, feed_fit: int,
    feed_example: Item,
    days_until_season, unlock_level: int,
    // First extra unit still to mature; currently ready units are counted separately.
    next_day, next_clock_seconds: int,
    crop: Crop,
    beast: Beast,
    source: Pantry_Source,
}

Pantry_Plan :: struct {
    output: Item,
    count, unlock_level, max_batches, output_room, workshop_batch: int,
    status: Pantry_Status,
    ingredients: [3]Pantry_Ingredient,
    capacity:Pantry_Capacity,
}

pantry_recipe :: proc(output: Item) -> (recipe: Trade_Recipe, found: bool) {
    for recipe in TRADE_RECIPES {
        if recipe.output==output do return recipe,true
    }
    return
}

pantry_crop :: proc(item: Item) -> Crop {
    return produce_crop(item)
}

pantry_beast :: proc(item: Item) -> Beast {
    if item==.None do return .None
    for beast in Beast {
        if beast_product(beast)==item do return beast
    }
    return .None
}

pantry_due :: proc(g: ^Game, r: ^Pantry_Ingredient, remaining: f32) {
    day, clock := planting_maturity(g.day,g.clock,remaining)
    if day<0 do return
    r.working_reachable+=1
    if r.next_day<0 || day<r.next_day || (day==r.next_day && clock<r.next_clock_seconds) {
        r.next_day, r.next_clock_seconds = day,clock
    }
}

pantry_crop_source :: proc(g: ^Game, r: ^Pantry_Ingredient, crop: Crop, s: Planting_Calendar_Row) {
    r.crop = crop
    r.unlock_level = s.unlock_level
    r.days_until_season = s.days_until_season
    for i in 0..<plot_capacity(g.level) {
        plot := g.plots[i]
        if plot.crop!=crop do continue
        if plot.growth>=1 {
            r.ready += 1
        } else {
            r.working += 1
            pantry_due(g,r,crop_work_left(g,plot))
        }
    }
    sowing_now:=can_plant_crop(crop,g.day,g.level)
    plain_day,plain_second:=planting_maturity(g.day,g.clock,crop_work_left(g,{crop=crop}))
    amended_day,amended_second:=planting_maturity(g.day,g.clock,crop_work_left(g,{crop=crop,fertilized=true}))
    can_amend:=g.inv[.Fertilizer]>0 && amended_day>0
    if sowing_now && (plain_day>0 || amended_day>0) {
        need:=max(0,r.remaining_after_chest-r.ready-r.working_reachable)
        if plain_day<0 {r.amend_needed=need}
        if plain_day>0 || can_amend {r.new_plots=need}
    }
    if r.ready>0 {
        r.source = .Harvest
        return
    }
    if r.working_reachable>0 {
        r.source = .Growing
        return
    }
    // Only classify an acquisition as impossible when there is no reachable
    // current or new plot harvest. A fertilizer-only finish remains possible.
    if s.status!=.Locked && (s.status==.No_Future_Season ||
        (sowing_now && plain_day<0 && !can_amend)) {
        r.source=.Too_Late
        return
    }
    r.next_day, r.next_clock_seconds = s.harvest_day,s.harvest_clock_seconds
    switch s.status {
    case .Locked: r.source=.Unlock
    case .Out_Of_Season: r.source=.Wait_Season
    case .No_Future_Season: r.source=.Too_Late
    case .No_Seed: r.source=.Buy_Seed
    case .No_Plot: r.source=.Free_Plot
    case .Recovery_Seed: r.source=.Recovery_Seed
    case .Plant_Now:
        r.source=.Sow
        if plain_day>0 {r.next_day,r.next_clock_seconds=plain_day,plain_second}
        else if can_amend {r.source=.Sow_With_Fertilizer;r.next_day,r.next_clock_seconds=amended_day,amended_second}
    }
}

pantry_beast_source :: proc(g: ^Game, r: ^Pantry_Ingredient, beast: Beast) {
    r.beast = beast
    r.unlock_level = beast_unlock(beast)
    owned := false
    for a in g.animals {
        if a.kind!=beast do continue
        owned = true
        if a.progress>=1 {
            r.ready += 1
        } else if a.feed>0 {
            r.working += 1
            pantry_due(g,r,a.feed)
        } else if animal_paid_residue(a) {
            r.working += 1
            pantry_due(g,r,0.001) // Fully paid legacy ration settles on first daylight step.
        } else {
            // The real ration reserves only the unfinished fraction, including in old saves.
            if pantry_hungry_reaches(g,a) {r.hungry_reachable+=1}
        }
    }
    r.feed_needed=min(r.hungry_reachable,max(0,r.remaining_after_chest-r.ready-r.working_reachable))
    if r.ready>0 {
        // The same forecast already proposes taking the available recipe
        // ingredients from the chest. Do not spend that stack space twice.
        r.product_space=max(0,INV_LIMIT-g.inv[r.item]-r.chest_cover)
        r.fertilizer_space=max(0,INV_LIMIT-g.inv[.Fertilizer])
        r.collect_needed=min(r.ready,r.remaining_after_chest)
        r.collectible=min(r.ready,min(r.product_space,r.fertilizer_space))
        r.source=.Collect
    } else if r.working_reachable>0 {
        r.source=.Producing
    } else if g.level<r.unlock_level {
        r.source=.Unlock
    } else {
        if owned {
            if r.hungry_reachable==0 {r.source=.Too_Late}
            else {r.source=.Find_Feed if animal_food(g,beast,.None)==.None else .Feed}
            return
        }
        fresh_day,_:=planting_maturity(g.day,g.clock,beast_feed_seconds(beast))
        if fresh_day<0 {r.source=.Too_Late;return}
        r.animal_cost=animal_price(beast)
        r.animal_coin_gap=max(0,r.animal_cost-g.coins)
        if !animal_can_add(g,beast) {r.source=.Animal_Space}
        else if r.animal_coin_gap>0 {r.source=.Animal_Coins}
        else {r.source=.Buy_Animal}
    }
}

pantry_ingredient :: proc(g: ^Game, mat: Trade_Material, count: int, calendar: ^Planting_Calendar) -> (r: Pantry_Ingredient) {
    r.next_day, r.next_clock_seconds, r.days_until_season = -1,-1,-1
    if mat.item==.None || mat.count<=0 do return
    r.item, r.needed, r.held = mat.item,mat.count*count,g.inv[mat.item]
    r.missing = max(0,r.needed-r.held)
    r.in_chest = g.stash[mat.item]
    r.chest_cover = min(r.missing,r.in_chest)
    r.remaining_after_chest = r.missing-r.chest_cover
    if r.missing==0 {
        r.source=.Bag
        return
    }
    crop := pantry_crop(mat.item)
    if crop!=.None {
        pantry_crop_source(g,&r,crop,calendar.rows[crop])
        return
    }
    beast := pantry_beast(mat.item)
    if beast!=.None do pantry_beast_source(g,&r,beast)
    return
}

pantry_plan :: proc(g: ^Game, output: Item, count := 1, include_sources := true) -> (p: Pantry_Plan) {
    p.output, p.count = output,count
    recipe, found := pantry_recipe(output)
    if !found || g==nil do return
    p.unlock_level = recipe.level
    limits := trade_craft_limits(g,recipe)
    p.output_room = limits.room
    if g.level>=recipe.level {
        p.max_batches = min(limits.room,limits.supply)
        p.workshop_batch = trade_batch_max(limits)
    }
    if count<=0 || count>INV_LIMIT {
        p.status = .Invalid_Count
        return
    }
    short := false
    for m in recipe.materials {
        if m.item!=.None && g.inv[m.item]<m.count*count {short=true}
    }
    if include_sources {
        calendar:=planting_calendar(g)
        for m,i in recipe.materials {p.ingredients[i]=pantry_ingredient(g,m,count,&calendar)}
        p.capacity=pantry_capacity(g,&p.ingredients,calendar.empty_plots)
        p.capacity.feed=pantry_feed_budget(g,&p.ingredients)
    }
    if g.level<recipe.level {
        p.status = .Locked
    } else if count>p.output_room {
        p.status = .Output_Full
    } else if short {
        p.status = .Short
    } else {
        p.status = .Ready
    }
    return
}

test_pantry :: proc() {
    g := new_game()
    p := pantry_plan(&g,.Bread,2)
    test_require(p.status==.Short && p.max_batches==0 && p.ingredients[0].needed==4 &&
        p.ingredients[0].missing==4 && p.ingredients[0].source==.Sow &&
        p.ingredients[0].next_day==1 && p.ingredients[0].next_clock_seconds==84 &&
        p.ingredients[1].needed==2 && p.ingredients[1].source==.Animal_Coins,
        "pantry uses actual bread recipe and live starter seed supply")
    g.clock=474
    g.plots[0]={crop=.Wheat,growth=0.5,fertilized=true}
    g.plots[1]={crop=.Wheat,growth=1}
    g.animals[0]={kind=.Chicken,feed=9,progress=0.85}
    p = pantry_plan(&g,.Bread,2)
    wheat, egg := p.ingredients[0],p.ingredients[1]
    test_require(wheat.source==.Harvest && wheat.ready==1 && wheat.working==1 && wheat.missing==4 &&
        wheat.next_day==2 && wheat.next_clock_seconds==23 &&
        egg.source==.Producing && egg.working==1 && egg.next_day==2 && egg.next_clock_seconds==3,
        "pantry separates today's ripeness from next-dawn paid and fertilized ETA")
    g.animals[0]={kind=.Chicken,progress=0.5}
    p = pantry_plan(&g,.Bread)
    test_require(p.ingredients[1].source==.Find_Feed && p.ingredients[1].next_day==-1,
        "pantry never forecasts unfed livestock as guaranteed")
    g.animals[0]={kind=.Chicken,progress=1}
    p = pantry_plan(&g,.Bread)
    test_require(p.ingredients[1].source==.Collect && p.ingredients[1].ready==1 && p.ingredients[1].next_day==-1,
        "pantry directs collection of ready produce")
    p = pantry_plan(&g,.Cheese)
    test_require(p.status==.Locked && p.unlock_level==2 && p.ingredients[0].source==.Unlock &&
        p.ingredients[0].unlock_level==2, "pantry separates workshop gate from producer lock")
    g.inv[.Bread]=INV_LIMIT; g.inv[.Wheat]=10; g.inv[.Egg]=5
    p = pantry_plan(&g,.Bread,2)
    test_require(p.status==.Output_Full && p.max_batches==0 && p.output_room==0 && p.ingredients[0].source==.Bag,
        "pantry output saturation matches actual crafting priority")
    g.inv[.Bread]=INV_LIMIT-2
    p = pantry_plan(&g,.Bread,2)
    test_require(p.status==.Ready && p.max_batches==2 && p.output_room==2 &&
        g.inv[.Bread]==INV_LIMIT-2 && g.inv[.Egg]==5 && g.inv[.Wheat]==10,
        "pantry quote and maxima are read-only")
    test_pantry_chest()
    test_pantry_capacity()
    test_pantry_shared_inputs()
    test_require(pantry_plan(&g,.Bread,0).status==.Invalid_Count &&
        pantry_plan(&g,.Bread,1<<30).status==.Invalid_Count && pantry_plan(&g,.Wheat).status==.Unknown_Recipe,
        "pantry rejects unrecognized or invalid orders")
}

test_pantry_chest :: proc() {
    g:=new_game()
    g.level=4; g.inv[.Wheat]=3; g.stash[.Wheat]=14; g.stash[.Egg]=2
    g.plots[0]={crop=.Wheat,growth=1}; g.plots[1]={crop=.Wheat,growth=0.5}
    before:=g
    for recipe in TRADE_RECIPES {
        test_require(pantry_plan(&g,recipe.output).count==1 &&
            pantry_plan(&g,recipe.output).unlock_level==recipe.level,
            "every workshop recipe is available to pantry planning")
    }
    p:=pantry_plan(&g,.Bread,5)
    wheat,egg:=p.ingredients[0],p.ingredients[1]
    test_require(p.status==.Short && wheat.missing==7 && wheat.in_chest==14 &&
        wheat.chest_cover==7 && wheat.ready==1 && wheat.working==1 && egg.chest_cover==2 &&
        egg.missing==5 && p.max_batches==0,
        "five-batch pantry uses bag supply and separately projects chest and farm stock")
    test_require(g.stash==before.stash && g.inv==before.inv && g.plots==before.plots,
        "pantry planning never withdraws or harvests")
}

test_artisan_pantry :: proc() {
    test_pantry_exact_withdraw()
    g := Game{day=1,level=1,coins=40}
    p := pantry_plan(&g,.Berry_Tart,2)
    test_require(p.status==.Short && p.unlock_level==1 && p.ingredients[0].item==.Berry &&
        p.ingredients[0].needed==4 && p.ingredients[0].source==.Buy_Seed && p.ingredients[1].needed==2,
        "pantry reads the staged berry tart recipe rather than a separate catalog")
    g.level=3; g.day=7; g.inv[.Sunflower_Seed]=1
    p = pantry_plan(&g,.Sunflower_Crunch)
    sunflower := Pantry_Ingredient{}
    for ingredient in p.ingredients {
        if ingredient.item==.Sunflower do sunflower=ingredient
    }
    test_require(p.status==.Short && p.unlock_level==3 && sunflower.source==.Wait_Season &&
        sunflower.days_until_season==1 && sunflower.next_day==8 && sunflower.next_clock_seconds==100,
        "pantry points to the next seasonal dawn for owned sunflower seed")
    g.level=4; g.day=15; g.inv[.Moon_Plum]=3; g.inv[.Pumpkin]=2
    p = pantry_plan(&g,.Moon_Preserve,2)
    test_require(p.status==.Ready && p.unlock_level==4 && p.max_batches==2 && p.ingredients[0].source==.Bag,
        "pantry moon preserve maximum uses actual matching ingredients")
}

