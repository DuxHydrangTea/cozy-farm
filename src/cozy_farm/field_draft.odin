package cozy_farm_runtime

FIELD_DRAFT_CAP :: 36

Field_Draft :: struct {
    tomorrow:bool,
    focus:Crop,
    plots,fertilized:[Crop]int,
    undo:Maybe(Field_Draft_Snapshot),
}
Field_Draft_Snapshot :: struct {
    tomorrow:bool,
    focus:Crop,
    plots,fertilized:[Crop]int,
}
Field_Draft_Status :: enum { Can_Sow, Locked, Out_Of_Season }
Field_Draft_Row :: struct {
    crop:Crop,
    status:Field_Draft_Status,
    plots,fertilized,bag,fetch,missing,seed_cost,buy_later,bag_over,harvest:int,
    early_day,early_second,late_day,late_second:int,
}
Field_Draft_View :: struct {
    valid,tomorrow,recovery_hint:bool,
    day,free,requested,legal,invalid,legal_over,harvest:int,
    fertilizer,fertilizer_room,fertilizer_over:int,
    cost,can_buy_now,coin_gap,seed_deferred,bag_over:int,
    rows:[Crop]Field_Draft_Row,
}

field_draft_starter :: proc(g:^Game,d:^Field_Draft) {
    if g==nil || d==nil {return}
    d^={focus=.Wheat,tomorrow=d.tomorrow}
    d.plots[.Wheat]=max(0,min(g.inv[.Wheat_Seed],farm_ledger(g).plots_empty))
}

field_draft_snapshot :: proc(d:Field_Draft)->Field_Draft_Snapshot {
    return {d.tomorrow,d.focus,d.plots,d.fertilized}
}

field_draft_replace :: proc(d:^Field_Draft,replacement:Field_Draft) {
    prior:=field_draft_snapshot(d^)
    if prior==field_draft_snapshot(replacement) {return}
    d^=replacement
    d.undo=prior
}

field_draft_undo :: proc(d:^Field_Draft) {
    prior,available:=d.undo.?
    if !available {return}
    d^={tomorrow=prior.tomorrow,focus=prior.focus,plots=prior.plots,fertilized=prior.fertilized}
}

field_draft_can_step :: proc(plots,fertilized,op:int)->bool {
    switch op {
    case 0: return plots>0
    case 1: return plots<FIELD_DRAFT_CAP
    case 2: return fertilized>0
    case 3: return fertilized<plots
    }
    return false
}

field_draft_step :: proc(d:^Field_Draft,op:int) {
    c:=d.focus
    if c<.Wheat || c>.Moon_Plum || !field_draft_can_step(d.plots[c],d.fertilized[c],op) {return}
    field_draft_adjust(d,c,1 if op%2==1 else -1,op>=2)
    d.undo=nil
}

field_draft_adjust :: proc(d:^Field_Draft,crop:Crop,delta:int,fertilizer:bool) {
    if d==nil || crop<=.None || crop>.Moon_Plum {return}
    d.focus=crop
    qty:=clamp(d.plots[crop],0,FIELD_DRAFT_CAP)
    amend:=clamp(delta,-1,1)
    if fertilizer {
        d.fertilized[crop]=clamp(clamp(d.fertilized[crop],0,qty)+amend,0,qty)
    } else {
        d.plots[crop]=clamp(qty+amend,0,FIELD_DRAFT_CAP)
        d.fertilized[crop]=clamp(d.fertilized[crop],0,d.plots[crop])
    }
}

// An explicit what-if, not an allocation or stock reservation. Tomorrow uses
// today's vacant plots and an unchanged inventory; no forecast frees a crop.
field_draft_view :: proc(g:^Game,d:^Field_Draft)->(v:Field_Draft_View) {
    if g==nil || d==nil || !playable_day(g.day) {return}
    v.valid=true
    next:=playable_day_after(g.day,1)
    v.tomorrow=d.tomorrow && next>0
    v.day=next if v.tomorrow else g.day
    clock:=0 if v.tomorrow else g.clock
    v.free=farm_ledger(g).plots_empty
    v.fertilizer_room=max(0,g.inv[.Fertilizer])
    // Project season gates and market purchasing power, not harvest or stock.
    snapshot:=g^
    snapshot.day=v.day
    v.recovery_hint=v.free>0 && emergency_seed_available(&snapshot)
    for crop in Crop {
        if crop==.None {continue}
        rule:=CROP_RULES[crop]
        row:=&v.rows[crop]
        row.crop=crop
        row.plots=clamp(d.plots[crop],0,FIELD_DRAFT_CAP)
        row.fertilized=clamp(d.fertilized[crop],0,row.plots)
        row.bag=max(0,g.inv[rule.seed])
        v.requested+=row.plots
        if g.level<rule.unlock_level {row.status=.Locked}
        else if !can_plant_crop(crop,v.day,g.level) {row.status=.Out_Of_Season}
        if row.status!=.Can_Sow {
            v.invalid+=row.plots
            continue
        }
        v.legal+=row.plots
        v.fertilizer+=row.fertilized
        if row.plots==0 {continue}
        row.fetch=min(max(0,row.plots-row.bag),max(0,g.stash[rule.seed]))
        row.missing=max(0,row.plots-row.bag-row.fetch)
        // The quote covers only the shortfall after the shown chest retrieval.
        // Seeds valid tomorrow may not be sold today, even at the same price.
        row.seed_cost=row.missing*seed_price(rule.seed)
        if row.missing>0 && !can_plant_crop(crop,g.day,g.level) {
            row.buy_later=row.missing
        }
        v.cost+=row.seed_cost
        v.seed_deferred+=row.buy_later
        if row.buy_later==0 {v.can_buy_now+=row.seed_cost}
        row.early_day,row.early_second=planting_maturity(v.day,clock,
            crop_work_left(g,{crop=crop,fertilized=row.fertilized>0}))
        row.late_day,row.late_second=planting_maturity(v.day,clock,
            crop_work_left(g,{crop=crop,fertilized=row.fertilized==row.plots}))
        if row.early_day>0 {
            row.harvest=row.plots if row.late_day>0 else row.fertilized
        }
        v.harvest+=row.harvest
        row.bag_over=max(0,row.harvest-max(0,INV_LIMIT-g.inv[rule.produce]))
        v.bag_over+=row.bag_over
    }
    v.legal_over=max(0,v.legal-v.free)
    v.coin_gap=max(0,v.cost-g.coins)
    v.fertilizer_over=max(0,v.fertilizer-v.fertilizer_room)
    return
}

test_field_draft :: proc() {
    g:=new_game()
    d:=Field_Draft{}
    d.plots[.Wheat]=4;d.plots[.Berry]=4
    g.inv[.Wheat_Seed]=1;g.stash[.Wheat_Seed]=2
    g.inv[.Berry_Seed]=1;g.stash[.Berry_Seed]=9
    g.coins=2;g.inv[.Wheat]=998
    g.clock=DUSK-10
    g.inv[.Fertilizer]=3;d.fertilized[.Wheat]=2;d.fertilized[.Berry]=2
    before,typed:=g,d
    v:=field_draft_view(&g,&d)
    w,b:=v.rows[.Wheat],v.rows[.Berry]
    test_require(v.valid && v.free==6 && v.requested==8 && v.legal_over==2 &&
        v.legal==8 && v.invalid==0 && g==before && d==typed,
        "Draft shares its six actual plots across crops without mutating farm or input")
    test_require(w.bag==1 && w.fetch==2 && w.missing==1 && b.fetch==3 && b.missing==0 &&
        v.cost==seed_price(.Wheat_Seed) && v.can_buy_now==v.cost && v.coin_gap==v.cost-2,
        "Draft quotas use limited chest stock and quote only genuinely missing seeds")
    test_require(v.fertilizer==4 && v.fertilizer_room==3 && v.fertilizer_over==1 &&
        w.early_day==2 && w.early_second==48 && w.late_day==2 && w.late_second==74,
        "Draft splits fertilized forecast from unamended crop and carries only remaining daylight work")
    test_require(w.bag_over==3 && b.bag_over==0 && v.bag_over==3,
        "Four planned wheat produce four items and exceed one free bag slot by three")
    g.day=7;g.plots[0]={crop=.Wheat,growth=1}
    d.plots[.Melon]=3;d.plots[.Sunflower]=2
    d.tomorrow=true
    v=field_draft_view(&g,&d)
    m,s:=v.rows[.Melon],v.rows[.Sunflower]
    test_require(v.day==8 && v.free==5 && m.status==.Can_Sow && m.early_day==8 &&
        m.early_second==114 && m.buy_later==3 && m.missing==3 &&
        v.seed_deferred==3 && v.cost-v.can_buy_now==3*seed_price(.Melon_Seed),
        "Tomorrow anticipates summer at dawn but neither harvests today nor promises pre-season seed sales")
    test_require(s.status==.Locked && s.early_day==0 && s.seed_cost==0 &&
        v.rows[.Berry].status==.Out_Of_Season && v.rows[.Berry].early_day==0 && v.invalid==6,
        "Season and upgrade reject impossible rows without inventing seed costs or harvest dates")
    test_require(v.requested==13 && v.legal==7 && v.legal_over==2,
        "Only legally plantable rows contribute to the capacity deficit")
    d.plots[.Wheat]=2;g.plots[0]={}
    mixed:=field_draft_view(&g,&d)
    test_require(mixed.requested==11 && mixed.legal==5 && mixed.invalid==6 &&
        mixed.legal_over==0,
        "Eligible plans that fit are not marked over capacity because other drafts are invalid")
    d.plots[.Wheat]=4;g.plots[0]={crop=.Wheat,growth=1}
    g.day=7;g.clock=DUSK+30;d.tomorrow=false
    v=field_draft_view(&g,&d)
    test_require(v.rows[.Berry].status==.Can_Sow && v.rows[.Berry].late_day==8 &&
        v.rows[.Berry].late_second==102,"Spring sowing at night can mature after the season changes")
    d=Field_Draft{tomorrow=true}
    g=new_game();field_draft_starter(&g,&d)
    test_require(d.focus==.Wheat && d.tomorrow && d.plots[.Wheat]==6 && d.fertilized[.Wheat]==0 &&
        field_draft_view(&g,&d).cost==0,"Starter draft uses only available wheat seeds and vacant plots")
    g.inv[.Wheat_Seed]=0;g.coins=0
    field_draft_starter(&g,&d)
    v=field_draft_view(&g,&d)
    test_require(v.recovery_hint && v.requested==0 && v.cost==0,
        "A single emergency seed is a separate hint, never a free starter batch")
    field_draft_adjust(&d,.Wheat,1,false);field_draft_adjust(&d,.Wheat,1,true)
    field_draft_adjust(&d,.Wheat,-1,false);g.day=LAST_PLAYABLE_DAY;d.tomorrow=true
    test_require(d.plots[.Wheat]==0 && d.fertilized[.Wheat]==0 &&
        !field_draft_view(&g,&d).tomorrow && !field_draft_view(nil,&d).valid,
        "Draft edit never assigns more fertilizer than plots and stays in the valid day range")
}
