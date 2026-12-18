package cozy_farm_runtime

import "core:fmt"

SEED_BUNDLE_WHEAT :: 3
SEED_BUNDLE_SEASON :: 2
SEED_BUNDLE_TOTAL :: SEED_BUNDLE_WHEAT+SEED_BUNDLE_SEASON

@(rodata) SEED_BUNDLE_CROPS := [4]Crop{.Berry,.Melon,.Pumpkin,.Snow_Turnip}

Seed_Bundle_Offer :: struct {seasonal:Item, price:int, reason:string}

seed_bundle_offer :: proc(g:^Game)->(o:Seed_Bundle_Offer) {
    if g==nil || g.panel!=.Seeds || !playable_day(g.day) {return {reason="Seed counter only"}}
    crop:=SEED_BUNDLE_CROPS[season(g.day)]
    o.seasonal=crop_seed(crop)
    o.price=seed_price(.Wheat_Seed)*SEED_BUNDLE_WHEAT+seed_price(o.seasonal)*SEED_BUNDLE_SEASON
    if g.level<crop_unlock(crop) {o.reason="Upgrade your farm first"}
    else if !can_plant_crop(crop,g.day,g.level) || !can_plant_crop(.Wheat,g.day,g.level) {o.reason="Out of season"}
    else if g.inv[.Wheat_Seed]<0 || g.inv[o.seasonal]<0 ||
        g.inv[.Wheat_Seed]>INV_LIMIT-SEED_BUNDLE_WHEAT || g.inv[o.seasonal]>INV_LIMIT-SEED_BUNDLE_SEASON {
        o.reason="Bag is full"
    } else if g.coins<o.price {o.reason="Not enough coins"}
    return
}

seed_bundle_buy :: proc(g:^Game)->bool {
    if g==nil {return false}
    o:=seed_bundle_offer(g)
    if o.reason!="" {tell(g,o.reason);return false}
    // Both distinct outputs and the full price are validated before writing any of them.
    g.inv[.Wheat_Seed]+=SEED_BUNDLE_WHEAT
    g.inv[o.seasonal]+=SEED_BUNDLE_SEASON
    g.coins-=o.price
    tell(g,"Seasonal seed basket added to your bag.")
    return true
}

seed_bundle_row :: proc(g:^Game)->Trade_Row {
    o:=seed_bundle_offer(g)
    detail:=fmt.ctprintf("%d wheat seed + %d %s",SEED_BUNDLE_WHEAT,SEED_BUNDLE_SEASON,item_name(o.seasonal))
    action:=fmt.ctprintf("Buy basket | %d g",o.price)
    return {"Seasonal seed basket",detail,.None,.None,o.reason,action,1,nil,.Standard}
}

test_seed_bundle :: proc() {
    all:=true
    for crop,i in SEED_BUNDLE_CROPS {
        g:=new_game();g.day=i*DAYS_PER_SEASON+1;g.level=4;g.panel=.Seeds
        seed:=crop_seed(crop)
        cost:=3*seed_price(.Wheat_Seed)+2*seed_price(seed)
        g.coins=cost
        before:=g
        m:=trade_menu(&g,TRADE_BATCH)
        row:=m.rows[m.count-2]
        receipt:=trade_activate_receipt(&g,row)
        all=all && receipt.kind==.Seed_Bundle && receipt.item==seed && receipt.count==5 &&
            receipt.total==-cost && before.coins-g.coins==cost &&
            g.inv[.Wheat_Seed]==before.inv[.Wheat_Seed]+3 && g.inv[seed]==before.inv[seed]+2 &&
            g.stash==before.stash && m.rows[0].item==.Wheat_Seed && m.rows[m.count-1].item==.Wheat
    }
    test_require(all,"seasonal seed bundle uses exactly the two in-season SKUs, full single-item price, one bundle on Shift")
    g:=new_game();g.day=3*DAYS_PER_SEASON+1;g.level=0;g.panel=.Seeds
    offer:=seed_bundle_offer(&g)
    test_require(offer.reason=="Upgrade your farm first","winter seed bundle preserves the plantable farm-level gate")
    g.level=4;g.coins=offer.price-1
    before:=g
    test_require(!seed_bundle_buy(&g) && g.inv==before.inv && g.coins==before.coins,
        "one coin short never buys the partial seasonal seed basket")
    g.coins=offer.price
    g.inv[offer.seasonal]=INV_LIMIT-1
    before=g
    test_require(!seed_bundle_buy(&g) && g.inv==before.inv && g.coins==before.coins,
        "one seasonal seed slot short never applies the wheat portion")
    g.inv[offer.seasonal]=INV_LIMIT-2;g.inv[.Wheat_Seed]=INV_LIMIT-3
    test_require(seed_bundle_buy(&g) && g.coins==0 && g.inv[offer.seasonal]==INV_LIMIT &&
        g.inv[.Wheat_Seed]==INV_LIMIT,"exact money and both exact capacities work")
}
