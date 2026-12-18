package cozy_farm_runtime

test_studio_weather_trade_guard :: proc() {
    g:=practice_town_setup()
    g.day=DAYS_PER_SEASON
    g.clock=FESTIVAL_OPEN
    g.inv[.Berry]=8
    g.stash[.Berry]=3
    g.player=STALL_POS[3]+ROUTE_MARKET_FACE_OFFSET
    s:=Session{game=g,elapsed=17,studio={active=true,sky=.Live}}
    before:=s.game
    elapsed:=s.elapsed
    live:=studio_weather_resolve(before.day,.Live)
    clear:=studio_weather_resolve(before.day,.Clear)
    rain:=studio_weather_resolve(before.day,.Rain)
    flurries:=studio_weather_resolve(before.day,.Flurries)

    quote:=market_quote(.Berry,before.day)
    outlook:=market_outlook(&s.game,.Berry)
    festival:=festival_market_reference(&s.game)
    courier:=order_offer(&s.game)
    cycle:=[5]Studio_Weather{.Clear,.Cloudy,.Rain,.Flurries,.Live}
    modes_ok,market_ok,seasonal_ok,state_ok:=true,true,true,true
    for mode in cycle {
        studio_weather_cycle(&s,1)
        resolved:=studio_weather_resolve(s.game.day,s.studio.sky)
        modes_ok=modes_ok && s.studio.sky==mode && resolved==studio_weather_resolve(before.day,mode)
        market_ok=market_ok && market_quote(.Berry,s.game.day)==quote &&
            sell_price(&s.game,.Berry)==quote && market_outlook(&s.game,.Berry)==outlook
        seasonal_ok=seasonal_ok && festival_active(&s.game) && festival_market_reference(&s.game)==festival &&
            order_offer(&s.game)==courier
        state_ok=state_ok && s.game.day==before.day && s.game.clock==before.clock && s.elapsed==elapsed &&
            s.game.inv==before.inv && s.game.stash==before.stash && s.game.coins==before.coins &&
            s.game.order_claim_day==before.order_claim_day && s.game.save_token==before.save_token
    }

    test_require(modes_ok && s.studio.active && s.studio.sky==.Live &&
        studio_weather_resolve(s.game.day,s.studio.sky)==live && clear!=rain && rain!=flurries && clear!=flurries,
        "Studio weather guard changes the active preview through all five modes and returns to live")
    test_require(market_ok && quote>0 && outlook.count==7 && outlook.days[0].day==before.day && outlook.days[0].unit==quote,
        "Studio weather guard preserves the actual Market quote and every day of Outlook")
    test_require(seasonal_ok && festival.item==.Berry && festival.quote==quote &&
        courier.status==.Ready && order_at_market(&s.game) && courier.item==.Berry && courier.reward>0,
        "Studio weather guard leaves a real active festival and a ready Courier offer exact")
    test_require(state_ok && s.game.area==before.area && s.game.player==before.player && s.game.panel==before.panel,
        "Studio weather guard does not advance the farm day, run time, or change stocks and save state")
}
