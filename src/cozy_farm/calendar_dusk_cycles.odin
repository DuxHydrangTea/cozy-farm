package cozy_farm_runtime

import "core:fmt"

Calendar_Dusk_Cycles :: struct {plain,first_fertilized:int, can_fertilize:bool}

// A one-plot simulation of planting and collecting immediately. No travel,
// companion bonus, hidden storage, sales, or free emergency seed is assumed.
calendar_dusk_cycles_one :: proc(g:^Game,crop:Crop,fertilize_first:bool)->(n:int) {
    item:=crop_seed(crop)
    harvest:=crop_produce(crop)
    seeds:=g.inv[item]
    capacity:=max(0,INV_LIMIT-g.inv[harvest])
    daylight:=f64(max(0,DUSK-g.clock))
    p:Plot
    for n<capacity && daylight>0 {
        if p.crop==.None {
            if seeds<=0 {break}
            seeds-=1
            p={crop=crop,fertilized=n==0 && fertilize_first}
        }
        need:=f64(crop_work_left(g,p))
        if need<=0 || need>daylight {break}
        daylight-=need
        n+=1
        p.growth=1
        if farm_wheat_seed_bonus(g,p) {seeds=min(INV_LIMIT,seeds+1)}
        p=Plot{crop=.Berry,growth=BERRY_REGROWTH_START} if farm_berry_regrows(g,p) else Plot{}
    }
    return
}

calendar_dusk_cycles :: proc(g:^Game,crop:Crop,empty:int)->(v:Calendar_Dusk_Cycles) {
    if g==nil || crop<=.None || int(crop)>=len(CROP_RULES) || empty<=0 ||
        !playable_day(g.day) || !can_plant_crop(crop,g.day,g.level) ||
        !has(g,crop_seed(crop),1) || night(g.clock) {return}
    v.plain=calendar_dusk_cycles_one(g,crop,false)
    v.can_fertilize=has(g,.Fertilizer,1)
    if v.can_fertilize {v.first_fertilized=calendar_dusk_cycles_one(g,crop,true)}
    return
}

calendar_dusk_cycles_copy :: proc(v:Calendar_Dusk_Cycles,vi:bool)->string {
    en:="One plot by dusk (no travel/companion)"
    title:="Một ô trước tối (chưa tính đi bộ/xen canh)"
    if v.can_fertilize {
        return fmt.tprintf("%s: %d vụ, bón đợt đầu: %d",title,v.plain,v.first_fertilized) if vi else
            fmt.tprintf("%s: %d harvests, fertilize first: %d",en,v.plain,v.first_fertilized)
    }
    return fmt.tprintf("%s: %d vụ",title,v.plain) if vi else fmt.tprintf("%s: %d harvests",en,v.plain)
}

test_calendar_dusk_cycles :: proc() {
    g:=new_game()
    g.clock=DUSK-84
    g.inv[.Wheat_Seed]=2
    initial:=g
    test_require(calendar_dusk_cycles(&g,.Wheat,1)=={plain=1} && g==initial,
        "Farm R3 calendar counts exact dusk harvest without changing state")
    g.clock+=0.25
    test_require(calendar_dusk_cycles(&g,.Wheat,1).plain==0,
        "Farm R3 calendar excludes a crop that misses dusk even slightly")
    g.clock=DUSK-144
    g.level=1
    g.inv[.Wheat_Seed]=1
    g.inv[.Fertilizer]=1
    test_require(calendar_dusk_cycles(&g,.Wheat,1)=={plain=1,first_fertilized=2,can_fertilize=true},
        "Farm R3 first-only fertilizer accounts for the real wheat seed bonus")
    g.clock=DUSK-140
    g.level=2
    g.day=7
    g.inv[.Berry_Seed]=1
    test_require(calendar_dusk_cycles(&g,.Berry,1)=={plain=1,first_fertilized=2,can_fertilize=true},
        "Farm R3 a fertilized spring berry can use its real second fruiting without a second seed")
    g.inv[.Berry]=INV_LIMIT-1
    test_require(calendar_dusk_cycles(&g,.Berry,1)=={plain=1,first_fertilized=1,can_fertilize=true},
        "Farm R3 forecast cannot claim produce that will not fit in the bag")
    g.day=8
    test_require(calendar_dusk_cycles(&g,.Berry,1)=={} && calendar_dusk_cycles(&g,.Wheat,0)=={},
        "Farm R3 no out-of-season crops and no invented empty plot")
    g.day=LAST_PLAYABLE_DAY
    g.clock=DUSK
    g.stash[.Wheat_Seed]=5;g.inv[.Wheat_Seed]=0
    test_require(calendar_dusk_cycles(&g,.Wheat,1)=={} &&
        locale_farm_glyphs_fit(calendar_dusk_cycles_copy({plain=2,first_fertilized=3,can_fertilize=true},true),13,650),
        "Farm R3 final night uses no tomorrow or chest seed, and bilingual copy fits")
}
