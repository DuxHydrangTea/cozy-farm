package cozy_farm

import "core:math"

Farm_Dusk_Report :: struct {
    plots_ready, animals_ready: int,
    // Time in gameplay seconds after dawn; -1 when no unfinished item has paid work pending.
    next_crop_seconds, next_animal_seconds: int,
}

dusk_nearer :: proc(old: int, remaining_daylight: f32) -> int {
    estimate := max(1, int(math.ceil(remaining_daylight)))
    return estimate if old < 0 else min(old, estimate)
}

farm_dusk_report :: proc(g: ^Game) -> (r: Farm_Dusk_Report) {
    tally := farm_ledger(g)
    r.plots_ready = tally.plots_ready
    r.animals_ready = tally.animals_ready
    r.next_crop_seconds = -1
    r.next_animal_seconds = -1
    for i in 0..<plot_capacity(g.level) {
        plot := g.plots[i]
        if plot.crop == .None || plot.growth >= 1 do continue
        r.next_crop_seconds = dusk_nearer(r.next_crop_seconds, crop_work_left(g, plot))
    }
    for a in g.animals {
        if a.kind == .None || a.progress >= 1 do continue
        if a.feed > 0 {
            // Remaining ration is authoritative in update_animals.
            r.next_animal_seconds = dusk_nearer(r.next_animal_seconds, a.feed)
        } else if a.progress > 0.999 {
            // Older saves may contain a fully paid ration with a small floating-point
            // residue. The first daylight step settles it; ordinary hunger does not.
            r.next_animal_seconds = dusk_nearer(r.next_animal_seconds, 0)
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
    test_require(report.next_animal_seconds==1 && report.animals_ready==1,
        "dusk forecasts a paid legacy ration at first daylight tick")
}

