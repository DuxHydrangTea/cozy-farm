package cozy_farm_runtime

Window_Trade_Test_Frame :: struct {ran, f5_forwarded, delivered:bool}

// Mirrors the input dispatch boundary without asking Raylib about a mouse or window.
// Courier confirmation follows order_update; the actual transaction is order_turn_in.
window_pause_trade_test_frame :: proc(s:^Session,focused,resume,confirm,f5:bool) -> Window_Trade_Test_Frame {
    if !window_pause_guard(s,true,focused,resume) { return {} }
    result:=Window_Trade_Test_Frame{ran=true,f5_forwarded=f5}
    if !confirm { return result }
    if order_offer(&s.game).status!=.Ready || !order_at_market(&s.game) {
        s.order_armed=false
        return result
    }
    if !s.order_armed {
        s.order_armed=true
        return result
    }
    s.order_armed=false
    result.delivered=order_turn_in(&s.game)
    return result
}

window_pause_trade_test_unchanged :: proc(s:^Session,baseline:^Session) -> bool {
    return s.game.inv==baseline.game.inv && s.game.stash==baseline.game.stash &&
        s.game.coins==baseline.game.coins && s.game.order_claim_day==baseline.game.order_claim_day &&
        s.game.day==baseline.game.day && s.game.clock==baseline.game.clock &&
        s.game.save_token==baseline.game.save_token && s.settings_token==baseline.settings_token &&
        s.settings_state==baseline.settings_state && s.settings_saved==baseline.settings_saved
}

test_window_pause_trade :: proc() {
    g:=new_game()
    g.day=ORDER_OPEN_DAY
    g.area=.Town
    g.panel=.Orders
    g.player=STALL_POS[3]+ROUTE_MARKET_FACE_OFFSET
    g.save_token=progress_stamp(transmute([]byte)string("window-pause fixture progress"))
    want:=order_offer(&g)
    _=give(&g,want.item,want.amount+1)
    opts:=progress_stamp(transmute([]byte)string("window-pause fixture options"))
    s:=Session{game=g,order_armed=true,settings_token=opts,settings_state=.OK,settings_saved=true}
    before:=s
    normal:=window_pause_trade_test_frame(&s,true,false,false,false)
    test_require(normal.ran && s.order_armed && order_offer(&s.game).status==.Ready &&
        order_at_market(&s.game) && g.save_token!=opts,"pause trade fixture is a real ready and correctly armed Courier order")

    lost:=window_pause_trade_test_frame(&s,false,true,true,true)
    held:=window_pause_trade_test_frame(&s,false,false,true,true)
    test_require(!lost.ran && !held.ran && !lost.delivered && !held.delivered && !s.order_armed &&
        s.window_pause.blocked && window_pause_trade_test_unchanged(&s,&before),
        "unfocused inputs cancel the old order confirmation and preserve goods, gold and claim date")
    test_require(!lost.f5_forwarded && !held.f5_forwarded && s.game.save_token==g.save_token &&
        s.settings_token==opts,"unfocused F5 never reaches dispatch or changes progress/options stamps")

    regain:=window_pause_trade_test_frame(&s,true,true,true,true)
    still_paused:=window_pause_trade_test_frame(&s,true,false,true,true)
    blocked_until_resume:=s.window_pause.blocked
    resume:=window_pause_trade_test_frame(&s,true,true,true,true)
    test_require(blocked_until_resume && !regain.ran && !still_paused.ran && !resume.ran &&
        !regain.f5_forwarded && !still_paused.f5_forwarded && !resume.f5_forwarded &&
        !s.window_pause.blocked && !s.order_armed && window_pause_trade_test_unchanged(&s,&before),
        "focus activation and deliberate Resume are consumed, not passed to Courier or F5")

    first:=window_pause_trade_test_frame(&s,true,false,true,false)
    test_require(first.ran && !first.delivered && s.order_armed && window_pause_trade_test_unchanged(&s,&before),
        "the first fresh Courier press only arms a new confirmation")
    second:=window_pause_trade_test_frame(&s,true,false,true,false)
    test_require(second.ran && second.delivered && !s.order_armed && s.game.inv[want.item]==1 &&
        s.game.coins==g.coins+want.reward && s.game.order_claim_day==g.day &&
        s.game.save_token==g.save_token && s.settings_token==opts,
        "the second fresh press alone exchanges the real order and leaves save stamps alone")
    repeated:=window_pause_trade_test_frame(&s,true,false,true,false)
    test_require(!repeated.delivered && !s.order_armed && s.game.inv[want.item]==1 &&
        s.game.coins==g.coins+want.reward && order_offer(&s.game).status==.Claimed,
        "replayed accepts after resume cannot deliver the same order again")
}

