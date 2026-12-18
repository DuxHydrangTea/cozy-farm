package cozy_farm

import "core:c"
import "core:fmt"
import "core:math"
import rl "vendor:raylib"


Quest_Waypoint :: enum u8 {
    None, Field, Bed, Pens, Kitchen, Hive, Farm_Gate, Town_Gate,
    Seeds, Animals, Tools, Market, Recipes, Mira, Theo,
}

Quest_Guide :: struct {
    pin, focus: Quest_Waypoint,
    quest_slot: int,
    keyboard, show_help, show_roadmap, show_profile_help, show_photo_help: bool,
    roadmap_pin: Quest_Milestone_Route,
}

quest_waypoint_label :: proc(pin: Quest_Waypoint) -> cstring {
    switch pin {
    case .None: return "No pin"
    case .Field: return "Field"
    case .Bed: return "Bed"
    case .Pens: return "Pens"
    case .Kitchen: return "Kitchen"
    case .Hive: return "Hive"
    case .Farm_Gate: return "East gate"
    case .Town_Gate: return "West gate"
    case .Seeds: return "Seeds"
    case .Animals: return "Animals"
    case .Tools: return "Tools"
    case .Market: return "Market"
    case .Recipes: return "Recipes"
    case .Mira: return "Mira"
    case .Theo: return "Theo"
    case: return "No pin"
    }
}

quest_landmark :: proc(g: ^Game, pin: Quest_Waypoint) -> (Area, rl.Vector2) {
    pos := STALL_POS
    switch pin {
    case .None: return g.area, g.player
    case .Field:
        road := g.guide.roadmap_pin
        if g.guide.pin==.Field && road.pin==.Field && road.plot>=0 && road.plot<plot_capacity(g.level) {
            return .Farm,plot_pos(road.plot)
        }
        step := quest_daily_plan(g).now
        if step.kind==.Harvest || step.kind==.Fertilize do return .Farm,plot_pos(step.plot)
        for p,i in g.plots {
            if i >= plot_capacity(g.level) do break
            if p.crop != .None && p.growth >= 1 && g.inv[crop_produce(p.crop)]<INV_LIMIT do return .Farm,plot_pos(i)
        }
        for p,i in g.plots {
            if i >= plot_capacity(g.level) do break
            if p.crop == .None do return .Farm, plot_pos(i)
        }
        return .Farm, plot_pos(0)
    case .Bed:
        return .Farm,(FARM_CHEST_POS if quest_roadmap_chest_pinned(g) else BED_POS)
    case .Pens:
        road := g.guide.roadmap_pin
        if g.guide.pin==.Pens && road.pin==.Pens && road.beast!=.None do return .Farm,pen_pos(road.beast)
        step := quest_daily_plan(g).now
        if step.pin==.Pens && step.beast!=.None do return .Farm,pen_pos(step.beast)
        for a in g.animals {
            if a.kind!=.None && a.kind!=.Bee && a.progress>=1 &&
                    g.inv[beast_product(a.kind)]<INV_LIMIT && g.inv[.Fertilizer]<INV_LIMIT {
                return .Farm,pen_pos(a.kind)
            }
        }
        for a in g.animals {
            if a.kind != .None && a.kind != .Bee do return .Farm, pen_pos(a.kind)
        }
        return .Farm, pen_pos(.Chicken)
    case .Kitchen: return .Farm, PROCESS_POS
    case .Hive: return .Farm, APIARY_POS
    case .Farm_Gate: return .Farm, GATE_FARM
    case .Town_Gate: return .Town, GATE_TOWN
    case .Seeds: return .Town, pos[0]
    case .Animals: return .Town, pos[1]
    case .Tools: return .Town, pos[2]
    case .Market: return .Town, pos[3]
    case .Recipes: return .Town, pos[4]
    case .Mira: return .Town, npc_position(g,0)
    case .Theo: return .Town, npc_position(g,1)
    case: return g.area, g.player
    }
}

quest_waypoint_target :: proc(g: ^Game) -> (rl.Vector2, cstring, bool) {
    pin := g.guide.pin
    if pin <= .None || pin > .Theo do return {}, nil, false
    area, point := quest_landmark(g,pin)
    if area == g.area {
        label:cstring="Farmhouse chest" if pin==.Bed && quest_roadmap_chest_pinned(g) else quest_waypoint_label(pin)
        return point,label,true
    }
    if g.area == .Farm do return GATE_FARM, quest_waypoint_label(.Farm_Gate), true
    return GATE_TOWN, quest_waypoint_label(.Town_Gate), true
}

quest_open_map :: proc(g: ^Game) {
    g.panel,g.guide.show_help,g.guide.show_roadmap,g.guide.show_profile_help,g.guide.show_photo_help = .Map,false,false,false,false
}

quest_open_help :: proc(g: ^Game) {
    g.panel,g.guide.show_help,g.guide.show_roadmap,g.guide.show_profile_help,g.guide.show_photo_help = .Map,true,false,false,false
}

quest_map_move_focus :: proc(g: ^Game, delta: int) {
    current := int(g.guide.focus)
    last := int(Quest_Waypoint.Theo)
    if current < 1 || current > last {
        g.guide.focus = (.Field if delta >= 0 else .Theo)
    } else {
        g.guide.focus = Quest_Waypoint(1+(current-1+delta+last)%last)
    }
    g.guide.keyboard = true
}

quest_ready_neighbor :: proc(g: ^Game, today_only := false) -> Quest_Waypoint {
    due := g.day + 2
    best := Quest_Waypoint.None
    for board, who in g.quests.records {
        for q in board {
            last:=quest_playable_deadline(q)
            if today_only && last != g.day do continue
            if last < due && quest_delivery_status(g,q)==.Ready {
                best = .Mira if who == 0 else .Theo
                due = last
            }
        }
    }
    return best
}

quest_due_today :: proc(g: ^Game) -> (due: int, ready: int) {
    plan := quest_due_reserve(g)
    return plan.due,plan.ready
}

QUEST_DUSK_NOTICE :: f32(45)
QUEST_RARE_CROPS :: [3]Crop{.Snow_Turnip,.Sunflower,.Moon_Plum}

quest_hotbar_key :: proc(g: ^Game, item: Item) -> int {
    if item==.None do return HOTBAR_HANDS_INDEX+1
    for slot in (HOTBAR_HANDS_INDEX+1)..<len(TOOL_ITEMS) {
        if hotbar_at(g,slot)==item do return slot+1
    }
    return 0
}

quest_seed_action_hint :: proc(g: ^Game, seed: Item, use_second_page := false) -> cstring {
    label := item_name(seed)
    if selected_item(g)==seed {
        if pad_hint_ready() do return fmt.ctprintf("%s equipped. Confirm at an empty plot.",label)
        return fmt.ctprintf("%s equipped. Walk to an empty plot and press E.",label)
    }
    key := quest_hotbar_key(g,seed)
    if key>0 {
        if pad_hint_ready() do return fmt.ctprintf("%s: bumpers to slot %d, then Confirm at a plot.",label,key)
        return fmt.ctprintf("%s: press %d, then E at an empty plot.",label,key)
    }
    if pad_hint_ready() {
        if use_second_page do return fmt.ctprintf("Unbound %s: Y, RB for page 2, select it, then Confirm.",label)
        return fmt.ctprintf("Unbound %s: Y opens Bag. Select it, then Confirm to equip.",label)
    }
    if use_second_page do return fmt.ctprintf("Unbound %s: I, PgDn for page 2, select it, then Enter.",label)
    return fmt.ctprintf("Unbound %s: I opens Bag. Select it, then Enter to equip.",label)
}

quest_wheat_help_line :: proc(g: ^Game) -> cstring {
    key := quest_hotbar_key(g,.Wheat_Seed)
    if key>0 do return fmt.ctprintf("Wheat seed: slot %d. Plant it in an empty plot.",key)
    return "Wheat seed unbound: Bag, select it, then equip."
}

quest_rare_next :: proc(g: ^Game, has_empty_plot: bool) -> (Quest_Waypoint, cstring) {
    if !has_empty_plot || g.clock >= DUSK-QUEST_DUSK_NOTICE do return .None,nil
    for crop in QUEST_RARE_CROPS {
        if !can_plant_crop(crop,g.day,g.level) do continue
        seed := crop_seed(crop)
        if has(g,seed,1) do return .Field,quest_seed_action_hint(g,seed,true)
        if seed_reason(g,seed,1) == "" do return .Seeds,"A rare seed is in season. Visit the Seeds stall."
    }
    return .None,nil
}

Quest_Chicken_Budget :: struct {
    next: Quest_Waypoint,
    quote, reserve, gap: int,
}

quest_chicken_pending :: proc(g: ^Game) -> (total: int, can_feed: bool) {
    for seed in TRADE_SEEDS {
        n := g.inv[seed]
        crop := seed_crop(seed)
        if n<=0 || !can_plant_crop(crop,g.day,g.level) do continue
        total += n
        if animal_food_choices(.Chicken,crop_produce(crop))[0] != .None do can_feed = true
    }
    for plot,i in g.plots {
        if i>=plot_capacity(g.level) do break
        if plot.crop==.None do continue
        total += 1
        if animal_food_choices(.Chicken,crop_produce(plot.crop))[0] != .None do can_feed = true
    }
    return
}

quest_chicken_sale_surplus :: proc(g: ^Game, keep: Item, needed: int) -> int {
    available := 0
    for item in Item {
        n := g.inv[item] - (1 if item==keep else 0)
        if n<=0 do continue
        available += n*sell_price(g,item)
        if available>=needed do return needed
    }
    return available
}

quest_chicken_budget :: proc(g: ^Game) -> Quest_Chicken_Budget {
    if g.level != 0 || g.clock >= DUSK-QUEST_DUSK_NOTICE || beast_count(g,.Chicken)>0 ||
            !animal_can_add(g,.Chicken) {
        return {}
    }
    quote := animal_price(.Chicken)
    packet := seed_price(.Wheat_Seed)
    feed := animal_food(g,.Chicken,.None)
    pending, pending_feed := quest_chicken_pending(g)
    usable := pending
    packets := 0
    if feed == .None {
        if pending_feed {usable -= 1}
        else {packets += 1}
    }
    if usable == 0 do packets += 1
    reserve := packets*packet
    gap := max(0,quote+reserve-g.coins)
    if gap == 0 do return {.Animals,quote,reserve,0}
    surplus := quest_chicken_sale_surplus(g,feed,gap)
    if surplus>=gap do return {.Market,quote,reserve,gap}
    if g.coins < (quote*3+3)/4 do return {}
    next: Quest_Waypoint = .Field if pending>0 else .Seeds
    return {next,quote,reserve,gap}
}

quest_chicken_guide :: proc(g: ^Game) -> (Quest_Waypoint, cstring) {
    plan := quest_chicken_budget(g)
    #partial switch plan.next {
    case .Animals:
        if plan.reserve>0 do return plan.next,fmt.ctprintf("Chicken: %d g. Keep %d g for wheat seed.",plan.quote,plan.reserve)
        return plan.next,fmt.ctprintf("Chicken: %d g. Save one crop for feed and one for income.",plan.quote)
    case .Market:
        if plan.reserve>0 do return plan.next,fmt.ctprintf("Chicken: %d g. Raise %d g from surplus; keep %d g for seed.",plan.quote,plan.gap,plan.reserve)
        return plan.next,fmt.ctprintf("Chicken: %d g. Raise %d g from surplus; save one feed crop.",plan.quote,plan.gap)
    case .Seeds,.Field:
        if plan.reserve>0 do return plan.next,fmt.ctprintf("Chicken: %d g + %d g seed reserve. Need %d g more; grow wheat.",plan.quote,plan.reserve,plan.gap)
        return plan.next,fmt.ctprintf("Chicken: %d g. Need %d g more; grow and sell another crop.",plan.quote,plan.gap)
    }
    return .None,nil
}

quest_journal_guide :: proc(g: ^Game) -> (Quest_Waypoint, cstring) {
    plan := quest_daily_plan(g)
    return quest_guide_from_plan(g,&plan)
}

quest_guide_from_plan :: proc(g: ^Game, plan: ^Quest_Daily_Plan) -> (Quest_Waypoint, cstring) {
    if night(g.clock) {
        if g.day==LAST_PLAYABLE_DAY {
            if plan.orders.ready>0 do return plan.orders.first,"Final day: deliver the ready order."
            if plan.now.kind==.Retrieve_Order || plan.now.kind==.Harvest || plan.now.kind==.Collect {
                return plan.now.pin,quest_daily_action_label(plan.now)
            }
            if plan.orders.due>0 do return .Bed,"Final day: review the orders you can still deliver."
            return .Bed,"This is the final day. You can still save manually."
        }
        if plan.orders.ready>0 {
            return plan.orders.first,"Deliver tonight's ready order before sleeping."
        }
        if plan.now.kind==.Retrieve_Order {return .Bed,quest_daily_action_label(plan.now)}
        if plan.orders.due>0 {
            return .Bed,"Accepted orders expire tonight. Check them before you sleep."
        }
        return .Bed,"Daylight is over. Use the Farm bed to begin a new day."
    }
    if plan.now.kind!=.None do return plan.now.pin,quest_daily_action_label(plan.now)
    for board,npc in g.quests.records {
        for q in board {
            if q.status==.Active && q.deadline>g.day && has(g,q.item,q.qty) &&
                    g.inv[q.item]-plan.protected[q.item]>=q.qty && g.coins<=Q_COINS_MAX-q.reward {
                return (.Mira if npc==0 else .Theo),"A delivery is ready. Find its owner in the town plaza."
            }
        }
    }
    any_crop, empty_plot := false,false
    for p, i in g.plots {
        if i >= plot_capacity(g.level) do break
        if p.crop == .None {empty_plot=true;continue}
        any_crop = true
    }
    if g.area == .Farm && g.clock >= DUSK-QUEST_DUSK_NOTICE && any_crop {
        if g.day==LAST_PLAYABLE_DAY do return .Field,"Final dusk is close. Check for crops ready to harvest."
        return .Field,"Dusk is close. Growth pauses at night; you can rest after dusk."
    }
    rare_pin,rare_hint := quest_rare_next(g,empty_plot)
    if rare_pin != .None do return rare_pin,rare_hint
    if plan.orders.due == 0 {
        chicken_pin,chicken_hint := quest_chicken_guide(g)
        if chicken_pin != .None do return chicken_pin,chicken_hint
    }
    spare_wheat := g.inv[.Wheat]-plan.protected[.Wheat]
    wheat_sale_ok := spare_wheat>0 && g.coins<=Q_COINS_MAX-sell_price(g,.Wheat)
    if g.area == .Town && wheat_sale_ok do return .Market,"Sell spare Wheat at Market. Save some to feed livestock."
    if g.level == 0 && g.inv[.Wheat_Seed]>0 && !any_crop do return .Field,quest_seed_action_hint(g,.Wheat_Seed)
    if g.level == 0 && any_crop do return .Field,"Crops grow in daylight. Check a plot's progress while you wait."
    if g.level == 0 && wheat_sale_ok do return .Market,"Take spare Wheat to the Market through the east gate."
    if g.level == 0 do return .Seeds,"Visit Seeds for another crop. The town gate is east of the Farm."
    if g.level < 4 do return .Tools,"Visit Tools to see the next expansion and its ingredients."
    return .Kitchen,"A large farm can turn crops and animal products into meals."
}

quest_waypoint_world :: proc(g: ^Game, elapsed: f32) {
    p, _, active := quest_waypoint_target(g)
    if !active do return
    j := 1.3*math.sin(elapsed*3.6)
    rl.DrawRing(p,17+j,20+j,0,360,24,{59,47,42,160})
    rl.DrawRing(p,14+j,16+j,0,360,24,{232,163,61,235})
}

quest_waypoint_hud :: proc(g: ^Game) {
    if g.panel != .None do return
    p, label, active := quest_waypoint_target(g)
    x, y := f32(16),f32(rl.GetScreenHeight())-51
    if !active {
        rl.DrawRectangleRounded({x,y,105,31},0.44,5,{43,58,46,235})
        quest_text("Start" if pad_hint_ready() else "F1  Help",x+12,y+7,16,Q_CREAM)
        return
    }
    rl.DrawRectangleRounded({x,y,216,36},0.42,5,{43,58,46,240})
    d := p-g.player
    distance := math.sqrt(d.x*d.x+d.y*d.y)
    center := rl.Vector2{x+18,y+18}
    if distance < 48 {
        rl.DrawCircle(c.int(center.x),c.int(center.y),5,Q_GOLD)
    } else {
        unit := d/distance
        wing := rl.Vector2{-unit.y,unit.x}
        tip := center+8*unit
        stem := center-7*unit
        rl.DrawLineEx(stem,tip,2,Q_GOLD)
        rl.DrawLineEx(tip,center+unit+4*wing,2,Q_GOLD)
        rl.DrawLineEx(tip,center+unit-4*wing,2,Q_GOLD)
    }
    pin_label := quest_waypoint_label(g.guide.pin)
    if string(label) != string(pin_label) {
        quest_textf(x+32,y+5,14,Q_CREAM,"%s via %s",string(pin_label),string(label))
    } else {
        quest_textf(x+32,y+5,14,Q_CREAM,"Pinned: %s",string(pin_label))
    }
    quest_text("M  Map    F1  Help",x+32,y+21,14,Q_GOLD)
}

Quest_Status :: enum u8 { Empty, Offered, Active, Complete, Expired }

Quest_Record :: struct {
    status: Quest_Status,
    item: Item,
    qty, reward, offer_day, deadline, closed_day: int,
}

Quest_State :: struct {
    records: [2][2]Quest_Record,
}

Quest_NPC :: struct {
    name, role, greeting: cstring,
    tint: rl.Color,
}

QUEST_NPCS :: [2]Quest_NPC{
    {"Mira", "Kitchen garden", "Fresh things always taste better from a neighbor.", {123, 160, 91, 255}},
    {"Theo", "Animal keeper", "I bring supplies to neighbors across the hollow.", {196, 87, 75, 255}},
}

Q_DARK :: rl.Color{43, 58, 46, 255}
Q_CREAM :: rl.Color{244, 235, 211, 255}
Q_INK :: rl.Color{59, 47, 42, 255}
Q_GOLD :: rl.Color{232, 163, 61, 255}
Q_RED :: rl.Color{196, 87, 75, 255}
Q_GREEN :: rl.Color{123, 160, 91, 255}
Q_PARCHMENT :: rl.Color{232, 220, 186, 255}
Q_MUTED :: rl.Color{103, 103, 76, 255}
Q_SHADOW :: rl.Color{43, 58, 46, 68}
Q_COINS_MAX :: 1_000_000_000
Q_UNIT_REWARD_LIMIT :: 5_000
Q_READY :: rl.Color{215, 225, 178, 255}
Q_RADIUS :: 76.0

quest_unit_value :: proc(item: Item) -> int {
    #partial switch item {
    case .Wheat: return 15
    case .Berry: return 27
    case .Melon: return 36
    case .Pumpkin: return 44
    case .Egg: return 30
    case .Duck_Egg: return 40
    case .Milk: return 55
    case .Wool: return 67
    case .Honey: return 76
    case .Bread: return 63
    case .Cheese: return 111
    case .Wool_Cake: return 172
    case: return 0
    }
}

quest_offer :: proc(g: ^Game, npc, slot: int) -> Quest_Record {
    seasonal := [4]Item{.Berry, .Melon, .Pumpkin, .Wheat}
    crop := seasonal[season(g.day)]
    if crop == .Pumpkin && g.level < 1 do crop = .Wheat
    item := Item.Wheat
    qty := 3 + ((g.day + npc + slot) % 2)
    if npc == 0 {
        if slot == 0 {
            // An accessible delivery always uses the starter crop.
            item, qty = .Wheat, 2
        } else if g.level >= 2 && g.day % 2 == 0 {
            item, qty = .Bread, 2
        } else {
            item = crop
        }
    } else {
        item, qty = .Egg, 3 + g.day % 2
        if slot == 1 {
            item, qty = .Egg, 5
            if g.level >= 1 do item, qty = .Duck_Egg, 3
            if g.level >= 2 && g.day % 2 == 0 do item, qty = .Milk, 3
            if g.level >= 3 && g.day % 2 != 0 do item, qty = .Wool, 3
        }
    }
    return {
        status = .Offered, item = item, qty = qty,
        reward = qty * clamp(int(f32(quest_unit_value(item)) * PRICE_SCALE + 0.5), 1, Q_UNIT_REWARD_LIMIT),
        offer_day = g.day,
    }
}

npc_update :: proc(g: ^Game, dt: f32) {
    for npc in 0..<len(g.quests.records) {
        for slot in 0..<len(g.quests.records[npc]) {
            q := &g.quests.records[npc][slot]
            switch q.status {
            case .Empty:
                q^ = quest_offer(g, npc, slot)
            case .Offered:
                if q.offer_day < g.day do q^ = quest_offer(g, npc, slot)
            case .Active:
                if g.day > q.deadline {
                    q.status, q.closed_day = .Expired, g.day
                }
            case .Complete, .Expired:
                if q.closed_day < g.day do q^ = quest_offer(g, npc, slot)
            }
        }
    }
}

quest_validate :: proc(g: ^Game) -> bool {
    for board in g.quests.records {
        for q in board {
            if q.status == .Empty {
                if q != (Quest_Record{}) do return false
                continue
            }
            if q.offer_day < 1 || q.offer_day > g.day || q.qty < 1 || q.qty > 10 do return false
            value := quest_unit_value(q.item)
            // Accepted quotes persist across balance adjustments to PRICE_SCALE.
            if value == 0 || q.reward < q.qty || q.reward > q.qty * Q_UNIT_REWARD_LIMIT do return false
            switch q.status {
            case .Offered:
                if q.deadline != 0 || q.closed_day != 0 do return false
            case .Active:
                if q.deadline < 2 || q.deadline-1 != q.offer_day || q.deadline-1 > g.day || q.closed_day != 0 do return false
            case .Complete:
                if q.deadline < 2 || q.deadline-1 != q.offer_day || q.closed_day < q.deadline-1 || q.closed_day > q.deadline || q.closed_day > g.day do return false
            case .Expired:
                if q.deadline < 2 || q.deadline-1 != q.offer_day || q.closed_day <= q.deadline || q.closed_day > g.day do return false
            case .Empty:
                // Already checked above.
            case: return false
            }
        }
    }
    return true
}

Quest_Delivery_Status :: enum {Unavailable, Expired, Bag_Short, Pouch_Full, Ready}

// A V5 file can contain a pre-fix order accepted on the final day, with
// a deadline one day past it. Preserve that record for validation and delivery.
quest_playable_deadline :: proc(q:Quest_Record)->int {
    return min(q.deadline,LAST_PLAYABLE_DAY)
}

quest_delivery_status :: proc(g:^Game,q:Quest_Record)->Quest_Delivery_Status {
    if q.status==.Expired || (q.status==.Active && q.deadline<g.day) {return .Expired}
    if q.status!=.Active || q.qty<=0 || q.qty>INV_LIMIT || q.item<=.None ||
        int(q.item)>=len(g.inv) || q.reward<=0 || q.reward>Q_COINS_MAX {return .Unavailable}
    if !has(g,q.item,q.qty) {return .Bag_Short}
    if g.coins<0 || g.coins>Q_COINS_MAX-q.reward {return .Pouch_Full}
    return .Ready
}

quest_offer_deadline :: proc(g:^Game,q:Quest_Record)->int {
    if q.status!=.Offered || q.offer_day!=g.day {return 0}
    return max(0,playable_day_after(g.day,1))
}

quest_accept :: proc(g: ^Game, npc, slot: int) -> bool {
    if npc < 0 || npc >= len(QUEST_NPCS) || slot < 0 || slot >= len(g.quests.records[npc]) do return false
    q := &g.quests.records[npc][slot]
    deadline:=quest_offer_deadline(g,q^)
    if deadline==0 do return false
    q.status, q.deadline = .Active, deadline
    tell(g, "Delivery accepted. Check M for the deadline.")
    return true
}

quest_deliver :: proc(g: ^Game, npc, slot: int) -> bool {
    if npc < 0 || npc >= len(QUEST_NPCS) || slot < 0 || slot >= len(g.quests.records[npc]) do return false
    q := &g.quests.records[npc][slot]
    if quest_delivery_status(g,q^)!=.Ready do return false
    if !spend(g, q.item, q.qty) do return false
    g.coins += q.reward
    q.status, q.closed_day = .Complete, g.day
    tell(g, "Delivery complete. Thank you, neighbor!")
    return true
}

npc_position :: proc(g: ^Game, index: int) -> rl.Vector2 {
    if festival_active(g) && index>=0 && index<len(QUEST_NPCS) {return festival_neighbor_point(index)}
    // Clock-driven looping paths stay on the plaza, clear of stalls and gates.
    t := g.clock * 0.058 + f32(index)*1.54
    if index == 0 {
        return {600 + 140*math.sin(t), 475 + 28*math.cos(t)}
    }
    return {1140 + 178*math.sin(t), 508 + 38*math.cos(t)}
}

npc_nearest :: proc(g: ^Game) -> int {
    return npc_nearest_point(g, g.player, Q_RADIUS)
}

npc_nearest_point :: proc(g: ^Game, point: rl.Vector2, radius: f32) -> int {
    if g.area != .Town || radius <= 0 do return -1
    best := radius*radius
    found := -1
    for _, i in QUEST_NPCS {
        delta := point - npc_position(g, i)
        d := delta.x*delta.x + delta.y*delta.y
        if d < best {
            found, best = i, d
        }
    }
    return found
}

quest_default_slot :: proc(g:^Game,npc:int)->int {
    if npc<0 || npc>=len(g.quests.records) {return 0}
    ready,active,offered:=-1,-1,-1
    records:=&g.quests.records[npc]
    for q,i in records^ {
        status:=quest_delivery_status(g,q)
        if status==.Ready && (ready<0 || q.deadline<records[ready].deadline) {ready=i}
        if q.status==.Active && q.deadline>=g.day && (active<0 || q.deadline<records[active].deadline) {active=i}
        if offered<0 && quest_offer_deadline(g,q)>0 {offered=i}
    }
    if ready>=0 {return ready}
    if active>=0 {return active}
    return max(0,offered)
}
npc_open :: proc(g: ^Game, index: int) {
    if g.area == .Town && index >= 0 && index < len(QUEST_NPCS) {
        g.npc_selected, g.panel = index, .NPC
        g.guide.quest_slot = quest_default_slot(g,index)
        g.guide.keyboard = true
    }
}

quest_textf :: proc(x, y: f32, size: c.int, color: rl.Color, format: string, args: ..any) {
    buf: [240]byte
    printed := fmt.bprintf(buf[:len(buf)-1], format, ..args)
    buf[len(printed)] = 0
    rl.DrawText(cstring(raw_data(buf[:])), c.int(x), c.int(y), size, color)
}

quest_text :: proc(value: cstring, x, y: f32, size: c.int, color: rl.Color) {
    rl.DrawText(value, c.int(x), c.int(y), size, color)
}

quest_actor :: proc(at: rl.Vector2, tint: rl.Color, bob: f32) {
    x, y := at.x, at.y
    rl.DrawCircleGradient(c.int(x), c.int(y+5), 20, Q_SHADOW, {43, 58, 46, 0})
    rl.DrawCircle(c.int(x-5), c.int(y), 4, Q_INK)
    rl.DrawCircle(c.int(x+5), c.int(y), 4, Q_INK)
    rl.DrawRectangleRounded({x-11, y-20+bob, 22, 20}, 0.45, 5, Q_INK)
    rl.DrawRectangleRounded({x-9, y-19+bob, 18, 17}, 0.45, 5, tint)
    rl.DrawCircle(c.int(x), c.int(y-23+bob), 9, Q_INK)
    rl.DrawCircle(c.int(x), c.int(y-23+bob), 8, {238, 194, 145, 255})
    rl.DrawRectangleRounded({x-11, y-32+bob, 22, 5}, 0.8, 4, tint)
    rl.DrawCircle(c.int(x-3), c.int(y-23+bob), 1, Q_INK)
    rl.DrawCircle(c.int(x+3), c.int(y-23+bob), 1, Q_INK)
}

quest_marker :: proc(g: ^Game, at: rl.Vector2, npc: int) {
    ready, offered := false, false
    for q in g.quests.records[npc] {
        if quest_delivery_status(g,q)==.Ready do ready = true
        if quest_offer_deadline(g,q)>0 do offered = true
    }
    color := Q_CREAM
    letter: cstring = "..."
    if ready {
        color, letter = Q_GREEN, "!"
    } else if offered {
        color, letter = Q_GOLD, "?"
    }
    rl.DrawCircle(c.int(at.x), c.int(at.y-46), 10, Q_DARK)
    rl.DrawCircle(c.int(at.x), c.int(at.y-46), 8, color)
    quest_text(letter, at.x-f32(rl.MeasureText(letter, 13))/2, at.y-52, 13, Q_INK)
}

npc_world_draw :: proc(g: ^Game, elapsed: f32,view:Draw_View={}) {
    if g.area != .Town do return
    merchants := [5]rl.Color{Q_GREEN, Q_GOLD, Q_RED, Q_GREEN, Q_GOLD}

    stalls := STALL_POS
    for tint, i in merchants {
        p := stalls[i]
        center:=p+rl.Vector2{68,45}
        if art_town_actor_visible(center,view) {quest_actor(center,tint,0)}
    }
    for person, i in QUEST_NPCS {
        p := npc_position(g, i)
        if art_town_actor_visible(p,view) {quest_actor(p, person.tint, -2 - 2*math.sin(elapsed*8 + f32(i)))}
        quest_marker(g, p, i)
        if npc_nearest(g) == i {
            w := f32(rl.MeasureText(person.name, 16))
            rl.DrawRectangleRounded({p.x-w/2-7, p.y+14, w+14, 22}, 0.75, 4, Q_DARK)
            quest_text(person.name, p.x-w/2, p.y+17, 16, Q_CREAM)
        }
    }
}

quest_panel_rect :: proc(is_map: bool) -> rl.Rectangle {
    w := min(f32(rl.GetScreenWidth()) - 40, 1000)
    if !is_map do w = min(w, 760)
    h := f32(440)
    if is_map do h = 530
    return {(f32(rl.GetScreenWidth())-w)/2, (f32(rl.GetScreenHeight())-h)/2, w, h}
}

quest_close_rect :: proc(r: rl.Rectangle) -> rl.Rectangle {
    return {r.x+r.width-58, r.y+20, 38, 34}
}

quest_button_rect :: proc(r: rl.Rectangle, slot: int) -> rl.Rectangle {
    return {r.x+r.width-170, r.y+140+f32(slot)*94, 132, 40}
}

quest_button :: proc(r: rl.Rectangle, label: cstring, enabled := true) {
    color := Q_PARCHMENT
    ink := Q_MUTED
    if enabled {
        ink = Q_INK
        color = Q_GOLD
        if rl.CheckCollisionPointRec(rl.GetMousePosition(), r) do color = Q_GREEN
    }
    rl.DrawRectangleRounded(r, 0.32, 6, color)
    w := f32(rl.MeasureText(label, 16))
    quest_text(label, r.x+(r.width-w)/2, r.y+(r.height-16)/2, 16, ink)
}


quest_guide_tab_rect :: proc(r: rl.Rectangle) -> rl.Rectangle {
    return {r.x+r.width-155,r.y+20,86,34}
}

quest_suggest_rect :: proc(r: rl.Rectangle) -> rl.Rectangle {
    return {r.x+r.width-155,r.y+440,131,31}
}

quest_action :: proc(g: ^Game, npc, slot: int) {
    if npc<0 || npc>=len(g.quests.records) || slot<0 || slot>=len(g.quests.records[npc]) do return
    q:=g.quests.records[npc][slot]
    if q.status==.Offered {
        if !quest_accept(g,npc,slot) {
            tell(g,"No new deliveries on the final day." if g.day==LAST_PLAYABLE_DAY else "This offer is no longer available.")
        }
        return
    }
    switch quest_delivery_status(g,q) {
    case .Ready: _=quest_deliver(g,npc,slot)
    case .Bag_Short: tell(g,"Bring the missing goods listed below the request.")
    case .Pouch_Full: tell(g,"Free enough coin pouch space to collect the reward.")
    case .Expired: tell(g,"This delivery deadline has passed.")
    case .Unavailable:
        if q.status!=.Complete {tell(g,"This request is not available.")}
    }
}

quest_map_keys :: proc(g: ^Game) {
    if rl.IsKeyPressed(.R) || pad_press(.LEFT_THUMB) {
        g.guide.show_profile_help,g.guide.show_photo_help = false,false
        g.guide.show_roadmap = !g.guide.show_roadmap
        return
    }
    if rl.IsKeyPressed(.H) || pad_press(.LEFT_TRIGGER_1) {
        if g.guide.show_profile_help || g.guide.show_photo_help {
            g.guide.show_profile_help,g.guide.show_photo_help = false,false
            return
        }
        g.guide.show_roadmap = false
        g.guide.show_help = !g.guide.show_help
        return
    }
    if g.guide.show_roadmap {
        if rl.IsKeyPressed(.V) || pad_press(.RIGHT_TRIGGER_1) {quest_pin_artisan(g);return}
        if ui_accept() do quest_pin_roadmap(g,quest_milestone(g).route)
        return
    }
    if g.guide.show_help {
        if rl.IsKeyPressed(.P) || pad_press(.RIGHT_TRIGGER_1) {quest_toggle_profile_help(g);return}
        if rl.IsKeyPressed(.TAB) || pad_press(.RIGHT_TRIGGER_2) do quest_toggle_photo_help(g)
        return
    }
    if rl.IsKeyPressed(.C) || pad_press(.RIGHT_TRIGGER_2) {map_clear_pin(g);return}
    if rl.IsKeyPressed(.TAB) || pad_press(.RIGHT_TRIGGER_1) {
        backwards := rl.IsKeyDown(.LEFT_SHIFT) || rl.IsKeyDown(.RIGHT_SHIFT)
        quest_map_move_focus(g,-1 if backwards else 1)
    } else if ui_left() || ui_up() {
        quest_map_move_focus(g,-1)
    } else if ui_right() || ui_down() {
        quest_map_move_focus(g,1)
    }
    if ui_accept() {
        suggested,_ := quest_journal_guide(g)
        g.guide.pin = g.guide.focus if g.guide.keyboard && g.guide.focus != .None else suggested
        g.guide.roadmap_pin = {}
    }
}

quest_map_click :: proc(g: ^Game, r: rl.Rectangle, mouse: rl.Vector2) {
    if rl.CheckCollisionPointRec(mouse,quest_roadmap_tab_rect(r)) {
        g.guide.show_profile_help,g.guide.show_photo_help = false,false
        g.guide.show_roadmap = !g.guide.show_roadmap
        return
    }
    if rl.CheckCollisionPointRec(mouse,quest_guide_tab_rect(r)) {
        g.guide.show_profile_help,g.guide.show_photo_help = false,false
        if g.guide.show_roadmap {
            g.guide.show_roadmap,g.guide.show_help = false,false
        } else {
            g.guide.show_help = !g.guide.show_help
        }
        return
    }
    if g.guide.show_roadmap {
        if rl.CheckCollisionPointRec(mouse,quest_artisan_button_rect(r)) {quest_pin_artisan(g);return}
        if rl.CheckCollisionPointRec(mouse,quest_roadmap_route_rect(r)) do quest_pin_roadmap(g,quest_milestone(g).route)
        return
    }
    if g.guide.show_help {
        if rl.CheckCollisionPointRec(mouse,quest_profile_help_button(r)) {quest_toggle_profile_help(g);return}
        if rl.CheckCollisionPointRec(mouse,quest_photo_help_button(r)) do quest_toggle_photo_help(g)
        return
    }
    if g.guide.pin!=.None && rl.CheckCollisionPointRec(mouse,map_clear_rect(r)) {
        map_clear_pin(g)
        return
    }
    if rl.CheckCollisionPointRec(mouse,quest_suggest_rect(r)) {
        g.guide.pin,_ = quest_journal_guide(g)
        g.guide.focus,g.guide.keyboard = g.guide.pin,false
        g.guide.roadmap_pin={}
        return
    }
    pin := quest_map_pick(g,quest_map_views(r),mouse)
    if pin != .None {
        g.guide.pin = .None if g.guide.pin == pin else pin
        g.guide.focus,g.guide.keyboard = pin,false
        g.guide.roadmap_pin={}
    }
}

npc_panel_update :: proc(g: ^Game) {
    is_map:=g.panel==.Map
    r:=quest_panel_rect(is_map)
    if is_map {
        quest_map_keys(g)
        if frame_mouse_pressed(.LEFT) {
            mouse:=rl.GetMousePosition()
            if rl.CheckCollisionPointRec(mouse,quest_close_rect(r)) {quest_close_panel(g)}
            else {quest_map_click(g,r,mouse)}
        }
        return
    }
    quest_conversation_input(g,r,ui_up() || ui_down() || rl.IsKeyPressed(.TAB),ui_accept(),
        frame_mouse_pressed(.LEFT),rl.GetMousePosition())
}
quest_close_panel :: proc(g:^Game) {
    g.panel,g.npc_selected,g.guide.show_help,g.guide.show_roadmap,g.guide.show_profile_help,g.guide.show_photo_help = .None,-1,false,false,false,false
}
quest_conversation_input :: proc(g:^Game,r:rl.Rectangle,cycle,confirm,click:bool,mouse:rl.Vector2) {
    if click && rl.CheckCollisionPointRec(mouse,quest_close_rect(r)) {
        quest_close_panel(g)
        return
    }
    npc:=g.npc_selected
    if npc<0 || npc>=len(g.quests.records) do return
    if cycle {
        g.guide.quest_slot=1-clamp(g.guide.quest_slot,0,1)
        g.guide.keyboard=true
        // Moving focus must paint the new terms before a confirm can spend.
        return
    }
    // Keyboard/pad confirm is one choice, even if a mouse button also fires.
    if confirm {
        g.guide.keyboard=true
        quest_action(g,npc,g.guide.quest_slot)
        return
    }
    if !click {return}
    for slot in 0..<len(g.quests.records[npc]) {
        if !rl.CheckCollisionPointRec(mouse,quest_button_rect(r,slot)) do continue
        g.guide.quest_slot,g.guide.keyboard=slot,true
        quest_action(g,npc,slot)
        return
    }
}

quest_status_label :: proc(status: Quest_Status) -> cstring {
    switch status {
    case .Empty: return "No request"
    case .Offered: return "Available"
    case .Active: return "Active"
    case .Complete: return "Delivered"
    case .Expired: return "Expired"
    case: return "Unavailable"
    }
}

quest_draw_conversation :: proc(g: ^Game, r: rl.Rectangle) {
    i := g.npc_selected
    if i < 0 || i >= len(QUEST_NPCS) do return
    people := QUEST_NPCS
    person := people[i]
    quest_text(person.name, r.x+24, r.y+21, 30, Q_INK)
    quest_text(person.role, r.x+24, r.y+59, 16, Q_MUTED)
    quest_text(person.greeting, r.x+24, r.y+88, 18, Q_INK)
    for q, slot in g.quests.records[i] {
        y := r.y+120+f32(slot)*94
        is_ready:=quest_delivery_status(g,q)==.Ready
        status_fill:=Q_READY if is_ready else Q_PARCHMENT
        if g.guide.keyboard && g.guide.quest_slot == slot {
            rl.DrawRectangleRounded({r.x+18,y-2,r.width-36,84},0.19,6,Q_GOLD)
        }
        rl.DrawRectangleRounded({r.x+20,y,r.width-40,80}, 0.19, 6, status_fill)
        if q.status == .Empty {
            quest_text("No request today", r.x+36, y+20, 20, Q_MUTED)
            continue
        }
        quest_textf(r.x+36,y+13,20,Q_INK,"%d x %s  |  %d coins",q.qty,string(item_name(q.item)),q.reward)
        if q.status == .Active {
            quest_draw_active_line(g,q,r.x+36,y+43)
            quest_button(quest_button_rect(r,slot),"Deliver",is_ready)
        } else if deadline:=quest_offer_deadline(g,q); deadline>0 {
            quest_textf(r.x+36,y+43,15,Q_MUTED,"Available  |  If accepted: due day %d",deadline)
            quest_button(quest_button_rect(r,slot),"Accept")
        } else if q.status==.Offered && g.day==LAST_PLAYABLE_DAY {
            locale_ui_text(g.vi_ui,"Final day: no new deliveries","Ngày cuối: không nhận đơn mới",i32(r.x)+36,
                i32(y)+(38 if g.vi_ui else 43),15,Q_MUTED)
        } else {
            quest_text(quest_status_label(q.status),r.x+36,y+43,16,Q_MUTED)
        }
    }
    quest_text("Bring the full order to this neighbor before the deadline.",r.x+24,r.y+349,16,Q_MUTED)
    quest_text("Up / Down  Choose    Enter  Confirm    M  Map    Esc  Close", r.x+24,r.y+404,16,Q_INK)
}

quest_map_point :: proc(r: rl.Rectangle, p: rl.Vector2) -> rl.Vector2 {
    return {r.x+r.width*p.x/WORLD_W, r.y+r.height*p.y/WORLD_H}
}


quest_map_views :: proc(r: rl.Rectangle) -> [2]rl.Rectangle {
    gap := f32(14)
    w := (r.width-48-gap)/2
    return {{r.x+24,r.y+82,w,142},{r.x+24+w+gap,r.y+82,w,142}}
}

quest_map_pick :: proc(g: ^Game, views: [2]rl.Rectangle, mouse: rl.Vector2) -> Quest_Waypoint {
    nearest, best := Quest_Waypoint.None, f32(17*17)
    for i in 1..=int(Quest_Waypoint.Theo) {
        mark := Quest_Waypoint(i)
        area,p := quest_landmark(g,mark)
        view := views[int(area)]
        if !rl.CheckCollisionPointRec(mouse,view) do continue
        delta := mouse-quest_map_point(view,p)-rl.Vector2{0,3}
        d := delta.x*delta.x+delta.y*delta.y
        if d < best do nearest,best = mark,d
    }
    return nearest
}

quest_map_dashes :: proc(a, b: rl.Vector2) {
    d := b-a
    distance := math.sqrt(d.x*d.x+d.y*d.y)
    count := clamp(int(distance/11),1,70)
    for i in 0..<count {
        start := f32(i)/f32(count)
        finish := (f32(i)+0.52)/f32(count)
        rl.DrawLineEx(a+d*start,a+d*finish,2.2,{135,91,33,210})
    }
}

quest_map_route :: proc(g: ^Game, views: [2]rl.Rectangle) {
    next,_,active := quest_waypoint_target(g)
    if !active do return
    view := views[int(g.area)]
    quest_map_dashes(quest_map_point(view,g.player),quest_map_point(view,next))
    destination,point := quest_landmark(g,g.guide.pin)
    if destination != g.area {
        opposite := views[int(destination)]
        start := GATE_FARM if destination == .Farm else GATE_TOWN
        quest_map_dashes(quest_map_point(opposite,start),quest_map_point(opposite,point))
    }
}

quest_draw_map :: proc(g: ^Game, r: rl.Rectangle) {
    views := quest_map_views(r)
    for view, i in views {
        if int(g.area) == i do rl.DrawRectangleRounded({view.x-2,view.y-2,view.width+4,view.height+4},0.18,7,Q_GOLD)
        rl.DrawRectangleRounded(view,0.18,7,Q_PARCHMENT)
        rl.DrawRectangleRounded({view.x+6,view.y+view.height/2-9,view.width-12,18},0.9,5,{220,203,162,255})
    }
    quest_map_route(g,views)
    farm,town := views[0],views[1]
    locale_ui_text(g.vi_ui,"FARM","NÔNG TRẠI",i32(farm.x)+11,i32(farm.y)+(6 if g.vi_ui else 10),15,Q_INK)
    locale_ui_text(g.vi_ui,"SHOP TOWN","PHỐ CHỢ",i32(town.x)+11,i32(town.y)+(6 if g.vi_ui else 10),15,Q_INK)
    map_view_marks(g,views)
}

quest_forecast_line :: proc(buf: []byte, day: int, clock: f32) -> string {
    phase := "Daylight"
    if night(clock) {
        phase = "Night"
    } else if clock >= DUSK-QUEST_DUSK_NOTICE {
        phase = "Dusk soon"
    }
    next:=playable_day_after(day,1)
    if next<0 {
        return fmt.bprintf(buf,"Today: %s  |  Final day  |  %s",string(weather_name(day)),phase)
    }
    return fmt.bprintf(buf,"Today: %s  |  Tomorrow: %s  |  %s",
        string(weather_name(day)),string(weather_name(next)),phase)
}

quest_draw_forecast :: proc(g: ^Game, r: rl.Rectangle) {
    buf: [112]byte
    label := quest_forecast_line(buf[:len(buf)-1],g.day,g.clock)
    buf[len(label)] = 0
    text := cstring(raw_data(buf[:]))
    width := f32(rl.MeasureText(text,15))+22
    x := min(r.x+252,r.x+r.width-169-width)
    y := r.y+24
    rl.DrawRectangleRounded({x,y,width,27},0.57,6,Q_PARCHMENT)
    quest_text(text,x+11,y+6,15,Q_DARK)
}

quest_walk_toggle_help :: proc(controller: bool) -> cstring {
    return "In play: LB + X toggles walking line." if controller else "In play: N toggles walking line."
}

quest_walk_guide_help :: proc(controller: bool) -> cstring {
    return "Map: X. In play: LB + X for pin line. J: Pantry." if controller else
        "Map: M. N toggles pin line in play. J: Pantry."
}

quest_draw_journal :: proc(g: ^Game, r: rl.Rectangle) {
    plan := quest_daily_plan(g)
    map_journal_header_draw(g,r)
    map_legend_draw(g,r)
    map_toggle_help_draw(g,r,pad_hint_ready())
    quest_draw_map(g,r)
    map_route_draw(g,r)
    for person, npc in QUEST_NPCS {
        w := (r.width-62)/2
        x := r.x+24+f32(npc)*(w+14)
        quest_text(person.name,x,r.y+278,20,Q_INK)
        for q, slot in g.quests.records[npc] {
            y := r.y+306+f32(slot)*63
            rl.DrawRectangleRounded({x,y,w,57},0.24,6,Q_PARCHMENT)
            if q.status == .Empty {
                quest_text("No request",x+10,y+12,16,Q_MUTED)
            } else {
                quest_textf(x+10,y+8,17,Q_INK,"%d x %s  |  %d coins",q.qty,string(item_name(q.item)),q.reward)
                if q.status == .Active {
                    if quest_playable_deadline(q)==g.day && quest_delivery_status(g,q)==.Ready && !plan.orders.assigned[npc][slot] {
                        quest_text("Not reserved: shared stock or coin space",x+10,y+31,14,Q_RED)
                    } else {
                        quest_draw_active_line(g,q,x+10,y+31)
                    }
                } else {
                    quest_text(quest_status_label(q.status),x+10,y+32,14,Q_MUTED)
                }
            }
        }
    }
    quest_draw_starter_hint(g,r,&plan)
    quest_text(quest_daily_note(g,&plan),r.x+35,r.y+474,14,Q_MUTED)
    en,vi:=map_controls_foot(pad_hint_ready())
    locale_ui_text(g.vi_ui,en,vi,i32(r.x)+24,i32(r.y)+(488 if g.vi_ui else 494),14,Q_MUTED)
}

npc_panel_draw :: proc(g: ^Game) {
    if g.panel != .NPC && g.panel != .Map do return
    r := quest_panel_rect(g.panel == .Map)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{43,58,46,125})
    rl.DrawRectangleRounded({r.x,r.y+5,r.width,r.height},0.07,7,Q_DARK)
    rl.DrawRectangleRounded(r,0.07,7,Q_CREAM)
    if g.panel == .Map {
        if g.guide.show_roadmap {
            quest_draw_roadmap(g,r)
            quest_button(quest_guide_tab_rect(r),"Map")
        } else if g.guide.show_help {
            if g.guide.show_profile_help {
                quest_draw_profile_help(g,r)
                quest_button(quest_profile_help_button(r),"Field guide")
            } else {
                photo_label: cstring = "Tab  Photo tips"
                profile_label: cstring = "P  Profiles"
                if pad_hint_ready() {photo_label="RT  Photo tips";profile_label="RB  Profiles"}
                if g.guide.show_photo_help {
                    quest_draw_photo_help(r)
                    photo_label="Field guide"
                } else {
                    quest_draw_help(g,r)
                }
                quest_button(quest_photo_help_button(r),photo_label)
                quest_button(quest_profile_help_button(r),profile_label)
            }
            quest_button(quest_guide_tab_rect(r),"Map")
        } else {
            quest_draw_journal(g,r)
            map_button(g,quest_guide_tab_rect(r),"Help","Trợ giúp")
        }
        road_label: cstring = "R  Roadmap"
        if pad_hint_ready() do road_label = "L3  Roadmap"
        if g.guide.show_roadmap do road_label = "Back"
        road_vi:="L3: Lộ trình" if pad_hint_ready() else "R: Lộ trình"
        if g.guide.show_roadmap {road_vi="Quay lại"}
        map_button(g,quest_roadmap_tab_rect(r),road_label,road_vi)
    } else {
        quest_draw_conversation(g,r)
    }
    quest_button(quest_close_rect(r),"X")
}


quest_draw_starter_hint :: proc(g: ^Game, r: rl.Rectangle, plan: ^Quest_Daily_Plan) {
    pin, hint := quest_guide_from_plan(g,plan)
    y := r.y+439
    rl.DrawRectangleRounded({r.x+24,y,r.width-48,33},0.35,6,Q_PARCHMENT)
    quest_text(hint,r.x+35,y+8,15,Q_DARK)
    label: cstring = "Pin next step"
    if g.guide.pin == pin do label = "Suggested pin"
    quest_button(quest_suggest_rect(r),label,true)
}

Quest_Help_Row :: struct {title, note: cstring}
quest_draw_help :: proc(g: ^Game, r: rl.Rectangle) {
    quest_text("Field guide",r.x+24,r.y+21,30,Q_INK)
    quest_draw_forecast(g,r)
    quest_text(quest_guide_compact_intro(g),r.x+24,r.y+57,16,Q_MUTED)
    rows := [8]Quest_Help_Row{
        {"Move and interact","WASD / arrows to move; E or click nearby."},
        {"Assign a bag tool","I opens Bag. Focus a tool; Shift+2-9 assigns."},
        {"Raise a crop",quest_wheat_help_line(g)},
        {"Feed livestock","At a pen, choose produce grown on your farm."},
        {"Controller: bumpers to slot 2-9","Y opens Bag. RT+Confirm assigns to that slot."},
        {"Bed saves at night; F5 anytime","If warned: E again or Confirm. Esc/B cancels."},
        {"Map pins and walking line",quest_walk_guide_help(pad_hint_ready())},
        {"Reset or keep bindings","Bag: Backspace resets. F4 opens Options."},
    }
    w := (r.width-62)/2
    for row,i in rows {
        x,y := r.x+24+f32(i%2)*(w+14),r.y+91+f32(i/2)*60
        rl.DrawRectangleRounded({x,y,w,53},0.21,6,Q_PARCHMENT)
        quest_text(row.title,x+12,y+8,18,Q_INK)
        quest_text(row.note,x+12,y+31,15,Q_MUTED)
    }
    quest_draw_rare_help(g,r)
    plan := quest_daily_plan(g)
    _,hint := quest_guide_from_plan(g,&plan)
    rl.DrawRectangleRounded({r.x+24,r.y+414,r.width-48,46},0.28,6,Q_DARK)
    quest_text(hint,r.x+38,r.y+421,16,Q_CREAM)
    quest_text(quest_daily_note(g,&plan),r.x+38,r.y+442,14,Q_GOLD)
    quest_text("Key 1 stays Hands; duplicates are allowed. Edits last only until restart unless you save Options.",
        r.x+24,r.y+465,14,Q_DARK)
    quest_text("F4: Save options on this computer    H: Back to map    Esc: Close",r.x+24,r.y+492,15,Q_MUTED)
}

quest_draw_rare_help :: proc(g: ^Game, r: rl.Rectangle) {
    quest_text("Unbound rare seeds   |   I, PgDn for page 2, select seed, Enter to equip.",
        r.x+25,r.y+338,16,Q_INK)
    labels := [3]cstring{
        "Snow turnip: Winter, level 2",
        "Sunflower: Summer, level 3",
        "Moon plum: Autumn, level 4",
    }
    w := (r.width-68)/3
    y := r.y+365
    for crop,i in QUEST_RARE_CROPS {
        x := r.x+24+f32(i)*(w+10)
        unlocked := can_plant_crop(crop,g.day,g.level)
        rl.DrawRectangleRounded({x,y,w,32},0.31,6,Q_READY if unlocked else Q_PARCHMENT)
        quest_text(labels[i],x+10,y+9,15,Q_INK)
    }
}

quest_draw_active_line :: proc(g: ^Game, q: Quest_Record, x, y: f32) {
    deadline:=quest_playable_deadline(q)
    due:="Final day" if g.day==LAST_PLAYABLE_DAY && g.day==deadline else "Due tonight" if g.day==deadline else fmt.tprintf("Ends day %d",deadline)
    switch quest_delivery_status(g,q) {
    case .Ready: quest_textf(x,y,15,Q_DARK,"Ready to deliver  |  %s",due)
    case .Pouch_Full: quest_textf(x,y,15,Q_RED,"Free %d coin space  |  %s",q.reward-(Q_COINS_MAX-g.coins),due)
    case .Bag_Short: quest_textf(x,y,15,Q_RED,"Missing %d (%d/%d in bag)  |  %s",q.qty-g.inv[q.item],g.inv[q.item],q.qty,due)
    case .Expired: quest_text("Deadline passed",x,y,15,Q_RED)
    case .Unavailable: quest_text("Request unavailable",x,y,15,Q_MUTED)
    }
}

test_quests :: proc() {
    g := new_game()
    test_require(quest_validate(&g), "fresh quest state is valid")
    npc_update(&g,0)
    test_require(g.quests.records[0][0].item == .Wheat && quest_accept(&g,0,0) && quest_accept(&g,0,1),
        "starter wheat request and second offer can both be accepted")
    q := g.quests.records[0][0]
    test_require(!quest_accept(&g,0,0) && !quest_deliver(&g,0,0), "cannot accept twice or deliver missing stock")
    test_require(give(&g,q.item,q.qty), "delivery fixture stock")
    coins := g.coins
    advance_day(&g)
    test_require(quest_deliver(&g,0,0) && g.inv[q.item] == 0 && g.coins == coins+q.reward,
        "delivery on due date exchanges exact produce and coins")
    test_require(!quest_deliver(&g,0,0), "duplicate reward rejected")
    advance_day(&g)
    test_require(quest_validate(&g) && !quest_deliver(&g,0,1), "unpruned overnight state saves and overdue delivery fails")
    npc_update(&g,0)
    test_require(g.quests.records[0][1].status == .Expired && quest_validate(&g), "missed request marked expired")
    advance_day(&g)
    npc_update(&g,0)
    test_require(g.quests.records[0][1].status == .Offered && quest_validate(&g), "expired slot refreshes next day")
    g.area, g.player = .Town, npc_position(&g,0)
    test_require(npc_nearest(&g) == 0 && npc_nearest_point(&g,GATE_TOWN,28) == -1, "NPC target hit and empty-space miss")
    g.quests.records[0][1].qty = INV_LIMIT+1
    test_require(!quest_validate(&g), "invalid quest payload rejected")
    test_quest_guide()
    test_quest_due_today()
    test_quest_daily_planner()
    test_quest_milestone_routes()
    test_quest_milestone_reserves()
    test_quest_artisan_unlock_stock()
    test_quest_artisan_reserved()
    test_quest_hotbar_hints()
    test_quest_profile_help_models()
    test_quest_profile_help_layout()
    test_quest_photo_help()
    test_quest_walking_help()
    test_quest_delivery_projection()
    test_daily_progression_edges()
}

test_quest_due_today :: proc() {
    g := new_game()
    npc_update(&g,0)
    due,ready := quest_due_today(&g)
    test_require(due==0 && ready==0,"bedtime tally ignores unaccepted offers")

    quest_accept(&g,0,0)
    quest_accept(&g,1,0)
    quest_accept(&g,1,1)
    wheat := g.quests.records[0][0].qty
    eggs_a := g.quests.records[1][0].qty
    eggs_b := g.quests.records[1][1].qty
    g.inv[.Wheat],g.inv[.Egg] = wheat,max(eggs_a,eggs_b)
    due,ready = quest_due_today(&g)
    test_require(due==0 && ready==0,"bedtime tally ignores tomorrow's accepted orders")
    advance_day(&g)
    before_quests,before_inv,before_coins := g.quests,g.inv,g.coins
    g.clock = DUSK
    due,ready = quest_due_today(&g)
    test_require(due==3 && ready==2,"bedtime tally avoids double-counting shared feedstock")
    test_require(g.quests==before_quests && g.inv==before_inv && g.coins==before_coins && g.day==2 && g.clock==DUSK,
        "bedtime tally leaves quests, bag, coins and clock unchanged")

    g.inv[.Egg] = eggs_a+eggs_b
    due,ready = quest_due_today(&g)
    test_require(due==3 && ready==3,"bedtime tally counts three accepted orders when all goods are available")
    quest_deliver(&g,0,0)
    due,ready = quest_due_today(&g)
    test_require(due==2 && ready==2,"bedtime tally excludes completed orders")
    advance_day(&g)
    due,ready = quest_due_today(&g)
    test_require(due==0 && ready==0,"bedtime tally ignores stale active orders before expiry pruning")
}

test_quest_guide :: proc() {
    g := new_game()
    suggested,_ := quest_journal_guide(&g)
    test_require(suggested == .Field,"new farm guide starts at the wheat field")
    g.guide.pin = .Mira
    point,label,ok := quest_waypoint_target(&g)
    test_require(ok && point == GATE_FARM && string(label) == "East gate","Town waypoint first routes through the farm gate")
    g.area = .Town
    point,label,ok = quest_waypoint_target(&g)
    test_require(ok && point == npc_position(&g,0) && string(label) == "Mira","gate crossing re-targets the live NPC position")
    quest_map_move_focus(&g,-1)
    test_require(g.guide.keyboard && g.guide.focus == .Theo,"reverse keyboard focus wraps to last landmark")
    quest_map_move_focus(&g,1)
    test_require(g.guide.focus == .Field,"forward keyboard focus wraps to first landmark")
    quest_open_help(&g)
    test_require(g.panel == .Map && g.guide.show_help && g.guide.pin == .Mira && g.day == 1,
        "opening help preserves waypoint and farm progress")
    quest_open_map(&g)
    test_require(!g.guide.show_help && g.guide.pin == .Mira,"returning to the map keeps the pin")
    test_quest_forecast()
    test_quest_rare_guide()
    test_quest_chicken_budget()
}

test_quest_chicken_budget :: proc() {
    g := new_game()
    quote := animal_price(.Chicken)
    packet := seed_price(.Wheat_Seed)
    g.coins = quote
    g.inv[.Wheat_Seed] = 0
    plan := quest_chicken_budget(&g)
    route,_ := quest_journal_guide(&g)
    test_require(route == .Seeds && plan.quote == quote && plan.reserve == 2*packet && plan.gap == 2*packet,
        "first chicken with bare pouch and plots safely budgets two wheat packets")
    g.inv[.Wheat_Seed],g.inv[.Wheat] = 1,1
    plan = quest_chicken_budget(&g)
    route,_ = quest_journal_guide(&g)
    test_require(route == .Animals && plan.reserve == 0 && plan.gap == 0 && g.coins == quote,
        "one ration and plantable packet make the quoted first chicken safe")
    sale := sell_price(&g,.Wheat)
    g.coins = quote-sale
    plan = quest_chicken_budget(&g)
    test_require(plan.next == .Field && plan.gap == sale,"last compatible feed is not counted as sale surplus")
    g.inv[.Wheat] = 2
    route,_ = quest_journal_guide(&g)
    test_require(route == .Market && quest_chicken_budget(&g).gap == sale && g.inv[.Wheat] == 2,
        "one spare ration can close the exact quote gap without spending any inventory")
}

test_quest_rare_guide :: proc() {
    g := new_game()
    g.day = 22
    g.level = 1
    g.inv[.Snow_Turnip_Seed] = 1
    target,_ := quest_rare_next(&g,true)
    test_require(target == .None,"guide does not suggest locked winter seed even when owned")
    g.level = 2
    target,_ = quest_journal_guide(&g)
    test_require(target == .Field,"guide routes unlocked winter seed on hand to a plot")
    g.day = 8
    target,_ = quest_rare_next(&g,true)
    test_require(target == .None,"guide suppresses out-of-season and higher-level rare seed")
    g.level = 3
    g.coins = 0
    g.inv[.Sunflower_Seed] = 1
    target,_ = quest_journal_guide(&g)
    test_require(target == .Field,"guide routes summer seed on hand despite empty coin pouch")
    target,_ = quest_rare_next(&g,false)
    test_require(target == .None,"guide skips rare seed if every plot is occupied")
    g.day = 15
    g.level = 4
    g.inv[.Moon_Plum_Seed] = 0
    target,_ = quest_rare_next(&g,true)
    test_require(target == .None,"guide does not send player to buy an unaffordable rare seed")
    g.coins = 200
    target,_ = quest_journal_guide(&g)
    test_require(target == .Seeds,"guide pins Seeds for available affordable autumn moon plum")
    g.clock = DUSK-1
    target,_ = quest_rare_next(&g,true)
    test_require(target == .None,"guide avoids a new rare-seed errand at dusk")
}

test_quest_forecast :: proc() {
    g := new_game()
    g.day = 23
    npc_update(&g,0)
    quest_accept(&g,0,0)
    q := g.quests.records[0][0]
    give(&g,q.item,q.qty)
    advance_day(&g)
    before := g.quests
    g.clock = DUSK-1
    suggested,_ := quest_journal_guide(&g)
    test_require(suggested == .Mira,"daylight guide prioritizes a ready delivery")
    g.clock = DUSK
    suggested,_ = quest_journal_guide(&g)
    test_require(suggested==.Mira && g.quests==before && g.day==24,
        "night guide pins an actually deliverable neighbor without changing the quest or day")
    g.guide.pin=suggested
    point,label,ok:=quest_waypoint_target(&g)
    test_require(ok && point==GATE_FARM && string(label)=="East gate","night delivery routes through the east gate")
    g.area=.Town
    point,label,ok=quest_waypoint_target(&g)
    test_require(ok && point==npc_position(&g,0) && string(label)=="Mira","night delivery targets the actual moving neighbor")
    g.coins=Q_COINS_MAX-q.reward+1
    suggested,_=quest_journal_guide(&g)
    g.guide.pin=suggested
    point,label,ok=quest_waypoint_target(&g)
    test_require(suggested==.Bed && ok && point==GATE_TOWN && string(label)=="West gate",
        "night guide routes back toward bed when the due order cannot pay")
    a,b: [112]byte
    test_require(quest_forecast_line(a[:],23,15) == "Today: Cloudy  |  Tomorrow: Flurries  |  Daylight",
        "winter forecast text predicts next-day flurries")
    first := quest_forecast_line(a[:],23,DUSK-1)
    second := quest_forecast_line(b[:],23,DUSK-1)
    test_require(first == second && first == "Today: Cloudy  |  Tomorrow: Flurries  |  Dusk soon",
        "forecast text stays deterministic and identifies approaching dusk")
    test_require(quest_forecast_line(a[:],23,DUSK) == "Today: Cloudy  |  Tomorrow: Flurries  |  Night",
        "night forecast retains the same deterministic tomorrow")
}











Quest_Daily_Kind :: enum {
    None, Deliver, Harvest, Collect, Feed, Sell, Fertilize, Await_Crop, Await_Product, Plant, Buy_Wheat,
    Retrieve_Order, Store_Surplus, Retrieve_Seed, Recovery_Seed,
}

Quest_Daily_Step :: struct {
    kind: Quest_Daily_Kind,
    pin: Quest_Waypoint,
    item: Item,
    count, plot, seconds: int,
    beast: Beast,
    for_order: bool,
}

Quest_Due_Reserve :: struct {
    due, ready: int,
    reserved: [Item]int,
    assigned: [2][2]bool,
    first: Quest_Waypoint,
}

Quest_Daily_Plan :: struct {
    now, morning: Quest_Daily_Step,
    orders: Quest_Due_Reserve,
    protected: [Item]int,
    blocked_slots: int,
}

Quest_Order_Ref :: struct {q: Quest_Record, npc, slot: int}

quest_due_reserve :: proc(g: ^Game) -> (out: Quest_Due_Reserve) {
    eligible: [4]Quest_Order_Ref
    count := 0
    for board,npc in g.quests.records {
        for q,slot in board {
            if q.status != .Active || quest_playable_deadline(q) != g.day do continue
            out.due += 1
            if quest_delivery_status(g,q)!=.Ready do continue
            eligible[count] = {q,npc,slot}
            count += 1
        }
    }

    // At most four orders. Exhaustive subsets give the true jointly deliverable count.
    best_mask, best_qty := 0,0
    for mask in 1..<(1<<uint(count)) {
        stock: [Item]int
        qty, coins, n := 0,0,0
        valid := true
        for ref,i in eligible[:count] {
            if mask & (1<<uint(i)) == 0 do continue
            q := ref.q
            qty += q.qty
            coins += q.reward
            stock[q.item] += q.qty
            if stock[q.item]>g.inv[q.item] || g.coins>Q_COINS_MAX-coins {
                valid=false
                break
            }
            n += 1
        }
        if valid && (n>out.ready || (n==out.ready && qty<best_qty)) {
            out.ready,out.reserved,best_mask,best_qty = n,stock,mask,qty
        }
    }
    for ref,i in eligible[:count] {
        if best_mask & (1<<uint(i)) == 0 do continue
        out.assigned[ref.npc][ref.slot] = true
        if out.first==.None do out.first = .Mira if ref.npc==0 else .Theo
    }
    return
}

Quest_Daily_Survey :: struct {
    available: [Item]int,
    plot: [Item]int,
    species: [Item]Beast,
    first_plot: int,
    first_beast: Beast,
    blocked: [Item]bool,
    blocked_slots: int,
}

quest_daily_survey :: proc(g: ^Game) -> (s: Quest_Daily_Survey) {
    s.first_plot = -1
    for item in Item do s.plot[item] = -1
    for p,i in g.plots {
        if i>=plot_capacity(g.level) do break
        if p.crop==.None || p.growth<1 do continue
        item := crop_produce(p.crop)
        if g.inv[item]+s.available[item]>=INV_LIMIT {
            s.blocked[item] = true
            s.blocked_slots += 1
            continue
        }
        if s.first_plot<0 do s.first_plot=i
        if s.plot[item]<0 do s.plot[item]=i
        s.available[item]+=1
    }
    fert_room:=max(0,INV_LIMIT-g.inv[.Fertilizer])
    candidates:[Item]int
    total:=0
    for a in g.animals {
        if a.kind==.None || a.progress<1 do continue
        item:=beast_product(a.kind)
        if g.inv[item]+candidates[item]>=INV_LIMIT {
            s.blocked[item]=true
            s.blocked_slots+=1
            continue
        }
        candidates[item]+=1
        total+=1
        // Alternative single-species pickups share the same total fertilizer capacity.
        s.available[item]=min(candidates[item],fert_room)
        if s.available[item]>0 {
            if s.first_beast==.None do s.first_beast=a.kind
            s.species[item]=a.kind
        }
    }
    if total>fert_room {
        s.blocked[.Fertilizer]=true
        s.blocked_slots+=total-fert_room
    }
    return
}

quest_beast_marker :: proc(beast: Beast) -> Quest_Waypoint {return .Hive if beast==.Bee else .Pens}

quest_daily_gather :: proc(item: Item, s: ^Quest_Daily_Survey, count := 1, for_order := false) -> Quest_Daily_Step {
    if s.plot[item]>=0 do return {kind=.Harvest,pin=.Field,item=item,count=count,plot=s.plot[item],for_order=for_order}
    beast := s.species[item]
    if beast!=.None do return {kind=.Collect,pin=quest_beast_marker(beast),item=item,count=count,beast=beast,for_order=for_order}
    return {}
}

quest_daily_fundable_order :: proc(g: ^Game, s: ^Quest_Daily_Survey, orders: ^Quest_Due_Reserve) -> Quest_Daily_Step {
    // If one harvest or pen visit can save a due order, do not spend its remaining stock on a ration.
    best: Quest_Daily_Step
    for board,npc in g.quests.records {
        for q,slot in board {
            if q.status!=.Active || quest_playable_deadline(q)!=g.day || orders.assigned[npc][slot] do continue
            if q.qty<=0 || q.reward<=0 || g.coins>Q_COINS_MAX-q.reward || q.item<=.None || int(q.item)>=len(g.inv) do continue
            free := g.inv[q.item]-orders.reserved[q.item]
            deficit := q.qty-free
            if deficit<=0 || deficit>s.available[q.item] || (best.kind!=.None && deficit>=best.count) do continue
            best = quest_daily_gather(q.item,s,deficit,true)
        }
    }
    return best
}

quest_hold_due_stock :: proc(g: ^Game, orders: ^Quest_Due_Reserve) -> (protected: [Item]int) {
    protected = orders.reserved
    for board,npc in g.quests.records {
        for q,slot in board {
            if q.status!=.Active || quest_playable_deadline(q)!=g.day || orders.assigned[npc][slot] do continue
            if q.qty<=0 || q.item<=.None || int(q.item)>=len(g.inv) do continue
            // Keep partial ingredients available too; the player can still choose to use them.
            protected[q.item] += min(q.qty,g.inv[q.item]-protected[q.item])
        }
    }
    return
}

quest_daily_make_room :: proc(g: ^Game, s: ^Quest_Daily_Survey, protected: [Item]int) -> Quest_Daily_Step {
    if s.blocked[.Fertilizer] && g.inv[.Fertilizer]>protected[.Fertilizer] {
        for p,i in g.plots {
            if i>=plot_capacity(g.level) do break
            if p.crop!=.None && p.growth<1 && !p.fertilized {
                return {kind=.Fertilize,pin=.Field,item=.Fertilizer,count=1,plot=i}
            }
        }
    }
    for item in Item {
        if !s.blocked[item] || g.inv[item]<=protected[item] do continue
        quote := sell_price(g,item)
        if quote>0 && g.coins<=Q_COINS_MAX-quote do return {kind=.Sell,pin=.Market,item=item,count=1}
    }
    for item in Item {
        if s.blocked[item] && g.inv[item]>protected[item] && g.stash[item]<STASH_ITEM_LIMIT {
            return {kind=.Store_Surplus,pin=.Bed,item=item,count=1}
        }
    }
    return {}
}

quest_daily_feed :: proc(g: ^Game, protected: [Item]int) -> Quest_Daily_Step {
    ready_pens: [Beast]bool
    for a in g.animals {
        if a.kind!=.None && a.progress>=1 do ready_pens[a.kind]=true
    }
    for a in g.animals {
        if a.kind==.None || a.progress>=1 || animal_ration_pending(a) || ready_pens[a.kind] do continue
         for item in animal_food_choices(a.kind,.None) {
            if item!=.None && g.inv[item]>protected[item] {
                return {kind=.Feed,pin=quest_beast_marker(a.kind),item=item,count=1,beast=a.kind}
            }
        }
    }
    return {}
}

quest_daily_tomorrow :: proc(g: ^Game, s: ^Quest_Daily_Survey) -> Quest_Daily_Step {
    next:=playable_day_after(g.day,1)
    if next<0 do return {}
    if s.first_plot>=0 do return quest_daily_gather(crop_produce(g.plots[s.first_plot].crop),s)
    if s.first_beast!=.None do return quest_daily_gather(beast_product(s.first_beast),s)

    morning: Quest_Daily_Step
    daylight := max(0,DUSK-g.clock)
    empty_plot := -1
    for p,i in g.plots {
        if i>=plot_capacity(g.level) do break
        if p.crop==.None {
            if empty_plot<0 do empty_plot=i
            continue
        }
        if p.growth>=1 do continue
        item := crop_produce(p.crop)
        if g.inv[item]>=INV_LIMIT do continue
        seconds := max(0,int(math.ceil(crop_work_left(g,p)-daylight)))
        if morning.kind==.None || seconds<morning.seconds {
            morning = {kind=.Await_Crop,pin=.Field,item=item,plot=i,seconds=seconds}
        }
    }
    for a in g.animals {
        if a.kind==.None || a.progress>=1 || (a.feed<=0 && a.progress<=0.999) do continue
        item := beast_product(a.kind)
        if g.inv[item]>=INV_LIMIT || g.inv[.Fertilizer]>=INV_LIMIT do continue
        seconds := max(0,int(math.ceil(a.feed-daylight)))
        if morning.kind==.None || seconds<morning.seconds {
            morning = {kind=.Await_Product,pin=quest_beast_marker(a.kind),item=item,beast=a.kind,seconds=seconds}
        }
    }
    if morning.kind!=.None do return morning
    if empty_plot<0 do return {}
    for seed in TRADE_SEEDS {
        if g.inv[seed]>0 && can_plant_crop(seed_crop(seed),next,g.level) {
            return {kind=.Plant,pin=.Field,item=seed,plot=empty_plot}
        }
    }
    tomorrow:=g^
    tomorrow.day=next;tomorrow.clock=0
    if stored:=farm_chest_plantable_seed(&tomorrow); stored!=.None {
        return {kind=.Retrieve_Seed,pin=.Bed,item=stored,count=1,plot=empty_plot}
    }
    if g.coins>=seed_price(.Wheat_Seed) do return {kind=.Buy_Wheat,pin=.Seeds,item=.Wheat_Seed}
    if emergency_seed_available(&tomorrow) {
        return {kind=.Recovery_Seed,pin=.Field,item=.Wheat_Seed,count=1,plot=empty_plot}
    }
    return {}
}

quest_daily_plan :: proc(g: ^Game) -> (p: Quest_Daily_Plan) {
    p.orders = quest_due_reserve(g)
    p.protected = quest_hold_due_stock(g,&p.orders)
    survey := quest_daily_survey(g)
    p.blocked_slots = survey.blocked_slots
    p.morning = quest_daily_tomorrow(g,&survey)
    if p.orders.ready>0 {
        p.now = {kind=.Deliver,pin=p.orders.first,count=p.orders.ready,for_order=true}
        return
    }
    p.now=quest_daily_chest_order(g,&p.orders)
    if p.now.kind!=.None do return
    p.now = quest_daily_fundable_order(g,&survey,&p.orders)
    if p.now.kind!=.None do return
    if survey.first_plot>=0 {
        p.now = quest_daily_gather(crop_produce(g.plots[survey.first_plot].crop),&survey)
        return
    }
    if survey.first_beast!=.None {
        p.now = quest_daily_gather(beast_product(survey.first_beast),&survey)
        return
    }
    p.now = quest_daily_make_room(g,&survey,p.protected)
    if p.now.kind!=.None do return
    p.now = quest_daily_feed(g,p.protected)
    return
}

quest_daily_action_label :: proc(step: Quest_Daily_Step) -> cstring {
    #partial switch step.kind {
    case .Deliver: return "Deliver a reserved order before it expires tonight."
    case .Harvest,.Collect:
        if step.for_order {
            return fmt.ctprintf("Gather %d %s for an order due tonight.",step.count,item_name(step.item))
        }
        verb := "Harvest" if step.kind==.Harvest else "Collect"
        return fmt.ctprintf("%s %s. There is room in the bag.",verb,item_name(step.item))
    case .Feed: return fmt.ctprintf("Equip %s from the bag before feeding. Keep order stock.",item_name(step.item))
    case .Sell: return fmt.ctprintf("Sell a spare %s to make room for today's harvest or product.",item_name(step.item))
    case .Fertilize: return "Use fertilizer on a growing crop so you can collect animal products."
    case .Retrieve_Order: return fmt.ctprintf("Take %d %s from the farmhouse chest for tonight's order.",step.count,item_name(step.item))
    case .Store_Surplus: return fmt.ctprintf("Store one spare %s in the farmhouse chest to make room.",item_name(step.item))
    }
    return nil
}

quest_daily_morning_label :: proc(step: Quest_Daily_Step) -> cstring {
    #partial switch step.kind {
    case .Harvest: return fmt.ctprintf("Morning: harvest %s (ready now).",item_name(step.item))
    case .Collect: return fmt.ctprintf("Morning: collect %s (ready now).",item_name(step.item))
    case .Await_Crop,.Await_Product:
        if step.seconds==0 do return fmt.ctprintf("Morning: %s should be ready at dawn.",item_name(step.item))
        return fmt.ctprintf("Morning: %s in about %d sec of daylight.",item_name(step.item),step.seconds)
    case .Plant: return fmt.ctprintf("Morning: plant %s from your bag.",item_name(step.item))
    case .Buy_Wheat: return "Morning: buy wheat seed if you want to sow another plot."
    case .Retrieve_Seed: return fmt.ctprintf("Morning: take %s from the farmhouse chest.",item_name(step.item))
    case .Recovery_Seed: return "Morning: equip wheat seed and sow one community seed."
    }
    return "Morning: check the Seeds stall or the next farm upgrade."
}

quest_daily_note :: proc(g: ^Game, p: ^Quest_Daily_Plan) -> cstring {
    next:=playable_day_after(g.day,1)
    if g.clock>=DUSK-QUEST_DUSK_NOTICE && next>0 {
        if p.blocked_slots>0 && p.morning.kind==.None do return "Morning: free bag space before collecting more."
        return quest_daily_morning_label(p.morning)
    }
    if p.orders.due>0 {
        return fmt.ctprintf("Daily plan: %d of %d orders due tonight fit your bag and coin pouch.",p.orders.ready,p.orders.due)
    }
    if p.blocked_slots>0 {
        return fmt.ctprintf("Daily plan: %d ready chores need bag space.",p.blocked_slots)
    }
    if next<0 do return "Final day: no next-morning plan."
    return "Daily plan: updated from your plots, pens and orders."
}

test_quest_daily_planner :: proc() {
    g := new_game()
    g.day=22
    npc_update(&g,0)
    quest_accept(&g,0,0)
    quest_accept(&g,0,1)
    advance_day(&g)
    g.inv[.Wheat]=max(g.quests.records[0][0].qty,g.quests.records[0][1].qty)
    snapshot,before_money,before_stock := g.quests,g.coins,g.inv
    p := quest_daily_plan(&g)
    test_require(p.orders.due==2 && p.orders.ready==1 && p.orders.assigned[0][0] &&
        p.protected[.Wheat]==g.inv[.Wheat] && p.now.kind==.Deliver && p.now.pin==.Mira,
        "daily planner assigns the largest feasible set and shields shared expiring stock")
    test_require(g.inv==before_stock && g.quests==snapshot && g.coins==before_money && g.day==23,
        "daily planner is read only")
    g.coins=Q_COINS_MAX-g.quests.records[0][0].reward+1
    p = quest_daily_plan(&g)
    test_require(p.orders.due==2 && p.orders.ready==0 && p.now.kind!=.Deliver,
        "daily planner cannot deliver into a full coin pouch")

    g=new_game()
    g.inv[.Wheat]=INV_LIMIT
    g.plots[0]={crop=.Wheat,growth=1}
    g.plots[1]={crop=.Berry,growth=1}
    p=quest_daily_plan(&g)
    area,point:=quest_landmark(&g,.Field)
    test_require(p.now.kind==.Harvest && p.now.item==.Berry && p.blocked_slots==1 &&
        area==.Farm && point==plot_pos(1),"planner pins a harvest that fits rather than pointing at the blocked plot")
    g.plots[1]={}
    p=quest_daily_plan(&g)
    test_require(p.now.kind==.Sell && p.now.pin==.Market && p.now.item==.Wheat,
        "planner points to an actual sale to free a full crop stack")

    g=new_game()
    g.animals[0]={kind=.Chicken,progress=1}
    g.inv[.Fertilizer]=INV_LIMIT
    g.plots[0]={crop=.Wheat,growth=0.5}
    p=quest_daily_plan(&g)
    test_require(p.now.kind==.Fertilize && p.blocked_slots==1 && p.morning.kind==.Await_Crop,
        "planner respects paired fertilizer space and finds a useful way to free it")

    g=new_game()
    npc_update(&g,0);quest_accept(&g,0,0);advance_day(&g)
    g.inv[.Wheat]=1
    g.inv[.Berry]=1
    g.animals[0]={kind=.Chicken}
    p=quest_daily_plan(&g)
    test_require(p.orders.ready==0 && p.protected[.Wheat]==1 && p.now.kind==.Feed && p.now.item==.Berry,
        "planner finds a spare ration without consuming the partial expiring order")
    g.plots[0]={crop=.Wheat,growth=1}
    p=quest_daily_plan(&g)
    test_require(p.now.kind==.Harvest && p.now.for_order && p.now.count==1,
        "planner can rescue an expiring order by harvesting its exact missing item")

    g=new_game()
    g.level=3;g.day=7;g.clock=DUSK
    g.inv[.Wheat_Seed]=0
    g.inv[.Sunflower_Seed]=1
    p=quest_daily_plan(&g)
    test_require(p.morning.kind==.Plant && p.morning.item==.Sunflower_Seed && season(g.day)==0 && g.day==7,
        "dusk preview recognizes tomorrow's seasonal seed without advancing")

    g.plots[0]={crop=.Wheat,growth=0.5}
    g.animals[0]={kind=.Chicken,feed=11,progress=0.82}
    p=quest_daily_plan(&g)
    test_require(p.morning.kind==.Await_Product && p.morning.item==.Egg && p.morning.seconds==11,
        "dusk preview selects the earliest collectible paid work")
    g.clock=DUSK-20
    p=quest_daily_plan(&g)
    test_require(p.morning.kind==.Await_Product && p.morning.seconds==0,
        "dusk preview subtracts remaining daylight and predicts readiness at dawn")
}



Quest_Milestone_Action :: enum {
    None, Harvest, Plant, Grow, Seeds, Collect, Feed, Await_Pen, Buy_Animal, Kitchen, Sell, Deliver, Upgrade,
    Fetch_Ingredient, Compost,
}

Quest_Milestone_Route :: struct {
    action: Quest_Milestone_Action,
    pin: Quest_Waypoint,
    item, supply: Item,
    beast: Beast,
    plot, count: int,
    blend:Compost_Blend,
}

Quest_Milestone_Need :: struct {item: Item, required, owned, missing, held: int}
Quest_Milestone :: struct {
    next_level, quote, coins_missing: int,
    title: cstring,
    needs: [3]Quest_Milestone_Need,
    route: Quest_Milestone_Route,
}

quest_milestone_crop_route :: proc(g: ^Game, item: Item) -> Quest_Milestone_Route {
    for crop in Crop {
        if crop==.None || crop_produce(crop)!=item do continue
        empty, growing := -1,-1
        for p,i in g.plots {
            if i>=plot_capacity(g.level) do break
            if p.crop==crop {
                if p.growth>=1 && g.inv[item]<INV_LIMIT do return {action=.Harvest,pin=.Field,item=item,plot=i}
                if p.growth<1 && growing<0 do growing=i
            }
            if p.crop==.None && empty<0 do empty=i
        }
        if growing>=0 do return {action=.Grow,pin=.Field,item=item,plot=growing}
        seed := crop_seed(crop)
        if empty>=0 && can_plant_crop(crop,g.day,g.level) {
            if g.inv[seed]>0 || (seed==.Wheat_Seed && emergency_seed_available(g)) {
                return {action=.Plant,pin=.Field,item=item,supply=seed,plot=empty}
            }
            if in_chest:=quest_roadmap_chest(g,seed,1); in_chest.action!=.None do return in_chest
            if seed_reason(g,seed,1)=="" do return {action=.Seeds,pin=.Seeds,item=item,supply=seed}
        }
    }
    return {}
}

quest_milestone_beast_route :: proc(g: ^Game, item: Item, beast: Beast, reserve: [Item]int) -> Quest_Milestone_Route {
    ready,hungry,busy := animal_activity(g,beast)
    pin := quest_beast_marker(beast)
    if ready!=nil {
        product := beast_product(beast)
        if g.inv[product]<INV_LIMIT && g.inv[.Fertilizer]<INV_LIMIT {
            return {action=.Collect,pin=pin,item=item,beast=beast}
        }
        blocked := product if g.inv[product]>=INV_LIMIT else .Fertilizer
        quote := sell_price(g,blocked)
        if g.inv[blocked]>reserve[blocked] && quote>0 && g.coins<=Q_COINS_MAX-quote {
            return {action=.Sell,pin=.Market,item=blocked,count=1}
        }
    } else if hungry!=nil {
        for feed in animal_food_choices(beast,.None) {
            if feed!=.None && g.inv[feed]>reserve[feed] {
                return {action=.Feed,pin=pin,item=item,supply=feed,beast=beast}
            }
        }
        return quest_milestone_crop_route(g,.Wheat)
    } else if busy {
        return {action=.Await_Pen,pin=pin,item=item,beast=beast}
    } else if animal_reason(g,beast)=="" {
        if beast==.Chicken {
            plan := quest_chicken_budget(g)
            if plan.gap>0 do return quest_milestone_crop_route(g,.Wheat)
        }
        return {action=.Buy_Animal,pin=.Animals,item=item,beast=beast}
    }
    return {}
}

quest_milestone_rank :: proc(action: Quest_Milestone_Action) -> int {
    #partial switch action {
    case .Harvest,.Collect,.Kitchen,.Deliver,.Upgrade,.Fetch_Ingredient,.Compost: return 0
    case .Plant,.Feed: return 1
    case .Seeds,.Buy_Animal,.Sell: return 2
    case .Grow,.Await_Pen: return 3
    }
    return 10
}

quest_milestone_source :: proc(g:^Game,item:Item,reserve:[Item]int,raw_only:=false,needed:=1)->Quest_Milestone_Route {
    chest:=quest_roadmap_chest(g,item,needed)
    if chest.action!=.None {return chest}
    crop := quest_milestone_crop_route(g,item)
    if crop.action!=.None do return crop
    if item==.Fertilizer {
        compost:=quest_roadmap_compost(g,needed,reserve)
        if compost.action!=.None {return compost}
        best: Quest_Milestone_Route
        for beast in Beast {
            if beast==.None || beast_count(g,beast)==0 do continue
            route := quest_milestone_beast_route(g,item,beast,reserve)
            if quest_milestone_rank(route.action)<quest_milestone_rank(best.action) do best=route
        }
        return best
    }
    for beast in Beast {
        if beast!=.None && beast_product(beast)==item do return quest_milestone_beast_route(g,item,beast,reserve)
    }
    if raw_only do return {}
    for recipe in TRADE_RECIPES {
        if recipe.output!=item || g.level<recipe.level || g.inv[item]>=INV_LIMIT do continue
        unmet := false
        best: Quest_Milestone_Route
        for m in recipe.materials {
            if m.item==.None || g.inv[m.item]-reserve[m.item]>=m.count do continue
            unmet=true
            route:=quest_milestone_source(g,m.item,reserve,true,m.count-max(0,g.inv[m.item]-reserve[m.item]))
            if quest_milestone_rank(route.action)<quest_milestone_rank(best.action) do best=route
        }
        if !unmet do return {action=.Kitchen,pin=.Kitchen,item=item}
        return best
    }
    return {}
}

quest_milestone_surplus :: proc(g: ^Game, reserve: [Item]int, gap: int) -> (route: Quest_Milestone_Route) {
    best := 0
    for item in Item {
        spare := g.inv[item]-reserve[item]
        quote := sell_price(g,item)
        if spare<=0 || quote<=0 do continue
        n := min(spare,(Q_COINS_MAX-g.coins)/quote,(gap+quote-1)/quote)
        if n<=0 || n*quote<=best do continue
        best = n*quote
        route = {action=.Sell,pin=.Market,item=item,count=n}
    }
    return
}

quest_milestone :: proc(g: ^Game) -> (m: Quest_Milestone) {
    if g.level<0 || g.level>=len(TRADE_UPGRADES) do return
    u := TRADE_UPGRADES[g.level]
    m.title,m.next_level,m.quote = u.title,g.level+1,scaled_trade_price(u.coins)
    m.coins_missing = max(0,m.quote-g.coins)
    due := quest_due_reserve(g)
    protected := quest_hold_due_stock(g,&due)
    reserve := protected
    for material,i in u.materials {
        if material.item==.None do continue
        item := material.item
        owned := g.inv[item]
        m.needs[i] = {item,material.count,owned,max(0,material.count-owned),protected[item]}
        reserve[item] += min(material.count,owned-protected[item])
    }
    all_ready := true
    for need in m.needs {
        if need.item==.None || need.owned-need.held>=need.required do continue
        all_ready=false
        missing:=need.required-max(0,need.owned-need.held)
        route := quest_milestone_source(g,need.item,reserve,false,missing)
        if quest_milestone_rank(route.action)<quest_milestone_rank(m.route.action) do m.route=route
    }
    if all_ready && m.coins_missing==0 {
        m.route = {action=.Upgrade,pin=.Tools}
    } else if due.ready>0 {
        // Orders can expire. Deeds remain available, so don't route away with their stock.
        m.route = {action=.Deliver,pin=due.first}
    } else if m.coins_missing>0 && quest_milestone_rank(m.route.action)>=3 {
        cash := quest_milestone_surplus(g,reserve,m.coins_missing)
        if cash.action!=.None do m.route=cash
    }
    return
}

quest_open_roadmap :: proc(g: ^Game) {
    g.panel,g.guide.show_roadmap = .Map,true
}

quest_pin_roadmap :: proc(g: ^Game, route: Quest_Milestone_Route) {
    if route.pin==.None do return
    g.guide.pin,g.guide.focus,g.guide.keyboard = route.pin,route.pin,false
    g.guide.roadmap_pin = route
}

quest_roadmap_action_label :: proc(route: Quest_Milestone_Route) -> cstring {
    switch route.action {
    case .None: return "No viable source right now. Check stock or let the farm grow."
    case .Upgrade: return "All materials and coins are ready. Visit the Tools stall."
    case .Deliver: return "Finish the reserved order first. This upgrade can wait."
    case .Harvest: return fmt.ctprintf("Harvest ripe %s for the upgrade.",item_name(route.item))
    case .Plant: return fmt.ctprintf("Plant %s in an open plot.",item_name(route.supply))
    case .Grow: return fmt.ctprintf("Check your growing %s when it ripens.",item_name(route.item))
    case .Seeds: return fmt.ctprintf("Buy %s at the Seeds stall.",item_name(route.supply))
    case .Collect: return fmt.ctprintf("Collect %s at the %s enclosure.",item_name(route.item),beast_name(route.beast))
    case .Feed: return fmt.ctprintf("Equip spare %s before feeding %s.",item_name(route.supply),beast_name(route.beast))
    case .Await_Pen: return fmt.ctprintf("Check the fed %s for %s after some daylight.",beast_name(route.beast),item_name(route.item))
    case .Buy_Animal: return fmt.ctprintf("Buy a %s to produce %s.",beast_name(route.beast),item_name(route.item))
    case .Kitchen: return fmt.ctprintf("Make %s in the Farm kitchen.",item_name(route.item))
    case .Fetch_Ingredient: return fmt.ctprintf("Take %d %s from the farmhouse chest.",route.count,item_name(route.item))
    case .Compost: return fmt.ctprintf("At the workshop, press K to make %d %s batch%s.",route.count,
        compost_recipe(route.blend).title,"" if route.count==1 else "es")
    case .Sell: return fmt.ctprintf("Sell %d spare %s at the Market.",route.count,item_name(route.item))
    }
    return nil
}

quest_roadmap_tab_rect :: proc(r: rl.Rectangle) -> rl.Rectangle {
    return {r.x+r.width-145,r.y+486,121,31}
}

quest_roadmap_draw_need :: proc(need: Quest_Milestone_Need, x,y,w: f32) {
    if need.item==.None do return
    fill := Q_READY if need.missing==0 && need.owned-need.held>=need.required else Q_PARCHMENT
    rl.DrawRectangleRounded({x,y,w,47},0.21,6,fill)
    quest_text(item_name(need.item),x+12,y+7,17,Q_INK)
    if need.held>0 {
        quest_textf(x+12,y+26,14,Q_MUTED,"%d/%d in bag | %d missing | %d held for orders",
            need.owned,need.required,need.missing,need.held)
    } else {
        quest_textf(x+12,y+26,14,Q_MUTED,"%d/%d in bag | %d missing",need.owned,need.required,need.missing)
    }
}

quest_draw_roadmap_levels :: proc(g: ^Game, r: rl.Rectangle, x,w: f32) {
    quest_text("FARM MILESTONES",x+2,r.y+92,16,Q_MUTED)
    pens := [4]cstring{"Duck pond","Dairy barn","Sheepfold","Apiary"}
    for u,i in TRADE_UPGRADES {
        level := i+1
        y := r.y+115+f32(i)*49
        fill := Q_PARCHMENT
        if level<=g.level do fill=Q_READY
        if level==g.level+1 do fill=Q_GOLD
        rl.DrawRectangleRounded({x,y,w,43},0.21,6,fill)
        quest_textf(x+11,y+6,15,Q_INK,"L%d  %s",level,u.title)
        state:=land_plan_level_copy(level,g.level,g.vi_ui)
        if g.vi_ui {
            vi_draw(fmt.tprintf("%d ô | %s",plot_capacity(level),state),i32(x+11),i32(y+20),14,Q_INK)
        } else {
            quest_textf(x+11,y+24,14,Q_INK,"%d plots | %s | %s",plot_capacity(level),pens[i],state)
        }
    }
}

quest_draw_roadmap :: proc(g: ^Game, r: rl.Rectangle) {
    m := quest_milestone(g)
    quest_text("Farm roadmap",r.x+24,r.y+21,30,Q_INK)
    quest_text("Expansion goals are separate from today's chores.",r.x+24,r.y+57,16,Q_MUTED)
    x,w := r.x+24,(r.width-65)*0.51
    right_x,right_w := x+w+17,r.width-w-65
    quest_draw_roadmap_levels(g,r,right_x,right_w)
    quest_draw_artisan_progress(g,r,right_x,right_w)
    if m.next_level==0 {
        quest_text("All four expansions are unlocked.",x,r.y+121,21,Q_DARK)
        return
    }
    quest_text("NEXT LEVEL",x,r.y+92,16,Q_MUTED)
    quest_textf(x,r.y+120,24,Q_INK,"L%d  %s",m.next_level,m.title)
    quest_textf(x,r.y+158,16,Q_DARK,"%d of %d coins  |  %d missing",g.coins,m.quote,m.coins_missing)
    for need,i in m.needs {
        quest_roadmap_draw_need(need,x,r.y+201+f32(i)*53,w)
    }
    y := r.y+414
    rl.DrawRectangleRounded({x,y,r.width-48,51},0.23,6,Q_DARK)
    quest_text(quest_roadmap_action_label(m.route),x+13,y+17,16,Q_CREAM)
    quest_button(quest_roadmap_route_rect(r),"Pin route",m.route.pin!=.None)
    quest_text("Enter / A  Pin route    R / L3  Back    Esc / B  Close",x,r.y+492,15,Q_MUTED)
}

quest_roadmap_route_rect :: proc(r: rl.Rectangle) -> rl.Rectangle {
    return {r.x+r.width-151,r.y+424,119,31}
}

test_quest_milestone_routes :: proc() {
    g := new_game()
    g.coins=40
    g.plots[3]={crop=.Wheat,growth=1}
    m := quest_milestone(&g)
    test_require(m.next_level==1 && m.quote==scaled_trade_price(TRADE_UPGRADES[0].coins) &&
        m.coins_missing==m.quote-40 && m.needs[0].item==.Wheat && m.needs[0].missing==4 &&
        m.needs[1].item==.Egg && m.needs[1].missing==2,"roadmap reflects exact upgrade quote and material gaps")
    test_require(m.route.action==.Harvest && m.route.plot==3,
        "roadmap can source missing wheat from the actual ripe plot")
    g.inv[.Wheat]=4
    g.animals[0]={kind=.Chicken,progress=1}
    m=quest_milestone(&g)
    quest_open_roadmap(&g)
    quest_pin_roadmap(&g,m.route)
    p,_,ok:=quest_waypoint_target(&g)
    test_require(g.guide.show_roadmap && m.route.action==.Collect && ok && p==pen_pos(.Chicken),
        "roadmap pins the exact source pen for a missing egg")
    g.level=2
    g.inv[.Milk]=3
    g.inv[.Egg]=1
    g.inv[.Fertilizer]=4
    m=quest_milestone(&g)
    test_require(m.route.action==.Kitchen && m.route.item==.Cheese,
        "roadmap uses actual cheese ingredients and opens a kitchen route")
}

test_quest_milestone_reserves :: proc() {
    g:=new_game()
    g.level=1
    g.coins=0
    g.inv[.Bread]=2;g.inv[.Duck_Egg]=2;g.inv[.Fertilizer]=2
    g.inv[.Wheat]=2;g.inv[.Berry]=3
    npc_update(&g,0)
    quest_accept(&g,0,0)
    advance_day(&g)
    before:=g.inv
    m:=quest_milestone(&g)
    test_require(m.route.action==.Deliver && m.route.pin==.Mira,
        "roadmap protects an expiring order before raising upgrade funds")
    quest_deliver(&g,0,0)
    g.inv[.Wheat]=0
    m=quest_milestone(&g)
    test_require(m.route.action==.Sell && m.route.item==.Berry && m.route.count==3 &&
        g.inv[.Bread]==before[.Bread] && g.inv[.Duck_Egg]==before[.Duck_Egg] &&
        g.inv[.Fertilizer]==before[.Fertilizer],
        "roadmap funds an upgrade with surplus, not its exact required stock")
    g.coins=m.quote
    m=quest_milestone(&g)
    test_require(m.route.action==.Upgrade && m.route.pin==.Tools &&
        upgrade_reason(&g)=="","roadmap recommends Tools only when real transaction is ready")
    g.level=4
    m=quest_milestone(&g)
    test_require(m.next_level==0 && m.route.action==.None && plot_capacity(g.level)==36,
        "roadmap ends after final level without a phantom purchase")
}



Quest_Artisan_Status :: enum {Locked, Needs_Stock, Held, Full, Ready}

Quest_Artisan_Row :: struct {
    recipe: Trade_Recipe,
    status: Quest_Artisan_Status,
    short_item: Item,
    short_count: int,
}

Quest_Artisan_Progress :: struct {
    rows: [3]Quest_Artisan_Row,
    count: int,
    craftable: Item,
}

quest_artisan_row :: proc(g: ^Game, recipe: Trade_Recipe, protected: [Item]int) -> Quest_Artisan_Row {
    if g.level<recipe.level do return {recipe=recipe,status=.Locked}
    if g.inv[recipe.output]>=INV_LIMIT do return {recipe=recipe,status=.Full}
    for m in recipe.materials {
        if m.item!=.None && g.inv[m.item]<m.count {
            return {recipe=recipe,status=.Needs_Stock,short_item=m.item,short_count=m.count-g.inv[m.item]}
        }
    }
    for m in recipe.materials {
        if m.item!=.None && g.inv[m.item]-protected[m.item]<m.count {
            return {recipe=recipe,status=.Held,short_item=m.item,short_count=m.count-(g.inv[m.item]-protected[m.item])}
        }
    }
    // Crafting is ingredients-only. Keep the guide in sync with the workshop's actual guard.
    if recipe_reason(g,recipe,1)!="" do return {recipe=recipe,status=.Needs_Stock}
    return {recipe=recipe,status=.Ready}
}

quest_artisan_progress :: proc(g: ^Game) -> (progress: Quest_Artisan_Progress) {
    goods := [3]Item{.Berry_Tart,.Sunflower_Crunch,.Moon_Preserve}
    due := quest_due_reserve(g)
    protected := quest_hold_due_stock(g,&due)
    for good in goods {
        for recipe in TRADE_RECIPES {
            if recipe.output!=good do continue
            row := quest_artisan_row(g,recipe,protected)
            progress.rows[progress.count] = row
            progress.count += 1
            if row.status==.Ready && progress.craftable==.None do progress.craftable=good
            break
        }
    }
    return
}

quest_pin_artisan :: proc(g: ^Game) -> bool {
    progress := quest_artisan_progress(g)
    if progress.craftable==.None do return false
    quest_pin_roadmap(g,{action=.Kitchen,pin=.Kitchen,item=progress.craftable})
    return true
}

quest_artisan_label :: proc(row: Quest_Artisan_Row) -> cstring {
    switch row.status {
    case .Locked: return "Locked"
    case .Full: return "Bag stack full"
    case .Held: return "Held for orders"
    case .Ready: return "Workshop ready"
    case .Needs_Stock:
        if row.short_item!=.None do return fmt.ctprintf("Need %d %s",row.short_count,item_name(row.short_item))
        return "Needs ingredients"
    }
    return ""
}

quest_artisan_button_rect :: proc(r: rl.Rectangle) -> rl.Rectangle {
    return {r.x+r.width-150,r.y+315,126,25}
}

quest_draw_artisan_progress :: proc(g: ^Game, r: rl.Rectangle, x,w: f32) {
    progress := quest_artisan_progress(g)
    quest_text("ARTISAN GOODS  |  J Pantry",x+2,r.y+321,14,Q_MUTED)
    pin_label: cstring = "V  Pin kitchen"
    if pad_hint_ready() do pin_label="RB  Pin kitchen"
    quest_button(quest_artisan_button_rect(r),pin_label,progress.craftable!=.None)
    for row,i in progress.rows[:progress.count] {
        y := r.y+344+f32(i)*21
        fill := Q_READY if row.status==.Ready else Q_PARCHMENT
        rl.DrawRectangleRounded({x,y,w,19},0.42,5,fill)
        quest_textf(x+7,y+3,14,Q_INK,"L%d  %s",row.recipe.level,item_name(row.recipe.output))
        quest_text(quest_artisan_label(row),x+w-151,y+3,14,Q_DARK)
    }
}

test_quest_artisan_unlock_stock :: proc() {
    g := new_game()
    g.coins=0
    g.inv[.Berry]=2;g.inv[.Egg]=1
    list := quest_artisan_progress(&g)
    test_require(list.count==3 && list.rows[0].recipe.level==1 && list.rows[1].recipe.level==3 && list.rows[2].recipe.level==4,
        "artisan guide uses the actual three recipe unlock levels")
    test_require(list.rows[0].status==.Locked && !quest_pin_artisan(&g),"artisan guide cannot route a locked recipe")
    g.level=1
    list=quest_artisan_progress(&g)
    stock := g.inv
    test_require(list.rows[0].status==.Ready && list.rows[1].status==.Locked && quest_pin_artisan(&g) &&
        g.guide.pin==.Kitchen && g.guide.roadmap_pin.item==.Berry_Tart && g.inv==stock && g.coins==0,
        "artisan route requires stock but not a coin fee and never crafts automatically")
    g.inv[.Berry_Tart]=INV_LIMIT
    list=quest_artisan_progress(&g)
    test_require(list.rows[0].status==.Full && list.craftable==.None,
        "artisan route respects the crafted output stack cap")
}

test_quest_artisan_reserved :: proc() {
    g:=new_game()
    g.level=3
    g.inv[.Sunflower]=1;g.inv[.Egg]=1;g.inv[.Wheat]=1
    npc_update(&g,0)
    quest_accept(&g,0,0)
    advance_day(&g)
    list:=quest_artisan_progress(&g)
    test_require(list.rows[1].status==.Held && list.rows[1].short_item==.Wheat && !quest_pin_artisan(&g),
        "artisan guide does not offer a workshop route that would spend the expiring order's wheat")
    g.inv[.Wheat]=3
    list=quest_artisan_progress(&g)
    test_require(list.rows[1].status==.Ready && list.craftable==.Sunflower_Crunch && quest_pin_artisan(&g),
        "artisan guide allows the workshop again when wheat is genuinely surplus")
    g.level=4
    g.inv[.Moon_Plum]=1
    list=quest_artisan_progress(&g)
    test_require(list.rows[2].status==.Needs_Stock && list.rows[2].short_item==.Pumpkin && list.rows[2].short_count==1,
        "artisan guide reports the precise missing moon preserve ingredient")
}



test_quest_hotbar_hints :: proc() {
    g := new_game()
    target,hint := quest_journal_guide(&g)
    test_require(target==.Field && quest_hotbar_key(&g,.None)==1 &&
        string(hint)=="Wheat seed: press 2, then E at an empty plot.",
        "guide preserves the real starter hands and wheat keys")
    test_require(hotbar_assign(&g,1,.Berry_Seed) && hotbar_assign(&g,6,.Wheat_Seed),"guide custom starter layout fixture")
    target,hint=quest_journal_guide(&g)
    test_require(target==.Field && string(hint)=="Wheat seed: press 7, then E at an empty plot." &&
        string(quest_wheat_help_line(&g))=="Wheat seed: slot 7. Plant it in an empty plot.",
        "starter waypoint and guide display the actual reassigned key")
    test_require(hotbar_assign(&g,3,.Wheat_Seed) && quest_hotbar_key(&g,.Wheat_Seed)==4,
        "guide selects the first usable key when duplicate bindings are present")
    hotbar_assign(&g,3,.Pumpkin_Seed)
    hotbar_assign(&g,6,.Berry)
    target,hint=quest_journal_guide(&g)
    test_require(target==.Field && quest_hotbar_key(&g,.Wheat_Seed)==0 &&
        string(hint)=="Unbound Wheat seed: I opens Bag. Select it, then Enter to equip.",
        "unbound starter seed still gets a real bag equip route")
    g.tool_pin=.Wheat_Seed
    target,hint=quest_journal_guide(&g)
    test_require(target==.Field && string(hint)=="Wheat seed equipped. Walk to an empty plot and press E.",
        "guide recognises wheat equipped straight from the bag")

    g=new_game()
    g.level=3;g.day=8;g.inv[.Sunflower_Seed]=1
    hotbar_assign(&g,8,.Sunflower_Seed)
    target,hint=quest_rare_next(&g,true)
    test_require(target==.Field && string(hint)=="Sunflower seed: press 9, then E at an empty plot.",
        "rare guide also uses live hotbar assignment")
    hotbar_reset(&g)
    target,hint=quest_rare_next(&g,true)
    test_require(target==.Field && string(hint)=="Unbound Sunflower seed: I, PgDn for page 2, select it, then Enter.",
        "rare seed falls back to bag page two after reset")
}




Quest_Profile_Help_Mode :: enum {Main, Named, Demo}

Quest_Profile_Help_Info :: struct {
    mode: Quest_Profile_Help_Mode,
    name: string,
}

quest_profile_help_info :: proc(g: ^Game) -> Quest_Profile_Help_Info {
    name := g.save_profile
    if name=="" do name="main"
    safe := len(name)<=24
    for ch in name {
        if !(('a'<=ch && ch<='z') || ('0'<=ch && ch<='9') || ch=='-') {
            safe=false
            break
        }
    }
    if !safe do name="named farm"
    if g.demo_mode do return {.Demo,name}
    if name=="main" do return {.Main,name}
    return {.Named,name}
}

quest_profile_help_badge :: proc(info: Quest_Profile_Help_Info) -> cstring {
    switch info.mode {
    case .Main: return "Active farm: main (default)"
    case .Named: return fmt.ctprintf("Active farm: %s",info.name)
    case .Demo:
        if info.name!="main" do return fmt.ctprintf("Demo farm: %s (no saving)",info.name)
        return "Demo farm: no progress saved"
    }
    return nil
}

quest_profile_guide_intro :: proc(g: ^Game) -> cstring {
    info := quest_profile_help_info(g)
    switch info.mode {
    case .Main: return "Open this guide whenever needed. It never resets your farm."
    case .Named: return fmt.ctprintf("Profile: %s   |   F10: Farm Profile",info.name)
    case .Demo: return "Demo mode: no farm progress is loaded or saved."
    }
    return nil
}

quest_profile_help_button :: proc(r: rl.Rectangle) -> rl.Rectangle {
    return {r.x+r.width-154,r.y+56,129,28}
}

quest_toggle_profile_help :: proc(g: ^Game) {
    if g.panel!=.Map || !g.guide.show_help || g.guide.show_roadmap do return
    g.guide.show_photo_help=false
    g.guide.show_profile_help = !g.guide.show_profile_help
}

Quest_Profile_Help_Layout :: struct {
    active, launch, preferences, demo: rl.Rectangle,
}

quest_profile_help_layout :: proc(r: rl.Rectangle) -> Quest_Profile_Help_Layout {
    x,w:=r.x+24,r.width-48
    return {
        {x,r.y+96,w,63},
        {x,r.y+173,w,112},
        {x,r.y+299,w,76},
        {x,r.y+389,w,70},
    }
}

quest_profile_help_card :: proc(rect: rl.Rectangle, title: cstring, color := Q_PARCHMENT) {
    rl.DrawRectangleRounded(rect,0.17,6,color)
    quest_text(title,rect.x+14,rect.y+9,19,Q_INK)
}

quest_draw_profile_help :: proc(g: ^Game, r: rl.Rectangle) {
    info := quest_profile_help_info(g)
    l := quest_profile_help_layout(r)
    quest_text("Farm profiles",r.x+24,r.y+21,30,Q_INK)
    quest_text("F10 opens Farm Profile with this farm's stats.",r.x+24,r.y+57,16,Q_MUTED)

    box := l.active
    quest_profile_help_card(box,quest_profile_help_badge(info),Q_READY if info.mode!=.Demo else Q_PARCHMENT)
    note: cstring = "Progress and backups belong to the active farm."
    if info.mode==.Demo do note="This session does not load or save farm progress or backups."
    quest_text(note,box.x+14,box.y+35,15,Q_DARK)

    box=l.launch
    quest_profile_help_card(box,"Choose a farm when launching")
    quest_text("cozy_farm.exe --profile=garden",box.x+14,box.y+34,17,Q_INK)
    quest_text("From source: odin run . -- --profile=garden",box.x+14,box.y+56,15,Q_DARK)
    quest_text("Use 1-24 lowercase letters, digits or hyphens.",box.x+14,box.y+75,15,Q_DARK)
    quest_text("No flag or --profile=main opens the original Main farm.",box.x+14,box.y+94,15,Q_DARK)

    box=l.preferences
    quest_profile_help_card(box,"One set of preferences, separate farms")
    quest_text("Each named farm keeps independent progress and backups.",box.x+14,box.y+35,15,Q_DARK)
    quest_text("F4 options, including hotbar bindings, are shared.",box.x+14,box.y+54,15,Q_DARK)

    box=l.demo
    quest_profile_help_card(box,"Try a demo without touching your farm")
    quest_text("cozy_farm.exe --demo",box.x+14,box.y+34,16,Q_INK)
    quest_text("Demo never reads or writes farm progress, even with a profile.",box.x+14,box.y+53,15,Q_DARK)
    quest_text("P / RB  Field Guide    F10  Farm Profile    Esc / B  Close",r.x+24,r.y+493,15,Q_MUTED)
}

test_quest_profile_help_models :: proc() {
    g:=new_game()
    info:=quest_profile_help_info(&g)
    test_require(info.mode==.Main && info.name=="main" &&
        string(quest_profile_help_badge(info))=="Active farm: main (default)",
        "profile guide labels default progress as Main")
    g.save_profile="main"
    info=quest_profile_help_info(&g)
    test_require(info.mode==.Main && info.name=="main","profile guide treats explicit main as the original farm")
    g.save_profile="orchard-27"
    info=quest_profile_help_info(&g)
    test_require(info.mode==.Named && info.name=="orchard-27" &&
        string(quest_profile_guide_intro(&g))=="Profile: orchard-27   |   F10: Farm Profile",
        "profile guide displays the named farm and read-only summary shortcut")
    g.demo_mode=true
    info=quest_profile_help_info(&g)
    test_require(info.mode==.Demo && info.name=="orchard-27" &&
        string(quest_profile_help_badge(info))=="Demo farm: orchard-27 (no saving)",
        "profile guide never promises progress writes for a named demo")
    g.demo_mode=false
    g.save_profile="../odd"
    info=quest_profile_help_info(&g)
    test_require(info.mode==.Named && info.name=="named farm","profile guide never displays an unsafe path as a name")
}

test_quest_profile_help_layout :: proc() {
    r:=rl.Rectangle{20,35,920,530}
    l:=quest_profile_help_layout(r)
    toggle:=quest_profile_help_button(r)
    test_require(toggle.x+toggle.width<r.x+r.width && l.active.y>toggle.y+toggle.height &&
        l.launch.y>l.active.y+l.active.height && l.preferences.y>l.launch.y+l.launch.height &&
        l.demo.y>l.preferences.y+l.preferences.height && l.demo.y+l.demo.height<r.y+493,
        "profile help cards and controls fit separately in the 960x600 guide")
    g:=new_game()
    g.save_profile="orchard"
    before:=g.inv
    quest_open_help(&g)
    quest_toggle_profile_help(&g)
    test_require(g.guide.show_profile_help && g.panel==.Map && g.save_profile=="orchard" && g.inv==before,
        "profile help navigation only changes runtime guide UI")
    quest_open_map(&g)
    test_require(!g.guide.show_profile_help && !g.guide.show_help && g.save_profile=="orchard",
        "opening the map leaves the current save profile unchanged")
}



Quest_Photo_Tip :: struct {title, keys, note: cstring}

QUEST_PHOTO_TIPS :: [4]Quest_Photo_Tip{
    {"Frame a subject","Tab / RB: cycle subjects.","Choose a farm landmark to frame."},
    {"Preview light and weather","T / LB: light  |  Y / X: weather","Visual only: real weather, day and crops unchanged."},
    {"Take a picture","F2 / A: take a screenshot.","The PNG stays on this computer."},
    {"Return to play","O / Esc / B: exit Studio.","Go back to the same farm state."},
}

quest_guide_compact_intro :: proc(g: ^Game) -> cstring {
    info := quest_profile_help_info(g)
    if info.mode==.Named do return fmt.ctprintf("Farm: %s",info.name)
    if info.mode==.Demo do return "Demo: progress is not saved."
    return "Open anytime. This guide never resets your farm."
}

quest_photo_help_button :: proc(r: rl.Rectangle) -> rl.Rectangle {
    return {r.x+r.width-290,r.y+56,127,28}
}

quest_photo_help_rect :: proc(r: rl.Rectangle, i: int) -> rl.Rectangle {
    w := (r.width-62)/2
    return {r.x+24+f32(i%2)*(w+14),r.y+186+f32(i/2)*94,w,82}
}

quest_toggle_photo_help :: proc(g: ^Game) {
    if g.panel!=.Map || !g.guide.show_help || g.guide.show_roadmap || g.guide.show_profile_help do return
    g.guide.show_photo_help = !g.guide.show_photo_help
}

quest_draw_photo_help :: proc(r: rl.Rectangle) {
    quest_text("Photo Studio tips",r.x+24,r.y+21,30,Q_INK)
    quest_text("Optional camera controls. Nothing to set up.",r.x+24,r.y+57,16,Q_MUTED)
    box := rl.Rectangle{r.x+24,r.y+96,r.width-48,70}
    rl.DrawRectangleRounded(box,0.17,6,Q_READY)
    quest_text("O opens Photo Studio from play",box.x+14,box.y+11,21,Q_INK)
    quest_text("Frame a picture without moving your farmer.",box.x+14,box.y+43,16,Q_DARK)
    for tip,i in QUEST_PHOTO_TIPS {
        card := quest_photo_help_rect(r,i)
        rl.DrawRectangleRounded(card,0.19,6,Q_PARCHMENT)
        quest_text(tip.title,card.x+13,card.y+8,18,Q_INK)
        quest_text(tip.keys,card.x+13,card.y+31,16,Q_DARK)
        quest_text(tip.note,card.x+13,card.y+55,15,Q_MUTED)
    }
    quest_text("V opens the separate Vietnamese Guide.",r.x+24,r.y+397,16,Q_MUTED)
    quest_text("Tab / RT: Field Guide    Esc / B: Close",r.x+24,r.y+492,15,Q_MUTED)
}

test_quest_photo_help :: proc() {
    g:=new_game()
    g.day=4;g.clock=171;g.save_profile="garden"
    before_inv:=g.inv
    quest_toggle_photo_help(&g)
    test_require(!g.guide.show_photo_help && g.panel==.None,"photo tips never start Studio in play")
    quest_open_help(&g)
    quest_toggle_photo_help(&g)
    test_require(g.guide.show_photo_help && g.panel==.Map && g.day==4 && g.clock==171 &&
        g.inv==before_inv && g.save_profile=="garden","photo tips navigation leaves farm time, stock and profile unchanged")
    quest_toggle_profile_help(&g)
    test_require(g.guide.show_profile_help && !g.guide.show_photo_help,"Profile and Photo tips remain separate Guide pages")
    quest_open_map(&g)
    test_require(!g.guide.show_photo_help && !g.guide.show_help,"returning to map closes only the Guide view")

    r:=rl.Rectangle{20,35,920,530}
    photo,profiles:=quest_photo_help_button(r),quest_profile_help_button(r)
    a,b,c,d:=quest_photo_help_rect(r,0),quest_photo_help_rect(r,1),quest_photo_help_rect(r,2),quest_photo_help_rect(r,3)
    test_require(photo.x+photo.width<profiles.x && a.x+a.width<b.x && a.y+a.height<c.y &&
        c.x+c.width<d.x && d.x+d.width<r.x+r.width && d.y+d.height<r.y+397,
        "photo help controls and cards fit independently at 960x600")
    tips:=QUEST_PHOTO_TIPS
    test_require(string(tips[0].keys)=="Tab / RB: cycle subjects." && string(tips[1].keys)=="T / LB: light  |  Y / X: weather" &&
        string(tips[2].keys)=="F2 / A: take a screenshot." && string(tips[3].keys)=="O / Esc / B: exit Studio.",
        "photo help explains subject, preview, local capture and exit controls")
    test_studio_weather_help()
}

test_studio_weather_help :: proc() {
    tips:=QUEST_PHOTO_TIPS
    t:=tips[1]
    test_require(string(t.title)=="Preview light and weather" &&
        string(t.keys)=="T / LB: light  |  Y / X: weather" &&
        string(t.note)=="Visual only: real weather, day and crops unchanged." &&
        len(string(t.title))<=28 && len(string(t.keys))<=35 && len(string(t.note))<=52,
        "Studio keys and render-only weather safety fit the existing Photo tips card")
}



test_quest_walking_help :: proc() {
    test_require(string(quest_walk_toggle_help(false))=="In play: N toggles walking line." &&
        string(quest_walk_toggle_help(true))=="In play: LB + X toggles walking line.",
        "map explains the real keyboard and controller walking-line toggles")
    test_require(len(string(quest_walk_guide_help(false)))<=52 &&
        len(string(quest_walk_guide_help(true)))<=52,
        "walking-line hint occupies one existing guide row")
    g:=new_game()
    point,_,active:=quest_waypoint_target(&g)
    test_require(!active,"walking-line help does not imply a target without a pin")
    g.guide.pin=.Market
    point,_,active=quest_waypoint_target(&g)
    test_require(active && point==GATE_FARM,"existing pin resolution uses the Farm gate for a Town destination")
    g.area=.Town
    point,_,active=quest_waypoint_target(&g)
    test_require(active && point==STALL_POS[3],"existing pin resolution reaches the Market after crossing the gate")
}



