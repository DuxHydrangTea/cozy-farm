package cozy_farm_runtime

import rl "vendor:raylib"

// Pure press/position fixtures at rendered X coordinates. No native input,
// transaction dispatch, or access to progress/settings files.
test_read_panel_market :: proc() {
    original_view:=trade_view
    defer {trade_view=original_view}

    g:=practice_town_setup()
    g.panel=.Market
    g.day=12
    g.clock=227
    g.coins=609
    g.inv[.Berry_Tart]=4
    g.inv[.Moon_Preserve]=9
    g.stash[.Egg]=20
    g.order_claim_day=10
    g.save_token={known=true,present=true,bytes=219,digest=177}
    quote:=sell_price(&g,.Moon_Preserve)
    trade_view={
        panel=.Market,filter=.Prepared,show_quotes=true,offset=1,focus=1,
        key={kind=.Item,item=.Moon_Preserve},enter_held=true,
        receipt={kind=.Sell,item=.Moon_Preserve,count=2,unit=quote,total=2*quote,stock=9},
    }
    market:=trade_view
    s:=Session{
        game=g,elapsed=13,outlook_item=.Egg,
        settings_token={known=true,present=true,bytes=319,digest=288},
    }
    log_entry(&s.journey,{kind=.Coins,source=.Trade,delta=2*quote,day=g.day,minute=550})
    market_outlook_open(&s)
    picked:=s.outlook_item
    market_outlook_cycle(&s,1)
    preview:=s

    w,h:=i32(1280),i32(720)
    r,has_x:=read_panel_dismiss_rect(.Market_Outlook,false,w,h)
    compact,compact_x:=read_panel_dismiss_rect(.Market_Outlook,false,960,540)
    _,market_x:=read_panel_dismiss_rect(.Market,false,w,h)
    _,world_x:=read_panel_dismiss_rect(.None,false,w,h)
    center:=rl.Vector2{r.x+r.width*0.5,r.y+r.height*0.5}
    test_require(has_x && compact_x && !market_x && !world_x &&
        r.width>0 && r.height>0 && compact.x>=0 && compact.y>=0 &&
        compact.x+compact.width<=960 && compact.y+compact.height<=540 &&
        preview.game.panel==.Market_Outlook && picked==.Moon_Preserve && preview.outlook_item!=picked,
        "read-panel/market Outlook has an in-bounds X and a distinct preview while normal Market and world do not")

    ignored_hover:=!read_panel_dismiss_at(&s,false,center,w,h)
    outside:=rl.Vector2{r.x-1,center.y}
    ignored_outside:=!read_panel_dismiss_at(&s,true,outside,w,h)
    test_require(ignored_hover && ignored_outside && s==preview && trade_view==market,
        "read-panel/market unpressed X and outside click preserve the open preview and trade focus")

    expected:=preview
    expected.game.panel=.Market
    closed:=read_panel_dismiss_at(&s,true,center,w,h)
    test_require(closed && s==expected && trade_view==market &&
        market_outlook_selected(&s.game)==picked && sell_price(&s.game,picked)==quote,
        "read-panel/market X restores the exact sale selection with no transaction, clock, journal or stamp change")

    ignored_market:=!read_panel_dismiss_at(&s,true,center,w,h) && s==expected && trade_view==market
    world:=expected
    world.game.panel=.None
    world_before:=world
    ignored_world:=!read_panel_dismiss_at(&world,true,center,w,h)
    test_require(ignored_market && ignored_world && world==world_before && trade_view==market,
        "read-panel/market repeating the X position in ordinary Market or world never dispatches another action")
}
