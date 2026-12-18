package cozy_farm_runtime

import "core:fmt"
import "core:strings"

Festival_Trade_Status :: enum { No_Stock, Seed_Level, Pouch_Limit, Ready, Chest_Stock }
Festival_Market_Reference :: struct {
    item: Item,
    quote,stock,seed_level,chest,wallet_gap:int,
    status: Festival_Trade_Status,
}

@(rodata) FESTIVAL_MARKET_CROPS := [4]Crop{.Berry,.Sunflower,.Moon_Plum,.Snow_Turnip}

// This is the ordinary Market's live selling quote, not a festival-only offer.
festival_market_reference :: proc(g:^Game) -> Festival_Market_Reference {
    crop:=FESTIVAL_MARKET_CROPS[season(g.day)]
    item:=crop_produce(crop)
    ref:=Festival_Market_Reference{
        item=item,
        quote=sell_price(g,item),
        stock=g.inv[item],
        chest=g.stash[item],
        seed_level=crop_unlock(crop),
    }
    ref.wallet_gap=max(0,ref.quote-max(0,TRADE_COIN_LIMIT-g.coins))
    if ref.stock<=0 {
        if ref.chest>0 {ref.status=.Chest_Stock}
        else if g.level<ref.seed_level { ref.status=.Seed_Level }
    } else if sell_reason(g,item,1)!="" {
        ref.status=.Pouch_Limit
    } else {
        ref.status=.Ready
    }
    return ref
}

festival_market_tip :: proc(g:^Game) -> cstring {
    ref:=festival_market_reference(g)
    status:cstring
    switch ref.status {
    case .No_Stock: status="Need harvest"
    case .Seed_Level: status=fmt.ctprintf("Seed needs Lv.%d",ref.seed_level)
    case .Pouch_Limit: status="Pouch too full"
    case .Ready: status="Ready to sell"
    case .Chest_Stock: status="Take from chest"
    }
    return fmt.ctprintf("Market sale: %s %d g each  |  Bag %d  |  %s",item_name(ref.item),ref.quote,ref.stock,status)
}

festival_market_copy :: proc(g:^Game,vi:bool)->string {
    r:=festival_market_reference(g)
    name:=chest_vi_item(r.item) if vi else string(item_name(r.item))
    base:=fmt.tprintf("%s %d xu/món | Túi %d | Rương %d",name,r.quote,r.stock,r.chest) if vi else
        fmt.tprintf("%s %d g each | Bag %d | Chest %d",name,r.quote,r.stock,r.chest)
    status:string
    switch r.status {
    case .No_Stock: status="Cần thu hoạch" if vi else "Need harvest"
    case .Seed_Level: status=fmt.tprintf("Hạt cần cấp %d",r.seed_level) if vi else fmt.tprintf("Seed needs L%d",r.seed_level)
    case .Pouch_Limit: status=fmt.tprintf("Cần chỗ cho %d xu",r.wallet_gap) if vi else fmt.tprintf("Free %d g in pouch",r.wallet_gap)
    case .Ready: status="Bán được" if vi else "Ready to sell"
    case .Chest_Stock:
        status="Lấy từ rương trước" if vi else "Take from chest first"
        if r.wallet_gap>0 {
            status=fmt.tprintf("Lấy rương; cần chỗ cho %d xu",r.wallet_gap) if vi else
                fmt.tprintf("Take from chest; free %d g",r.wallet_gap)
        }
    }
    return fmt.tprintf("%s | %s",base,status)
}

test_festival_market_tip :: proc() {
    g:=new_game()
    expected:=[4]Item{.Berry,.Sunflower,.Moon_Plum,.Snow_Turnip}
    all_current,all_compact:=true,true
    for want,i in expected {
        g.day=1+i*DAYS_PER_SEASON
        ref:=festival_market_reference(&g)
        tip:=string(festival_market_tip(&g))
        if ref.item!=want || ref.quote!=sell_price(&g,want) || ref.stock!=0 || !strings.contains(tip,"Market sale") { all_current=false }
        if len(tip)>76 { all_compact=false }
    }
    test_require(all_current && all_compact,"festival board uses real per-season Market sale quotes and compact labels")
    g.day=1+2*DAYS_PER_SEASON
    test_require(festival_market_reference(&g).status==.Seed_Level && strings.contains(string(festival_market_tip(&g)),"Seed needs Lv.4"),
        "festival guide distinguishes empty bags and a locked featured seed")
    g.level=4
    test_require(festival_market_reference(&g).status==.No_Stock,"unlocked crop with no inventory still needs a harvest")
    g.level=0
    g.inv[.Moon_Plum]=2
    g.coins=100
    test_require(festival_market_reference(&g).status==.Ready && strings.contains(string(festival_market_tip(&g)),"Bag 2"),
        "normal Market accepts existing produce regardless of seed unlock")
    g.coins=TRADE_COIN_LIMIT-sell_price(&g,.Moon_Plum)+1
    before:=g
    test_require(festival_market_reference(&g).status==.Pouch_Limit && strings.contains(string(festival_market_tip(&g)),"Pouch too full"),
        "festival guide detects insufficient coin room without selling")
    test_require(g.day==before.day && g.clock==before.clock && g.coins==before.coins && g.inv==before.inv && g.save_token==before.save_token,
        "festival Market hint does not mutate time, bag, coins or saved state")
}

