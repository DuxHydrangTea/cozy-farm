package cozy_farm_runtime

import rl "vendor:raylib"

click_town_matrix_session :: proc(g:Game) -> Session {
    return {game=g,camera=fit_camera(g.player,g.player,1)}
}

click_town_matrix_no_trade :: proc(g,before:^Game) -> bool {
    return g.area==before.area && g.day==before.day && g.inv==before.inv &&
        g.stash==before.stash && g.coins==before.coins &&
        g.order_claim_day==before.order_claim_day && g.save_token==before.save_token
}

// The caller owns the one QA window. The existing raylib automation helpers
// press and release the real pointer; nothing here opens or saves a profile.
test_click_town_matrix :: proc() {
    g:=practice_town_setup()
    s:=click_town_matrix_session(g)
    before:=s.game
    qa_click_world(&s,STALL_POS[3])
    test_require(s.game.panel==.Market && s.game.demo_mode &&
        click_town_matrix_no_trade(&s.game,&before),
        "click-matrix/town/reachable Market counter click opens without trading")

    menu:=trade_menu(&s.game,1,.All)
    r:=trade_row_rect(trade_rect(),0)
    pixel:=rl.Vector2{r.x+r.width/2,r.y+r.height/2}
    quote:=sell_price(&s.game,.Wheat)
    rl.PlayAutomationEvent({type=QA_MOUSE_POS,params={i32(pixel.x),i32(pixel.y),0,0}})
    qa_tick(&s,0.017)
    hover_did_not_trade:=click_town_matrix_no_trade(&s.game,&before)
    expected:=before.inv
    expected[.Wheat]-=1
    qa_click_screen(&s,pixel)
    test_require(menu.count==1 && menu.rows[0].item==.Wheat && quote>0 &&
        hover_did_not_trade && s.game.panel==.Market && s.game.inv==expected &&
        s.game.stash==before.stash && s.game.coins==before.coins+quote &&
        s.game.order_claim_day==before.order_claim_day && s.game.save_token==before.save_token,
        "click-matrix/town/hover is inert and a Market row click sells exactly one")

    g=practice_town_setup()
    g.day=ORDER_OPEN_DAY
    s=click_town_matrix_session(g)
    qa_press_key(&s,.G)
    offer:=order_offer(&s.game)
    before=s.game
    button:=order_button(order_rect())
    confirm:=rl.Vector2{button.x+button.width/2,button.y+button.height/2}
    qa_click_screen(&s,confirm)
    armed_only:=s.order_armed && click_town_matrix_no_trade(&s.game,&before) && s.journey.count==0
    expected=before.inv
    expected[offer.item]-=offer.amount
    qa_click_screen(&s,confirm)
    committed:=!s.order_armed && s.game.inv==expected &&
        s.game.coins==before.coins+offer.reward && s.game.order_claim_day==before.day &&
        s.game.stash==before.stash && s.game.save_token==before.save_token
    delivered:=s.game
    qa_click_screen(&s,confirm)
    test_require(before.panel==.Orders && s.game.panel==.Orders &&
        offer.status==.Ready && offer.item!=.None && offer.amount>0 && offer.reward>0 &&
        armed_only && committed && !s.order_armed &&
        click_town_matrix_no_trade(&s.game,&delivered),
        "click-matrix/town/Courier first click only arms and second pays once")
    s.journey.filter=.Quest
    rows,n:=log_visible(&s.journey)
    rollup:=journal_day_summary(&s.journey,s.game.day)
    test_require(n==3 && rows[0].kind==.Courier_Delivered && rows[0].item==offer.item &&
        rollup.courier==1 && rollup.coin_in==offer.reward && rollup.items.units_out==offer.amount &&
        rollup.sources[.Trade]==0,"Courier logs one Quest marker and one pair of actual deltas")

    g=practice_town_setup()
    g.day=ORDER_OPEN_DAY
    g.player=GATE_TOWN
    s=click_town_matrix_session(g)
    qa_press_key(&s,.G)
    before=s.game
    qa_click_screen(&s,confirm)
    remote_first:=!s.order_armed && click_town_matrix_no_trade(&s.game,&before)
    qa_click_screen(&s,confirm)
    test_require(before.panel==.Orders && s.game.panel==.Orders &&
        order_offer(&s.game).status==.Ready && !order_at_market(&s.game) &&
        remote_first && !s.order_armed && click_town_matrix_no_trade(&s.game,&before) && s.journey.count==0,
        "click-matrix/town/remote Courier clicks neither arm nor deliver")
    test_quest_conversation_one_frame()
}
