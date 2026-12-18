package cozy_farm_runtime

test_idle_pacer_benchmark_scope :: proc() {
    // Native benchmark inputs must not acquire the production idle rate,
    // including a hidden or temporarily unfocused benchmark window.
    qa_stays_normal:=true
    for f in 0..<2 {
        for paused in 0..<2 {
            qa_stays_normal=qa_stays_normal && !frame_pacer_idle_requested(f!=0,paused!=0,true)
        }
    }
    test_require(qa_stays_normal && FRAME_PACER_PERIOD==f64(1.0/60.0),
        "idle pacing: all paced QA focus and pause combinations stay at 60 Hz")

    idle:=frame_pacer_idle_requested(false,true,false)
    bypass:=frame_pacer_idle_requested(false,false,false)
    test_require(idle && FRAME_PACER_IDLE_PERIOD==f64(1.0/30.0) && !bypass &&
        !frame_pacer_idle_requested(true,true,false) &&
        !frame_pacer_idle_requested(true,false,false),
        "idle pacing: 30 Hz only when paused and unfocused, never when keep-running is requested")

    phase:=Window_Pause_State{focused=true}
    away_runs:=window_pause_update(&phase,true,false,false)
    returned_runs:=window_pause_update(&phase,true,true,true)
    waiting_runs:=window_pause_update(&phase,true,true,false)
    test_require(!away_runs && !returned_runs && !waiting_runs && phase.blocked && phase.focused &&
        !frame_pacer_idle_requested(phase.focused,true,false),
        "idle pacing: focused Resume prompt uses 60 Hz without unpausing gameplay")

    g:=new_game()
    g.day=3*DAYS_PER_SEASON+2
    g.clock=DUSK
    g.area=.Town
    g.panel=.Market
    g.inv[.Wheat]=7
    g.stash[.Wheat]=19
    before:=g
    forecast:=market_outlook(&g,.Wheat)
    quote:=trade_quote_preview(&g,.Wheat)
    asks:=0
    stable:=forecast.count==7 && forecast.bag==7 && quote.item==.Wheat &&
        quote.today==sell_price(&g,.Wheat)
    for i in 0..<8 {
        if frame_pacer_idle_requested(i%2!=0,true,false) {asks+=1}
        stable=stable && market_outlook(&g,.Wheat)==forecast && trade_quote_preview(&g,.Wheat)==quote
    }
    test_require(stable && asks==4 && g.day==before.day && g.clock==before.clock &&
        g.inv==before.inv && g.stash==before.stash && g.coins==before.coins &&
        g.panel==before.panel && g.order_claim_day==before.order_claim_day && g.save_token==before.save_token,
        "idle pacing: switching choices cannot mutate an open Market quote or Outlook")
}
