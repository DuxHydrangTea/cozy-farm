package cozy_farm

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
}
@(rodata) CROP_RULES := [Crop]Crop_Rule{
    .None        = {},
    .Wheat       = {.Wheat_Seed,       .Wheat,       84, -1, 0},
    .Berry       = {.Berry_Seed,       .Berry,      102,  0, 0},
    .Melon       = {.Melon_Seed,       .Melon,      114,  1, 0},
    .Pumpkin     = {.Pumpkin_Seed,     .Pumpkin,    110,  2, 1},
    .Snow_Turnip = {.Snow_Turnip_Seed, .Snow_Turnip, 96,  3, 2},
    .Sunflower   = {.Sunflower_Seed,   .Sunflower,  112,  1, 3},
    .Moon_Plum   = {.Moon_Plum_Seed,   .Moon_Plum,  118,  2, 4},
}
FERTILIZED_RATE :: 1.45
TOOL_LEVEL_RATE :: 0.04

crop_seed :: proc(crop: Crop) -> Item {
    return CROP_RULES[crop].seed
}

seed_crop :: proc(item: Item) -> Crop {
    #partial switch item {
    case .Wheat_Seed: return .Wheat
    case .Berry_Seed: return .Berry
    case .Melon_Seed: return .Melon
    case .Pumpkin_Seed: return .Pumpkin
    case .Snow_Turnip_Seed: return .Snow_Turnip
    case .Sunflower_Seed: return .Sunflower
    case .Moon_Plum_Seed: return .Moon_Plum
    case: return .None
    }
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
    if daylight <= 0 do return
    for i in 0..<plot_capacity(g.level) {
        p := &g.plots[i]
        if p.crop == .None || p.growth >= 1 do continue
        p.growth = min(1, p.growth + daylight * grow_rate(g, p^) / CROP_RULES[p.crop].seconds)
        // Snap rounding noise close to maturity, including reproducible exact-duration steps.
        if p.growth > 0.99999 do p.growth = 1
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
    column:=index%PLOT_COLUMNS
    // Row-major order exactly matches the former radius scan. A diagonal is
    // farther than 72 units; both adjacent axes are inside it.
    candidates:=[5]int{index-PLOT_COLUMNS,
        index-1 if column>0 else -1,index,
        index+1 if column<PLOT_COLUMNS-1 else -1,index+PLOT_COLUMNS}
    for i in candidates {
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
    return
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
        if action == .Plant do g.plots[i] = {crop=seed_crop(item)}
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

farm_batch_harvest :: proc(g: ^Game, tiles: []int) -> bool {
    yield, fits := farm_batch_yield(g,tiles)
    if !fits {
        tell(g, "Not enough bag space for the batch. Use E for one plot.")
        return true
    }
    for n, kind in yield {
        if n > 0 do give(g, kind, n)
    }
    for i in tiles { g.plots[i] = {} }
    tell(g, "Nearby crops harvested.")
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
        plant_plot(g, p, item)
    } else if p.growth >= 1 {
        if !give(g, crop_produce(p.crop), 1) {
            tell(g, "Bag full. The harvest will wait.")
            return
        }
        p^ = {}
        tell(g, "Harvest collected. Sell it, feed an animal, or cook with it.")
    } else if item == .Fertilizer {
        if p.fertilized {
            tell(g, "This crop is already fertilized.")
        } else if spend(g, .Fertilizer, 1) {
            p.fertilized = true
            tell(g, "Fertilized. This crop will grow faster.")
        } else {
            tell(g, "Collect fertilizer from your animals.")
        }
    } else if night(g.clock) {
        tell(g, "This crop will start growing again at dawn.")
    } else {
        tell(g, "Still growing. Fertilizer can help.")
    }
}

plant_plot :: proc(g: ^Game, p: ^Plot, item: Item) {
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
    p^ = {crop = crop}
    tell(g, "Seed planted.")
}

farm_cannot_buy_wheat_seed :: proc(g: ^Game) -> bool {
    needed := seed_price(.Wheat_Seed) - g.coins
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

farm_batch_preview :: proc(g: ^Game, index: int, item: Item) -> cstring {
    action, tiles, count := farm_batch_targets(g,index,item)
    if count < 2 do return nil
    #partial switch action {
    case .Harvest:
        harvest, fits := farm_batch_yield(g,tiles[:count])
        if !fits do return farm_batch_room_hint(g,harvest)
        return rl.TextFormat("Shift+E  Harvest %d plots", c.int(count))
    case .Fertilize:
        if !has(g,item,count) do return fmt.ctprintf("Batch needs %d fertilizer (short %d)",count,count-g.inv[item])
        return rl.TextFormat("Shift+E  Fertilize %d plots", c.int(count))
    case .Plant:
        if !has(g,item,count) do return fmt.ctprintf("Batch needs %d seeds (short %d)",count,count-g.inv[item])
        return rl.TextFormat("Shift+E  Plant %d plots", c.int(count))
    }
    return nil
}

farm_plot_hint :: proc(g: ^Game, index: int, item: Item, batch := false, pad_hint := false) -> cstring {
    if index < 0 || index >= plot_capacity(g.level) do return "Locked plot"
    if batch {
        preview := farm_batch_preview(g,index,item)
        if preview != nil do return preview
    }
    p := g.plots[index]
    if p.growth>=1 {
        if g.inv[crop_produce(p.crop)]>=INV_LIMIT do return "Bag full. Harvest will wait."
        return "E  Harvest"
    }
    if p.crop != .None {
        n, dawn := grow_forecast(g, crop_work_left(g, p))
        if item == .Fertilizer && !p.fertilized && has(g, item, 1) {
            if g.day==LAST_PLAYABLE_DAY {
                p.fertilized=true
                seconds,_:=grow_forecast(g,crop_work_left(g,p))
                if seconds>=0 {return rl.TextFormat("E Fertilize | ready in %ds",seconds)}
                return "Not enough daylight, even with fertilizer"
            }
            return rl.TextFormat("E Fertilize | ready %ds after dawn", n) if dawn else rl.TextFormat("E Fertilize | ready in %ds", n)
        }
        if n<0 {return "Not enough daylight left to ripen"}
        return rl.TextFormat("Crop ready %ds after dawn", n) if dawn else rl.TextFormat("Crop ready in %ds", n)
    }
    crop := seed_crop(item)
    if crop == .None || !can_plant_crop(crop, g.day, g.level) || !has(g, item, 1) {
        if emergency_seed_available(g) {
            return "E  Plant a free wheat seed" if item == .Wheat_Seed else hud_seed_selection_hint(g,true,pad_hint)
        }
        if crop==.None && farm_chest_plantable_seed(g)!=.None do return "Plantable seeds are in the farmhouse chest."
        if crop == .None do return hud_seed_selection_hint(g,false,pad_hint)
        if !can_plant_crop(crop, g.day, g.level) do return crop_season_hint(crop,g.day,g.level)
        return "Out of selected seed"
    }
    return "E  Plant seed"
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

