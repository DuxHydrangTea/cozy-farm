package cozy_farm_runtime

import "core:fmt"

SEED_BARTER_WHEAT :: 2
SEED_BARTER_SHORT :: "Need two wheat in bag"

seed_barter_reason :: proc(g:^Game)->string {
    if g==nil || g.panel!=.Seeds {return "Seed counter only"}
    if !has(g,.Wheat,SEED_BARTER_WHEAT) {return SEED_BARTER_SHORT}
    if g.inv[.Wheat_Seed]<0 || g.inv[.Wheat_Seed]>=INV_LIMIT {return "Bag is full"}
    return ""
}

seed_barter :: proc(g:^Game)->bool {
    if g==nil {return false}
    reason:=seed_barter_reason(g)
    if reason!="" {tell(g,reason);return false}
    if !give(g,.Wheat_Seed,1) {return false}
    // Consumption was already validated, and output is a separate stack.
    _=spend(g,.Wheat,SEED_BARTER_WHEAT)
    tell(g,"Exchanged two wheat for one wheat seed.")
    return true
}

seed_barter_row :: proc(g:^Game)->Trade_Row {
    return {"Wheat seed exchange",fmt.ctprintf("2 wheat -> 1 wheat seed | Bag wheat: %d",g.inv[.Wheat]),
        .Wheat,.None,seed_barter_reason(g),"Exchange",1,nil,.Standard}
}

seed_barter_detail_vi :: proc(wheat:int)->string {
    return fmt.tprintf("2 lúa mì đổi 1 hạt | Lúa trong túi: %d",wheat)
}

test_seed_barter :: proc() {
    g:=new_game()
    g.panel=.Seeds;g.coins=0;g.inv[.Wheat_Seed]=0;g.inv[.Wheat]=1;g.stash[.Wheat]=12
    buy:=trade_menu(&g).rows[0]
    before:=g
    test_require(!seed_barter(&g) && buy.item==.Wheat_Seed && buy.reason=="Not enough coins" &&
        g.inv==before.inv && g.stash==before.stash && g.coins==0,
        "seed barter will not use chest wheat or change the existing coin sale")
    g.inv[.Wheat]=4;g.inv[.Wheat_Seed]=INV_LIMIT
    before=g
    test_require(!seed_barter(&g) && g.inv==before.inv && g.stash==before.stash,
        "full seed stack prevents consuming any wheat")
    g.inv[.Wheat_Seed]=0
    m:=trade_menu(&g,5)
    i:=m.count-1
    old_menu:=trade_menu(&g,1)
    distinct_key:=trade_row_key(.Seeds,&m,i,g.level)!=trade_row_key(.Seeds,&old_menu,0,g.level)
    view:=Trade_View{panel=.Seeds,focus=-1}
    trade_focus_select(&view,&m,i,g.level)
    receipt:=trade_dispatch(&g,&view,&m,6,5,false,true,true,-1)
    m=trade_menu(&g,5)
    _=trade_dispatch(&g,&view,&m,6,5,false,true,true,-1)
    test_require(distinct_key && receipt.kind==.Barter && receipt.stock==1 && receipt.total==0 &&
        g.inv[.Wheat]==2 && g.inv[.Wheat_Seed]==1 && g.stash[.Wheat]==12 &&
        g.coins==0 && can_plant_crop(.Wheat,g.day,g.level),
        "one explicit seed exchange works at zero coins, remains one even with Shift, and a held key does not repeat")
    g.panel=.Market
    before=g
    test_require(!seed_barter(&g) && g.inv==before.inv && g.coins==before.coins,
        "seed exchange is unavailable at the Market")
}
