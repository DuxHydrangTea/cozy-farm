package cozy_farm_runtime

import "core:fmt"

// A read-only, one-unit shopping note for the currently focused counter.
// It never reserves an item, changes the scratch itinerary or runs a purchase.
Town_Counter_Prep_Kind :: enum {
    None, Seed, Animal, Deed_Material, Deed_Coins, Deed_Ready, Sale, Courier_Only,
    Special_In_Bag, Special_In_Chest, Special_Cook, Special_Material,
}

Town_Counter_Prep :: struct {
    kind: Town_Counter_Prep_Kind,
    item: Item, beast: Beast,
    // Material: bag deficit and its available chest portion. Sale: price for one.
    missing, chest, price, balance: int,
}

town_prep_material :: proc(g:^Game,mats:[3]Trade_Material,kind:Town_Counter_Prep_Kind)->Town_Counter_Prep {
    for m in mats {
        if m.item==.None || m.count<=g.inv[m.item] {continue}
        need:=m.count-g.inv[m.item]
        return {kind=kind,item=m.item,missing=need,chest=min(need,max(0,g.stash[m.item]))}
    }
    return {}
}

town_counter_prep :: proc(g:^Game,stop:Town_Errand_Stop)->(p:Town_Counter_Prep) {
    if g==nil {return}
    switch stop {
    case .None:
    case .Seeds:
        for seed in TRADE_SEEDS {
            cost:=seed_price(seed)
            if seed_reason(g,seed,1)!="" || (p.kind!=.None && cost>=p.price) {continue}
            p={kind=.Seed,item=seed,price=cost,balance=g.coins-cost}
        }
    case .Animals:
        for beast in TRADE_STOCK {
            cost:=animal_price(beast)
            if animal_reason(g,beast)!="" || (p.kind!=.None && cost>=p.price) {continue}
            p={kind=.Animal,beast=beast,price=cost,balance=g.coins-cost}
        }
    case .Tools:
        if g.level<0 || g.level>=len(TRADE_UPGRADES) {return}
        u:=TRADE_UPGRADES[g.level]
        p=town_prep_material(g,u.materials,.Deed_Material)
        cost:=scaled_trade_price(u.coins)
        p.price=cost;p.balance=g.coins-cost
        if p.kind==.None {p.kind=.Deed_Ready if p.balance>=0 else .Deed_Coins}
    case .Market:
        order:=order_offer(g)
        keep:=order.item!=.None && order.status!=.Claimed && order.status!=.Unavailable
        held:=false
        for item in Item {
            quote:=sell_price(g,item)
            if trade_sale_reason(g,item,1,quote)!="" {continue}
            if keep && item==order.item && g.inv[item]<=order.amount {held=true;continue}
            if p.kind==.None || quote>p.price {
                p={kind=.Sale,item=item,price=quote,balance=g.coins+quote}
            }
        }
        if held && p.kind==.None {p={kind=.Courier_Only,item=order.item}}
    case .Recipes:
        special:=special_item(g)
        quote:=special_quote(g)
        if g.inv[special]>0 || g.stash[special]>0 {
            p.kind=.Special_In_Bag if g.inv[special]>0 else .Special_In_Chest
            p.item=special;p.price=quote
            p.missing=max(0,quote-(TRADE_COIN_LIMIT-g.coins))
            return
        }
        for recipe in TRADE_RECIPES {
            if recipe.output!=special || recipe.level>g.level {continue}
            p=town_prep_material(g,recipe.materials,.Special_Material)
            if p.kind==.None {p={kind=.Special_Cook,item=special,price=quote}}
            return
        }
    }
    return
}

town_counter_prep_copy :: proc(p:Town_Counter_Prep,vi:bool)->(title,detail:string) {
    name:=chest_vi_item(p.item) if vi else string(item_name(p.item))
    switch p.kind {
    case .None: return
    case .Seed,.Animal:
        if p.kind==.Animal {name=care_beast_vi(p.beast) if vi else string(beast_name(p.beast))}
        title="Mua lẻ rẻ nhất hiện tại" if vi else "Lowest-cost standard purchase now"
        detail=fmt.tprintf("1 %s: %d xu | Còn %d xu sau khi mua.",name,p.price,p.balance) if vi else
            fmt.tprintf("1 %s: %d coins | %d coins left after buying.",name,p.price,p.balance)
    case .Deed_Material,.Special_Material:
        title="Giấy đất thường: nguyên liệu thiếu đầu tiên" if vi else "Standard deed: first missing material"
        if p.kind==.Special_Material {title="Món đặc biệt: nguyên liệu thiếu đầu tiên" if vi else "Today's special: first missing ingredient"}
        detail=fmt.tprintf("%s: thiếu %d trong túi | Lấy %d từ rương, tìm thêm %d.",name,p.missing,p.chest,p.missing-p.chest) if vi else
            fmt.tprintf("%s: bag short %d | Take %d from chest, find %d more.",name,p.missing,p.chest,p.missing-p.chest)
    case .Deed_Coins,.Deed_Ready:
        title="Giấy đất thường: đủ nguyên liệu trong túi" if vi else "Standard deed: all materials are in your bag"
        if p.kind==.Deed_Coins {
            detail=fmt.tprintf("Giá %d xu | Cần thêm %d xu.",p.price,-p.balance) if vi else
                fmt.tprintf("Price: %d coins | Bring %d more coins.",p.price,-p.balance)
        } else {
            detail=fmt.tprintf("Giá %d xu | Còn %d xu sau khi mua.",p.price,p.balance) if vi else
                fmt.tprintf("Price: %d coins | %d coins left after buying.",p.price,p.balance)
        }
    case .Sale:
        title="Bán lẻ giá cao nhất mà vẫn giữ hàng cho đơn hôm nay" if vi else "Best single sale without using today's courier goods"
        detail=fmt.tprintf("1 %s: +%d xu | Số dư sau khi bán: %d xu.",name,p.price,p.balance) if vi else
            fmt.tprintf("1 %s: +%d coins | Balance after selling: %d.",name,p.price,p.balance)
    case .Courier_Only:
        title="Giữ hàng cho đơn hôm nay" if vi else "Keeping today's courier goods"
        detail=fmt.tprintf("Chỉ bán được %s đang cần cho đơn. Bạn vẫn có thể bán ở Chợ.",name) if vi else
            fmt.tprintf("Only the order's %s fits a sale. You can still choose to sell it at the Market.",name)
    case .Special_In_Bag,.Special_In_Chest:
        title="Món đặc biệt: có sẵn trong túi" if vi else "Today's special: already in your bag"
        if p.kind==.Special_In_Chest {title="Món đặc biệt: lấy 1 từ rương ở trại" if vi else "Today's special: take one from the farm chest"}
        if p.missing>0 {
            detail=fmt.tprintf("%s: +%d xu | Cần chừa thêm %d xu trong túi tiền.",name,p.price,p.missing) if vi else
                fmt.tprintf("%s: +%d coins | Free %d more coins of pouch space.",name,p.price,p.missing)
        } else {
            detail=fmt.tprintf("%s: +%d xu | Túi tiền còn đủ chỗ.",name,p.price) if vi else
                fmt.tprintf("%s: +%d coins | Payout fits your pouch.",name,p.price)
        }
    case .Special_Cook:
        title="Món đặc biệt: đã có nguyên liệu trong túi" if vi else "Today's special: ingredients are in your bag"
        detail=fmt.tprintf("Có thể nấu 1 %s ở trại.",name) if vi else fmt.tprintf("You can cook 1 %s at the farm.",name)
    }
    return
}
