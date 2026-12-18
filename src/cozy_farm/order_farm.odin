package cozy_farm_runtime

ORDER_STARTER_DAYS :: 3

// Pick the posted ingredient from the date alone. An upgrade may reveal a
// gated request, but it must not swap the ingredient on that day's board.
order_farm_crop_for_day :: proc(day: int) -> Crop {
    today := max(1,day)
    if today<=ORDER_STARTER_DAYS do return .Wheat
    week_day := (today-1)%DAYS_PER_SEASON+1
    // Keep frequent year-round offers available, even at low farm levels.
    if week_day==1 || week_day==4 do return .Wheat
    switch season(today) {
    case 0: return .Berry
    case 1: return .Sunflower if week_day==DAYS_PER_SEASON else .Melon
    case 2: return .Moon_Plum if week_day==DAYS_PER_SEASON else .Pumpkin
    case 3: return .Snow_Turnip if week_day%2==1 else .Wheat
    }
    return .Wheat
}

order_farm_choice :: proc(g: ^Game) -> Item {
    crop := order_farm_crop_for_day(g.day)
    if !can_plant_crop(crop,g.day,g.level) do return .None
    return crop_produce(crop)
}

test_order_farm_choice :: proc() {
    g := new_game()
    whole_start := true
    for day in 1..=ORDER_STARTER_DAYS {
        g.day=day
        if order_farm_choice(&g)!=.Wheat do whole_start=false
    }
    test_require(whole_start,"farm orders begin with accessible wheat only")
    g.day=5
    test_require(order_farm_choice(&g)==.Berry,"farm orders include spring berry once past starter days")
    g.day=10
    test_require(order_farm_choice(&g)==.Melon,"farm orders use field melon in summer")
    g.day=14; g.level=2
    test_require(order_farm_crop_for_day(g.day)==.Sunflower && order_farm_choice(&g)==.None,
        "farm orders withhold a locked rare crop rather than changing today's ingredient")
    g.level=3
    first := order_farm_choice(&g)
    g.level=4; g.clock=599; g.coins=0; g.inv[.Sunflower]=32
    loaded := Game{day=14,level=4,clock=120}
    test_require(first==.Sunflower && order_farm_choice(&g)==first && order_farm_choice(&loaded)==first,
        "farm order candidate is stable across clock, stock, reload-like state and further upgrades")
    g.day=17; g.level=0
    test_require(order_farm_choice(&g)==.None,"farm orders honor pumpkin's existing planting level")
    g.level=1
    test_require(order_farm_choice(&g)==.Pumpkin,"farm orders reveal the same fall pumpkin after unlock")
    g.day=21; g.level=3
    test_require(order_farm_crop_for_day(g.day)==.Moon_Plum && order_farm_choice(&g)==.None,
        "farm orders gate fall moon plum correctly")
    g.day=24;g.level=1
    test_require(order_farm_choice(&g)==.None,"farm orders gate winter turnip correctly")
    g.level=2
    test_require(order_farm_choice(&g)==.Snow_Turnip,"farm orders use actual winter turnip harvest")
    g.day=25;g.level=0
    test_require(order_farm_choice(&g)==.Wheat,"farm orders retain year-round fallback days in winter")
    test_order_farm_calendar()
}

test_order_farm_calendar :: proc() {
    seen: [Crop]bool
    valid := true
    g := Game{level=4}
    for day in 1..=(8*DAYS_PER_SEASON) {
        g.day=day
        crop := order_farm_crop_for_day(day)
        seen[crop]=true
        if !can_plant_crop(crop,day,g.level) || order_farm_choice(&g)!=crop_produce(crop) {
            valid=false
        }
    }
    test_require(valid,"farm orders only name crops plantable that day across two full years")
    for crop in Crop {
        if crop==.None do continue
        if !seen[crop] do valid=false
    }
    test_require(valid,"farm order calendar includes every existing crop without adding items")
}

