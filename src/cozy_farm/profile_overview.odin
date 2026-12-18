package cozy_farm_runtime

Farm_Profile_Animal :: struct {
    housed, hungry, producing, ready: int,
    // Nominal per-pen capacity and space actually available under the global limit.
    capacity, open, unlock_level: int,
    unlocked: bool,
}

Farm_Profile_Summary :: struct {
    day, season_index, season_day, level: int,
    plots_planted, plots_ripe, plots_open, plot_capacity, plots_future: int,
    animals_housed, animals_hungry, animal_capacity, animals_open: int,
    inventory_distinct, inventory_full_stacks: int,
    species: [Beast]Farm_Profile_Animal,
}

farm_profile_summary :: proc(g: ^Game) -> (s: Farm_Profile_Summary) {
    ledger := farm_ledger(g)
    s.day, s.season_index, s.level = g.day,season(g.day),g.level
    s.season_day = (max(1,g.day)-1)%DAYS_PER_SEASON+1
    s.plots_planted = ledger.plots_growing+ledger.plots_ready
    s.plots_ripe, s.plots_open = ledger.plots_ready,ledger.plots_empty
    s.plot_capacity = plot_capacity(g.level)
    s.plots_future = max(0,plot_capacity(4)-s.plot_capacity)

    farm_profile_animals(g,&s)
    for amount, item in g.inv {
        if item==.None || amount<=0 do continue
        s.inventory_distinct += 1
        if amount>=INV_LIMIT do s.inventory_full_stacks += 1
    }
    return
}

farm_profile_animals :: proc(g: ^Game, s: ^Farm_Profile_Summary) {
    nominal_capacity := 0
    for beast in Beast {
        if beast==.None do continue
        pen := &s.species[beast]
        pen.unlock_level = beast_unlock(beast)
        pen.unlocked = g.level>=pen.unlock_level
        if pen.unlocked {
            pen.capacity = beast_capacity(g.level)
            nominal_capacity += pen.capacity
        }
    }
    for a in g.animals {
        if a.kind==.None || int(a.kind)<0 || int(a.kind)>=len(s.species) do continue
        pen := &s.species[a.kind]
        pen.housed += 1
        s.animals_housed += 1
        if a.progress>=1 {
            pen.ready += 1
        } else if animal_ration_pending(a) {
            pen.producing += 1
        } else {
            pen.hungry += 1
            s.animals_hungry += 1
        }
    }
    s.animal_capacity = min(nominal_capacity,len(g.animals))
    s.animals_open = max(0,s.animal_capacity-s.animals_housed)
    for beast in Beast {
        if beast==.None do continue
        pen := &s.species[beast]
        pen.open = min(s.animals_open,max(0,pen.capacity-pen.housed))
    }
}

test_farm_profile_summary :: proc() {
    g := new_game()
    s := farm_profile_summary(&g)
    test_require(s.day==1 && s.season_index==0 && s.season_day==1 && s.level==0 &&
        s.plots_planted==0 && s.plots_ripe==0 && s.plots_open==6 && s.plot_capacity==6 &&
        s.plots_future==30, "profile overview distinguishes active empty plots from future land")
    test_require(s.animals_housed==0 && s.animals_hungry==0 && s.animal_capacity==2 &&
        s.animals_open==2 && s.species[.Chicken].unlocked && s.species[.Chicken].open==2 &&
        !s.species[.Duck].unlocked && s.species[.Duck].capacity==0 && s.species[.Duck].unlock_level==1,
        "profile overview starter coop and unreached species gates")
    g.day=9; g.level=2
    g.plots[0]={crop=.Wheat,growth=1}
    g.plots[1]={crop=.Berry,growth=0.5}
    g.animals[0]={kind=.Chicken,progress=1}
    g.animals[1]={kind=.Duck}
    g.animals[2]={kind=.Cow,progress=0.3,feed=60}
    g.inv[.Berry]=INV_LIMIT; g.inv[.Egg]=12
    inv, plots, animals := g.inv,g.plots,g.animals
    s = farm_profile_summary(&g)
    test_require(s.day==9 && s.season_index==1 && s.season_day==2 && s.level==2 &&
        s.plots_planted==2 && s.plots_ripe==1 && s.plots_open==18 && s.plot_capacity==20 &&
        s.plots_future==16, "profile overview mixed season and plot state")
    test_require(s.animals_housed==3 && s.animals_hungry==1 && s.animal_capacity==12 &&
        s.animals_open==9 && s.species[.Chicken].ready==1 && s.species[.Duck].hungry==1 &&
        s.species[.Cow].producing==1 && s.species[.Cow].open==3 && s.species[.None].housed==0,
        "profile overview separates hungry, producing and ready per species")
    test_require(s.inventory_distinct==3 && s.inventory_full_stacks==1 &&
        g.inv==inv && g.plots==plots && g.animals==animals,
        "profile overview counts stacks without mutating its source game")
    test_farm_profile_global_capacity()
    test_farm_profile_paid_and_capacity()
}

test_farm_profile_paid_and_capacity :: proc() {
    g:=Game{day=1,level=4,coins=100_000}
    g.animals[0]={kind=.Cow,progress=0.999}
    g.animals[1]={kind=.Cow,progress=0.9999}
    info:=farm_profile_summary(&g)
    test_require(info.species[.Cow].hungry==1 && info.species[.Cow].producing==1,
        "farm profile distinguishes an unpaid ration from an already paid legacy one")
    g.animals={}
    full:=[4]Beast{.Chicken,.Duck,.Cow,.Sheep}
    for beast in full {
        for _ in 0..<5 {_=add_animal(&g,beast)}
    }
    before:=g.coins
    test_require(animal_reason(&g,.Chicken)=="No room in the enclosure" &&
        animal_reason(&g,.Bee)=="Farm animal cap reached (20)" &&
        !buy_animal(&g,.Bee) && g.coins==before && beast_count(&g,.Bee)==0,
        "livestock shop separates a full pen from the shared farm cap without charging")
}

test_farm_profile_global_capacity :: proc() {
    g := Game{day=22,level=4}
    animals := [4]Beast{.Chicken,.Duck,.Cow,.Sheep}
    for beast in animals {
        for _ in 0..<5 { add_animal(&g,beast) }
    }
    s := farm_profile_summary(&g)
    test_require(s.plot_capacity==36 && s.plots_future==0 && s.animals_housed==20 &&
        s.animal_capacity==20 && s.animals_open==0 && s.species[.Bee].unlocked &&
        s.species[.Bee].capacity==5 && s.species[.Bee].open==0,
        "profile overview distinguishes open pen space from reached global cap")
}

