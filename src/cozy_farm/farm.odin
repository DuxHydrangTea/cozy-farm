package cozy_farm_runtime

import rl "vendor:raylib"
import "core:c"
import "core:math"
import "core:fmt"

// Growth is normalized so the HUD, renderer, and save format share the same scale.
// Keep these ordinals append-only for disk saves.
Crop :: enum { None, Wheat, Berry, Melon, Pumpkin, Snow_Turnip, Sunflower, Moon_Plum }
Plot :: struct {
    crop: Crop,
    growth: f32,
    fertilized: bool,
}
Crop_Rule :: struct {
    seed, produce: Item,
    seconds: f32,
    season_required: int, // -1 is the year-round staple.
    unlock_level: int,
    base_seed_price: int,
}
@(rodata) CROP_RULES := [Crop]Crop_Rule{
    .None        = {},
    .Wheat       = {.Wheat_Seed,       .Wheat,       84, -1, 0,  5},
    .Berry       = {.Berry_Seed,       .Berry,      102,  0, 0,  9},
    .Melon       = {.Melon_Seed,       .Melon,      114,  1, 0, 12},
    .Pumpkin     = {.Pumpkin_Seed,     .Pumpkin,    110,  2, 1, 15},
    .Snow_Turnip = {.Snow_Turnip_Seed, .Snow_Turnip, 96,  3, 2, 19},
    .Sunflower   = {.Sunflower_Seed,   .Sunflower,  112,  1, 3, 28},
    .Moon_Plum   = {.Moon_Plum_Seed,   .Moon_Plum,  118,  2, 4, 34},
}
FERTILIZED_RATE :: 1.45
TOOL_LEVEL_RATE :: 0.04

crop_seed :: proc(crop: Crop) -> Item {
    return CROP_RULES[crop].seed
}

seed_crop :: proc(item: Item) -> Crop {
    if item<=.None || int(item)>=len(ITEM_NAMES) {return .None}
    for rule,crop in CROP_RULES {
        if rule.seed==item {return crop}
    }
    return .None
}

produce_crop :: proc(item:Item)->Crop {
    if item<=.None || int(item)>=len(ITEM_NAMES) {return .None}
    for rule,crop in CROP_RULES {
        if rule.produce==item {return crop}
    }
    return .None
}

crop_produce :: proc(crop: Crop) -> Item {
    return CROP_RULES[crop].produce
}

crop_unlock :: proc(crop: Crop) -> int {
    return CROP_RULES[crop].unlock_level
}

@(rodata) CROP_SEASONS := [4]cstring{"Spring","Summer","Fall","Winter"}

days_until_crop_season :: proc(crop: Crop, day: int) -> int {
    if crop == .None do return -1
    required := CROP_RULES[crop].season_required
    if required < 0 do return 0
    distance := (required - season(day) + len(CROP_SEASONS)) % len(CROP_SEASONS)
    if distance == 0 do return 0
    return distance * DAYS_PER_SEASON - (max(day,1)-1) % DAYS_PER_SEASON
}

can_plant_crop :: proc(crop: Crop, day: int, level := 4) -> bool {
    return level >= crop_unlock(crop) && days_until_crop_season(crop, day)==0
}

crop_season_hint :: proc(crop: Crop, day: int, level := 4) -> cstring {
    if crop == .None do return "Select a seed (2-5 or bag)"
    required := crop_unlock(crop)
    if level < required do return rl.TextFormat("Requires farm level %d", c.int(required))
    days := days_until_crop_season(crop, day)
    if days == 0 do return "In planting season"
    label := CROP_SEASONS[CROP_RULES[crop].season_required]
    if playable_day_after(day,days)<0 do return "No later sowing window"
    if days == 1 do return rl.TextFormat("%s only | opens tomorrow", label)
    return rl.TextFormat("%s only | opens in %d days", label, c.int(days))
}

grow_daylight_dt :: proc(g: ^Game, dt: f32) -> f32 {
    if dt <= 0 || night(g.clock) do return 0
    // The step is measured from the old clock, so crossing dusk only counts daylight.
    return min(dt, max(0, DUSK - g.clock))
}

update_farm :: proc(g: ^Game, dt: f32) {
    daylight := grow_daylight_dt(g, dt)
    if daylight>0 {advance_plots(g,f64(daylight))}
}

advance_plots :: proc(g:^Game,daylight:f64) {
    for i in 0..<plot_capacity(g.level) {
        p:=&g.plots[i]
        track:=&g.timing.plots[i]
        if p.crop==.None || p.growth>=1 {track^={};continue}
        if track.crop!=p.crop {track^={crop=p.crop}}
        growth:=timing_exact(&track.sample,p.growth)
        growth=min(1,growth+daylight*f64(grow_rate(g,p^))/f64(CROP_RULES[p.crop].seconds))
        p.growth=timing_publish(&track.sample,growth)
    }
}

Farm_Plot_Action :: enum { None, Plant, Harvest, Fertilize }
PLOT_NEIGHBOR_RADIUS :: f32(72) // The cardinal grid spacing is 67 x 64 world units.

farm_plot_action :: proc(p: Plot, item: Item) -> Farm_Plot_Action {
    if p.crop == .None {
        if seed_crop(item) != .None do return .Plant
    } else if p.growth >= 1 {
        return .Harvest
    } else if item == .Fertilizer && !p.fertilized {
        return .Fertilize
    }
    return .None
}

nearby_plots :: proc(g: ^Game, index: int, item: Item, action: Farm_Plot_Action) -> (tiles: [5]int, count: int) {
    capacity:=plot_capacity(g.level)
    if index<0 || index>=capacity {return}
    for i in farm_cardinal_plots(index) {
        if i<0 || i>=capacity || farm_plot_action(g.plots[i],item)!=action {continue}
        tiles[count]=i;count+=1
    }
    return
}

farm_batch_targets :: proc(g: ^Game, index: int, item: Item) -> (action: Farm_Plot_Action, tiles: [5]int, count: int) {
    action = farm_plot_action(g.plots[index], item)
    if action == .None do return
    if action == .Plant {
        if !can_plant_crop(seed_crop(item), g.day, g.level) do return
        if item == .Wheat_Seed && !has(g,item,1) && emergency_seed_available(g) do return
    }
    tiles, count = nearby_plots(g, index, item, action)
    if action==.Harvest {
        crop:=farm_harvest_filter(g.plots[index],item)
        if crop!=.None {
            keep:=0
            for i in tiles[:count] {
                if g.plots[i].crop==crop {tiles[keep]=i;keep+=1}
            }
            for i in keep..<count {tiles[i]=0}
            count=keep
        }
    }
    return
}

farm_harvest_filter :: proc(focus:Plot,item:Item)->Crop {
    crop:=seed_crop(item)
    return crop if crop!=.None && crop==focus.crop && focus.growth>=1 else .None
}

farm_apply_batch :: proc(g: ^Game, index: int, item: Item) -> bool {
    action, tiles, count := farm_batch_targets(g,index,item)
    if count < 2 do return false
    if action == .Harvest {
        return farm_batch_harvest(g, tiles[:count])
    }
    if !spend(g, item, count) {
        tell(g, "Not enough seeds or fertilizer for the batch. Use E for one plot.")
        return true
    }
    for i in tiles[:count] {
        if action == .Plant do g.plots[i] = farm_companion_plant(g,i,seed_crop(item))
        if action == .Fertilize do g.plots[i].fertilized = true
    }
    tell(g, "Nearby plots planted." if action == .Plant else "Nearby crops fertilized.")
    return true
}

farm_batch_yield :: proc(g: ^Game, tiles: []int) -> (yield: [Item]int, fits: bool) {
    fits = true
    for i in tiles { yield[crop_produce(g.plots[i].crop)] += 1 }
    for n, kind in yield {
        if n > 0 && n > INV_LIMIT - g.inv[kind] do fits = false
    }
    return
}

BERRY_REGROWTH_START :: f32(0.35)

farm_berry_regrows :: proc(g:^Game,p:Plot)->bool {
    return p.crop==.Berry && p.fertilized && can_plant_crop(.Berry,g.day,g.level)
}

farm_harvested_plot :: proc(g:^Game,index:int)->bool {
    regrows:=farm_berry_regrows(g,g.plots[index])
    g.plots[index]=Plot{crop=.Berry,growth=BERRY_REGROWTH_START} if regrows else Plot{}
    g.timing.plots[index]={}
    return regrows
}

farm_wheat_seed_bonus :: proc(g:^Game,p:Plot)->bool {
    return g.level>=1 && p.crop==.Wheat && p.fertilized && p.growth>=1
}

farm_batch_seed_bonus :: proc(g:^Game,tiles:[]int)->(count:int) {
    for i in tiles {if farm_wheat_seed_bonus(g,g.plots[i]) {count+=1}}
    return min(count,max(0,INV_LIMIT-g.inv[.Wheat_Seed]))
}

farm_batch_harvest :: proc(g: ^Game, tiles: []int) -> bool {
    yield, fits := farm_batch_yield(g,tiles)
    if !fits {
        tell(g, "Not enough bag space for the batch. Use E for one plot.")
        return true
    }
    for n, kind in yield {
        if n > 0 do give(g, kind, n)
    }
    seeds:=farm_batch_seed_bonus(g,tiles)
    if seeds>0 {_=give(g,.Wheat_Seed,seeds)}
    regrew:=false
    for i in tiles { if farm_harvested_plot(g,i) {regrew=true} }
    if seeds>0 && regrew {
        tell(g,fmt.tprintf("Bụi dâu sẽ mọc lại. Giữ %d hạt lúa.",seeds) if g.vi_ui else
            fmt.tprintf("Berry bushes regrow. Saved %d wheat seeds.",seeds))
    } else if seeds>0 {
        tell(g,fmt.tprintf("Đã thu hoạch và giữ %d hạt lúa.",seeds) if g.vi_ui else
            fmt.tprintf("Harvested and saved %d wheat seeds.",seeds))
    } else if regrew {
        tell(g, "Đã thu hoạch. Bụi dâu được bón phân sẽ mọc lại." if g.vi_ui else
            "Harvested. Fertilized berry bushes will regrow.")
    } else {tell(g, "Nearby crops harvested.")}
    return true
}

farm_plot :: proc(g: ^Game, index: int, item: Item, batch := false) {
    if index < 0 || index >= plot_capacity(g.level) {
        tell(g, "Expand the farm to open this plot.")
        return
    }
    if batch && farm_apply_batch(g, index, item) do return
    p := &g.plots[index]
    if p.crop == .None {
        plant_plot(g, index, item)
    } else if p.growth >= 1 {
        if !give(g, crop_produce(p.crop), 1) {
            tell(g, "Bag full. The harvest will wait.")
            return
        }
        saved_seed:=farm_wheat_seed_bonus(g,p^) && give(g,.Wheat_Seed,1)
        if farm_harvested_plot(g,index) {
            tell(g, "Đã hái dâu. Bụi dâu sẽ mọc lại." if g.vi_ui else "Picked a berry. The bush will regrow.")
        } else if saved_seed {
            tell(g,"Thu lúa và giữ một hạt giống." if g.vi_ui else "Harvested wheat and saved one seed.")
        } else {tell(g, "Harvest collected. Sell it, feed an animal, or cook with it.")}
    } else if item == .Fertilizer {
        if p.fertilized {
            tell(g, "This crop is already fertilized.")
        } else if spend(g, .Fertilizer, 1) {
            p.fertilized = true
            if g.day==LAST_PLAYABLE_DAY && crop_work_left(g,p^)>max(0,DUSK-g.clock) {
                tell(g,"Đã bón phân, nhưng không còn đủ nắng để cây chín." if g.vi_ui else
                    "Fertilized, but there is not enough daylight left to ripen.")
            } else {tell(g, "Fertilized. This crop will grow faster.")}
        } else {
            tell(g, "Collect fertilizer from your animals.")
        }
    } else if night(g.clock) {
        if g.day==LAST_PLAYABLE_DAY {
            tell(g,"Ngày cuối: cây không còn thời gian lớn thêm." if g.vi_ui else
                "Last day: this crop has no more daylight to grow.")
        } else {tell(g, "This crop will start growing again at dawn.")}
    } else {
        tell(g, "Still growing. Fertilizer can help.")
    }
}

plant_plot :: proc(g: ^Game, index:int, item: Item) {
    p:=&g.plots[index]
    crop := seed_crop(item)
    if crop == .None {
        tell(g, "Select a seed to plant here.")
        return
    }
    if g.level < crop_unlock(crop) {
        tell(g, "Upgrade the farm before planting this seed.")
        return
    }
    if !can_plant_crop(crop, g.day, g.level) {
        tell(g, "That seed is out of season. Wheat grows all year.")
        return
    }
    if !spend(g, item, 1) {
        if item == .Wheat_Seed && emergency_seed_available(g) {
            p^ = {crop=.Wheat}
            tell(g, "Planted a community wheat seed. You can start again.")
            return
        }
        tell(g,"This seed is in the farmhouse chest." if g.stash[item]>0 else "No seeds of this type in your bag.")
        return
    }
    p^=farm_companion_plant(g,index,crop)
    if p.growth>0 {
        tell(g,"Gieo xen canh: cây bắt đầu ở 10%." if g.vi_ui else "Companion planting: crop starts at 10%.")
    } else {tell(g, "Seed planted.")}
}

farm_cannot_buy_wheat_seed :: proc(g:^Game)->bool {
    return farm_seed_purse_short(g,g.coins)
}

farm_seed_purse_short :: proc(g: ^Game,funds:int) -> bool {
    needed := seed_price(.Wheat_Seed) - funds
    if needed <= 0 do return false
    // If ordinary market proceeds can pay for Wheat, there is still a normal path.
    for n, item in g.inv {
        if n <= 0 do continue
        quote := sell_price(g, item)
        if quote <= 0 do continue
        if n >= 1 + (needed-1) / quote do return false
        needed -= n * quote
    }
    return true
}

farm_chest_plantable_seed :: proc(g:^Game)->Item {
    for item in TRADE_SEEDS {
        if g.stash[item]>0 && can_plant_crop(seed_crop(item),g.day,g.level) {return item}
    }
    return .None
}
emergency_seed_available :: proc(g: ^Game) -> bool {
    if !farm_cannot_buy_wheat_seed(g) || farm_chest_plantable_seed(g)!=.None do return false
    for crop in Crop {
        if can_plant_crop(crop, g.day, g.level) && has(g, crop_seed(crop), 1) do return false
    }
    for i in 0..<plot_capacity(g.level) {
        if g.plots[i].crop != .None do return false
    }
    return true
}

grow_rate :: proc(g: ^Game, p: Plot) -> f32 {
    rate := 1 + TOOL_LEVEL_RATE * f32(g.level)
    return rate * FERTILIZED_RATE if p.fertilized else rate
}

crop_work_left :: proc(g: ^Game, p: Plot) -> f32 {
    return max(0, 1-p.growth) * CROP_RULES[p.crop].seconds / grow_rate(g, p)
}

// Shared estimate for a crop or animal. Use the remaining daylight before counting after dawn.
grow_forecast :: proc(g: ^Game, work_left: f32) -> (seconds: c.int, after_dawn: bool) {
    daylight_left := max(0, DUSK - g.clock)
    after_dawn = work_left > daylight_left
    if after_dawn && g.day==LAST_PLAYABLE_DAY {return -1,false}
    seconds_left := work_left-daylight_left if after_dawn else work_left
    return c.int(max(1, int(math.ceil(seconds_left)))), after_dawn
}

farm_batch_room_hint :: proc(g:^Game,yield:[Item]int)->cstring {
    note:string
    for qty,item in yield {
        if qty<=0 {continue}
        short:=max(0,qty-max(0,INV_LIMIT-g.inv[item]))
        if short==0 {continue}
        note=fmt.tprintf("%s%s%s +%d",note,", " if len(note)>0 else "",item_name(item),short)
    }
    if len(note)==0 {return nil}
    return fmt.ctprintf("Free bag room: %s",note)
}

farm_fertilizer_dusk_wins :: proc(g:^Game,tiles:[]int)->(count:int) {
    daylight:=max(0,DUSK-g.clock)
    if daylight<=0 {return 0}
    for i in tiles {
        before:=g.plots[i]
        if before.crop==.None || before.fertilized || before.growth>=1 {continue}
        after:=before
        after.fertilized=true
        if crop_work_left(g,before)>daylight && crop_work_left(g,after)<=daylight {count+=1}
    }
    return
}

farm_batch_preview :: proc(g: ^Game, index: int, item: Item) -> cstring {
    action, tiles, count := farm_batch_targets(g,index,item)
    if count < 2 do return nil
    #partial switch action {
    case .Harvest:
        harvest, fits := farm_batch_yield(g,tiles[:count])
        if !fits do return farm_batch_room_hint(g,harvest)
        seeds:=farm_batch_seed_bonus(g,tiles[:count])
        crop:=farm_harvest_filter(g.plots[index],item)
        if crop!=.None {
            if seeds>0 {return fmt.ctprintf("Shift+E %s x%d | +%d seed",item_name(crop_produce(crop)),count,seeds)}
            return fmt.ctprintf("Shift+E Harvest only %s x%d",item_name(crop_produce(crop)),count)
        }
        if seeds>0 {return fmt.ctprintf("Shift+E Harvest %d | +%d wheat seed",count,seeds)}
        return rl.TextFormat("Shift+E  Harvest %d plots", c.int(count))
    case .Fertilize:
        if !has(g,item,count) do return fmt.ctprintf("Batch needs %d fertilizer (short %d)",count,count-g.inv[item])
        gains:=farm_fertilizer_dusk_wins(g,tiles[:count])
        if gains>0 {return fmt.ctprintf("Shift+E Fertilize %d | %d/%d newly ripe by dusk",count,gains,count)}
        return rl.TextFormat("Shift+E  Fertilize %d plots", c.int(count))
    case .Plant:
        if !has(g,item,count) do return fmt.ctprintf("Batch needs %d seeds (short %d)",count,count-g.inv[item])
        return rl.TextFormat("Shift+E  Plant %d plots", c.int(count))
    }
    return nil
}

farm_plot_hint :: proc(g: ^Game, index: int, item: Item, batch := false, pad_hint := false) -> cstring {
    if g==nil || index<0 || index>=plot_capacity(g.level) {return "Locked plot"}
    if batch {
        preview:=farm_batch_preview(g,index,item)
        if preview!=nil {return preview}
    }
    return farm_plot_hud_prompt(g,farm_plot_prompt(g,index,item),pad_hint)
}

Farm_Ledger :: struct {
    plots_empty, plots_growing, plots_ready: int,
    animals_hungry, animals_working, animals_ready: int,
}

farm_ledger :: proc(g: ^Game) -> (ledger: Farm_Ledger) {
    for i in 0..<plot_capacity(g.level) {
        p := g.plots[i]
        if p.crop == .None {
            ledger.plots_empty += 1
        } else if p.growth >= 1 {
            ledger.plots_ready += 1
        } else {
            ledger.plots_growing += 1
        }
    }
    for a in g.animals {
        if a.kind == .None do continue
        if a.progress >= 1 {
            ledger.animals_ready += 1
        } else if animal_ration_pending(a) {
            ledger.animals_working += 1
        } else {
            ledger.animals_hungry += 1
        }
    }
    return
}

