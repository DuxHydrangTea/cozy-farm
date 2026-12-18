package cozy_farm_runtime

import "core:math"

Planting_Status :: enum { Locked, Out_Of_Season, No_Seed, No_Plot, Recovery_Seed, Plant_Now, No_Future_Season }
Planting_Calendar_Row :: struct {
    seed: Item,
    seed_stock, chest_seed_stock, plantable_now, unlock_level, season_required, days_until_season: int,
    season_last_plant_day: int,
    status: Planting_Status,
    // Dates are absolute game days. Clock values are elapsed seconds that day.
    // -1 means there is no actionable forecast with the present resources.
    sow_day, harvest_day, harvest_clock_seconds: int,
    fertilized_harvest_day, fertilized_harvest_clock_seconds, fertilizer_saved_seconds: int,
}
Planting_Calendar :: struct {
    season_index, season_day, days_to_next_season, empty_plots: int,
    seed_recovery_available: bool,
    rows: [Crop]Planting_Calendar_Row,
}

planting_maturity :: proc(sowing_day: int, sowing_clock, required: f32) -> (day, second: int) {
    if !playable_day(sowing_day) do return -1,-1
    day = sowing_day
    daylight_remaining := max(0, DUSK - sowing_clock)
    if daylight_remaining >= required {
        return day, int(math.ceil(sowing_clock + required))
    }
    // Night contributes zero work; continue at the next dawn. Ceil on the
    // day count preserves exactly-at-dusk harvests, even for longer crops.
    unfunded_by_today := required - daylight_remaining
    mornings := max(1, int(math.ceil(unfunded_by_today / DUSK)))
    next:=playable_day_after(sowing_day,mornings)
    if next<0 do return -1,-1
    clock := clamp(unfunded_by_today - f32(mornings-1)*DUSK, 0, DUSK)
    return next, int(math.ceil(clock))
}

planting_row :: proc(g: ^Game, crop: Crop, empty_plots:int, recovery: bool) -> (r: Planting_Calendar_Row) {
    rule := CROP_RULES[crop]
    r.seed = rule.seed
    r.seed_stock = g.inv[rule.seed]
    r.chest_seed_stock = g.stash[rule.seed]
    has_plot:=empty_plots>0
    r.unlock_level = rule.unlock_level
    r.season_required = rule.season_required
    r.days_until_season = days_until_crop_season(crop,g.day)
    sow:=playable_day_after(g.day,r.days_until_season)
    r.season_last_plant_day = -1
    if sow<0 {
        r.days_until_season=-1
    } else if r.season_required>=0 {
        r.season_last_plant_day=min(LAST_PLAYABLE_DAY,sow+DAYS_PER_SEASON-1-(sow-1)%DAYS_PER_SEASON)
    }
    r.sow_day, r.harvest_day, r.harvest_clock_seconds = -1,-1,-1
    r.fertilized_harvest_day, r.fertilized_harvest_clock_seconds, r.fertilizer_saved_seconds = -1,-1,-1
    if g.level < r.unlock_level {
        r.status = .Locked
        return
    }
    if sow<0 {
        r.status=.No_Future_Season
        return
    }
    use_recovery := recovery && crop == .Wheat && r.seed_stock <= 0
    if r.days_until_season > 0 {
        r.status = .Out_Of_Season
    } else if r.seed_stock <= 0 && !use_recovery {
        r.status = .No_Seed
    } else if !has_plot {
        r.status = .No_Plot
    } else {
        r.status = .Recovery_Seed if use_recovery else .Plant_Now
        r.plantable_now = 1 if use_recovery else min(r.seed_stock,empty_plots)
    }
    if !has_plot || (r.seed_stock <= 0 && !use_recovery) do return

    r.sow_day = sow
    start := g.clock if r.sow_day == g.day else 0
    r.harvest_day, r.harvest_clock_seconds = planting_maturity(
        r.sow_day,start,crop_work_left(g,{crop=crop}),
    )
    if has(g,.Fertilizer,1) {
        r.fertilized_harvest_day, r.fertilized_harvest_clock_seconds = planting_maturity(
            r.sow_day,start,crop_work_left(g,{crop=crop,fertilized=true}),
        )
        if r.harvest_day>0 && r.fertilized_harvest_day>0 {
            r.fertilizer_saved_seconds=(r.harvest_day-r.fertilized_harvest_day)*int(DUSK)+
                r.harvest_clock_seconds-r.fertilized_harvest_clock_seconds
        }
    }
    return
}

calendar_season_timing :: proc(day:int)->(day_in_season,days_to_next:int) {
    day_in_season=(max(day,1)-1)%DAYS_PER_SEASON+1
    days_to_next=DAYS_PER_SEASON-day_in_season+1
    if playable_day_after(day,days_to_next)<0 {days_to_next=-1}
    return
}

planting_calendar :: proc(g: ^Game) -> (calendar: Planting_Calendar) {
    calendar.season_index = season(g.day)
    calendar.season_day,calendar.days_to_next_season = calendar_season_timing(g.day)
    ledger := farm_ledger(g)
    calendar.empty_plots = ledger.plots_empty
    calendar.seed_recovery_available = ledger.plots_empty > 0 && emergency_seed_available(g)
    for crop in Crop {
        if crop == .None do continue
        calendar.rows[crop] = planting_row(g,crop,ledger.plots_empty,calendar.seed_recovery_available)
    }
    return
}

test_planting_calendar :: proc() {
    g := new_game()
    c := planting_calendar(&g)
    test_require(c.season_index==0 && c.season_day==1 && c.days_to_next_season==7 && c.empty_plots==6,
        "calendar spring opening and usable plot count")
    test_require(c.rows[.Wheat].status==.Plant_Now && c.rows[.Wheat].sow_day==1 &&
        c.rows[.Wheat].harvest_day==1 && c.rows[.Wheat].harvest_clock_seconds==84,
        "calendar daily wheat forecast uses real crop time")
    test_require(c.rows[.Berry].status==.No_Seed && c.rows[.Berry].harvest_day==-1 &&
        c.rows[.Snow_Turnip].status==.Locked && c.rows[.Snow_Turnip].unlock_level==2 &&
        c.rows[.Snow_Turnip].days_until_season==21 && c.rows[.Sunflower].days_until_season==7 &&
        c.rows[.Moon_Plum].days_until_season==14,
        "calendar distinguishes seed stock and upgrade locks across four seasons")
    g.day=7; g.clock=470; g.inv[.Melon_Seed]=1; g.inv[.Fertilizer]=1
    c = planting_calendar(&g)
    w := c.rows[.Wheat]
    test_require(w.sow_day==7 && w.harvest_day==8 && w.harvest_clock_seconds==74 &&
        w.fertilized_harvest_day==8 && w.fertilized_harvest_clock_seconds==48,
        "calendar dusk rollover carries only unsatisfied crop work")
    m := c.rows[.Melon]
    test_require(m.status==.Out_Of_Season && m.days_until_season==1 && m.sow_day==8 &&
        m.harvest_day==8 && m.harvest_clock_seconds==114,
        "calendar owned summer seed starts at future seasonal dawn")
    g.clock=DUSK-84
    c = planting_calendar(&g)
    test_require(c.rows[.Wheat].harvest_day==7 && c.rows[.Wheat].harvest_clock_seconds==int(DUSK),
        "calendar work finishing exactly at dusk stays same day")
    g.clock=500; g.inv[.Berry_Seed]=1
    c = planting_calendar(&g)
    test_require(c.rows[.Wheat].harvest_day==8 && c.rows[.Wheat].harvest_clock_seconds==84 &&
        c.rows[.Berry].status==.Plant_Now && c.rows[.Berry].harvest_day==8,
        "calendar night sowing can carry planted spring crop into summer")
    g.day=8; g.clock=0
    c = planting_calendar(&g)
    test_require(c.rows[.Berry].days_until_season==21 && c.rows[.Berry].sow_day==29,
        "calendar next eligible spring wraps the year")
    test_planting_calendar_resources()
    test_planting_calendar_planning()
    test_playable_day_limits()
}

test_planting_calendar_planning :: proc() {
    g:=new_game()
    g.level=2; g.day=28; g.clock=470; g.inv[.Fertilizer]=1
    g.inv[.Wheat_Seed]=5;g.stash[.Berry_Seed]=4;g.inv[.Snow_Turnip_Seed]=2
    for i in 0..<(plot_capacity(g.level)-2) {g.plots[i]={crop=.Wheat,growth=0.5}}
    before:=g
    cal:=planting_calendar(&g)
    wheat,berry,turnip:=cal.rows[.Wheat],cal.rows[.Berry],cal.rows[.Snow_Turnip]
    test_require(wheat.season_last_plant_day==-1 && turnip.season_last_plant_day==28 &&
        berry.days_until_season==1 && berry.season_last_plant_day==35,
        "calendar knows the last day of winter and the next spring window, without a limit on wheat")
    test_require(wheat.plantable_now==2 && turnip.plantable_now==2 && berry.plantable_now==0 &&
        berry.seed_stock==0 && berry.chest_seed_stock==4 && berry.sow_day==-1,
        "calendar uses open plots and bag seeds only when quoting sowable stock")
    test_require(wheat.harvest_day==29 && wheat.fertilized_harvest_day==29 &&
        wheat.fertilizer_saved_seconds==24,
        "calendar reports daylight saved even when sowing near dusk")
    g.day=29
    berry=planting_calendar(&g).rows[.Berry]
    test_require(berry.season_last_plant_day==35 && berry.status==.No_Seed && berry.plantable_now==0,
        "calendar does not count chest stock as planted after the season turns")
    g.level=0
    test_require(planting_calendar(&g).rows[.Snow_Turnip].plantable_now==0 &&
        planting_calendar(&g).rows[.Snow_Turnip].status==.Locked,
        "locked seeds can never be quoted as plantable")
    test_require(g.plots==before.plots && g.inv==before.inv && g.stash==before.stash && g.clock==before.clock,
        "planning doesn't sow, fertilize, or transfer resources")
    rescue:=Game{day=1,level=0}
    test_require(planting_calendar(&rescue).rows[.Wheat].plantable_now==1 &&
        planting_calendar(&rescue).rows[.Wheat].status==.Recovery_Seed,
        "community seed offers exactly one plantable unit")
}

test_planting_calendar_resources :: proc() {
    g := Game{day=22,level=1}
    g.inv[.Snow_Turnip_Seed]=1
    c := planting_calendar(&g)
    test_require(c.rows[.Snow_Turnip].status==.Locked && c.rows[.Snow_Turnip].harvest_day==-1 &&
        c.seed_recovery_available && c.rows[.Wheat].status==.Recovery_Seed &&
        c.rows[.Wheat].sow_day==22 && g.inv[.Wheat_Seed]==0 && g.coins==0,
        "calendar reflects starter rescue without spending or inventing seed")
    g.level=2
    c = planting_calendar(&g)
    test_require(c.rows[.Snow_Turnip].status==.Plant_Now &&
        c.rows[.Snow_Turnip].harvest_clock_seconds==89 &&
        !c.seed_recovery_available && c.rows[.Wheat].status==.No_Seed,
        "calendar recognizes unlocked winter seed and tool speed")
    g.inv[.Snow_Turnip_Seed]=0; g.inv[.Egg]=1
    c = planting_calendar(&g)
    test_require(!c.seed_recovery_available && c.rows[.Wheat].status==.No_Seed,
        "calendar does not offer rescue when market stock pays for seed")
    g.inv[.Wheat_Seed]=1
    for i in 0..<plot_capacity(g.level) { g.plots[i]={crop=.Wheat,growth=0.5} }
    c = planting_calendar(&g)
    test_require(c.empty_plots==0 && c.rows[.Wheat].status==.No_Plot &&
        c.rows[.Wheat].harvest_day==-1 && g.inv[.Wheat_Seed]==1,
        "calendar suppresses actionable harvest forecast without plot space")
}

