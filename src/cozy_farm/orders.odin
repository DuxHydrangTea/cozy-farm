package cozy_farm_runtime

ORDER_OPEN_DAY :: 2
ORDER_BONUS_NUMERATOR :: 5
ORDER_BONUS_DENOMINATOR :: 4
ORDER_MARKET_RADIUS :: f32(130)

Order_Status :: enum { Unavailable, Claimed, Missing_Stock, Pouch_Full, Ready, Too_Far }
Order_Offer :: struct {
    item: Item,
    amount,base_unit,reward,stock,required_level: int,
    status: Order_Status,
}

order_base_unit :: proc(item:Item) -> int {
    // Query the existing price table on a neutral, non-peak date.
    // The offer keeps this base even when the trading stall quote changes.
    peak:=market_peak_season(item)
    for day in 1..<(4*DAYS_PER_SEASON+1) {
        if MARKET_DAYS[(day-1)%len(MARKET_DAYS)]==0 && season(day)!=peak {
            return market_quote(item,day)
        }
    }
    return 0
}

order_amount_for :: proc(day:int,item:Item)->int {return 2+(day+int(item))%3}

order_offer :: proc(g:^Game) -> Order_Offer {
    if g.day<ORDER_OPEN_DAY { return {} }
    item:=order_farm_choice(g)
    required:=crop_unlock(order_farm_crop_for_day(g.day))
    base:=order_base_unit(item)
    if base<=0 || !has(g,item,0) { return {required_level=required} }
    amount:=order_amount_for(g.day,item)
    total:=base*amount
    reward:=(total*ORDER_BONUS_NUMERATOR+ORDER_BONUS_DENOMINATOR-1)/ORDER_BONUS_DENOMINATOR
    o:=Order_Offer{item=item,amount=amount,base_unit=base,reward=reward,stock=g.inv[item],required_level=required}
    if g.order_claim_day>=g.day { o.status=.Claimed }
    else if !has(g,item,amount) { o.status=.Missing_Stock }
    else if g.coins<0 || g.coins>TRADE_COIN_LIMIT-reward { o.status=.Pouch_Full }
    else { o.status=.Ready }
    return o
}

order_status_text :: proc(status:Order_Status) -> cstring {
    switch status {
    case .Unavailable: return "No request available today"
    case .Claimed: return "Delivered today; check again tomorrow"
    case .Missing_Stock: return "Not enough produce"
    case .Pouch_Full: return "Coin pouch too full"
    case .Ready: return "Ready to deliver"
    case .Too_Far: return "Bring the goods to the Harvest Market"
    }
    return ""
}

order_at_market :: proc(g:^Game) -> bool {
    return g.area==.Town && distance_sq(g.player,STALL_POS[3])<=ORDER_MARKET_RADIUS*ORDER_MARKET_RADIUS
}

order_delivery_status :: proc(g:^Game) -> Order_Status {
    status:=order_offer(g).status
    return .Too_Far if status==.Ready && !order_at_market(g) else status
}

order_turn_in :: proc(g:^Game,mix:=false) -> bool {
    o:=order_offer(g)
    pay:=courier_payment(g,o.reward,o.status,mix)
    if !courier_payment_ready(pay) || !order_at_market(g) || !spend(g,o.item,o.amount) {return false}
    courier_pay(g,pay)
    tell(g,"Daily request delivered.")
    return true
}

test_orders_calendar :: proc() {
    g:=new_game()
    test_require(order_offer(&g).status==.Unavailable && !order_turn_in(&g) && g.order_claim_day==0,
        "daily board opens on day two without claiming anything")
    year_ok,terms_fixed,economy_ok:=true,true,true
    locked_count:=0
    for level in 0..<5 {
        g.level=level
        for day in ORDER_OPEN_DAY..<(4*DAYS_PER_SEASON+2) {
            g.day=day
            g.clock=0
            a:=order_offer(&g)
            if a.item==.None {
                if a.status!=.Unavailable || a.required_level<=level { year_ok=false }
                locked_count+=1
                continue
            }
            if a.amount<2 || a.amount>4 || a.base_unit<=0 || a.reward<=0 { year_ok=false }
            for crop in Crop {
                if crop==.None || crop_produce(crop)!=a.item { continue }
                if !can_plant_crop(crop,day,level) { year_ok=false }
            }
            market:=sell_price(&g,a.item)*a.amount
            if a.reward<market || a.reward>market*3/2 { economy_ok=false }
            g.clock=DUSK
            if a.item!=order_offer(&g).item || a.amount!=order_offer(&g).amount ||
               a.reward!=order_offer(&g).reward { terms_fixed=false }
        }
    }
    test_require(year_ok && locked_count>0,"daily board chooses only accessible requests of two to four and labels locked dates")
    test_require(terms_fixed && order_base_unit(.Berry)==scaled_trade_price(20) && order_base_unit(.Snow_Turnip)==scaled_trade_price(41),
        "daily order terms use fixed non-peak base quotes and ignore the clock")
    test_require(economy_ok,"daily request premium stays modest relative to normal Market quotes")
}

test_orders_delivery :: proc() {
    g:=new_game()
    g.day=ORDER_OPEN_DAY
    offer:=order_offer(&g)
    coins:=g.coins
    snapshot:=g.inv
    test_require(offer.status==.Missing_Stock && !order_turn_in(&g) && g.inv==snapshot &&
        g.coins==coins && g.order_claim_day==0,"reading or rejecting an unfunded order does not change stock, funds or claim date")
    g.area=.Town
    g.player=STALL_POS[3]+{0,62}
    _=give(&g,offer.item,offer.amount*2)
    filled:=g.inv
    g.coins=TRADE_COIN_LIMIT-offer.reward+1
    coins=g.coins
    test_require(order_offer(&g).status==.Pouch_Full && !order_turn_in(&g) && g.inv==filled &&
        g.coins==coins && g.order_claim_day==0,"order with one coin less than needed capacity leaves no partial changes")
    g.coins=TRADE_COIN_LIMIT-offer.reward
    test_require(order_offer(&g).status==.Ready && g.inv==filled && g.order_claim_day==0,
        "opening a fully stocked order never hands it in")
    g.area=.Farm
    test_require(!order_at_market(&g) && order_delivery_status(&g)==.Too_Far && !order_turn_in(&g) &&
        g.inv==filled && g.order_claim_day==0,"same coordinates on Farm never hand in Market orders")
    g.area=.Town
    g.player=STALL_POS[3]+{131,0}
    test_require(!order_at_market(&g) && !order_turn_in(&g) && g.inv==filled && g.order_claim_day==0 &&
        g.coins==TRADE_COIN_LIMIT-offer.reward,"one unit outside Market radius leaves every transaction field unchanged")
    g.player=STALL_POS[3]+{130,0}
    test_require(order_at_market(&g) && order_delivery_status(&g)==.Ready && order_turn_in(&g) &&
        g.inv[offer.item]==offer.amount && g.coins==TRADE_COIN_LIMIT &&
        g.order_claim_day==g.day,"successful delivery deducts exact stock and stamps the claim with exact reward")
    restored:=new_game()
    restored.day,restored.order_claim_day=g.day,g.order_claim_day
    restored.inv=g.inv
    restored.area,restored.player=.Town,STALL_POS[3]
    test_require(order_offer(&restored).status==.Claimed && !order_turn_in(&restored) &&
        restored.inv[offer.item]==offer.amount,"restored claim stamp prevents duplicate delivery despite spare inventory")
    advance_day(&restored)
    test_require(order_offer(&restored).status!=.Claimed && restored.order_claim_day==g.day,
        "next day reopens order without disturbing the older claim stamp")
}

test_orders :: proc() {
    test_orders_calendar()
    test_orders_delivery()
    test_courier_planning()
    test_breakfast_parcel()
    test_specialty_parcel()
    test_courier_mixed_payout()
}

