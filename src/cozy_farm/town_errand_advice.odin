package cozy_farm_runtime

import "core:fmt"

Town_Counter_Status :: enum { Ready, Coins, Space, Stock, At_Max, Materials, Farm_Full, Pen_Full, Coins_And_Materials, Chest }
Town_Counter_Check :: struct {
    status:Town_Counter_Status,
    count,coins,capacity:int,
    missing:[3]Trade_Material,
    item:Item,
    quote,pouch_gap:int,
}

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
        c.capacity=len(g.animals)
        if beast_count(g,.None)==0 {c.status=.Farm_Full;return}
        c.coins=max(int)
        for beast in TRADE_STOCK {
            if !animal_can_add(g,beast) {continue}
            c.coins=min(c.coins,max(0,animal_price(beast)-g.coins))
            if animal_reason(g,beast)=="" {c.count+=1}
        }
        if c.count>0 {c.status=.Ready}
        else if c.coins!=max(int) {c.status=.Coins}
        else {c.status=.Pen_Full;c.coins=0}
    case .Tools:
        if g.level>=len(TRADE_UPGRADES) {c.status=.At_Max;return}
        if g.level<0 {return}
        u:=TRADE_UPGRADES[g.level]
        c.coins=max(0,scaled_trade_price(u.coins)-g.coins)
        for m,i in u.materials {
            if m.item==.None || g.inv[m.item]>=m.count {continue}
            c.missing[i]={item=m.item,count=m.count-g.inv[m.item]}
            c.count+=1
        }
        c.status=.Ready
        if c.coins>0 {c.status=.Coins_And_Materials if c.count>0 else .Coins}
        else if c.count>0 {c.status=.Materials}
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
        c.item,c.quote=special_item(g),special_quote(g)
        c.pouch_gap=max(0,c.quote-max(0,TRADE_COIN_LIMIT-g.coins))
        if g.inv[c.item]<=0 {
            c.status=.Chest if g.stash[c.item]>0 else .Stock
            return
        }
        c.status=.Ready if trade_sale_reason(g,c.item,1,c.quote)=="" else .Space
    }
    return
}

town_errand_tool_short :: proc(c:Town_Counter_Check,vi:bool)->string {
    line:="Thiếu " if vi else "Need "
    sep:=""
    if c.coins>0 {
        line=fmt.tprintf("%s%d %s",line,c.coins,"xu" if vi else "g")
        sep=" + "
    }
    for m in c.missing {
        if m.item==.None {continue}
        name:=chest_vi_item(m.item) if vi else string(item_name(m.item))
        line=fmt.tprintf("%s%s%d %s",line,sep,m.count,name)
        sep=" + "
    }
    return line
}

town_errand_recipe_copy :: proc(c:Town_Counter_Check,vi:bool)->string {
    name:=chest_vi_item(c.item) if vi else string(item_name(c.item))
    base:=fmt.tprintf("%s +%d xu",name,c.quote) if vi else fmt.tprintf("%s +%d g",name,c.quote)
    #partial switch c.status {
    case .Ready: return fmt.tprintf("%s | Bán được",base) if vi else fmt.tprintf("%s | ready to sell",base)
    case .Space:
        return fmt.tprintf("%s | Cần chỗ cho %d xu",base,c.pouch_gap) if vi else
            fmt.tprintf("%s | free %d g of pouch space",base,c.pouch_gap)
    case .Chest:
        if c.pouch_gap>0 {
            return fmt.tprintf("%s | Lấy từ rương, cần chỗ cho %d xu",base,c.pouch_gap) if vi else
                fmt.tprintf("%s | take from chest; free %d g",base,c.pouch_gap)
        }
        return fmt.tprintf("%s | Lấy từ rương trước",base) if vi else fmt.tprintf("%s | take from chest first",base)
    }
    return fmt.tprintf("%s | Chưa có, hãy chế biến",base) if vi else fmt.tprintf("%s | missing; cook at the farm",base)
}

town_errand_advice :: proc(g:^Game,stop:Town_Errand_Stop,vi:bool)->string {
    c:=town_errand_counter(g,stop)
    #partial switch stop {
    case .Seeds:
        if c.status==.Ready {return fmt.tprintf("%d giống đúng vụ có thể mua",c.count) if vi else fmt.tprintf("%d in-season seeds affordable",c.count)}
        if c.status==.Space {return "Không còn chỗ cho hạt đúng vụ." if vi else "Bag has no room for in-season seeds."}
    case .Animals:
        if c.status==.Ready {return fmt.tprintf("%d loài đủ xu và có chỗ nuôi",c.count) if vi else fmt.tprintf("%d species have room and funds",c.count)}
        if c.status==.Farm_Full {
            return fmt.tprintf("Trại đầy %d/%d. Xem Tìm nhà mới.",c.capacity,c.capacity) if vi else
                fmt.tprintf("Farm full %d/%d. See Rehome in Animal Care.",c.capacity,c.capacity)
        }
        if c.status==.Pen_Full {return "Khu nuôi đã mở đều đầy; trại còn chỗ." if vi else "Unlocked pens are full; the farm still has room."}
    case .Tools:
        if c.status==.Ready {return "Đủ xu và nguyên liệu nâng cấp." if vi else "Next deed: coins and materials ready."}
        if c.status==.At_Max {return "Đã đủ giấy đất." if vi else "All land deeds claimed."}
        if c.status==.Materials || c.status==.Coins || c.status==.Coins_And_Materials {return town_errand_tool_short(c,vi)}
    case .Market:
        if c.status==.Ready {return fmt.tprintf("%d món có thể bán ở chợ",c.count) if vi else fmt.tprintf("Items sellable now: %d",c.count)}
        if c.status==.Space {return "Túi xu không đủ chỗ cho một món." if vi else "Coin pouch too full for any sale."}
        return "Không có hàng để bán." if vi else "Nothing sellable in bag."
    case .Recipes:
        return town_errand_recipe_copy(c,vi)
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
