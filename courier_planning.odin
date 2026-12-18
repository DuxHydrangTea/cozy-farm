package cozy_farm

import "core:fmt"

Courier_Plan :: struct {
    missing,withdraw,remaining,balance,space_needed,market_value:int,
    next_item:Item,
    next_amount,next_level:int,
}
courier_plan :: proc(g:^Game,o:Order_Offer)->(p:Courier_Plan) {
    if g==nil {return}
    if o.item!=.None {
        p.missing=max(0,o.amount-o.stock)
        p.withdraw=min(p.missing,max(0,g.stash[o.item]))
        p.remaining=max(0,o.stock-o.amount)
        p.balance=g.coins+o.reward
        p.space_needed=max(0,p.balance-TRADE_COIN_LIMIT)
        p.market_value=market_quote(o.item,g.day)*o.amount
    }
    if g.day>=1 && g.day<MARKET_OUTLOOK_MAX_GAME_DAY {
        day:=g.day+1
        crop:=order_farm_crop_for_day(day)
        p.next_item=crop_produce(crop)
        p.next_amount=order_amount_for(day,p.next_item)
        p.next_level=crop_unlock(crop)
    }
    return
}

courier_conditions :: proc(g:^Game,o:Order_Offer,p:Courier_Plan,vi:bool)->string {
    #partial switch o.status {
    case .Missing_Stock:
        if vi {return fmt.tprintf("Trong túi: %d/%d. Thiếu %d; có thể lấy %d từ rương.",o.stock,o.amount,p.missing,p.withdraw)}
        return fmt.tprintf("In bag: %d/%d. Missing %d; up to %d available from chest.",o.stock,o.amount,p.missing,p.withdraw)
    case .Pouch_Full:
        if vi {return fmt.tprintf("Túi tiền đầy. Cần chừa thêm %d xu để nhận thưởng.",p.space_needed)}
        return fmt.tprintf("Pouch full. Make room for %d more coins to receive the reward.",p.space_needed)
    case .Ready:
        if vi {return fmt.tprintf("Trong túi: %d/%d. Sau khi giao: còn %d, số dư %d xu.",o.stock,o.amount,p.remaining,p.balance)}
        return fmt.tprintf("In bag: %d/%d. After delivery: %d left and %d coins.",o.stock,o.amount,p.remaining,p.balance)
    }
    return ""
}

courier_planning_copy :: proc(g:^Game,o:Order_Offer,vi:bool)->(value,tomorrow:string) {
    p:=courier_plan(g,o)
    if o.item!=.None {
        if vi {value=fmt.tprintf("Cùng %d món: chợ trả %d xu; đơn trả %d xu.",o.amount,p.market_value,o.reward)}
        else {value=fmt.tprintf("Same %d goods: Market %d coins; courier %d coins.",o.amount,p.market_value,o.reward)}
    }
    if p.next_item==.None {return}
    if vi {
        tomorrow=fmt.tprintf("Ngày mai: %d %s.",p.next_amount,chest_vi_item(p.next_item))
        if g.level<p.next_level {tomorrow=fmt.tprintf("%s Cần cấp %d.",tomorrow,p.next_level)}
    } else {
        tomorrow=fmt.tprintf("Tomorrow: %d x %s.",p.next_amount,item_name(p.next_item))
        if g.level<p.next_level {tomorrow=fmt.tprintf("%s Requires farm level %d.",tomorrow,p.next_level)}
    }
    return
}

test_courier_planning :: proc() {
    g:=new_game()
    g.day=ORDER_OPEN_DAY
    o:=order_offer(&g)
    g.inv[o.item]=o.amount-2;g.stash[o.item]=1
    before:=g;p:=courier_plan(&g,order_offer(&g))
    test_require(p.missing==2 && p.withdraw==1 && p.market_value==o.amount*sell_price(&g,o.item) &&
        g==before,"Courier preview uses today's Market price and only available chest goods without withdrawing")
    g.inv[o.item]=o.amount+5;g.coins=TRADE_COIN_LIMIT-o.reward+1
    o=order_offer(&g);p=courier_plan(&g,o)
    test_require(o.status==.Pouch_Full && p.space_needed==1,"Courier preview reports exact overflow of one coin")
    g.coins-=1
    o=order_offer(&g);p=courier_plan(&g,o)
    test_require(o.status==.Ready && p.balance==TRADE_COIN_LIMIT && p.remaining==5 && p.space_needed==0,
        "Courier preview reports exact-fit payout and leftover stock")
    ok:=true
    for day in 1..<2*DAYS_PER_SEASON*4 {
        g.day=day;g.level=0;before=g
        forecast:=courier_plan(&g,order_offer(&g))
        ok=ok && g==before
        g.day+=1;g.level=4
        actual:=order_offer(&g)
        ok=ok && forecast.next_item==actual.item && forecast.next_amount==actual.amount && forecast.next_level==actual.required_level
    }
    g.day=13;g.level=0
    locked:=courier_plan(&g,order_offer(&g))
    test_require(ok && locked.next_item==.Sunflower && locked.next_level==3,
        "Tomorrow's courier preview matches the real next offer across dates and season changes including locked goods")
}
