package cozy_farm_runtime

Field_Prep :: struct {
    kept:bool,
    day:int,
    plan:Field_Draft_Snapshot,
    back:Panel,
}
Field_Prep_Phase :: enum {Empty,Future,Today,Past}
Field_Prep_Row :: struct {
    crop:Crop,
    status:Planting_Status,
    plots,harvest,bag,fetch,buy,buy_day,basket,cost:int,
}
Field_Prep_View :: struct {
    phase:Field_Prep_Phase,
    day,plots,invalid,over,unreachable:int,
    blocked:bool,
    seed_fetch,buy_today,buy_later,today_cost,later_cost,coins,today_gap,basket_units,basket_cost:int,
    fertilizer,fert_bag,fert_fetch,fert_short:int,
    rows:[Crop]Field_Prep_Row,
}

field_prep_keepable :: proc(d:^Field_Draft)->bool {
    for crop in Crop {if crop!=.None && d.plots[crop]>0 {return true}}
    return false
}
field_prep_keep :: proc(g:^Game,d:^Field_Draft,p:^Field_Prep)->bool {
    if g==nil || d==nil || p==nil || !field_prep_keepable(d) {return false}
    v:=field_draft_view(g,d)
    if !v.valid || !playable_day(v.day) {return false}
    p^={kept=true,day=v.day,plan=field_draft_snapshot(d^)}
    return true
}

field_prep_copy_view :: proc(g:^Game,p:^Field_Prep)->(v:Field_Prep_View) {
    if g==nil || p==nil || !p.kept || !playable_day(g.day) || !playable_day(p.day) {return}
    v.day=p.day
    v.phase=.Today
    if p.day>g.day {v.phase=.Future}
    else if p.day<g.day {v.phase=.Past}
    v.coins=g.coins
    for crop in Crop {
        if crop==.None {continue}
        n:=clamp(p.plan.plots[crop],0,FIELD_DRAFT_CAP)
        v.rows[crop]={crop=crop,plots=n}
        v.plots+=n
    }
    if v.phase==.Past {
        v.blocked=true
        return
    }

    // Anchor to the date the player kept, but take today's stock and vacant
    // plots. This never advances a live game or promises a future receipt.
    sow:=g^
    if p.day>g.day {sow.day=p.day;sow.clock=0}
    hypothetical:=Field_Draft{focus=p.plan.focus,plots=p.plan.plots,fertilized=p.plan.fertilized}
    actual:=field_draft_view(&sow,&hypothetical)
    v.invalid=actual.invalid;v.over=actual.legal_over
    v.unreachable=max(0,actual.legal-actual.harvest)
    v.blocked=v.invalid>0 || v.over>0 || v.unreachable>0
    v.fertilizer=actual.fertilizer;v.fert_bag=max(0,g.inv[.Fertilizer])
    fert_gap:=max(0,v.fertilizer-v.fert_bag)
    v.fert_fetch=min(fert_gap,max(0,g.stash[.Fertilizer]))
    v.fert_short=fert_gap-v.fert_fetch
    for crop in Crop {
        row:=&v.rows[crop]
        if crop==.None || row.plots<=0 {continue}
        planned:=actual.rows[crop]
        row.harvest=planned.harvest;row.bag=planned.bag
        switch planned.status {
        case .Locked: row.status=.Locked;continue
        case .Out_Of_Season: row.status=.Out_Of_Season;continue
        case .Can_Sow: row.status=.Plant_Now
        }
        // Quote only supplies that could still reach harvest. When plan
        // totals are impossible, the view labels them as conditional.
        required:=row.harvest
        row.fetch=min(max(0,required-row.bag),max(0,g.stash[crop_seed(crop)]))
        row.buy=max(0,required-row.bag-row.fetch)
        v.seed_fetch+=row.fetch
        if row.buy<=0 {continue}
        row.buy_day=playable_day_after(g.day,days_until_crop_season(crop,g.day))
        if row.buy_day<g.day || row.buy_day>p.day {
            row.buy=0;row.buy_day=0;continue
        }
        row.cost=row.buy*seed_price(crop_seed(crop))
        if row.buy_day==g.day {v.buy_today+=row.buy;v.today_cost+=row.cost}
        else {v.buy_later+=row.buy;v.later_cost+=row.cost}
    }
    v.today_gap=max(0,v.today_cost-g.coins)
    if v.blocked {return}

    // Use a shared scratch purse. First the focused crop, then canonical order.
    // Seed checks are the real game's checks, but transactions are never called.
    cheap:=g^
    for crop in Crop {
        if crop!=.None {cheap.inv[crop_seed(crop)]+=v.rows[crop].fetch}
    }
    if p.plan.focus>.None && p.plan.focus<=.Moon_Plum {field_prep_basket(&cheap,&v,p.plan.focus)}
    for crop in Crop {
        if crop!=.None && crop!=p.plan.focus {field_prep_basket(&cheap,&v,crop)}
    }
    return
}

field_prep_basket :: proc(scratch:^Game,v:^Field_Prep_View,crop:Crop) {
    row:=&v.rows[crop]
    if row.buy<=0 || row.buy_day!=scratch.day {return}
    seed:=crop_seed(crop)
    limit:=trade_seed_limits(scratch,seed)
    qty:=min(row.buy,limit.supply,limit.room)
    if qty<=0 || seed_reason(scratch,seed,qty)!="" {return}
    price:=qty*seed_price(seed)
    row.basket=qty;v.basket_units+=qty;v.basket_cost+=price
    scratch.coins-=price;scratch.inv[seed]+=qty
}
