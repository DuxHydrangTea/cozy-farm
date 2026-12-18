package cozy_farm_runtime

import rl "vendor:raylib"
import "core:math"
import "core:c"

Beast :: enum { None, Chicken, Duck, Cow, Sheep, Bee }
Animal :: struct {
    kind: Beast,
    feed: f32,      // Remaining daylight work from this ration.
    progress: f32,  // One completed product is held at exactly 1.
}
Beast_Rule :: struct {
    label: cstring,
    product, food, backup_food: Item,
    seconds: f32,
    unlock_level: int,
}
@(rodata) BEAST_RULES := [Beast]Beast_Rule{
    .None    = {},
    .Chicken = {"Chicken", .Egg,      .Wheat,   .Berry,   64,  0},
    .Duck    = {"Duck",    .Duck_Egg, .Melon,   .Berry,   76,  1},
    .Cow     = {"Cow",     .Milk,     .Wheat,   .Pumpkin, 92,  2},
    .Sheep   = {"Sheep",   .Wool,     .Pumpkin, .Melon,   108, 3},
    .Bee     = {"Bee",     .Honey,    .Berry,   .Melon,   85,  4},
}

beast_name :: proc(beast: Beast) -> cstring { return BEAST_RULES[beast].label }
beast_unlock :: proc(beast: Beast) -> int { return BEAST_RULES[beast].unlock_level }
beast_product :: proc(beast: Beast) -> Item { return BEAST_RULES[beast].product }
beast_feed_seconds :: proc(beast: Beast) -> f32 { return BEAST_RULES[beast].seconds }

beast_count :: proc(g: ^Game, beast: Beast) -> int {
    count := 0
    for a in g.animals {
        if a.kind == beast do count += 1
    }
    return count
}

beast_capacity :: proc(level: int) -> int { return min(2 + clamp(level, 0, 4), 5) }

animal_can_add :: proc(g: ^Game, beast: Beast) -> bool {
    if beast == .None || g.level < beast_unlock(beast) do return false
    return beast_count(g, beast) < beast_capacity(g.level) && beast_count(g, .None) > 0
}

add_animal :: proc(g: ^Game, beast: Beast) -> bool {
    if !animal_can_add(g, beast) do return false
    for &a in g.animals {
        if a.kind == .None {
            a = {kind = beast}
            g.animal_roster_revision+=1
            return true
        }
    }
    return false
}

// Old saves can contain a nearly complete, already paid ration with no work left.
animal_paid_residue :: proc(a: Animal) -> bool {
    return a.feed<=0 && a.progress>0.999 && a.progress<1
}
animal_ration_pending :: proc(a: Animal) -> bool {
    return a.progress<1 && (a.feed>0 || animal_paid_residue(a))
}

update_animals :: proc(g: ^Game, dt: f32) {
    daylight := grow_daylight_dt(g, dt)
    if daylight>0 {advance_rations(g,f64(daylight))}
}

advance_rations :: proc(g:^Game,daylight:f64) {
    for &a,i in g.animals {
        track:=&g.timing.rations[i]
        if a.kind==.None || a.progress>=1 {track^={};continue}
        if a.feed<=0 {
            track^={}
            // Recover the fully paid but just-shy-of-ready state from older saves.
            if animal_paid_residue(a) {a.progress=1}
            continue
        }
        if track.kind!=a.kind || track.progress!=a.progress {track^={kind=a.kind}}
        feed:=max(0,timing_exact(&track.sample,a.feed)-daylight)
        a.feed=timing_publish(&track.sample,feed)
        // The ration is the sole progress clock. Keep legacy paid progress as the floor.
        a.progress=max(a.progress,f32(1-feed/f64(beast_feed_seconds(a.kind))))
        if a.feed<=0 || a.progress>=1 {
            a.progress=1
            a.feed=0
            track^={}
        } else {track.progress=a.progress}
    }
}

collect_animal :: proc(g: ^Game, a: ^Animal) {
    product := beast_product(a.kind)
    if !give(g, product, 1) {
        tell(g, "No bag space. The product will wait.")
        return
    }
    if !give(g, .Fertilizer, 1) {
        // Treat the paired reward as one transaction. Never duplicate a product.
        spend(g, product, 1)
        tell(g, "Make room for the product and fertilizer.")
        return
    }
    a.progress = 0
    a.feed = 0
    tell(g, "Collected one product and one fertilizer.")
}

feed_crop :: proc(item:Item)->bool {
    return produce_crop(item)!=.None
}

animal_food_choices :: proc(beast: Beast, choice: Item) -> [6]Item {
    if beast == .None do return {}
    preferred := BEAST_RULES[beast].food
    backup := BEAST_RULES[beast].backup_food
    sunflower := beast == .Chicken || beast == .Duck || beast == .Bee
    plum := beast == .Sheep || beast == .Bee
    if feed_crop(choice) {
        good := choice == preferred || choice == backup || choice == .Wheat || choice == .Snow_Turnip ||
            (choice == .Sunflower && sunflower) || (choice == .Moon_Plum && plum)
        if !good do return {}
        return {choice,.None,.None,.None,.None,.None}
    }
    // Automatic feeding spends common crops before rare ones. Explicit bag selection can override.
    return {.Wheat, .None if preferred == .Wheat else preferred, backup, .Snow_Turnip,
        .Sunflower if sunflower else .None, .Moon_Plum if plum else .None}
}

animal_alternate_hint :: proc(beast: Beast) -> cstring {
    if beast == .None do return "Wheat or snow turnip"
    rule := BEAST_RULES[beast]
    extra := rule.backup_food if rule.food == .Wheat else rule.food
    return rl.TextFormat("Try wheat, snow turnip, or %s", item_name(extra))
}

animal_ready_order_reserve :: proc(g:^Game,choice:Item)->(item:Item,amount:int) {
    if feed_crop(choice) {return}
    order:=order_offer(g)
    if order.status==.Ready {return order.item,order.amount}
    return
}

animal_food :: proc(g: ^Game, beast: Beast, choice: Item) -> Item {
    foods := animal_food_choices(beast,choice)
    reserved,held:=animal_ready_order_reserve(g,choice)
    for item in foods {
        if item==.None {continue}
        limit:=held if item==reserved else 0
        if g.inv[item]>limit {return item}
    }
    // No substitute food: using the order crop remains possible.
    if reserved!=.None {
        for item in foods {if item==reserved && g.inv[item]>0 {return item}}
    }
    return .None
}

favorite_ration :: proc(beast:Beast,choice:Item)->bool {
    return beast!=.None && choice!=.None && choice!=.Wheat && choice==BEAST_RULES[beast].food
}

FAVORITE_RATION_RATE :: f32(0.85)

reserve_ration :: proc(a: ^Animal, choice:=Item.None) {
    base:=beast_feed_seconds(a.kind)
    a.feed = (1-a.progress) * base
    if favorite_ration(a.kind,choice) {
        a.feed*=FAVORITE_RATION_RATE
        // Credit the saved work immediately; the usual single clock then
        // resumes across dusk and reload without a new save field.
        a.progress=min(0.99999994,1-a.feed/base)
    }
}

feed_animal :: proc(g: ^Game, a: ^Animal, choice: Item) {
    item := animal_food(g, a.kind, choice)
    if item == .None || !spend(g, item, 1) {
        if feed_crop(choice) {
            tell(g, "Selected crop unavailable or unsuitable. Try wheat.")
        } else {
            tell(g, "No suitable feed. Wheat feeds every animal.")
        }
        return
    }
    reserve_ration(a,choice)
    if favorite_ration(a.kind,choice) {
        tell(g,"Thức ăn ưa thích: giảm 15% thời gian còn lại." if g.vi_ui else "Favorite feed: 15% less remaining work.")
    } else {tell(g, "Fed one animal. Check again after some daylight.")}
}

animal_activity :: proc(g: ^Game, beast: Beast) -> (ready, hungry: ^Animal, busy: bool) {
    for &a in g.animals {
        if a.kind != beast do continue
        if a.progress >= 1 do return &a, hungry, busy
        if animal_ration_pending(a) {
            busy = true
        } else if hungry == nil {
            hungry = &a
        }
    }
    return
}

Pen_Batch_Action :: enum { None, Feed, Collect }
Pen_Batch :: struct {
    action: Pen_Batch_Action,
    slots: [20]int,
    count: int,
    costs: [Item]int,
    enough: bool,
}

pen_batch_plan :: proc(g: ^Game, beast: Beast, choice: Item) -> (p: Pen_Batch) {
    hungry: [20]int
    hungry_count := 0
    for a, i in g.animals {
        if a.kind != beast do continue
        if a.progress >= 1 {
            p.slots[p.count] = i
            p.count += 1
        } else if !animal_ration_pending(a) {
            hungry[hungry_count] = i
            hungry_count += 1
        }
    }
    if p.count > 0 {
        p.action = .Collect
        product := beast_product(beast)
        p.enough = p.count <= INV_LIMIT - g.inv[product] && p.count <= INV_LIMIT - g.inv[.Fertilizer]
        return
    }
    if hungry_count <= 0 do return
    p.action, p.count, p.slots = .Feed, hungry_count, hungry
    remaining := hungry_count
    choices := animal_food_choices(beast,choice)
    reserved,held:=animal_ready_order_reserve(g,choice)
    for item in choices {
        if item == .None || remaining <= 0 do continue
        limit:=held if item==reserved else 0
        count := min(remaining,max(0,g.inv[item]-limit-p.costs[item]))
        p.costs[item] += count
        remaining -= count
    }
    if reserved!=.None && remaining>0 {
        for item in choices {
            if item!=reserved {continue}
            count:=min(remaining,max(0,g.inv[item]-p.costs[item]))
            p.costs[item]+=count
            remaining-=count
            break
        }
    }
    p.enough = remaining == 0
    return
}

pen_apply_batch :: proc(g: ^Game, beast: Beast, choice: Item) -> bool {
    plan := pen_batch_plan(g,beast,choice)
    if plan.count < 2 do return false
    if !plan.enough {
        if plan.action == .Collect {
            tell(g, "Not enough bag space for all produce and fertilizer. Use E for one.")
        } else {
            tell(g, "Not enough suitable food for the pen. Use E for one animal.")
        }
        return true
    }
    if plan.action == .Collect {
        give(g,beast_product(beast),plan.count)
        give(g,.Fertilizer,plan.count)
        for i in plan.slots[:plan.count] {
            g.animals[i].progress = 0
            g.animals[i].feed = 0
        }
        tell(g, "Collected all the ready produce and fertilizer here.")
    } else {
        for n, item in plan.costs {
            if n > 0 do spend(g,item,n)
        }
        for i in plan.slots[:plan.count] { reserve_ration(&g.animals[i],choice) }
        if favorite_ration(beast,choice) {
            tell(g,"Cả chuồng ăn món ưa thích: giảm 15% thời gian." if g.vi_ui else "Favorite feed for the pen: 15% less remaining work.")
        } else {tell(g, "Fed the hungry animals in this enclosure.")}
    }
    return true
}

farm_animals :: proc(g: ^Game, beast: Beast, choice := Item.None, batch := false) {
    if beast == .None || g.level < beast_unlock(beast) {
        tell(g, "Upgrade the farm to open this enclosure.")
        return
    }
    if batch && pen_apply_batch(g,beast,choice) do return
    ready, hungry, busy := animal_activity(g, beast)
    if ready != nil {
        collect_animal(g, ready)
    } else if hungry != nil {
        feed_animal(g, hungry, choice)
    } else if busy {
        if !batch && farm_ration_topup(g,beast,choice) {return}
        tell(g, "Animals are fed. No products are ready yet.")
    } else {
        tell(g, "Empty enclosure. Visit the town animal shop.")
    }
}

pen_batch_preview :: proc(g:^Game,beast:Beast,choice:Item)->cstring {
    if g==nil || !care_beast_valid(beast) || g.level<beast_unlock(beast) {return nil}
    return pen_batch_hint_copy(g,beast,choice,pen_batch_plan(g,beast,choice))
}

farm_pen_hint :: proc(g:^Game,beast:Beast,choice:=Item.None,batch:=false)->cstring {
    if batch {
        preview:=pen_batch_preview(g,beast,choice)
        if preview!=nil {return preview}
    }
    return farm_pen_hud_prompt(farm_pen_prompt(g,beast,choice,!batch))
}

animal_shelter_amount :: proc(g: ^Game) -> f32 {
    // Ease indoors around dusk and out over the first daylight seconds.
    shelter := max(clamp((g.clock - DUSK + 5)/9, 0, 1), clamp(1-g.clock/4, 0, 1))
    return shelter*shelter*(3-2*shelter)
}

animal_pos :: proc(g: ^Game, index: int, elapsed: f32) -> rl.Vector2 {
    if index < 0 || index >= len(g.animals) do return {}
    kind := g.animals[index].kind
    if kind == .None do return {}
    order := 0
    for i in 0..<index {
        if g.animals[i].kind == kind do order += 1
    }
    return animal_pos_ranked(kind,index,order,animal_shelter_amount(g),elapsed)
}

animal_pos_ranked :: proc(kind: Beast, index,order: int, shelter,elapsed: f32) -> rl.Vector2 {
    place := pen_pos(kind)
    phase := elapsed * (1.42 if kind == .Bee else 0.48) + f32(index) * 2.39996
    x, y := math.sin(phase), math.cos(phase*0.83)
    if kind == .Bee {
        orbit := rl.Vector2{x*(25+f32(order)*3), y*12-25}
        return place + orbit*(1-shelter) + rl.Vector2{0,-20}*shelter
    }
    if kind == .Duck {
        pond := rl.Vector2{f32(order%3-1)*28+x*11, f32(order/3)*16+y*8}
        bank := rl.Vector2{40+f32(order%2)*8, 25+f32(order/2)*5}
        return place + pond*(1-shelter) + bank*shelter
    }
    yard := rl.Vector2{f32(order%3-1)*32+x*12, 23+f32(order/3)*25+y*8}
    barn_door := rl.Vector2{f32(order%3-1)*3,-9+f32(order/3)*2}
    return place + yard*(1-shelter) + barn_door*shelter
}

// One pass over the actual slots in index order, before any render-only
// shelter or visibility rule. Never store render ranks/positions in Game.
render_animal_places :: proc(g:^Game, elapsed:=f32(0)) -> [20]rl.Vector2 {
    positions:[20]rl.Vector2
    if g==nil {return positions}
    shelter:=animal_shelter_amount(g)
    ranks:[Beast]int
    for i in 0..<len(g.animals) {
        kind:=g.animals[i].kind
        if kind==.None {continue}
        if int(kind)<0 || int(kind)>=len(ranks) {
            // Valid save/game data cannot take this branch; preserve the
            // original position even for an invalid synthetic kind.
            positions[i]=animal_pos(g,i,elapsed)
            continue
        }
        order:=ranks[kind]
        ranks[kind]+=1
        positions[i]=animal_pos_ranked(kind,i,order,shelter,elapsed)
    }
    return positions
}
