package cozy_farm_runtime

import "core:fmt"

COURIER_DEED_CLAIMED :: "Courier delivery already used today"

Courier_Deed :: struct {
    item:Item,
    order_units,price,discount:int,
    needs:[Item]int,
    reason:string,
}

courier_deed_quote :: proc(g:^Game)->(p:Courier_Deed) {
    if g==nil || g.panel!=.Tools || g.level<0 || g.level>=len(TRADE_UPGRADES) {return}
    if g.area!=.Town || distance_sq(g.player,STALL_POS[2])>ORDER_MARKET_RADIUS*ORDER_MARKET_RADIUS {return}
    o:=order_offer(g)
    if o.item==.None || o.status==.Unavailable {return}
    p.item,p.order_units=o.item,o.amount
    u:=TRADE_UPGRADES[g.level]
    base:=scaled_trade_price(u.coins)
    p.discount=min(base/5,o.reward*11/10)
    p.price=base-p.discount
    p.needs[o.item]+=o.amount
    for m in u.materials {if m.item!=.None {p.needs[m.item]+=m.count}}
    if o.status==.Claimed {p.reason=COURIER_DEED_CLAIMED;return}
    if g.coins<p.price || g.coins>TRADE_COIN_LIMIT {p.reason="Not enough coins";return}
    for item in Item {
        if p.needs[item]>0 && !has(g,item,p.needs[item]) {p.reason="Missing materials";return}
    }
    return
}

courier_deed_buy :: proc(g:^Game,item:Item)->bool {
    p:=courier_deed_quote(g)
    if item==.None || p.item!=item || p.reason!="" {return false}
    next:=g.inv
    for kind in Item {next[kind]-=p.needs[kind]}
    g.inv=next
    g.coins-=p.price
    g.level+=1
    g.order_claim_day=g.day
    tell(g,"Deed upgraded with today's Courier delivery.")
    return true
}

courier_deed_requirements :: proc(p:Courier_Deed,vi:=false)->string {
    label:=""
    for item in Item {
        if p.needs[item]<=0 {continue}
        name:=chest_vi_item(item) if vi else string(item_name(item))
        label=fmt.tprintf("%s%s%d %s",label," + " if label!="" else "",p.needs[item],name)
    }
    return label
}

courier_deed_row :: proc(p:Courier_Deed)->Trade_Row {
    title:=fmt.ctprintf("Deed + Courier | Save %d g",p.discount)
    detail:=fmt.ctprintf("Total materials: %s",courier_deed_requirements(p))
    action:=fmt.ctprintf("Upgrade | %d g",p.price)
    return {title,detail,p.item,.None,p.reason,action,1,nil,.Standard}
}

test_courier_deed :: proc() {
    g:=new_game();g.day=ORDER_OPEN_DAY;g.area=.Town;g.player=STALL_POS[2]+{0,62};g.panel=.Tools
    g.inv[.Wheat]=40;g.inv[.Egg]=10;g.coins=10000
    normal:=scaled_trade_price(TRADE_UPGRADES[0].coins)
    o:=order_offer(&g)
    quote:=courier_deed_quote(&g)
    test_require(o.item==.Wheat && quote.item==.Wheat && quote.needs[.Wheat]==4+o.amount &&
        quote.needs[.Egg]==2 && quote.price==normal-quote.discount &&
        quote.discount==min(normal/5,o.reward*11/10),"Courier deed sums overlapping wheat and exactly caps the discount")
    g.inv[.Wheat]=quote.needs[.Wheat]-1;g.coins=quote.price
    before:=g
    test_require(!courier_deed_buy(&g,quote.item) && g==before,"Courier deed refuses the whole purchase if one shared ingredient is missing")
    g.inv[.Wheat]+=1;g.coins-=1
    before=g
    test_require(!courier_deed_buy(&g,quote.item) && g==before,"Courier deed refuses one coin short without claiming or charging")
    g.coins+=1
    before=g
    m:=trade_menu(&g)
    standard:=m.rows[0];combined:=m.rows[m.count-1]
    test_require(m.count==3 && trade_row_key(.Tools,&m,0,g.level)!=trade_row_key(.Tools,&m,2,g.level) &&
        standard.reason=="Not enough coins" && combined.reason=="",
        "Courier deed is a distinct selectable choice without discounting the normal transaction")
    receipt:=trade_activate_receipt(&g,combined)
    test_require(receipt.kind==.Upgrade && receipt.sponsor_units==o.amount && g.level==1 &&
        g.inv[.Wheat]==0 && g.inv[.Egg]==before.inv[.Egg]-2 && g.coins==0 &&
        g.order_claim_day==before.day && !courier_deed_buy(&g,.Wheat),
        "Courier deed commits exactly one upgrade, its materials, discounted payment, and the one daily claim")
    bytes,enc:=save_payload(&g)
    defer if bytes!=nil {delete(bytes)}
    loaded:=new_game()
    dec:=save_apply(&loaded,bytes)
    loaded.level=4 // Probe all unlocked Courier choices against the persisted daily claim.
    loaded.player=STALL_POS[3]
    test_require(enc==.OK && dec==.OK && loaded.order_claim_day==loaded.day && !order_turn_in(&loaded) &&
        !breakfast_turn_in(&loaded) && !specialty_turn_in(&loaded),
        "Courier deed consumes the existing claim across normal, breakfast, specialty and mixed rewards after reload")
    original:=new_game();original.day=2;original.panel=.Tools
    original.inv[.Wheat]=4;original.inv[.Egg]=2;original.coins=normal
    test_require(upgrade(&original) && original.level==1 && original.order_claim_day==0,
        "the normal deed keeps ordinary materials and does not consume a Courier claim")
}
