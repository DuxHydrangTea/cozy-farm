package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

MARKET_SURPLUS_EMPTY :: "No unreserved stock"

market_surplus_count :: proc(g:^Game,item:Item)->int {
    if g==nil || !has(g,item,0) {return 0}
    other:=trade_keep_advice(g,item)
    courier:=courier_sale_reserve(g,item)
    return max(0,g.inv[item]-other.upgrade-other.recipe-other.starter-courier.needed)
}

market_surplus_chip :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+r.width-418,r.y+17,104,34}}

market_surplus_toggle :: proc(v:^Trade_View,r:rl.Rectangle,pressed,click:bool,pointer:rl.Vector2)->bool {
    if v.panel!=.Market || (!pressed && !(click && rl.CheckCollisionPointRec(pointer,market_surplus_chip(r)))) {return false}
    v.surplus_only=!v.surplus_only
    v.refusal=""
    return true
}

market_surplus_draw :: proc(r:rl.Rectangle,active,vi,pad:bool) {
    chip:=market_surplus_chip(r)
    rl.DrawRectangleRounded(chip,0.28,7,TRADE_MOSS if active else TRADE_PINE)
    key_en:="LT" if pad else "R"
    label:=fmt.tprintf("Spare / %s",key_en)
    if active {label=fmt.tprintf("Spare ON / %s",key_en)}
    caption:=fmt.tprintf("Dư / %s",key_en)
    if active {caption=fmt.tprintf("Chỉ dư / %s",key_en)}
    field_draft_text(vi,label,caption,chip.x+8,chip.y+10,chip.width-16,14,TRADE_CREAM)
}

test_market_surplus_mode :: proc() {
    g:=new_game();g.day=ORDER_OPEN_DAY;g.panel=.Market
    o:=order_offer(&g)
    before_advice:=trade_keep_advice(&g,.Wheat)
    reserve:=o.amount+before_advice.upgrade+before_advice.recipe+before_advice.starter
    g.inv[.Wheat]=reserve+2;g.stash[.Wheat]=12
    g.coins=0
    v:=Trade_View{panel=.Market,focus=-1}
    r:=rl.Rectangle{0,0,770,516}
    box:=market_surplus_chip(r)
    test_require(!v.surplus_only && market_surplus_toggle(&v,r,false,true,{box.x+2,box.y+2}) && v.surplus_only,
        "Market surplus defaults off and can be explicitly toggled with the chip")
    plain:=trade_menu(&g,TRADE_BATCH)
    m:=trade_menu(&g,TRADE_BATCH,.All,v.surplus_only)
    test_require(m.rows[0].count==2 && plain.rows[0].count==TRADE_BATCH && market_surplus_count(&g,.Wheat)==2,
        "Market surplus counts both optional and Courier reserves, never the chest")
    trade_focus_select(&v,&m,0,g.level)
    first:=trade_dispatch(&g,&v,&m,6,TRADE_BATCH,false,true,true,-1)
    protected:=trade_menu(&g,TRADE_BATCH,.Harvest,true)
    _=trade_dispatch(&g,&v,&protected,6,TRADE_BATCH,false,true,true,-1)
    test_require(first.kind==.Sell && first.count==2 && g.inv[.Wheat]==reserve &&
        protected.rows[0].reason==MARKET_SURPLUS_EMPTY && protected.rows[0].item==.Wheat,
        "Market surplus sells only the shown spare wheat and the held button never repeats")
    _=trade_dispatch(&g,&v,&protected,6,TRADE_BATCH,false,false,false,-1)
    now:=g
    ref:=trade_dispatch(&g,&v,&plain,6,TRADE_BATCH,false,true,true,-1)
    test_require(ref.kind==.None && g==now && v.refusal==MARKET_SURPLUS_EMPTY,
        "Market surplus revalidates a stale larger row against today's reserve")
    v.enter_held=false
    trade_filter_set(&v,&g,6,TRADE_BATCH,.Harvest)
    test_require(v.surplus_only && v.filter==.Harvest,"Market filters leave the explicit surplus choice in place")
    g.order_claim_day=g.day
    test_require(market_surplus_count(&g,.Wheat)==o.amount,"a completed Courier order immediately releases its reserve")
    g.coins=TRADE_COIN_LIMIT-sell_price(&g,.Wheat)
    capped:=trade_menu(&g,TRADE_BATCH,.Harvest,true)
    test_require(capped.rows[0].count==1 && capped.rows[0].reason=="" &&
        market_surplus_toggle(&v,r,true,false,{}) && !v.surplus_only,
        "wallet room still caps sale and turning mode off restores manual choice")
}
