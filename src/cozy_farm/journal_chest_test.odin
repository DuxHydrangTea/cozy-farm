package cozy_farm_runtime

// Headless model of the Chest confirmation edge: use actual quantity, review,
// transfer and logging code, but no native key/pointer input or progress files.
journal_chest_test_confirm :: proc(s:^Session,item:Item)->bool {
    before:=log_probe(&s.game)
    defer log_change(s,before,.Farm)
    amount:=chest_units(s,item)
    if amount<1 || !chest_review_request(s,item,amount) {return false}
    return storage_transfer(&s.game,item,amount,s.chest_deposit)
}

test_journal_chest_summary :: proc() {
    g:=new_game()
    g.demo_mode=true
    g.day=ORDER_OPEN_DAY
    g.player=FARM_CHEST_POS
    g.inv[.Wheat]=9
    s:=Session{game=g,window_pause={focused=true}}
    chest_open(&s)
    s.chest_qty=2
    blank:=s.journey.count==0 && !journal_chest_test_confirm(&s,.None)
    first:=journal_chest_test_confirm(&s,.Wheat)
    test_require(blank && !first && s.chest_review.armed && s.chest_review.impact.courier_loss &&
        s.game.inv==g.inv && s.game.stash==g.stash && s.journey.count==0,
        "Daybook Chest records neither opening, an unavailable amount nor the risk review")

    deposited:=journal_chest_test_confirm(&s,.Wheat)
    out:=journal_day_summary(&s.journey,g.day)
    test_require(deposited && !s.chest_review.armed && s.game.inv[.Wheat]==0 && s.game.stash[.Wheat]==9 &&
        out.events==1 && out.sources[.Farm]==1 && out.items.units_out==9 && out.items.units_in==0 &&
        out.items.top==.Wheat && out.items.top_delta==-9 && out.coin_in==0 && out.coin_out==0,
        "Daybook Chest confirmed deposit logs one exact bag outflow and no coin change")

    s.chest_deposit=false
    withdrawn:=journal_chest_test_confirm(&s,.Wheat)
    paired:=journal_day_summary(&s.journey,g.day)
    test_require(withdrawn && s.game.inv==g.inv && s.game.stash==g.stash &&
        paired.events==2 && paired.sources[.Farm]==2 && paired.items.units_in==9 &&
        paired.items.units_out==9 && paired.items.top==.None && paired.items.top_delta==0,
        "Daybook Chest withdrawal logs one opposite flow without duplicating or losing the deposit")

    logged:=s.journey
    no_stock:=journal_chest_test_confirm(&s,.Wheat)
    test_require(!no_stock && s.journey==logged && s.game.inv==g.inv && s.game.stash==g.stash &&
        s.game.day==g.day && s.game.clock==g.clock && s.game.coins==g.coins &&
        s.game.order_claim_day==g.order_claim_day && s.game.save_token==g.save_token,
        "Daybook Chest unsuccessful repeat creates no row or progress change")
}
