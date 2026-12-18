package cozy_farm_runtime

Trade_Recipe_Variant :: enum { Standard, Egg_Free, Save_Seeds }

EGG_FREE_CHEESE :: Trade_Recipe{.Cheese,2,{{.Milk,2},{},{}}}

trade_recipe_definition :: proc(output:Item,variant:Trade_Recipe_Variant)->(Trade_Recipe,bool) {
    switch variant {
    case .Standard:
        for recipe in TRADE_RECIPES {if recipe.output==output {return recipe,true}}
    case .Egg_Free:
        if output==.Cheese {return EGG_FREE_CHEESE,true}
    case .Save_Seeds:
        for recipe in WORKSHOP_SEED_RECIPES {if recipe.output==output {return recipe,true}}
    }
    return {},false
}

test_egg_free_cheese :: proc() {
    g:=new_game();g.level=2;g.panel=.Processor
    g.inv[.Milk]=4;g.inv[.Egg]=1
    m:=trade_menu(&g,TRADE_BATCH)
    alt:=m.count-1
    normal:=1
    standard,alternate:=m.rows[normal],m.rows[alt]
    normal_key:=trade_row_key(g.panel,&m,normal,g.level)
    alt_key:=trade_row_key(g.panel,&m,alt,g.level)
    normal_offer:=trade_menu(&g,1)
    view:=Trade_View{panel=.Processor,focus=-1}
    trade_focus_select(&view,&m,alt,g.level)
    trade_focus_reconcile(&view,&normal_offer,6,g.level)
    test_require(standard.item==.Cheese && standard.count==1 && alternate.item==.Cheese &&
        alternate.variant==.Egg_Free && alternate.count==2 && normal_key!=alt_key &&
        view.key==alt_key && normal_offer.rows[view.focus].variant==.Egg_Free,
        "egg-free Cheese has distinct workshop focus and preview from the standard recipe")
    receipt:=trade_activate_receipt(&g,alternate)
    test_require(receipt.kind==.Craft && receipt.count==2 && g.inv[.Milk]==0 &&
        g.inv[.Egg]==1 && g.inv[.Cheese]==2,
        "egg-free Cheese consumes two milk per batch without consuming any eggs")
    g.inv[.Milk]=1
    std:=trade_menu(&g,1)
    test_require(trade_activate_receipt(&g,std.rows[normal]).kind==.Craft &&
        g.inv[.Milk]==0 && g.inv[.Egg]==0 && g.inv[.Cheese]==3,
        "standard Cheese still consumes one milk and one egg")
    g.inv[.Milk]=3;g.inv[.Cheese]=INV_LIMIT
    before:=g
    test_require(!craft(&g,.Cheese,1,.Egg_Free) && g.inv==before.inv,
        "full output stack does not spend milk")
    g.level=1
    test_require(!craft(&g,.Cheese,1,.Egg_Free) && g.inv==before.inv,
        "the alternate Cheese route retains its level gate")
    g.level=2;g.inv[.Cheese]=0;g.inv[.Milk]=1
    before=g
    test_require(!craft(&g,.Cheese,1,.Egg_Free) && !craft(&g,.Bread,1,.Egg_Free) && g.inv==before.inv,
        "missing milk or pretending to craft another alternate recipe cannot consume items")
    balance:=true
    for day in 1..=(4*DAYS_PER_SEASON) {
        g.day=day
        a:=artisan_spread(&g,.Cheese,1,.Egg_Free)
        s:=artisan_spread(&g,.Cheese,1)
        expected:=sell_price(&g,.Milk)*2
        balance=balance && a.valid && s.valid && a.raw==expected && a.delta<=s.delta && a.prepared==s.prepared
    }
    test_require(balance,"egg-free Cheese spread uses both milk inputs and never outperforms the standard recipe at equal sale price")
}
