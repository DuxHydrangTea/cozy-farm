package cozy_farm_runtime

import "core:fmt"
import "core:strings"

vi_market_artisan_line :: proc(level:int) -> string {
    if level<1 { return "Cấp 1 mở bánh tart dâu ở xưởng: 2 dâu + 1 trứng." }
    if level<3 { return "Cấp 3 mở bánh giòn: hướng dương, trứng và lúa mì." }
    if level<4 { return "Cấp 4 mở mứt mận trăng: 1 mận trăng + 1 bí đỏ." }
    return "Xưởng làm tart dâu, bánh giòn, mứt mận khi đủ nguyên liệu."
}

vi_market_lines :: proc(g:^Game) -> [5]string {
    seed:=seed_price(.Wheat_Seed)
    wheat:=sell_price(g,.Wheat)
    buy_cap:=trade_batch_max(trade_seed_limits(g,.Wheat_Seed))
    if seed_reason(g,.Wheat_Seed,1)!="" { buy_cap=0 }
    sell_cap:=trade_batch_max(trade_stock_limits(g,.Wheat,wheat))
    keep:=trade_keep_advice(g,.Wheat)
    goal:=keep.upgrade+keep.recipe+keep.starter
    forecast:="Ngày cuối cùng: không có giá sáng mai."
    if next_day:=playable_day_after(g.day,1); next_day>0 {
        next:=market_quote(.Wheat,next_day)
        forecast=fmt.tprintf("Dự báo sáng mai: lúa mì %d vàng/phần (%+d).",next,next-wheat)
    }
    return {
        fmt.tprintf("Mua hạt lúa mì: %d vàng. Hôm nay bán: %d vàng/phần.",seed,wheat),
        fmt.tprintf("Giữ Shift/RT: mua tối đa %d hạt, bán tối đa %d phần lúa mì.",buy_cap,sell_cap),
        fmt.tprintf("Gợi ý giữ %d phần để nâng cấp, nấu hoặc cho ăn; dư %d.",goal,keep.spare),
        forecast,
        vi_market_artisan_line(g.level),
    }
}

vi_market_lines_fit :: proc(lines:[5]string) -> bool {
    for line in lines {
        n:=0
        for _ in line { n+=1 }
        if n==0 || n>68 { return false }
    }
    return true
}

test_vi_market :: proc() {
    g:=new_game()
    g.day=7
    g.coins=14
    g.inv[.Wheat]=3
    before:=g
    lines:=vi_market_lines(&g)
    today:=sell_price(&g,.Wheat)
    next:=market_quote(.Wheat,g.day+1)
    test_require(lines[0]==fmt.tprintf("Mua hạt lúa mì: %d vàng. Hôm nay bán: %d vàng/phần.",seed_price(.Wheat_Seed),today) &&
        lines[3]==fmt.tprintf("Dự báo sáng mai: lúa mì %d vàng/phần (%+d).",next,next-today),
        "Vietnamese market guide uses live and next-dawn wheat prices")
    test_require(strings.contains(lines[1],"mua tối đa 2 hạt") && strings.contains(lines[1],"bán tối đa 3 phần") &&
        strings.contains(lines[2],"giữ 7 phần") && strings.contains(lines[2],"dư 0"),
        "Vietnamese market guide uses real stock, affordability and reserve")
    test_require(g.day==before.day && g.clock==before.clock && g.coins==before.coins && g.inv==before.inv && g.save_token==before.save_token,
        "Vietnamese market guide is read-only")
    test_require(vi_market_lines_fit(lines),"Vietnamese market guide stays within five short Unicode lines")
    g.coins=TRADE_COIN_LIMIT-today
    g.inv[.Wheat_Seed]=INV_LIMIT
    g.inv[.Wheat]=9
    lines=vi_market_lines(&g)
    test_require(strings.contains(lines[1],"mua tối đa 0 hạt") && strings.contains(lines[1],"bán tối đa 1 phần") &&
        strings.contains(lines[2],"dư 2"),"Vietnamese guide respects full seed bag, coin pouch and wheat surplus")
    test_require(strings.contains(vi_market_artisan_line(0),"Cấp 1") && strings.contains(vi_market_artisan_line(2),"Cấp 3") &&
        strings.contains(vi_market_artisan_line(3),"Cấp 4") && strings.contains(vi_market_artisan_line(4),"khi đủ nguyên liệu"),
        "Vietnamese artisan advice describes unlocks and never guarantees stock")
}

