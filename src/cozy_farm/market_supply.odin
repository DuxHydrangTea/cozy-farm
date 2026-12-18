package cozy_farm_runtime

import "core:fmt"

@(rodata) MARKET_SUPPLY_CYCLE := [5]Beast{.Chicken,.Duck,.Cow,.Sheep,.Bee}
MARKET_SUPPLY_SOLD :: "Daily supply already bought"

Market_Supply_Offer :: struct {item:Item,beast:Beast,price:int,reason:string}

market_supply_offer :: proc(g:^Game)->(o:Market_Supply_Offer) {
    if g==nil || g.panel!=.Market || g.level<1 || !playable_day(g.day) || !order_at_market(g) {return}
    beast:=MARKET_SUPPLY_CYCLE[(g.day-1)%len(MARKET_SUPPLY_CYCLE)]
    if g.level<beast_unlock(beast) || beast_count(g,beast)<1 {return}
    o.beast,o.item=beast,beast_product(beast)
    quote:=sell_price(g,o.item)
    o.price=quote+(quote+3)/4 // ceil(125%), always above that day's buyback-to-Market price.
    if g.market_supply_day>=g.day {o.reason=MARKET_SUPPLY_SOLD}
    else if g.inv[o.item]<0 || g.inv[o.item]>=INV_LIMIT {o.reason="Bag is full"}
    else if g.coins<o.price || g.coins>TRADE_COIN_LIMIT {o.reason="Not enough coins"}
    return
}

market_supply_buy :: proc(g:^Game)->bool {
    o:=market_supply_offer(g)
    if o.item==.None || o.reason!="" {return false}
    if !give(g,o.item,1) {return false}
    g.coins-=o.price
    g.market_supply_day=g.day
    tell(g,"Bought today's one Market supply item.")
    return true
}

market_supply_owner_caption :: proc(o:Market_Supply_Offer,vi:bool)->string {
    if o.beast<=.None || o.beast>.Bee || o.item!=beast_product(o.beast) {return ""}
    return fmt.tprintf("Nguồn: %s | Mỗi ngày mua một",care_beast_vi(o.beast)) if vi else
        fmt.tprintf("Producer: %s | One purchase per day",beast_name(o.beast))
}

market_supply_icon_item :: proc(o:Market_Supply_Offer)->Item {
    if o.item==.Egg && o.beast==.Chicken {return .Egg}
    if o.item==.Milk && o.beast==.Cow {return .Milk}
    return .None
}

market_supply_row :: proc(o:Market_Supply_Offer)->Trade_Row {
    return {fmt.ctprintf("Daily supply: %s",item_name(o.item)),
        fmt.ctprintf("%s",market_supply_owner_caption(o,false)),.None,.None,o.reason,
        fmt.ctprintf("Buy 1 | %d g",o.price),1,nil,.Standard}
}

test_market_supply :: proc() {
    g:=new_game();g.day=1;g.area=.Town;g.player=STALL_POS[3]+{0,62};g.panel=.Market
    g.coins=1000;g.animals[0]={kind=.Chicken}
    test_require(market_supply_offer(&g).item==.None && !market_supply_buy(&g),
        "Market daily supply cannot bypass the opening farm level")
    g.level=4
    g.animals[1]={kind=.Duck};g.animals[2]={kind=.Cow};g.animals[3]={kind=.Sheep};g.animals[4]={kind=.Bee}
    fair:=true
    model_identity:=true
    producers_vi:=[5]string{"Gà","Vịt","Bò","Cừu","Ong"}
    for day in 1..=(4*DAYS_PER_SEASON) {
        g.day=day
        q:=market_supply_offer(&g)
        price:=market_quote(q.item,day)
        fair=fair && q.item!=.None && q.price==(price*5+3)/4 && q.price>price
        producer:=producers_vi[(day-1)%len(producers_vi)]
        vi:=market_supply_owner_caption(q,true)
        row:=market_supply_row(q)
        model_identity=model_identity && row.item==.None && row.reason==q.reason &&
            vi==fmt.tprintf("Nguồn: %s | Mỗi ngày mua một",producer) && vi_supported(vi) && vi_width(vi,14)<=698 &&
            market_supply_icon_item(q)==(q.item if q.item==.Egg || q.item==.Milk else .None)
    }
    test_require(model_identity && market_supply_icon_item({item=.Egg,beast=.Duck})==.None &&
        market_supply_owner_caption({},true)=="",
        "Market supply names its actual producer on all five days without becoming a normal sale row")
    test_require(fair,"Market daily supply follows all five owned species and no same-day resale can profit")
    g.day=3
    o:=market_supply_offer(&g)
    animals:=g.animals
    g.animals[2]={}
    test_require(o.item==.Milk && market_supply_offer(&g).item==.None,
        "Market daily supply never bootstraps an unowned production line")
    g.animals=animals
    g.coins=o.price-1
    before:=g
    test_require(!market_supply_buy(&g) && g==before,"Market daily supply one coin short cannot spend or stamp")
    g.coins+=1;g.inv[.Milk]=INV_LIMIT
    before=g
    test_require(!market_supply_buy(&g) && g==before,"Market daily supply full stack cannot spend or stamp")
    g.inv[.Milk]=INV_LIMIT-1
    m:=trade_menu(&g,TRADE_BATCH)
    row:=m.rows[m.count-1]
    receipt:=trade_activate_receipt(&g,row)
    test_require(receipt.kind==.Buy && receipt.item==.Milk && receipt.count==1 && receipt.total==-o.price &&
        g.inv[.Milk]==INV_LIMIT && g.coins==0 && g.market_supply_day==g.day && !market_supply_buy(&g),
        "Market daily supply Shift still buys exactly one and consumes its daily stamp")
    g.day+=1;g.coins=1000
    test_require(market_supply_offer(&g).item==.Wool && market_supply_buy(&g) && g.market_supply_day==g.day,
        "Market daily supply next dawn rotates the item and allows one more purchase")
}
