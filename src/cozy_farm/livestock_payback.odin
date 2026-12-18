package cozy_farm_runtime

import "core:fmt"

Livestock_Payback :: struct {valid:bool, feed:Item, cost, net, products:int}

livestock_products_to_cover :: proc(price,net:int)->int {
    if price<=0 || net<=0 {return 0}
    return 1+(price-1)/net
}

// A comparison using today's Market prices and the primary feed for one ration.
// Fertilizer, growth time, alternative feed and future price changes are excluded.
livestock_payback :: proc(g:^Game,beast:Beast)->(p:Livestock_Payback) {
    if g==nil || !playable_day(g.day) || int(beast)<=0 || int(beast)>=len(BEAST_RULES) {return}
    rule:=BEAST_RULES[beast]
    feed_quote:=market_quote(rule.food,g.day)
    product_quote:=market_quote(rule.product,g.day)
    p.cost=animal_price(beast)
    if feed_quote<=0 || product_quote<=0 || p.cost<=0 {return {}}
    p.valid=true
    p.feed=rule.food
    p.net=product_quote-feed_quote
    p.products=livestock_products_to_cover(p.cost,p.net)
    return
}

livestock_payback_copy :: proc(p:Livestock_Payback,vi:bool)->string {
    if !p.valid {return ""}
    if vi {
        if p.products==0 {return fmt.tprintf("Giá chợ hôm nay: dùng %s thì bán sản phẩm chưa bù nổi thức ăn (chưa tính phân).",chest_vi_item(p.feed))}
        return fmt.tprintf("Giá hôm nay: dùng %s, cần bán %d sản phẩm để bù giá mua (chưa tính phân).",chest_vi_item(p.feed),p.products)
    }
    if p.products==0 {return fmt.tprintf("At today's prices, %s costs at least the product value (fertilizer excluded).",item_name(p.feed))}
    return fmt.tprintf("Today's prices: with %s feed, sell %d products to cover purchase (excludes fertilizer).",item_name(p.feed),p.products)
}

test_livestock_payback :: proc() {
    g:=new_game()
    g.panel=.Animals;g.level=4
    good,shown,no_gain:=true,0,0
    for day in 1..=(DAYS_PER_SEASON*4) {
        g.day=day
        before:=g
        menu:=trade_menu(&g)
        for row in menu.rows[:menu.count] {
            p:=livestock_payback(&g,row.beast)
            rule:=BEAST_RULES[row.beast]
            net:=sell_price(&g,rule.product)-sell_price(&g,rule.food)
            good=good && p.valid && p.feed==rule.food && p.cost==animal_price(row.beast) &&
                p.net==net && len(livestock_payback_copy(p,false))>0 && len(livestock_payback_copy(p,true))>0
            if net<=0 {
                no_gain+=1
                good=good && p.products==0
            } else {
                shown+=1
                good=good && p.products*net>=p.cost && (p.products-1)*net<p.cost
            }
        }
        good=good && g==before && menu.count==len(TRADE_STOCK)
    }
    test_require(good && shown>0 && no_gain>0,"livestock comparison respects every species and season without changing purchases or stock")
    test_require(livestock_products_to_cover(240,20)==12 && livestock_products_to_cover(241,20)==13 &&
        livestock_products_to_cover(1,0)==0 && !livestock_payback(&g,.None).valid,
        "livestock payback rounds up only when there is positive value per product")
}
