package cozy_farm

import "core:fmt"

Town_Counter_Status :: enum { Ready, Coins, Space, Stock, At_Max, Materials }
Town_Counter_Check :: struct {status:Town_Counter_Status,count,coins:int}

town_errand_counter :: proc(g:^Game,stop:Town_Errand_Stop)->(c:Town_Counter_Check) {
    c.status=.Stock
    switch stop {
    case .None:
    case .Seeds:
        funds:=max(int(g.coins),0)
        c.coins=max(int)
        for seed in TRADE_SEEDS {
            crop:=seed_crop(seed)
            if !can_plant_crop(crop,g.day,g.level) || g.inv[seed]>=INV_LIMIT {continue}
            c.coins=min(c.coins,max(0,seed_price(seed)-funds))
            if seed_reason(g,seed,1)=="" {c.count+=1}
        }
        if c.count>0 {c.status=.Ready}
        else if c.coins!=max(int) {c.status=.Coins}
        else {c.status=.Space;c.coins=0}
    case .Animals:
        c.coins=max(int)
        for beast in TRADE_STOCK {
            if !animal_can_add(g,beast) {continue}
            c.coins=min(c.coins,max(0,animal_price(beast)-g.coins))
            if animal_reason(g,beast)=="" {c.count+=1}
        }
        if c.count>0 {c.status=.Ready}
        else if c.coins!=max(int) {c.status=.Coins}
        else {c.status=.Space;c.coins=0}
    case .Tools:
        if g.level>=len(TRADE_UPGRADES) {c.status=.At_Max;return}
        if g.level<0 {return}
        u:=TRADE_UPGRADES[g.level]
        c.coins=max(0,scaled_trade_price(u.coins)-g.coins)
        c.status=.Ready if upgrade_reason(g)=="" else .Coins if c.coins>0 else .Materials
    case .Market:
        owns:=false
        for item in Item {
            quote:=sell_price(g,item)
            if quote<=0 || g.inv[item]<=0 {continue}
            owns=true
            if trade_sale_reason(g,item,1,quote)=="" {c.count+=1}
        }
        c.status=.Ready if c.count>0 else .Space if owns else .Stock
    case .Recipes:
        item:=special_item(g)
        if g.inv[item]<=0 {return}
        c.status=.Ready if trade_sale_reason(g,item,1,special_quote(g))=="" else .Space
    }
    return
}

town_errand_advice :: proc(g:^Game,stop:Town_Errand_Stop,vi:bool)->string {
    c:=town_errand_counter(g,stop)
    #partial switch stop {
    case .Seeds:
        if c.status==.Ready {return fmt.tprintf("%d giống đúng vụ có thể mua",c.count) if vi else fmt.tprintf("%d in-season seeds affordable",c.count)}
        if c.status==.Space {return "Không còn chỗ cho hạt đúng vụ." if vi else "Bag has no room for in-season seeds."}
    case .Animals:
        if c.status==.Ready {return fmt.tprintf("%d loài đủ xu và có chỗ nuôi",c.count) if vi else fmt.tprintf("%d species have room and funds",c.count)}
        if c.status==.Space {return "Hết chỗ cho các loài đã mở." if vi else "No room in unlocked enclosures."}
    case .Tools:
        if c.status==.Ready {return "Đủ xu và nguyên liệu nâng cấp." if vi else "Next deed: coins and materials ready."}
        if c.status==.At_Max {return "Đã đủ giấy đất." if vi else "All land deeds claimed."}
        if c.status==.Materials {return "Thiếu nguyên liệu trong túi." if vi else "Next deed needs bag materials."}
    case .Market:
        if c.status==.Ready {return fmt.tprintf("%d món có thể bán ở chợ",c.count) if vi else fmt.tprintf("Items sellable now: %d",c.count)}
        if c.status==.Space {return "Túi xu không đủ chỗ cho một món." if vi else "Coin pouch too full for any sale."}
        return "Không có hàng để bán." if vi else "Nothing sellable in bag."
    case .Recipes:
        if c.status==.Ready {return "Có món đặc biệt để bán." if vi else "Today's special is ready to sell."}
        if c.status==.Space {return "Túi xu không nhận thêm tiền bán món." if vi else "Pouch too full for the special."}
        return "Thiếu món đặc biệt; chế biến ở trại." if vi else "Special missing; cook at the farm."
    }
    if c.status==.Coins {
        return fmt.tprintf("Cần thêm %d xu.",c.coins) if vi else fmt.tprintf("Need %d more coins.",c.coins)
    }
    return ""
}

town_errand_courier :: proc(g:^Game,vi:bool)->string {
    o:=order_offer(g)
    #partial switch o.status {
    case .Ready: return "Đơn giao hôm nay: đủ hàng." if vi else "Today's courier: ready to deliver."
    case .Missing_Stock:
        return fmt.tprintf("Đơn hôm nay: thiếu %d món.",o.amount-o.stock) if vi else fmt.tprintf("Today's courier: missing %d.",o.amount-o.stock)
    case .Pouch_Full: return "Đơn giao: túi xu đầy." if vi else "Courier payout will not fit pouch."
    case .Claimed: return "Đã giao đơn hôm nay." if vi else "Today's courier already delivered."
    }
    return "Không có đơn giao hiện tại." if vi else "No courier order currently available."
}
