package cozy_farm_runtime

import "core:math"

Farm_Dusk_Report :: struct {
    plots_ready, animals_ready, plots_collectible, animals_collectible: int,
    // Time in gameplay seconds after dawn; -1 when no unfinished item has paid work pending.
    next_crop_seconds, next_animal_seconds: int,
    next_crop_item, next_animal_item: Item,
}

dusk_eta_seconds :: proc(remaining_daylight:f32)->int {
    return max(1,int(math.ceil(remaining_daylight)))
}

farm_dusk_report :: proc(g: ^Game) -> (r: Farm_Dusk_Report) {
    r.next_crop_seconds, r.next_animal_seconds = -1,-1
    best_crop,best_animal:f32=-1,-1
    collected:[Item]int
    for i in 0..<plot_capacity(g.level) {
        plot:=g.plots[i]
        if plot.crop==.None {continue}
        item:=crop_produce(plot.crop)
        if plot.growth>=1 {
            r.plots_ready+=1
            if g.inv[item]+collected[item]<INV_LIMIT {
                collected[item]+=1
                r.plots_collectible+=1
            }
            continue
        }
        work:=crop_work_left(g,plot)
        if best_crop<0 || work<best_crop {
            best_crop=work
            r.next_crop_seconds=dusk_eta_seconds(work)
            r.next_crop_item=item
        }
    }
    fertilizer_room:=max(0,INV_LIMIT-g.inv[.Fertilizer])
    for a in g.animals {
        if a.kind==.None {continue}
        item:=beast_product(a.kind)
        if a.progress>=1 {
            r.animals_ready+=1
            if fertilizer_room>0 && g.inv[item]+collected[item]<INV_LIMIT {
                fertilizer_room-=1
                collected[item]+=1
                r.animals_collectible+=1
            }
            continue
        }
        if !animal_ration_pending(a) {continue}
        work:=max(0,a.feed)
        if best_animal<0 || work<best_animal {
            best_animal=work
            r.next_animal_seconds=dusk_eta_seconds(work)
            r.next_animal_item=item
        }
    }
    return
}

test_farm_dusk_report :: proc() {
    g := Game{day=23,clock=DUSK,level=2}
    report := farm_dusk_report(&g)
    test_require(report.plots_ready==0 && report.animals_ready==0 &&
        report.next_crop_seconds==-1 && report.next_animal_seconds==-1,
        "dusk empty farm has no due work")
    g.plots[0] = {crop=.Wheat,growth=1}
    g.animals[0] = {kind=.Chicken,progress=1}
    g.animals[1] = {kind=.Chicken,progress=0.55}
    g.inv[.Wheat] = 1
    report = farm_dusk_report(&g)
    test_require(report.plots_ready==1 && report.animals_ready==1 &&
        report.next_crop_seconds==-1 && report.next_animal_seconds==-1 &&
        g.inv[.Wheat]==1 && g.animals[1].feed==0,
        "dusk ready-only farm excludes uncharged hungry animals")
    g.plots[1] = {crop=.Wheat,growth=0.5,fertilized=true}
    g.plots[2] = {crop=.Berry,growth=0.1}
    g.plots[35] = {crop=.Wheat,growth=0.999} // Locked area is never forecast.
    g.animals[2] = {kind=.Cow,feed=29.5,progress=0.67}
    g.animals[3] = {kind=.Duck,feed=8.1,progress=0.89}
    report = farm_dusk_report(&g)
    test_require(report.plots_ready==1 && report.animals_ready==1 &&
        report.next_crop_seconds==27 && report.next_animal_seconds==9,
        "dusk selects first fertilized crop and paid ration across the mixed farm")
    test_require(g.plots[1].growth==0.5 && g.animals[3].feed==8.1 && g.clock==DUSK,
        "dusk forecast leaves ration, crops and clock untouched")
    g.animals[4] = {kind=.Cow,progress=0.9999}
    report = farm_dusk_report(&g)
    test_require(report.next_animal_seconds==1 && report.animals_ready==1 && report.next_animal_item==.Milk,
        "dusk forecasts a paid legacy ration with its product at first daylight tick")
    test_dusk_collection_room()
    test_dusk_quest_paid_ration()
    test_bedtime_copy()
    test_bedtime_optional_courier()
}

test_dusk_collection_room :: proc() {
    g:=Game{day=6,level=2,clock=505}
    g.plots[0]={crop=.Wheat,growth=1}
    g.plots[1]={crop=.Wheat,growth=1}
    g.plots[2]={crop=.Berry,growth=1}
    g.plots[3]={crop=.Pumpkin,growth=0.99,fertilized=true}
    g.plots[4]=g.plots[3]
    g.animals[0]={kind=.Chicken,progress=1}
    g.animals[1]={kind=.Duck,progress=1}
    g.animals[2]={kind=.Chicken,feed=20}
    g.animals[3]={kind=.Duck,feed=20}
    g.inv[.Wheat]=INV_LIMIT-1;g.inv[.Berry]=INV_LIMIT
    g.inv[.Fertilizer]=INV_LIMIT-1
    before:=g
    report:=farm_dusk_report(&g)
    test_require(report.plots_ready==3 && report.plots_collectible==1 &&
        report.animals_ready==2 && report.animals_collectible==1,
        "dusk projection shares fertilizer capacity across all species and counts each crop stack")
    test_require(report.next_crop_item==.Pumpkin && report.next_crop_seconds==1 &&
        report.next_animal_item==.Egg && report.next_animal_seconds==20,
        "dusk names the earliest crop and animal product with deterministic ties")
    test_require(g.inv==before.inv && g.plots==before.plots && g.animals==before.animals && g.clock==before.clock,
        "dusk forecasts never collect a crop or spend room needed for paired rewards")
}

test_dusk_quest_paid_ration :: proc() {
    g:=Game{day=6,level=2,clock=DUSK}
    g.inv[.Wheat]=5
    g.animals[0]={kind=.Chicken,progress=0.9999}
    test_require(quest_daily_feed(&g,{}).kind==.None,
        "daily guide does not recommend paying for a legacy animal twice")
    g.animals[1]={kind=.Duck,progress=0.999}
    step:=quest_daily_feed(&g,{})
    test_require(step.kind==.Feed && step.beast==.Duck && step.item==.Wheat,
        "daily guide skips the already paid ration but suggests truly hungry animals")
}

