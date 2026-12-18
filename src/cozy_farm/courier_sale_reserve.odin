package cozy_farm_runtime

import "core:fmt"

Courier_Sale_Reserve :: struct {needed,short,spare:int}

// Advisory only. Today's Courier request never reserves or transfers stock.
courier_sale_reserve :: proc(g:^Game,item:Item)->(r:Courier_Sale_Reserve) {
    if g==nil || item==.None {return}
    offer:=order_offer(g)
    if offer.item!=item || offer.status==.Claimed || offer.status==.Unavailable {return}
    r.needed=offer.amount
    r.short=max(0,offer.amount-offer.stock)
    r.spare=max(0,offer.stock-offer.amount)
    return
}

courier_sale_reserve_copy :: proc(r:Courier_Sale_Reserve,vi:bool)->string {
    if r.needed==0 {return ""}
    if vi {return fmt.tprintf("Đơn hôm nay: giữ %d | thiếu %d | dư %d",r.needed,r.short,r.spare)}
    return fmt.tprintf("Courier today: keep %d | short %d | spare %d",r.needed,r.short,r.spare)
}

test_courier_sale_reserve :: proc() {
    g:=new_game()
    test_require(courier_sale_reserve(&g,.Wheat).needed==0,"Courier reserve is absent before board opening")
    g.day=ORDER_OPEN_DAY
    offer:=order_offer(&g)
    g.inv[offer.item]=offer.amount-1
    g.stash[offer.item]=8
    g.panel=.Market
    before:=g
    r:=courier_sale_reserve(&g,offer.item)
    menu:=trade_menu(&g)
    test_require(r.needed==offer.amount && r.short==1 && r.spare==0 && g==before &&
        menu.count==1 && menu.rows[0].reason=="" && menu.rows[0].item==offer.item &&
        courier_sale_reserve(&g,.Egg).needed==0,
        "Courier advice checks only bag stock and leaves voluntary Market sales available")
    g.inv[offer.item]=offer.amount+2
    test_require(courier_sale_reserve(&g,offer.item).spare==2,"Courier reserve separates waiting goods from surplus")
    g.coins=TRADE_COIN_LIMIT
    test_require(courier_sale_reserve(&g,offer.item).needed==offer.amount,"a full wallet does not cancel Courier advice")
    g.order_claim_day=g.day
    test_require(courier_sale_reserve(&g,offer.item).needed==0,"delivered Courier orders no longer advise keeping stock")
}
