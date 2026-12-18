package cozy_farm_runtime

replay_town_courier_festival :: proc() {
    g:=new_game()
    g.day=DAYS_PER_SEASON
    g.clock=FESTIVAL_OPEN
    g.area=.Town
    g.player=TOWN_START
    posted:=order_offer(&g)
    g.inv[.Berry]=posted.amount+2
    before:=g
    first:=festival_market_reference(&g)
    remote_declined:=order_delivery_status(&g)==.Too_Far && !order_turn_in(&g) &&
        g.inv==before.inv && g.coins==before.coins && g.order_claim_day==0
    face,found:=route_market_approach(.Market)
    g.player=face
    handed:=order_turn_in(&g)
    duplicate:=order_turn_in(&g)
    last:=festival_market_reference(&g)
    test_require(posted.item==.Berry && festival_active(&g) && remote_declined && found &&
        handed && !duplicate && order_offer(&g).status==.Claimed && g.order_claim_day==before.day &&
        first.item==.Berry && last.item==first.item && last.quote==first.quote && last.quote==sell_price(&g,.Berry) &&
        first.stock==posted.amount+2 && last.stock==2 && g.coins==before.coins+posted.reward &&
        g.day==before.day && g.clock==before.clock && g.stash==before.stash,
        "matrix/town/courier sale quote independent of the active festival")
}

replay_town_market_chest :: proc() {
    g:=new_game()
    g.player=FARM_CHEST_POS
    g.inv[.Wheat]=8
    put_away:=storage_transfer(&g,.Wheat,5,true)
    placed:=g.stash
    swap_area(&g)
    face,found:=route_market_approach(.Market)
    g.player=face
    g.panel=.Market
    q:=sell_price(&g,.Wheat)
    g.coins=TRADE_COIN_LIMIT-2*q
    before:=g
    over_cap:=!sell(&g,.Wheat,3) && g.inv==before.inv && g.coins==before.coins && g.stash==placed
    menu:=trade_menu(&g,TRADE_BATCH,.Harvest)
    view:=Trade_View{panel=.Market,filter=.Harvest,focus=-1}
    trade_dispatch(&g,&view,&menu,6,TRADE_BATCH,true,false,false,0)
    test_require(put_away && found && before.inv[.Wheat]==3 && placed[.Wheat]==5 &&
        storage_transfer_limit(&g,.Wheat,false)==0 && over_cap && menu.count==1 &&
        menu.rows[0].count==2 && view.receipt.kind==.Sell && view.receipt.total==2*q &&
        g.inv[.Wheat]==1 && g.stash==placed && g.coins==TRADE_COIN_LIMIT && g.clock==before.clock,
        "matrix/town/market pouch cap remains atomic across stash and bag")
}

replay_town_artisan_outlet :: proc() {
    g:=new_game()
    g.day=1+2*DAYS_PER_SEASON
    g.level=4
    g.panel=.Processor
    g.inv[.Moon_Plum]=2
    g.inv[.Pumpkin]=1
    raw:=g.inv
    coin:=g.coins
    atomic:=!craft(&g,.Moon_Preserve,2) && g.inv==raw && g.coins==coin
    made:=craft(&g,.Moon_Preserve,1)
    clean_inputs:=g.inv[.Moon_Plum]==1 && g.inv[.Pumpkin]==0 && g.inv[.Moon_Preserve]==1
    swap_area(&g)
    g.panel=.Recipes
    wrong_outlet:=!sell_special(&g,.Moon_Preserve) && g.coins==coin && g.inv[.Moon_Preserve]==1
    g.panel=.Market
    q:=sell_price(&g,.Moon_Preserve)
    menu:=trade_menu(&g,TRADE_BATCH,.Prepared)
    view:=Trade_View{panel=.Market,filter=.Prepared,focus=-1}
    trade_dispatch(&g,&view,&menu,6,TRADE_BATCH,true,false,false,0)
    test_require(atomic && made && clean_inputs && wrong_outlet && q>sell_price(&g,.Moon_Plum)+sell_price(&g,.Pumpkin) &&
        menu.count==1 && menu.rows[0].item==.Moon_Preserve && view.receipt.kind==.Sell &&
        view.receipt.count==1 && view.receipt.total==q && g.coins==coin+q &&
        g.inv[.Moon_Preserve]==0 && g.inv[.Moon_Plum]==1 && g.order_claim_day==0,
        "matrix/town/artisan inputs and paying Prepared outlet agree")
}

replay_town_moving_npc_readonly :: proc() {
    g:=new_game()
    g.day=6
    g.player=GATE_FARM+{0,40}
    g.guide.pin=.Mira
    g.inv[.Berry]=2
    history:=g
    quote_before:=festival_market_reference(&g)
    order_before:=order_offer(&g)
    gate,label,cross_room:=quest_waypoint_target(&g)
    target:=target_at(&g,g.player)
    crossed:=interact(&g,target)
    if crossed { swap_area(&g) }
    first,_,first_active:=quest_waypoint_target(&g)
    g.player=first
    initial_focus:=focus_town_candidates(&g)
    work:=g.clock
    world_step(&g,24)
    moved,_,moved_active:=quest_waypoint_target(&g)
    focus_at_old:=focus_town_candidates(&g)
    quote_after:=festival_market_reference(&g)
    order_after:=order_offer(&g)
    test_require(cross_room && label!=nil && gate==GATE_FARM && target.kind==.Gate && crossed &&
        g.area==.Town && first_active && initial_focus.count==1 && initial_focus.entries[0].target==Target{.NPC,0} &&
        moved_active && moved==npc_position(&g,0) && moved!=first && g.player==first && focus_at_old.count==0 &&
        quote_before==quote_after && order_before==order_after && g.coins==history.coins &&
        g.inv==history.inv && g.stash==history.stash && g.order_claim_day==0 && g.day==history.day && g.clock==work+24,
        "matrix/town/crossing retargets the moving NPC without an economic action")
}

test_replay_town_matrix :: proc() {
    replay_town_courier_festival()
    replay_town_market_chest()
    replay_town_artisan_outlet()
    replay_town_moving_npc_readonly()
}

