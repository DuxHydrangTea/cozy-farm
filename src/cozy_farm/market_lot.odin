package cozy_farm_runtime

import "core:fmt"

Market_Outlook_Lot_Mode :: enum {Whole_Bag, One, Up_To_Five}

Market_Lot_Preview :: struct {
    valid,flat:bool,
    count,quantity,today_value,best_value,gain,wait_days:int,
    today_sellable,today_sellable_coins,best_sellable,best_sellable_coins:int,
    wallet_day,wallet_wait,wallet_units,wallet_payout:int,
    today_over,best_over:bool,
}

market_lot_best_quote :: proc(unit,maximum:int)->bool {
    return maximum>0 && unit==maximum
}

// Gross quotes, not a transaction. Chest stock and Courier terms never enter this view.
market_lot_preview :: proc(g:^Game,v:^Market_Outlook_View,mode:=Market_Outlook_Lot_Mode.Whole_Bag)->(p:Market_Lot_Preview) {
    if g==nil || v==nil || v.count<1 || v.count>len(v.days) || v.best<0 || v.best>=v.count ||
        v.bag<0 || v.bag>INV_LIMIT || g.coins<0 || g.coins>TRADE_COIN_LIMIT {return}
    today,best:=v.days[0],v.days[v.best]
    if today.unit<=0 || best.unit<today.unit || best.day<today.day {return}
    p.valid=true;p.flat=true;p.count=v.count;p.wait_days=best.day-today.day
    p.quantity=v.bag
    #partial switch mode {
    case .One: p.quantity=min(p.quantity,1)
    case .Up_To_Five: p.quantity=min(p.quantity,5)
    }
    for i in 0..<v.count {if v.days[i].unit!=today.unit {p.flat=false;break}}
    p.today_value=p.quantity*today.unit;p.best_value=p.quantity*best.unit
    p.gain=p.best_value-p.today_value
    room:=TRADE_COIN_LIMIT-g.coins
    p.today_over=p.today_value>room;p.best_over=p.best_value>room
    p.today_sellable=min(p.quantity,room/today.unit);p.today_sellable_coins=p.today_sellable*today.unit
    p.best_sellable=min(p.quantity,room/best.unit);p.best_sellable_coins=p.best_sellable*best.unit
    p.wallet_day=today.day;p.wallet_units=p.today_sellable;p.wallet_payout=p.today_sellable_coins
    for row in v.days[1:v.count] {
        if row.unit<1 {continue}
        units:=min(p.quantity,room/row.unit)
        payout:=row.unit*units
        if payout>p.wallet_payout {
            p.wallet_day,p.wallet_units,p.wallet_payout=row.day,units,payout
        }
    }
    p.wallet_wait=max(0,p.wallet_day-today.day)
    return
}

market_lot_copy :: proc(p:Market_Lot_Preview,vi:bool)->(timing,lot:string) {
    if !p.valid {return}
    if vi {
        timing=fmt.tprintf("Giá %d ngày | Chờ %d ngày tới giá cao nhất.",p.count,p.wait_days)
        if p.count==1 {timing="Chỉ có giá hôm nay | Ngày cuối cùng."}
        else if p.flat {timing=fmt.tprintf("Giá %d ngày | Đồng giá: không cần chờ.",p.count)}
        else if p.wait_days==0 {timing=fmt.tprintf("Giá %d ngày | Hôm nay đã có giá cao nhất.",p.count)}
        lot=fmt.tprintf("Lô %d: hôm nay %d xu; chờ giá cao nhất: +%d xu.",p.quantity,p.today_value,p.gain)
        if p.count==1 {lot=fmt.tprintf("Lô %d: hôm nay %d xu.",p.quantity,p.today_value)}
        if p.today_over || p.best_over {
            lot=fmt.tprintf("Cả lô: nay %d xu, giá đỉnh %d xu | Túi xu nay: %d món, %d xu.",
                p.today_value,p.best_value,p.today_sellable,p.today_sellable_coins)
        }
    } else {
        dates:="Seven dates" if p.count==7 else fmt.tprintf("%d dates",p.count)
        timing=fmt.tprintf("%s | Best price in %d days.",dates,p.wait_days)
        if p.wait_days==1 {timing=fmt.tprintf("%s | Best price tomorrow.",dates)}
        if p.count==1 {timing="Today's quote only | Final day."}
        else if p.flat {timing=fmt.tprintf("%s | All prices equal: no need to wait.",dates)}
        else if p.wait_days==0 {timing=fmt.tprintf("%s | Today already has the best price.",dates)}
        lot=fmt.tprintf("Bag lot x%d: %dc today; waiting gains %dc.",p.quantity,p.today_value,p.gain)
        if p.count==1 {lot=fmt.tprintf("Bag lot x%d: %dc today.",p.quantity,p.today_value)}
        if p.today_over || p.best_over {
            lot=fmt.tprintf("Gross now/peak %d/%dc | Today's pouch fits %d for %dc.",
                p.today_value,p.best_value,p.today_sellable,p.today_sellable_coins)
        }
    }
    return
}

market_wallet_copy :: proc(p:Market_Lot_Preview,vi:bool)->string {
    if !p.valid || (!p.today_over && !p.best_over) || p.quantity<=0 {return ""}
    if p.wallet_payout==0 {
        return "Giữ nguyên túi xu: không bán được món nào trong kỳ dự báo." if vi else
            "Same pouch: no sale fits on the forecast dates."
    }
    if vi {
        date:="hôm nay" if p.wallet_wait==0 else fmt.tprintf("ngày %d",p.wallet_day)
        return fmt.tprintf("Giữ túi xu và hàng: thu nhiều nhất %s, %d món = %d xu.",date,p.wallet_units,p.wallet_payout)
    }
    date:="today" if p.wallet_wait==0 else fmt.tprintf("day %d",p.wallet_day)
    return fmt.tprintf("Same pouch and stock: best payout %s, %d for %dc.",date,p.wallet_units,p.wallet_payout)
}

test_market_lot_quantity_choice :: proc() {
    g:=new_game();g.day=7;g.stash[.Wheat]=999
    quantities:=[3]int{0,3,999}
    valid:=true
    for n in quantities {
        g.inv[.Wheat]=n
        view:=market_outlook(&g,.Wheat)
        saved:=g;quote_model:=view
        bag:=market_lot_preview(&g,&view)
        one:=market_lot_preview(&g,&view,.One)
        five:=market_lot_preview(&g,&view,.Up_To_Five)
        valid=valid && bag.quantity==n && one.quantity==min(n,1) && five.quantity==min(n,5) &&
            five.today_value==min(n,5)*view.days[0].unit && one.best_value==min(n,1)*view.days[view.best].unit &&
            one.wait_days==bag.wait_days && five.count==bag.count && g==saved && view==quote_model
    }
    test_require(valid,"Outlook quantity uses only 0, 3 or 999 bag units and never changes quotes or saved progress")
    g.coins=TRADE_COIN_LIMIT-market_quote(.Wheat,g.day)
    near:=market_outlook(&g,.Wheat)
    one:=market_lot_preview(&g,&near,.One)
    five:=market_lot_preview(&g,&near,.Up_To_Five)
    g.coins=TRADE_COIN_LIMIT
    full:=market_lot_preview(&g,&near,.Up_To_Five)
    test_require(one.today_sellable==1 && !one.today_over && five.today_sellable==1 && five.today_over &&
        five.wallet_units<=five.quantity && full.today_sellable==0 && full.wallet_payout==0,
        "Outlook One and Up to Five honor the exact shared purse capacity independently")
    flat:=near
    for i in 0..<flat.count {flat.days[i].unit=17}
    flat.best=0
    tie:=market_lot_preview(&g,&flat,.One)
    test_require(tie.count>1 && tie.flat && tie.quantity==1 && tie.gain==0 && tie.wait_days==0,
        "Outlook One preview does not create a gain or wait when all seven prices tie")
    g.day=LAST_PLAYABLE_DAY;g.coins=0
    last:=market_outlook(&g,.Wheat)
    final:=market_lot_preview(&g,&last,.Up_To_Five)
    test_require(final.count==1 && final.quantity==5 && final.wait_days==0 && final.gain==0 && final.flat,
        "Outlook quantity on the final day does not invent a future price")
}

test_market_lot :: proc() {
    test_market_lot_quantity_choice()
    g:=new_game();g.inv[.Wheat]=6;g.stash[.Wheat]=10;g.day=3*DAYS_PER_SEASON+1
    before:=g;v:=market_outlook(&g,.Wheat);p:=market_lot_preview(&g,&v)
    test_require(p.valid && p.wait_days==1 && !p.flat && p.quantity==6 &&
        p.today_value==6*v.days[0].unit && p.gain==6*(v.days[v.best].unit-v.days[0].unit) && g==before,
        "Market lot values only bag stock at actual quotes and reports waiting gain without selling")
    g.coins=TRADE_COIN_LIMIT-p.today_value
    fit:=market_lot_preview(&g,&v)
    g.coins+=1
    over:=market_lot_preview(&g,&v)
    test_require(!fit.today_over && fit.best_over && over.today_over && fit.today_sellable==6 &&
        fit.today_sellable_coins==fit.today_value && over.today_sellable==5 &&
        over.today_sellable_coins==5*v.days[0].unit && over.best_sellable<6,
        "Market lot distinguishes gross value, exact wallet-funded payout and one-coin overflow")
    for &row in v.days {row.unit=10};v.best=0
    flat:=market_lot_preview(&g,&v);v.bag=0;empty:=market_lot_preview(&g,&v)
    test_require(market_lot_best_quote(10,10) && !market_lot_best_quote(9,10) && !market_lot_best_quote(0,0) &&
        flat.flat && flat.gain==0 && flat.wait_days==0 && empty.today_value==0 && !empty.best_over &&
        !market_lot_preview(nil,&v).valid,"Market lot supports equal-price weeks and empty bags")
    test_market_wallet_capacity()
}
