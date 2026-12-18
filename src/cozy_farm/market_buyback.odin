package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Market_Buyback :: struct {sale:Trade_Receipt,day:int,armed:bool}

market_buyback_valid :: proc(g:^Game,v:^Trade_View)->bool {
    if g==nil || v==nil || g.panel!=.Market || v.panel!=.Market || v.buyback.day!=g.day {return false}
    sale:=v.buyback.sale
    return sale.kind==.Sell && market_outlook_sellable(sale.item) &&
        sale.count>=1 && sale.count<=TRADE_BATCH && sale.unit>=1 &&
        sale.unit<=TRADE_UNIT_PRICE_LIMIT && sale.total==sale.count*sale.unit
}

market_buyback_action :: proc(g:^Game,v:^Trade_View)->(r:Trade_Receipt) {
    if !market_buyback_valid(g,v) {return}
    sale:=v.buyback.sale
    if g.coins<sale.total || g.coins>TRADE_COIN_LIMIT {
        v.refusal="Not enough coins";v.buyback.armed=false;return
    }
    if g.inv[sale.item]<0 || g.inv[sale.item]>INV_LIMIT-sale.count {
        v.refusal="Bag is full";v.buyback.armed=false;return
    }
    v.refusal=""
    if !v.buyback.armed {v.buyback.armed=true;return}
    if !give(g,sale.item,sale.count) {v.buyback.armed=false;return}
    g.coins-=sale.total
    r={kind=.Buyback,item=sale.item,count=sale.count,unit=sale.unit,total=-sale.total,stock=g.inv[sale.item]}
    v.receipt=r
    v.buyback={}
    tell(g,"Last Market sale bought back.")
    return
}

market_buyback_chip :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+r.width-188,r.y+53,164,27}}

market_buyback_draw :: proc(g:^Game,r:rl.Rectangle,use_pad:bool) {
    if !market_buyback_valid(g,&trade_view) {return}
    b:=market_buyback_chip(r)
    armed:=trade_view.buyback.armed
    fill:=TRADE_MOSS if armed else TRADE_PINE
    rl.DrawRectangleRounded(b,0.32,7,fill)
    en,key:="Buy back","Bksp"
    vi:="Mua lại"
    if use_pad {key="L3"}
    if armed {en,vi="Confirm","Xác nhận"}
    field_draft_text(g.vi_ui,fmt.tprintf("%s / %s",en,key),fmt.tprintf("%s / %s",vi,key),
        b.x+9,b.y+8,b.width-18,14,TRADE_CREAM)
}

test_market_buyback :: proc() {
    g:=new_game();g.panel=.Market;g.day=2;g.coins=20
    g.inv[.Egg]=5
    v:=Trade_View{panel=.Market,focus=-1}
    original:=g
    test_require(!market_buyback_valid(&g,&v),"Market buyback starts with no reversible sale")
    menu:=trade_menu(&g,TRADE_BATCH)
    trade_focus_select(&v,&menu,0,g.level)
    sold:=trade_dispatch(&g,&v,&menu,6,TRADE_BATCH,false,true,true,-1)
    quoted:=g
    test_require(sold.kind==.Sell && sold.item==.Egg && sold.count==5 && market_buyback_valid(&g,&v),
        "Market buyback records one actual normal sale, with the original amount and price")
    _=market_buyback_action(&g,&v)
    test_require(g==quoted && v.buyback.armed,"Market buyback first press only reviews")
    g.inv[.Egg]=INV_LIMIT-4
    too_full:=g
    _=market_buyback_action(&g,&v)
    test_require(g==too_full && v.refusal=="Bag is full" && !v.buyback.armed,"Market buyback never buys part of a sold lot")
    g.inv[.Egg]=0;g.coins=sold.total-1
    poor:=g
    _=market_buyback_action(&g,&v)
    test_require(g==poor && v.refusal=="Not enough coins","Market buyback never takes partial payment")
    g.coins=quoted.coins
    _=market_buyback_action(&g,&v)
    back:=market_buyback_action(&g,&v)
    restored:=g
    _=market_buyback_action(&g,&v)
    test_require(back.kind==.Buyback && back.count==sold.count && back.total==-sold.total &&
        restored.inv==original.inv && restored.coins==original.coins && g==restored && !market_buyback_valid(&g,&v),
        "Market buyback restores the full original lot and debit exactly once")
    v.buyback={sale=sold,day=g.day}
    g.day+=1
    test_require(!market_buyback_valid(&g,&v),"Market buyback never changes the quote or survives a day boundary")
    g.day-=1;g.panel=.Recipes
    test_require(!market_buyback_valid(&g,&v),"Market buyback does not reach Faye, the land office, or the Courier")
}
