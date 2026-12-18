package cozy_farm_runtime

// The Chest already chooses a legal deposit amount. Preview only what
// taking those units out of the bag would do to the current day's order.
// Ready describes the goods and reward, not how close the farmer is to Town.
chest_courier_loss :: proc(g:^Game,item:Item,n:int)->bool {
    if g==nil || n<1 || n>INV_LIMIT {return false}
    before:=order_offer(g)
    if before.status!=.Ready || before.item!=item {return false}
    preview:=g^
    if !spend(&preview,item,n) {return false}
    return order_offer(&preview).status!=.Ready
}

test_chest_courier_loss :: proc() {
    g:=new_game()
    g.day=ORDER_OPEN_DAY
    g.player=FARM_CHEST_POS
    request:=order_offer(&g)
    funded:=give(&g,request.item,request.amount+2)
    g.stash[.Wheat]=9
    before:=g
    test_require(funded && request.item==.Wheat && request.amount>=2 && order_offer(&g).status==.Ready &&
        !order_at_market(&g) && !chest_courier_loss(&g,request.item,2) &&
        chest_courier_loss(&g,request.item,3) && chest_courier_loss(&g,request.item,request.amount+2),
        "chest Courier impact detects only the deposit that breaks bag readiness, even away from Town")
    test_require(g.inv==before.inv && g.stash==before.stash && g.coins==before.coins &&
        g.order_claim_day==before.order_claim_day && g.day==before.day && g.clock==before.clock &&
        g.save_token==before.save_token && order_offer(&g).status==.Ready,
        "chest Courier preview changes no stock, payment, calendar, claim or save stamp")

    g.inv[.Egg]=5
    test_require(!chest_courier_loss(&g,.Egg,5) && !chest_courier_loss(&g,.None,1) &&
        !chest_courier_loss(&g,Item(-1),1) && !chest_courier_loss(nil,.Wheat,1) &&
        !chest_courier_loss(&g,request.item,0) && !chest_courier_loss(&g,request.item,-1) &&
        !chest_courier_loss(&g,request.item,request.amount+3) && !chest_courier_loss(&g,request.item,INV_LIMIT+1),
        "chest Courier preview ignores unrelated items and rejects invalid or unaffordable units")

    g.inv[request.item]=request.amount-1
    missing:=order_offer(&g).status==.Missing_Stock && !chest_courier_loss(&g,request.item,1)
    g.inv[request.item]=request.amount
    g.order_claim_day=g.day
    claimed:=order_offer(&g).status==.Claimed && !chest_courier_loss(&g,request.item,1)
    g.order_claim_day=0
    g.coins=TRADE_COIN_LIMIT
    full:=order_offer(&g).status==.Pouch_Full && !chest_courier_loss(&g,request.item,1)
    g.day=1
    unavailable:=order_offer(&g).status==.Unavailable && !chest_courier_loss(&g,request.item,1)
    test_require(missing && claimed && full && unavailable,
        "chest Courier preview never warns about an order that was not ready before the deposit")
}
