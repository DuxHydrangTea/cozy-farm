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
    keyboard, show_help: bool,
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
        for p,i in g.plots {
            if i >= plot_capacity(g.level) do break
            if p.crop != .None && p.growth >= 1 do return .Farm, plot_pos(i)
        }
        for p,i in g.plots {
            if i >= plot_capacity(g.level) do break
            if p.crop == .None do return .Farm, plot_pos(i)
        }
        return .Farm, plot_pos(0)
    case .Bed: return .Farm, BED_POS
    case .Pens:
        for a in g.animals {
            if a.kind != .None && a.kind != .Bee && a.progress >= 1 do return .Farm, pen_pos(a.kind)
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
    if area == g.area do return point, quest_waypoint_label(pin), true
    if g.area == .Farm do return GATE_FARM, quest_waypoint_label(.Farm_Gate), true
    return GATE_TOWN, quest_waypoint_label(.Town_Gate), true
}

quest_open_map :: proc(g: ^Game) {
    g.panel, g.guide.show_help = .Map, false
}

quest_open_help :: proc(g: ^Game) {
    g.panel, g.guide.show_help = .Map, true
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
            if today_only && q.deadline != g.day do continue
            if q.status == .Active && q.deadline >= g.day && q.deadline < due && has(g,q.item,q.qty) {
                best = .Mira if who == 0 else .Theo
                due = q.deadline
            }
        }
    }
    return best
}

quest_due_today :: proc(g: ^Game) -> (due: int, ready: int) {
    candidates: [len(g.quests.records)*len(g.quests.records[0])]Quest_Record
    count := 0
    for board in g.quests.records {
        for q in board {
            if q.status != .Active || q.deadline != g.day do continue
            due += 1
            if q.qty<=0 || !has(g,q.item,q.qty) do continue

            // Smallest requests first gives the maximum number payable from shared stock.
            index := count
            for index>0 && q.qty<candidates[index-1].qty {
                candidates[index]=candidates[index-1]
                index-=1
            }
            candidates[index]=q
            count+=1
        }
    }
    stock := g.inv
    for q in candidates[:count] {
        if stock[q.item] < q.qty do continue
        stock[q.item] -= q.qty
        ready += 1
    }
    return
}

QUEST_DUSK_NOTICE :: f32(45)
QUEST_RARE_CROPS :: [3]Crop{.Snow_Turnip,.Sunflower,.Moon_Plum}

quest_rare_next :: proc(g: ^Game, has_empty_plot: bool) -> (Quest_Waypoint, cstring) {
    if !has_empty_plot || g.clock >= DUSK-QUEST_DUSK_NOTICE do return .None,nil
    for crop in QUEST_RARE_CROPS {
        if !can_plant_crop(crop,g.day,g.level) do continue
        seed := crop_seed(crop)
        if has(g,seed,1) {
            if selected_item(g) == seed do return .Field,"Rare seed equipped. Plant it in an open plot."
            return .Field,"Rare seed on hand. Open I, use PgDn, select the seed, then Enter."
        }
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
    if night(g.clock) {
        if quest_ready_neighbor(g,true) != .None {
            return .Bed,"Bed starts tomorrow. Deliver today's ready order before you sleep."
        }
        return .Bed,"Daylight is over. Use the Farm bed to begin a new day."
    }
    ready := quest_ready_neighbor(g)
    if ready != .None do return ready,"A delivery is ready. Find its owner in the town plaza."
    any_crop, empty_plot := false,false
    for p, i in g.plots {
        if i >= plot_capacity(g.level) do break
        if p.crop == .None {empty_plot=true;continue}
        if p.growth >= 1 do return .Field,"Walk to a ripe plot and press E or click to harvest."
        any_crop = true
    }
    for a in g.animals {
        if a.kind == .None do continue
        if a.progress >= 1 do return (.Hive if a.kind == .Bee else .Pens),"Collect a ready product from your animals."
    }
    if g.area == .Farm && g.clock >= DUSK-QUEST_DUSK_NOTICE && any_crop {
        return .Field,"Dusk is close. Growth pauses at night; you can rest after dusk."
    }
    rare_pin,rare_hint := quest_rare_next(g,empty_plot)
    if rare_pin != .None do return rare_pin,rare_hint
    chicken_pin,chicken_hint := quest_chicken_guide(g)
    if chicken_pin != .None do return chicken_pin,chicken_hint
    if g.area == .Town && g.inv[.Wheat]>0 do return .Market,"Sell spare Wheat at Market. Save some to feed livestock."
    if g.level == 0 && g.inv[.Wheat_Seed]>0 && !any_crop do return .Field,"Select 2 for Wheat seed. Walk to the Field and press E at a plot."
    if g.level == 0 && any_crop do return .Field,"Crops grow in daylight. Check a plot's progress while you wait."
    if g.level == 0 && g.inv[.Wheat]>0 do return .Market,"Take spare Wheat to the Market through the east gate."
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
        quest_text("Start" if pad_ready() else "F1  Help",x+12,y+7,16,Q_CREAM)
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

quest_accept :: proc(g: ^Game, npc, slot: int) -> bool {
    if npc < 0 || npc >= len(QUEST_NPCS) || slot < 0 || slot >= len(g.quests.records[npc]) do return false
    q := &g.quests.records[npc][slot]
    if q.status != .Offered || q.offer_day != g.day do return false
    q.status, q.deadline = .Active, g.day + 1
    tell(g, "Delivery accepted. Check M for the deadline.")
    return true
}

quest_deliver :: proc(g: ^Game, npc, slot: int) -> bool {
    if npc < 0 || npc >= len(QUEST_NPCS) || slot < 0 || slot >= len(g.quests.records[npc]) do return false
    q := &g.quests.records[npc][slot]
    if q.status != .Active || g.day > q.deadline || g.coins > Q_COINS_MAX - q.reward do return false
    if !spend(g, q.item, q.qty) do return false
    g.coins += q.reward
    q.status, q.closed_day = .Complete, g.day
    tell(g, "Delivery complete. Thank you, neighbor!")
    return true
}

npc_position :: proc(g: ^Game, index: int) -> rl.Vector2 {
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

npc_open :: proc(g: ^Game, index: int) {
    if g.area == .Town && index >= 0 && index < len(QUEST_NPCS) {
        g.npc_selected, g.panel = index, .NPC
        g.guide.quest_slot = 0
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
        if q.status == .Active && q.deadline >= g.day && has(g, q.item, q.qty) do ready = true
        if q.status == .Offered do offered = true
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

npc_world_draw :: proc(g: ^Game, elapsed: f32) {
    if g.area != .Town do return
    merchants := [5]rl.Color{Q_GREEN, Q_GOLD, Q_RED, Q_GREEN, Q_GOLD}

    stalls := STALL_POS
    for tint, i in merchants {
        p := stalls[i]
        quest_actor({p.x+68, p.y+45}, tint, 0)
    }
    for person, i in QUEST_NPCS {
        p := npc_position(g, i)
        quest_actor(p, person.tint, -2 - 2*math.sin(elapsed*8 + f32(i)))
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
    if slot < 0 || slot >= len(g.quests.records[npc]) do return
    q := g.quests.records[npc][slot]
    if q.status == .Offered {
        quest_accept(g,npc,slot)
    } else if q.status == .Active && has(g,q.item,q.qty) {
        quest_deliver(g,npc,slot)
    }
}

quest_map_keys :: proc(g: ^Game) {
    if rl.IsKeyPressed(.H) || pad_press(.LEFT_TRIGGER_1) {g.guide.show_help = !g.guide.show_help; return}
    if g.guide.show_help do return
    if rl.IsKeyPressed(.C) {g.guide.pin = .None; return}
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
    }
}

quest_map_click :: proc(g: ^Game, r: rl.Rectangle, mouse: rl.Vector2) {
    if rl.CheckCollisionPointRec(mouse,quest_guide_tab_rect(r)) {
        g.guide.show_help = !g.guide.show_help
        return
    }
    if g.guide.show_help do return
    if rl.CheckCollisionPointRec(mouse,quest_suggest_rect(r)) {
        g.guide.pin,_ = quest_journal_guide(g)
        g.guide.focus,g.guide.keyboard = g.guide.pin,false
        return
    }
    pin := quest_map_pick(g,quest_map_views(r),mouse)
    if pin != .None {
        g.guide.pin = .None if g.guide.pin == pin else pin
        g.guide.focus,g.guide.keyboard = pin,false
    }
}

npc_panel_update :: proc(g: ^Game) {
    is_map := g.panel == .Map
    r := quest_panel_rect(is_map)
    if is_map do quest_map_keys(g)
    if !is_map {
        i := g.npc_selected
        if i >= 0 && i < len(QUEST_NPCS) {
            if ui_up() || ui_down() || rl.IsKeyPressed(.TAB) {
                g.guide.quest_slot = 1-clamp(g.guide.quest_slot,0,1)
                g.guide.keyboard = true
            }
            if ui_accept() do quest_action(g,i,g.guide.quest_slot)
        }
    }
    if !rl.IsMouseButtonPressed(.LEFT) do return
    mouse := rl.GetMousePosition()
    if rl.CheckCollisionPointRec(mouse,quest_close_rect(r)) {
        g.panel,g.npc_selected,g.guide.show_help = .None,-1,false
        return
    }
    if is_map {quest_map_click(g,r,mouse); return}
    i := g.npc_selected
    if i < 0 || i >= len(QUEST_NPCS) do return
    for slot in 0..<len(g.quests.records[i]) {
        if !rl.CheckCollisionPointRec(mouse,quest_button_rect(r,slot)) do continue
        g.guide.quest_slot,g.guide.keyboard = slot,false
        quest_action(g,i,slot)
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
        status_fill := Q_PARCHMENT
        if q.status == .Active && q.deadline >= g.day && has(g,q.item,q.qty) do status_fill = Q_READY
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
            count := g.inv[q.item]
            quest_draw_active_line(g,q,r.x+36,y+43)
            quest_button(quest_button_rect(r,slot),"Deliver",count>=q.qty && g.day<=q.deadline)
        } else {
            quest_text(quest_status_label(q.status), r.x+36,y+43,16,Q_MUTED)
            if q.status == .Offered do quest_button(quest_button_rect(r,slot),"Accept")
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

quest_map_mark :: proc(g: ^Game, r: rl.Rectangle, mark: Quest_Waypoint, p: rl.Vector2) {
    q := quest_map_point(r,p)
    pin := g.guide.pin == mark
    focus := g.guide.keyboard && g.guide.focus == mark
    label := quest_waypoint_label(mark)
    dot := Q_GREEN
    if mark == .Farm_Gate || mark == .Town_Gate do dot = Q_GOLD
    if mark == .Mira do dot = QUEST_NPCS[0].tint
    if mark == .Theo do dot = QUEST_NPCS[1].tint
    if pin || focus {
        rl.DrawCircle(c.int(q.x),c.int(q.y),9, Q_DARK if pin else Q_MUTED)
        rl.DrawCircle(c.int(q.x),c.int(q.y),7,Q_GOLD)
    } else {
        rl.DrawCircle(c.int(q.x),c.int(q.y),5,Q_INK)
    }
    rl.DrawCircle(c.int(q.x),c.int(q.y),4,dot)
    w := f32(rl.MeasureText(label, 14))
    x := clamp(q.x-w/2,r.x+4,r.x+r.width-w-4)
    quest_text(label,x,q.y+9,14,Q_DARK)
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
    quest_text("FARM",farm.x+11,farm.y+10,15,Q_INK)
    quest_text("SHOP TOWN",town.x+11,town.y+10,15,Q_INK)
    for i in 1..=int(Quest_Waypoint.Theo) {
        mark := Quest_Waypoint(i)
        area, point := quest_landmark(g,mark)
        quest_map_mark(g,views[int(area)],mark,point)
    }
    p := quest_map_point(views[int(g.area)],g.player)
    rl.DrawCircle(c.int(p.x),c.int(p.y),6,Q_RED)
    rl.DrawCircle(c.int(p.x),c.int(p.y),2,Q_CREAM)
}

quest_draw_route_bar :: proc(g: ^Game, r: rl.Rectangle) {
    box := rl.Rectangle{r.x+24,r.y+234,r.width-48,32}
    rl.DrawRectangleRounded(box,0.36,6,Q_DARK)
    _, leg, active := quest_waypoint_target(g)
    if !active {
        quest_text("No pin. Click a map dot or choose the suggested next step.",box.x+11,box.y+8,15,Q_CREAM)
        return
    }
    final := quest_waypoint_label(g.guide.pin)
    if string(leg) != string(final) {
        quest_textf(box.x+11,box.y+8,15,Q_CREAM,"Pinned: %s  |  Take the %s first.",string(final),string(leg))
    } else {
        quest_textf(box.x+11,box.y+8,15,Q_CREAM,"Pinned: %s  |  Follow the direction marker.",string(final))
    }
    quest_text("C  Clear pin",box.x+box.width-102,box.y+8,15,Q_GOLD)
}

quest_forecast_line :: proc(buf: []byte, day: int, clock: f32) -> string {
    phase := "Daylight"
    if night(clock) {
        phase = "Night"
    } else if clock >= DUSK-QUEST_DUSK_NOTICE {
        phase = "Dusk soon"
    }
    return fmt.bprintf(buf,"Today: %s  |  Tomorrow: %s  |  %s",
        string(weather_name(day)),string(weather_name(day+1)),phase)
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

quest_draw_journal :: proc(g: ^Game, r: rl.Rectangle) {
    quest_text("Map & journal",r.x+24,r.y+21,30,Q_INK)
    quest_draw_forecast(g,r)
    quest_text("Red dot: you. Click a landmark to pin it, or use arrows and Enter.",r.x+24,r.y+55,16,Q_MUTED)
    quest_draw_map(g,r)
    quest_draw_route_bar(g,r)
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
                    quest_draw_active_line(g,q,x+10,y+31)
                } else {
                    quest_text(quest_status_label(q.status),x+10,y+32,14,Q_MUTED)
                }
            }
        }
    }
    quest_draw_starter_hint(g,r)
    quest_text("Arrows/Tab  Focus    Enter  Pin    C  Clear    H  Help    Esc  Close",r.x+24,r.y+490,16,Q_MUTED)
}

npc_panel_draw :: proc(g: ^Game) {
    if g.panel != .NPC && g.panel != .Map do return
    r := quest_panel_rect(g.panel == .Map)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{43,58,46,125})
    rl.DrawRectangleRounded({r.x,r.y+5,r.width,r.height},0.07,7,Q_DARK)
    rl.DrawRectangleRounded(r,0.07,7,Q_CREAM)
    if g.panel == .Map {
        if g.guide.show_help {
            quest_draw_help(g,r)
            quest_button(quest_guide_tab_rect(r),"Map")
        } else {
            quest_draw_journal(g,r)
            quest_button(quest_guide_tab_rect(r),"Help")
        }
    } else {
        quest_draw_conversation(g,r)
    }
    quest_button(quest_close_rect(r),"X")
}


quest_draw_starter_hint :: proc(g: ^Game, r: rl.Rectangle) {
    pin, hint := quest_journal_guide(g)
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
    quest_text("Open this guide whenever needed. It never resets your farm.",r.x+24,r.y+57,16,Q_MUTED)
    rows := [8]Quest_Help_Row{
        {"Move and interact","WASD / arrows to move; E or click nearby."},
        {"Open your bag","I opens inventory; 1-9 or wheel pick a tool."},
        {"Raise a crop","Pick seed, plant in a plot, then harvest when ripe."},
        {"Feed livestock","At a pen, choose produce grown on your farm."},
        {"Sleep in the Farm bed","If warned: E again or Confirm. Esc/B cancels."},
        {"Earn and expand","Sell at Market; visit Tools to expand the farm."},
        {"Find a neighbor","Use M to pin a stall or a wandering townsfolk."},
        {"Save progress","F5 saves; progress is also saved when you sleep."},
    }
    w := (r.width-62)/2
    for row,i in rows {
        x,y := r.x+24+f32(i%2)*(w+14),r.y+91+f32(i/2)*60
        rl.DrawRectangleRounded({x,y,w,53},0.21,6,Q_PARCHMENT)
        quest_text(row.title,x+12,y+8,18,Q_INK)
        quest_text(row.note,x+12,y+31,15,Q_MUTED)
    }
    quest_draw_rare_help(g,r)
    _,hint := quest_journal_guide(g)
    rl.DrawRectangleRounded({r.x+24,r.y+414,r.width-48,46},0.28,6,Q_DARK)
    quest_text(hint,r.x+38,r.y+429,16,Q_CREAM)
    quest_text("H  Back to map    Esc  Close",r.x+24,r.y+491,16,Q_MUTED)
}

quest_draw_rare_help :: proc(g: ^Game, r: rl.Rectangle) {
    quest_text("Rare seeds   |   I, PgDn for page 2, select a seed, then Enter to equip.",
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
    count := g.inv[q.item]
    if g.day > q.deadline {
        quest_text("Deadline passed",x,y,15,Q_RED)
    } else if count >= q.qty && g.day == q.deadline {
        quest_text("Ready to deliver  |  Due tonight",x,y,15,Q_DARK)
    } else if count >= q.qty {
        quest_textf(x,y,15,Q_DARK,"Ready to deliver  |  Ends day %d",q.deadline)
    } else if g.day == q.deadline {
        quest_textf(x,y,15,Q_RED,"In bag: %d/%d  |  Due tonight",count,q.qty)
    } else {
        quest_textf(x,y,15,Q_MUTED,"In bag: %d/%d  |  Ends day %d",count,q.qty,q.deadline)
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
    test_require(suggested == .Bed && g.quests == before && g.day == 24,
        "night guide recommends bed even with a due order without changing the quest or day")
    g.guide.pin = suggested
    g.area = .Town
    point,label,ok := quest_waypoint_target(&g)
    test_require(ok && point == GATE_TOWN && string(label) == "West gate","night guide routes home through the town gate")
    g.area = .Farm
    point,label,ok = quest_waypoint_target(&g)
    test_require(ok && point == BED_POS && string(label) == "Bed","night guide retargets the actual farmhouse bed")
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









