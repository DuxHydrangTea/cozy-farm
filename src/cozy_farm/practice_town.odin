package cozy_farm_runtime

PRACTICE_TOWN_WHEAT :: 6
PRACTICE_TOWN_CLOCK :: f32(104)

practice_town_setup :: proc() -> Game {
    g:=new_game()
    g.demo_mode=true
    g.area=.Town
    g.clock=PRACTICE_TOWN_CLOCK
    g.player=STALL_POS[3]+ROUTE_MARKET_FACE_OFFSET
    // This rehearsal begins just after harvesting the ordinary starter plots.
    g.inv[.Wheat_Seed]=0
    g.inv[.Wheat]=PRACTICE_TOWN_WHEAT
    return g
}

test_practice_town :: proc() {
    g:=practice_town_setup()
    original:=new_game()
    mark,found:=route_market_approach(.Market)
    target:=target_at(&g,g.player)
    test_require(g.demo_mode && g.day==1 && g.area==.Town && g.panel==.None &&
        found && g.player==mark && target==Target{.Stall,3} &&
        !world_blocks(.Town,mark+{0,10},mark),"Town practice starts with the real Market in interaction reach and no open shop")
    test_require(g.coins==original.coins && g.inv[.Wheat]==PRACTICE_TOWN_WHEAT &&
        g.inv[.Wheat_Seed]==0 && g.save_token==original.save_token &&
        g.save_profile==original.save_profile && g.order_claim_day==0,
        "Town practice starts modestly and never pretends to have loaded a save")
    g.panel=STALL_PANELS[target.index]
    menu:=trade_menu(&g,TRADE_BATCH,.All)
    quote:=sell_price(&g,.Wheat)
    view:=Trade_View{panel=.Market,focus=-1}
    start:=g
    test_require(g.panel==.Market && menu.count==1 && menu.rows[0].item==.Wheat &&
        menu.rows[0].count==5 && quote==market_quote(.Wheat,g.day),
        "Town practice offers the normal live Market quote and ordinary Shift/RT preview")
    trade_dispatch(&g,&view,&menu,6,TRADE_BATCH,true,false,false,0)
    test_require(g.inv[.Wheat]==1 && g.coins==start.coins+5*quote && view.receipt.kind==.Sell &&
        view.receipt.count==5 && view.receipt.unit==quote && view.receipt.total==5*quote &&
        g.order_claim_day==0 && g.save_token==start.save_token,
        "Town practice sells through real batch rules with exact payment and no save/order side effects")
    again:=practice_town_setup()
    fresh:=practice_town_setup()
    test_require(again.demo_mode && again.area==fresh.area && again.player==fresh.player &&
        again.day==fresh.day && again.clock==fresh.clock && again.coins==original.coins &&
        again.inv==fresh.inv && again.stash==fresh.stash && again.inv[.Wheat]==PRACTICE_TOWN_WHEAT &&
        again.panel==.None && again.save_token==original.save_token,
        "reopening Town practice always creates a fresh independent encounter")
}

