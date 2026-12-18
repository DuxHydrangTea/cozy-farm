package cozy_farm

import "core:fmt"
import "core:math"
import "core:strings"

focus_farm_action :: proc(g: ^Game, t: Target) -> cstring {
    if g.area!=.Farm do return nil
    #partial switch t.kind {
    case .Gate: return "Travel to Shop Town"
    case .Bed:
        if !night(g.clock) do return "Sleep is available after dusk"
        if g.day==LAST_PLAYABLE_DAY do return "Review the final day"
        if sleep_review_needed(g) do return "Review the day before sleeping"
        return "Sleep until morning"
    case .Process: return "Open the workshop"
    case .Plot: return focus_plot_action(g,t.index,selected_item(g))
    case .Pen: return focus_pen_action(g,t.index,selected_item(g))
    }
    return nil
}

focus_plot_action :: proc(g: ^Game, index: int, item: Item) -> cstring {
    if index<0 || index>=plot_capacity(g.level) do return "Plot locked or unavailable"
    p := g.plots[index]
    switch farm_plot_action(p,item) {
    case .Plant:
        crop := seed_crop(item)
        if g.level<crop_unlock(crop) do return fmt.ctprintf("Seed requires farm level %d",crop_unlock(crop))
        if !can_plant_crop(crop,g.day,g.level) do return "Selected seed is out of season"
        if !has(g,item,1) {
            if item==.Wheat_Seed && emergency_seed_available(g) do return "Plant one free starter wheat seed"
            return "No selected seed in bag"
        }
        return fmt.ctprintf("Plant %s",item_name(crop_produce(crop)))
    case .Harvest:
        produce := crop_produce(p.crop)
        if g.inv[produce]>=INV_LIMIT do return "Bag full for this harvest"
        return fmt.ctprintf("Harvest %s",item_name(produce))
    case .Fertilize:
        if !has(g,.Fertilizer,1) do return "No fertilizer in bag"
        return focus_fertilizer_forecast(g,p)
    case .None:
        if p.crop==.None {
            if emergency_seed_available(g) do return "Equip wheat seed for starter recovery"
            return "Equip a seed to plant here"
        }
        if item==.Fertilizer && p.fertilized do return "This crop is already fertilized"
        if night(g.clock) do return "No more daylight on the final day" if g.day==LAST_PLAYABLE_DAY else "Crop growth resumes at dawn"
        return "Crop is not ready to harvest"
    }
    return nil
}

focus_fertilizer_forecast :: proc(g:^Game,p:Plot)->cstring {
    normal:=crop_work_left(g,p)
    faster:=p
    faster.fertilized=true
    boosted:=crop_work_left(g,faster)
    saved:=max(0,int(math.ceil(normal))-int(math.ceil(boosted)))
    seconds,dawn:=grow_forecast(g,boosted)
    if seconds<0 {return "Not enough daylight, even with fertilizer"}
    return fmt.ctprintf("Fertilize: -%ds | ready dawn+%ds",saved,int(seconds)) if dawn else
        fmt.ctprintf("Fertilize: -%ds | ready in %ds",saved,int(seconds))
}
focus_pen_action :: proc(g: ^Game, raw: int, choice: Item) -> cstring {
    if raw<=int(Beast.None) || raw>=len(BEAST_RULES) do return "Enclosure unavailable"
    kind := Beast(raw)
    if g.level<beast_unlock(kind) do return fmt.ctprintf("Enclosure requires farm level %d",beast_unlock(kind))
    ready, hungry, busy := animal_activity(g,kind)
    if ready!=nil {
        product := beast_product(kind)
        if g.inv[product]>=INV_LIMIT || g.inv[.Fertilizer]>=INV_LIMIT {
            return "Bag needs room for produce and fertilizer"
        }
        return fmt.ctprintf("Collect %s and fertilizer",item_name(product))
    }
    if hungry!=nil {
        food := animal_food(g,kind,choice)
        if food!=.None do return fmt.ctprintf("Feed one %s with %s",beast_name(kind),item_name(food))
        if feed_crop(choice) do return "Selected feed is missing or unsuitable"
        return "No suitable animal feed in bag"
    }
    if busy {
        if night(g.clock) do return "No more daylight on the final day" if g.day==LAST_PLAYABLE_DAY else "Production resumes at dawn"
        return "Animal product is not ready"
    }
    return "Empty enclosure; buy animals in Town"
}

focus_farm_caption_fits :: proc(text: cstring) -> bool {
    if text==nil do return false
    s := string(text)
    if len(s)>45 do return false
    for r in s {
        if r<32 || r>126 do return false
    }
    return true
}

test_focus_farm_action :: proc() {
    g := new_game()
    g.slot=1
    g.player=(plot_pos(0)+plot_pos(1))*0.5
    g.plots[1]={crop=.Berry,growth=1}
    f := focus_farm_candidates(&g)
    first := focus_farm_action(&g,{.Plot,0})
    second := focus_farm_action(&g,{.Plot,1})
    test_require(f.count==2 && string(first)=="Plant Wheat" && string(second)=="Harvest Berry" &&
        target_at(&g,g.player).index==0 && g.inv[.Wheat_Seed]==6 && g.plots[1].growth==1,
        "focus farm caption follows chosen overlapping plot, not nearest plot")
    g.inv[.Berry]=INV_LIMIT
    test_require(strings.contains(string(focus_farm_action(&g,{.Plot,1})),"Bag full") &&
        string(focus_farm_action(&g,{.Plot,8}))=="Plot locked or unavailable" && g.plots[1].growth==1,
        "focus farm caption checks harvest capacity and locked plot without mutation")
    test_focus_farm_action_seeds()
    test_focus_farm_action_animals()
    test_field_action_capacity_eta()

    gate := focus_farm_action(&g,{.Gate,0})
    workshop := focus_farm_action(&g,{.Process,0})
    day_bed := focus_farm_action(&g,{.Bed,0})
    g.clock=DUSK
    review := focus_farm_action(&g,{.Bed,0})
    g.plots[1]={}
    sleep := focus_farm_action(&g,{.Bed,0})
    test_require(string(gate)=="Travel to Shop Town" && string(workshop)=="Open the workshop" &&
        strings.contains(string(day_bed),"after dusk") && strings.contains(string(review),"Review") &&
        string(sleep)=="Sleep until morning" && g.panel==.None && g.day==1,
        "focus farm caption previews travel/workshop and actual sleep review gate read-only")
    g.area=.Town
    test_require(focus_farm_action(&g,{.Gate,0})==nil && focus_farm_caption_fits(first) &&
        focus_farm_caption_fits(second) && focus_farm_caption_fits(review),
        "focus farm caption stays ASCII-short and leaves Town to its resolver")
}

test_focus_farm_action_seeds :: proc() {
    g := new_game()
    g.day=22;g.level=1;g.tool_pin=.Snow_Turnip_Seed
    g.inv[.Snow_Turnip_Seed]=1
    locked := focus_farm_action(&g,{.Plot,0})
    g.level=2;g.day=8
    season_wait := focus_farm_action(&g,{.Plot,0})
    g.day=22
    in_season := focus_farm_action(&g,{.Plot,0})
    g.inv[.Snow_Turnip_Seed]=0
    short := focus_farm_action(&g,{.Plot,0})
    test_require(strings.contains(string(locked),"level 2") &&
        strings.contains(string(season_wait),"out of season") && string(in_season)=="Plant Snow turnip" &&
        string(short)=="No selected seed in bag" && g.plots[0].crop==.None,
        "focus farm seed caption distinguishes exact level, season and bag gates")
    g.inv[.Wheat_Seed]=0;g.coins=0;g.tool_pin=.Wheat_Seed
    rescue := focus_farm_action(&g,{.Plot,0})
    g.plots[0]={crop=.Wheat,growth=0.3};g.tool_pin=.Fertilizer
    missing := focus_farm_action(&g,{.Plot,0})
    g.inv[.Fertilizer]=1
    apply := focus_farm_action(&g,{.Plot,0})
    test_require(strings.contains(string(rescue),"free starter") && string(missing)=="No fertilizer in bag" &&
        strings.contains(string(apply),"Fertilize: -") && !g.plots[0].fertilized &&
        g.inv[.Fertilizer]==1 && g.inv[.Wheat_Seed]==0 && focus_farm_caption_fits(rescue),
        "focus farm caption previews real starter rescue and fertilizer without using either")
}

test_field_action_capacity_eta :: proc() {
    g:=new_game()
    g.plots[0]={crop=.Wheat,growth=1}
    g.inv[.Wheat]=INV_LIMIT
    before:=g
    test_require(strings.contains(string(farm_plot_hint(&g,0,.None)),"Bag full") &&
        strings.contains(string(focus_plot_action(&g,0,.None)),"Bag full"),
        "normal, mouse and focus harvest prompts agree on the exact full stack")
    farm_plot(&g,0,.None)
    test_require(g.plots==before.plots && g.inv==before.inv,"full-stack harvest preserves ripe crop and stock")
    g.inv[.Wheat]-=1
    test_require(string(farm_plot_hint(&g,0,.None))=="E  Harvest","one unit of space permits the same crop again")
    farm_plot(&g,0,.None)
    test_require(g.plots[0].crop==.None && g.inv[.Wheat]==INV_LIMIT,"one unit harvest fills the exact open space")
    g.clock=DUSK-10;g.inv[.Fertilizer]=1
    g.plots[0]={crop=.Wheat,growth=0.3}
    projection:=focus_plot_action(&g,0,.Fertilizer)
    test_require(strings.contains(string(projection),"-18s") && strings.contains(string(projection),"dawn+") &&
        focus_farm_caption_fits(projection) && !g.plots[0].fertilized && g.inv[.Fertilizer]==1,
        "preview shows fertilizer's current work saving and named dawn rollover without consuming")
}

test_focus_farm_action_animals :: proc() {
    g := new_game()
    t := Target{.Pen,int(Beast.Duck)}
    locked := focus_farm_action(&g,t)
    g.level=1
    empty := focus_farm_action(&g,t)
    owned := add_animal(&g,.Duck)
    g.tool_pin=.Moon_Plum
    g.inv[.Melon]=1
    unsuitable := focus_farm_action(&g,t)
    g.tool_pin=.None
    feed := focus_farm_action(&g,t)
    test_require(owned && strings.contains(string(locked),"level 1") &&
        strings.contains(string(empty),"Empty enclosure") && strings.contains(string(unsuitable),"unsuitable") &&
        string(feed)=="Feed one Duck with Melon" && focus_farm_caption_fits(feed) &&
        g.inv[.Melon]==1 && g.animals[0].feed==0,
        "focus farm pen caption reads actual diet, unlock and selected feed without feeding")
    g.animals[0].progress=1
    g.inv[.Fertilizer]=INV_LIMIT
    cap := focus_farm_action(&g,t)
    g.inv[.Fertilizer]=0
    collect := focus_farm_action(&g,t)
    test_require(strings.contains(string(cap),"room for produce and fertilizer") &&
        string(collect)=="Collect Duck egg and fertilizer" && focus_farm_caption_fits(cap) &&
        g.inv[.Duck_Egg]==0 && g.animals[0].progress==1,
        "focus farm pen caption previews paired output capacity without collecting")
}

