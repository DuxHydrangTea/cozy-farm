package cozy_farm_runtime
import "core:strings"

test_growth_round_one :: proc() {
    r := Game{day=1,level=1,coins=6}
    r.inv[.Wheat_Seed]=3
    farm_plot(&r,1,.Wheat_Seed,true)
    test_require(r.inv[.Wheat_Seed]==3 && r.plots[1].crop==.None, "growth batch seed preflight")
    r.inv[.Wheat_Seed]=4
    farm_plot(&r,1,.Wheat_Seed,true)
    test_require(r.inv[.Wheat_Seed]==0 && r.plots[0].crop==.Wheat && r.plots[1].crop==.Wheat &&
       r.plots[2].crop==.Wheat && r.plots[10].crop==.Wheat && r.plots[9].crop==.None, "growth batch cardinal plots only")
    r.inv[.Fertilizer]=4
    farm_plot(&r,1,.Fertilizer,true)
    test_require(r.inv[.Fertilizer]==0 && r.plots[10].fertilized && r.plots[2].fertilized, "growth batch fertilizer")
    update_farm(&r,100)
    r.inv[.Wheat]=998
    farm_plot(&r,1,.None,true)
    test_require(r.inv[.Wheat]==998 && r.plots[2].growth==1, "growth batch harvest no partial bag overrun")
    r.inv[.Wheat]=990
    farm_plot(&r,1,.None,true)
    test_require(r.inv[.Wheat]==994 && r.plots[1].crop==.None && r.inv[.Wheat_Seed]==4,
        "growth batch harvest commits every fertilized wheat seed bonus")
    // Separate the emergency-seed scenario from the harvest reward.
    r.inv[.Wheat_Seed]=0
    r.inv[.Wheat]=0
    r.coins=0
    r.inv[.Melon_Seed]=1
    test_require(emergency_seed_available(&r), "growth emergency recognizes out-of-season packet")
    r.inv[.Egg]=1
    test_require(!emergency_seed_available(&r), "growth emergency defers to live market quote")
    r.inv[.Egg]=0
    r.coins=seed_price(.Wheat_Seed)
    test_require(!emergency_seed_available(&r), "growth emergency only below market price")
    r.coins=0
    farm_plot(&r,1,.Wheat_Seed,true)
    test_require(r.plots[1].crop==.Wheat && r.plots[0].crop==.None && r.inv[.Melon_Seed]==1 &&
       !emergency_seed_available(&r), "growth emergency yields one plot, not a batch")
    r.plots[1]={}
    r.inv[.Berry_Seed]=1
    test_require(!emergency_seed_available(&r), "growth emergency defers to a plantable packet")
    r.inv[.Berry_Seed]=0
    test_require(add_animal(&r,.Duck), "growth feed test fixture")
    r.inv[.Melon]=2
    r.inv[.Wheat]=2
    farm_animals(&r,.Duck,.Pumpkin)
    test_require(r.animals[0].feed==0 && r.inv[.Wheat]==2 && r.inv[.Melon]==2, "growth explicit feed rejects incompatible crop atomically")
    test_require(strings.contains(string(farm_pen_hint(&r,.Duck)), "Wheat"), "growth feed preview uses actual crop")
    farm_animals(&r,.Duck)
    test_require(r.animals[0].feed==76 && r.inv[.Wheat]==1 && r.inv[.Melon]==2, "growth automatic feed preserves seasonal crop")
    update_animals(&r,76)
    farm_animals(&r,.Duck)
    farm_animals(&r,.Duck,.Melon)
    test_require(r.animals[0].feed==76*FAVORITE_RATION_RATE && r.inv[.Wheat]==1 && r.inv[.Melon]==1, "growth explicit feed spends selected melon")
    r.clock=466
    n,dawn := grow_forecast(&r,34)
    test_require(n==20 && dawn && strings.contains(string(farm_pen_hint(&r,.Duck)), "after dawn"), "growth forecast crossing dusk")
    r.clock=0
    n,dawn = grow_forecast(&r,34.0001)
    test_require(n==35 && !dawn && strings.contains(string(farm_pen_hint(&r,.Duck)), "in 65s"), "growth forecast normal daylight")
}


test_growth_round_two :: proc() {
    r := Game{day=7,level=1,coins=50}
    test_require(days_until_crop_season(.Melon,7)==1 && days_until_crop_season(.Melon,8)==0 &&
        days_until_crop_season(.Pumpkin,22)==21 && days_until_crop_season(.Wheat,22)==0, "growth seasonal calendar crosses year")
    test_require(strings.contains(string(farm_plot_hint(&r,1,.Melon_Seed)), "opens tomorrow"), "growth seasonal tooltip shows next window")
    r.inv[.Wheat_Seed]=2
    test_require(strings.contains(string(farm_plot_hint(&r,1,.Wheat_Seed,true)), "needs 4 seeds"), "growth batch plot preview counts stock shortage")
    r.inv[.Wheat_Seed]=4
    test_require(strings.contains(string(farm_plot_hint(&r,1,.Wheat_Seed,true)), "Plant 4 plots"), "growth batch plot preview shows actual scope")

    test_require(add_animal(&r,.Duck) && add_animal(&r,.Duck) && add_animal(&r,.Duck), "growth pen batch fixture")
    r.inv[.Wheat]=1
    r.inv[.Melon]=1
    feed_hint:=string(farm_pen_hint(&r,.Duck,.None,true))
    test_require(strings.contains(feed_hint,"2/3 crops") && strings.contains(feed_hint,"Short 1"),
        "growth feed preview reports exact mixed-stock batch shortage")
    farm_animals(&r,.Duck,.None,true)
    test_require(r.inv[.Wheat]==1 && r.inv[.Melon]==1 && r.animals[0].feed==0, "growth short mixed feed batch has no partial mutations")
    r.inv[.Berry]=1
    farm_animals(&r,.Duck,.Wheat,true)
    test_require(r.inv[.Wheat]==1 && r.inv[.Melon]==1 && r.inv[.Berry]==1 &&
        r.animals[2].feed==0, "growth explicit feed batch never mixes other crops")
    farm_animals(&r,.Duck,.None,true)
    test_require(r.inv[.Wheat]==0 && r.inv[.Melon]==0 && r.inv[.Berry]==0 &&
        r.animals[0].feed==76 && r.animals[2].feed==76, "growth automatic feed batch uses compatible fallbacks")
    update_animals(&r,80)
    r.inv[.Fertilizer]=998
    farm_animals(&r,.Duck,.None,true)
    test_require(r.inv[.Duck_Egg]==0 && r.inv[.Fertilizer]==998 && r.animals[2].progress==1,
        "growth pen batch collect no matter loss at output cap")
    r.inv[.Fertilizer]=0
    farm_animals(&r,.Duck,.None,true)
    test_require(r.inv[.Duck_Egg]==3 && r.inv[.Fertilizer]==3 && r.animals[2].progress==0,
        "growth pen collect commits all paired rewards once")

    farm_plot(&r,1,.Wheat_Seed)
    r.plots[2]={crop=.Berry,growth=1}
    ledger := farm_ledger(&r)
    test_require(ledger.plots_empty==10 && ledger.plots_growing==1 && ledger.plots_ready==1 &&
        ledger.animals_hungry==3 && ledger.animals_working==0 && ledger.animals_ready==0, "growth ledger reflects real active states")
    test_growth_frame_rations()
    test_growth_batch_diagnostics()
    test_farm_ledger_paid_residue()
    test_favorite_rations()
    test_courier_feed_reserve()
    test_batch_fertilizer_dusk_projection()
}

test_growth_batch_diagnostics :: proc() {
    g:=Game{day=1,level=1,coins=50}
    g.inv[.Wheat_Seed]=1
    test_require(strings.contains(string(farm_batch_preview(&g,1,.Wheat_Seed)),"short 3"),
        "batch planting preview reports missing seeds, not only the total")
    g.plots[1]={crop=.Wheat,growth=0.5};g.plots[0]={crop=.Berry,growth=0.6}
    test_require(strings.contains(string(farm_batch_preview(&g,1,.Fertilizer)),"short 2"),
        "batch fertilizer preview reports total and exact missing fertilizer")
    g.plots[0].growth=1;g.plots[1].growth=1
    g.plots[2]={crop=.Wheat,growth=1};g.plots[10]={crop=.Berry,growth=1}
    g.inv[.Wheat]=INV_LIMIT-1;g.inv[.Berry]=INV_LIMIT
    hint:=string(farm_batch_preview(&g,1,.None))
    test_require(strings.contains(hint,"Wheat +1") && strings.contains(hint,"Berry +2"),
        "mixed batch harvest names each blocked stack with its exact shortage")
    kept:=g.plots
    farm_plot(&g,1,.None,true)
    test_require(g.plots==kept && g.inv[.Wheat]==INV_LIMIT-1 && g.inv[.Berry]==INV_LIMIT,
        "partial capacity leaves the mixed batch unharvested and inventory unchanged")
    g.inv[.Wheat]=INV_LIMIT-2;g.inv[.Berry]=INV_LIMIT-2
    farm_plot(&g,1,.None,true)
    test_require(g.inv[.Wheat]==INV_LIMIT && g.inv[.Berry]==INV_LIMIT &&
        g.plots[0].crop==.None && g.plots[1].crop==.None && g.plots[2].crop==.None && g.plots[10].crop==.None,
        "exact capacity harvests all targeted plots and no others")
}

test_farm_ledger_paid_residue :: proc() {
    g:=Game{day=2,clock=DUSK}
    g.animals[0]={kind=.Chicken,progress=0.999}
    g.animals[1]={kind=.Chicken,progress=0.9999}
    ledger:=farm_ledger(&g)
    test_require(ledger.animals_hungry==1 && ledger.animals_working==1 && ledger.animals_ready==0,
        "farm HUD reads legacy paid residue as working rather than hungry")
    advance_day(&g)
    update_animals(&g,0.001)
    ledger=farm_ledger(&g)
    test_require(ledger.animals_hungry==1 && ledger.animals_working==0 && ledger.animals_ready==1,
        "farm HUD matches the first daylight completion of a legacy ration")
}

test_growth_frame_rations :: proc() {
    animals := [5]Beast{.Chicken,.Duck,.Cow,.Sheep,.Bee}
    rates := [3]int{30,60,144}
    for fps in rates {
        g := Game{day=1,level=4}
        g.inv[.Wheat]=len(animals)
        for beast in animals {
            test_require(add_animal(&g,beast), "growth frame ration fixture")
            farm_animals(&g,beast)
        }
        for _ in 0..<(108*fps+6) {
            update_animals(&g,1/f32(fps))
        }
        for i in 0..<len(animals) {
            test_require(g.animals[i].feed==0 && g.animals[i].progress==1,
                "growth one ration completes at variable frame counts")
            farm_animals(&g,animals[i])
        }
        update_animals(&g,150)
        for i in 0..<len(animals) {
            test_require(g.animals[i].progress==0, "growth completed ration cannot issue a second item")
        }
    }
    g := Game{day=1,level=4}
    g.animals[0]={kind=.Cow,progress=0.9999}
    update_animals(&g,1.0/60)
    test_require(g.animals[0].progress==1 && g.animals[0].feed==0,
        "growth migrates legacy fully paid near-ready ration")
}



test_growth_round_four :: proc() {
    Test_Rare_Crop :: struct {crop: Crop, seed, harvest: Item, day, level: int, seconds: f32}
    cases := [?]Test_Rare_Crop{
        {.Snow_Turnip,.Snow_Turnip_Seed,.Snow_Turnip,22,2,96},
        {.Sunflower,.Sunflower_Seed,.Sunflower,8,3,112},
        {.Moon_Plum,.Moon_Plum_Seed,.Moon_Plum,15,4,118},
    }
    test_require(int(Crop.Pumpkin)==4 && crop_unlock(.Pumpkin)==1 &&
         !can_plant_crop(.Pumpkin,15,0) && can_plant_crop(.Pumpkin,15,1), "growth level one unlocks legacy autumn pumpkin")
    for v in cases {
        g := Game{day=v.day,level=v.level-1,coins=40}
        g.inv[v.seed]=1
        test_require(crop_seed(v.crop)==v.seed && seed_crop(v.seed)==v.crop &&
           crop_produce(v.crop)==v.harvest && crop_unlock(v.crop)==v.level, "growth rare crop mapping preserves level and crop identity")
        test_require(can_plant_crop(v.crop,v.day) && !can_plant_crop(v.crop,v.day,g.level) &&
           strings.contains(string(farm_plot_hint(&g,0,v.seed)), "Requires farm level"), "growth rare crop level lock appears in hint")
        farm_plot(&g,0,v.seed,true)
        test_require(g.plots[0].crop==.None && g.inv[v.seed]==1, "growth rare crop rejected without consuming locked seed")
        g.level=v.level; g.day=1
        farm_plot(&g,0,v.seed)
        test_require(g.plots[0].crop==.None && g.inv[v.seed]==1, "growth rare crop rejected outside its seasonal window")
        g.day=v.day
        farm_plot(&g,0,v.seed)
        g.clock=DUSK
        update_farm(&g,150)
        test_require(g.plots[0].crop==v.crop && g.plots[0].growth==0 && g.inv[v.seed]==0, "growth rare crop takes one seed and rests at night")
        g.clock=0
        grow_time:=v.seconds/grow_rate(&g,g.plots[0])
        update_farm(&g,grow_time-0.05)
        farm_plot(&g,0,.None)
        test_require(g.plots[0].growth<1 && g.inv[v.harvest]==0, "growth rare crop cannot be picked prematurely")
        update_farm(&g,0.09)
        farm_plot(&g,0,.None)
        test_require(g.plots[0].crop==.None && g.inv[v.harvest]==1, "growth rare crop yields its correct produce at maturity")
    }
    test_rare_rations()
}

test_rare_rations :: proc() {
    g := Game{day=22,level=4}
    creatures := [5]Beast{.Chicken,.Duck,.Cow,.Sheep,.Bee}
    g.inv[.Snow_Turnip]=len(creatures)
    for beast,i in creatures {
        test_require(add_animal(&g,beast), "growth rare universal ration fixture")
        farm_animals(&g,beast,.Snow_Turnip)
        test_require(g.animals[i].feed==beast_feed_seconds(beast) && g.inv[.Snow_Turnip]==len(creatures)-i-1,
            "growth snow turnip is one full ration for every species")
    }
    test_require(animal_food_choices(.Chicken,.Sunflower)[0]==.Sunflower &&
        animal_food_choices(.Duck,.Sunflower)[0]==.Sunflower &&
        animal_food_choices(.Bee,.Sunflower)[0]==.Sunflower &&
        animal_food_choices(.Cow,.Sunflower)[0]==.None && animal_food_choices(.Sheep,.Sunflower)[0]==.None,
        "growth sunflower diet is exact across all species")
    test_require(animal_food_choices(.Sheep,.Moon_Plum)[0]==.Moon_Plum &&
        animal_food_choices(.Bee,.Moon_Plum)[0]==.Moon_Plum &&
        animal_food_choices(.Chicken,.Moon_Plum)[0]==.None && animal_food_choices(.Duck,.Moon_Plum)[0]==.None &&
        animal_food_choices(.Cow,.Moon_Plum)[0]==.None, "growth moon plum diet is exact across all species")
    r := Game{day=1,level=4}
    test_require(add_animal(&r,.Duck) && add_animal(&r,.Duck) && add_animal(&r,.Sheep) && add_animal(&r,.Bee),
        "growth rare selective ration fixture")
    r.inv[.Sunflower]=3
    r.inv[.Moon_Plum]=2
    r.inv[.Wheat]=2
    farm_animals(&r,.Duck,.Moon_Plum,true)
    test_require(r.animals[0].feed==0 && r.inv[.Moon_Plum]==2 && r.inv[.Wheat]==2,
        "growth wrong rare ration never falls back to wheat")
    farm_animals(&r,.Duck,.Sunflower,true)
    test_require(r.animals[0].feed==76 && r.animals[1].feed==76 && r.inv[.Sunflower]==1,
        "growth sunflower is valid for atomic duck batch")
    farm_animals(&r,.Sheep,.Moon_Plum)
    test_require(r.animals[2].feed==108 && r.inv[.Moon_Plum]==1 && !feed_crop(.Moon_Plum_Seed),
        "growth sheep takes moon plum produce, never its seed")
    farm_animals(&r,.Bee)
    test_require(r.animals[3].feed==85 && r.inv[.Wheat]==1 && r.inv[.Moon_Plum]==1 && r.inv[.Sunflower]==1,
        "growth automatic feeding preserves rare produce when wheat is available")
}

test_favorite_rations :: proc() {
    g:=new_game()
    g.level=1
    g.clock=DUSK-5
    test_require(add_animal(&g,.Duck) && add_animal(&g,.Duck),"favorite ration fixture has two ducks")
    g.inv[.Melon]=2
    g.inv[.Wheat]=1
    test_require(farm_pen_prompt(&g,.Duck,.Melon).favorite && !farm_pen_prompt(&g,.Duck,.None).favorite &&
        strings.contains(string(farm_pen_hint(&g,.Duck,.Melon,true)),"-15%"),
        "favorite preview applies only to explicitly selected preference and also describes the batch")
    farm_animals(&g,.Duck,.Melon,true)
    initial:=beast_feed_seconds(.Duck)*FAVORITE_RATION_RATE
    test_require(g.inv[.Melon]==0 && g.inv[.Wheat]==1 && g.animals[0].feed==initial && g.animals[1].feed==initial,
        "favorite batch spends exactly one melon each and cuts remaining daylight work by 15 percent")
    world_step(&g,20)
    before, status:=save_payload(&g)
    reloaded:=new_game()
    test_require(status==.OK && save_apply(&reloaded,before)==.OK && reloaded.animals==g.animals &&
        reloaded.animals[0].feed==initial-5 && reloaded.animals[0].progress<1,
        "favorite ration persists the real remaining work and stops at dusk")
    if before!=nil {delete(before)}
    advance_day(&reloaded)
    update_animals(&reloaded,initial-5.1)
    test_require(reloaded.animals[0].progress<1,"favorite ration cannot collect before its saved remaining work")
    update_animals(&reloaded,0.2)
    farm_animals(&reloaded,.Duck,.None,true)
    test_require(reloaded.inv[.Duck_Egg]==2 && reloaded.inv[.Fertilizer]==2,"favorite feed still awards exactly one pair per duck")
    farm_animals(&reloaded,.Duck,.Wheat)
    test_require(reloaded.animals[0].feed==76 && reloaded.inv[.Wheat]==0,"explicit universal wheat keeps ordinary timing")
}
test_courier_feed_reserve :: proc() {
    g:=new_game()
    g.day=ORDER_OPEN_DAY
    g.level=2
    amount:=order_amount_for(g.day,.Wheat)
    g.inv[.Wheat]=amount
    g.inv[.Pumpkin]=2
    for _ in 0..<4 {test_require(add_animal(&g,.Cow),"Courier reserve fixture adds a cow")}
    test_require(order_offer(&g).status==.Ready && animal_food(&g,.Cow,.None)==.Pumpkin &&
        animal_food(&g,.Cow,.Wheat)==.Wheat && strings.contains(string(farm_pen_hint(&g,.Cow)),"Pumpkin"),
        "automatic feed previews a substitute for ready Courier wheat while explicit wheat remains available")
    farm_animals(&g,.Cow)
    test_require(g.inv[.Wheat]==amount && g.inv[.Pumpkin]==1 && g.animals[0].feed==92,
        "real single action matches the safe substitute preview")
    g.inv[.Wheat]+=1
    g.inv[.Pumpkin]=2
    plan:=pen_batch_plan(&g,.Cow,.None)
    test_require(plan.enough && plan.costs[.Wheat]==1 && plan.costs[.Pumpkin]==2,
        "batch consumes only surplus wheat plus enough substitute food while ready order is protected")
    farm_animals(&g,.Cow,.None,true)
    test_require(g.inv[.Wheat]==amount && g.inv[.Pumpkin]==0 && order_offer(&g).status==.Ready,
        "real mixed batch leaves the Courier ready to deliver")
    for &a in g.animals {a={kind=.Cow}}
    before:=g.inv
    farm_animals(&g,.Cow,.None,true)
    if amount<4 {
        test_require(g.inv==before && g.animals[0].feed==0,"insufficient batch never spends reserved crop partially")
    }
    test_require(animal_food(&g,.Cow,.None)==.Wheat,"with no alternative, ready stock remains usable for a single feed")
    farm_animals(&g,.Cow,.Wheat)
    test_require(g.inv[.Wheat]==amount-1 && g.animals[0].feed==92,
        "explicit option spends the order crop even without another available feed")
}
test_batch_fertilizer_dusk_projection :: proc() {
    g:=new_game()
    g.clock=DUSK-25
    g.plots[0]={crop=.Wheat,growth=0.65} // bonus crosses the threshold
    g.plots[1]={crop=.Wheat,growth=0.85} // would ripen anyway
    g.plots[2]={crop=.Wheat,growth=0.2}  // still needs more daylight
    g.inv[.Fertilizer]=3
    before:=g
    hint:=string(farm_batch_preview(&g,1,.Fertilizer))
    test_require(strings.contains(hint,"1/3 newly ripe by dusk") && g==before,
        "fertilizer dusk preview only counts newly ripe crops and changes no field")
    g.inv[.Fertilizer]=2
    blocked:=string(farm_batch_preview(&g,1,.Fertilizer))
    test_require(strings.contains(blocked,"short 1") && !strings.contains(blocked,"by dusk"),
        "short fertilizer stock preserves priority of the existing missing-stock report")
    g.inv[.Fertilizer]=3
    g.clock=DUSK
    test_require(!strings.contains(string(farm_batch_preview(&g,1,.Fertilizer)),"by dusk"),
        "preview at night does not claim a crop will ripen today")
    g.clock=DUSK-25
    farm_plot(&g,1,.Fertilizer,true)
    world_step(&g,25)
    world_step(&before,25)
    test_require(g.inv[.Fertilizer]==0 && g.plots[0].growth==1 && before.plots[0].growth<1 &&
        g.plots[1].growth==1 && before.plots[1].growth==1 && g.plots[2].growth<1 && before.plots[2].growth<1,
        "real fertilize and dusk match forecast with adjacent already-ripe and still-growing cases")
}
