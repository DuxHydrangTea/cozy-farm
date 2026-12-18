package cozy_farm

import "core:fmt"

Market_Lot_Preview :: struct {
    valid,flat:bool,
    quantity,today_value,best_value,gain,wait_days:int,
    today_over,best_over:bool,
}

market_lot_best_quote :: proc(unit,maximum:int)->bool {
    return maximum>0 && unit==maximum
}

// Gross quotes, not a transaction. Chest stock and Courier terms never enter this view.
market_lot_preview :: proc(g:^Game,v:^Market_Outlook_View)->(p:Market_Lot_Preview) {
    if g==nil || v==nil || v.count!=len(v.days) || v.best<0 || v.best>=v.count ||
        v.bag<0 || v.bag>INV_LIMIT || g.coins<0 || g.coins>TRADE_COIN_LIMIT {return}
    today,best:=v.days[0],v.days[v.best]
    if today.unit<=0 || best.unit<today.unit || best.day<today.day {return}
    p.valid=true;p.flat=true;p.quantity=v.bag;p.wait_days=best.day-today.day
    for row in v.days {if row.unit!=today.unit {p.flat=false;break}}
    p.today_value=v.bag*today.unit;p.best_value=v.bag*best.unit
    p.gain=p.best_value-p.today_value
    room:=TRADE_COIN_LIMIT-g.coins
    p.today_over=p.today_value>room;p.best_over=p.best_value>room
    return
}

market_lot_copy :: proc(p:Market_Lot_Preview,vi:bool)->(timing,lot:string) {
    if !p.valid {return}
    if vi {
        timing=fmt.tprintf("Giá 7 ngày | Chờ %d ngày tới giá cao nhất.",p.wait_days)
        if p.flat {timing="Giá 7 ngày | Cả 7 ngày đồng giá: không cần chờ."}
        else if p.wait_days==0 {timing="Giá 7 ngày | Hôm nay đã có giá cao nhất."}
        lot=fmt.tprintf("Lô %d: hôm nay %d xu; chờ giá cao nhất: +%d xu.",p.quantity,p.today_value,p.gain)
        if p.today_over {lot=fmt.tprintf("%s Túi xu không đủ cho lô hôm nay.",lot)}
        else if p.best_over {lot=fmt.tprintf("%s Túi xu thiếu chỗ ở giá cao nhất.",lot)}
    } else {
        timing=fmt.tprintf("Seven dates | Best price in %d days.",p.wait_days)
        if p.wait_days==1 {timing="Seven dates | Best price tomorrow."}
        if p.flat {timing="Seven dates | All seven prices are equal: no need to wait."}
        else if p.wait_days==0 {timing="Seven dates | Today already has the best price."}
        lot=fmt.tprintf("Bag lot x%d: %dc today; waiting gains %dc.",p.quantity,p.today_value,p.gain)
        if p.today_over {lot=fmt.tprintf("%s Pouch too small for today's lot.",lot)}
        else if p.best_over {lot=fmt.tprintf("%s Best-day lot exceeds pouch capacity.",lot)}
    }
    return
}

test_market_lot :: proc() {
    g:=new_game();g.inv[.Wheat]=6;g.stash[.Wheat]=10;g.day=3*DAYS_PER_SEASON+1
    before:=g;v:=market_outlook(&g,.Wheat);p:=market_lot_preview(&g,&v)
    test_require(p.valid && p.wait_days==1 && !p.flat && p.quantity==6 &&
        p.today_value==6*v.days[0].unit && p.gain==6*(v.days[v.best].unit-v.days[0].unit) && g==before,
        "Market lot values only bag stock at actual quotes and reports waiting gain without selling")
    g.coins=TRADE_COIN_LIMIT-p.today_value
    fit:=market_lot_preview(&g,&v)
    g.coins+=1
    over:=market_lot_preview(&g,&v)
    test_require(!fit.today_over && fit.best_over && over.today_over,"Market lot distinguishes exact payout capacity today from best-day overflow")
    for &row in v.days {row.unit=10};v.best=0
    flat:=market_lot_preview(&g,&v);v.bag=0;empty:=market_lot_preview(&g,&v)
    test_require(market_lot_best_quote(10,10) && !market_lot_best_quote(9,10) && !market_lot_best_quote(0,0) &&
        flat.flat && flat.gain==0 && flat.wait_days==0 && empty.today_value==0 && !empty.best_over &&
        !market_lot_preview(nil,&v).valid,"Market lot supports equal-price weeks and empty bags")
}
