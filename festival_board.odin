package cozy_farm

import "core:fmt"
import rl "vendor:raylib"

festival_status :: proc(g:^Game)->cstring {
    switch festival_phase(g) {
    case .Before_Open: return "TODAY  /  Opens at 09:30"
    case .Open: return "NOW OPEN  /  Fountain Plaza"
    case .Closed: return "CLOSED  /  See you next season"
    case .Off_Day: return fmt.ctprintf("UP NEXT  /  In %d days",festival_days_until(g))
    case .Invalid: return "SCHEDULE UNAVAILABLE"
    }
    return "SCHEDULE UNAVAILABLE"
}

FESTIVAL_VI_HEADER :: "LỄ HỘI THEO MÙA"
FESTIVAL_VI_PARTIAL :: "Tên, lời thoại và gợi ý: tiếng Anh"
FESTIVAL_VI_NOTE :: "Ghé miễn phí nếu thích. Bảng không đổi giá hay mua bán."
FESTIVAL_VI_CLOSE :: "U hoặc Esc/B: đóng | Khi chơi: giữ LB, nhấn RB"

festival_vi_minute :: proc(clock:f32)->int {
    // Match the in-game clock, including its evening scale.
    return clamp(1200+int((clock-DUSK)*2),360,1439) if night(clock) else clamp(360+int(clock*1.75),360,1439)
}

festival_vi_schedule :: proc()->string {
    opens,closes:=festival_vi_minute(FESTIVAL_OPEN),festival_vi_minute(FESTIVAL_CLOSE)
    return fmt.tprintf("Ngày cuối mùa | %02d:%02d - %02d:%02d | Đài phun nước thị trấn",
        opens/60,opens%60,closes/60,closes%60)
}

festival_vi_status :: proc(g:^Game)->string {
    switch festival_phase(g) {
    case .Before_Open:
        minute:=festival_vi_minute(FESTIVAL_OPEN)
        return fmt.tprintf("Hôm nay | Mở lúc %02d:%02d",minute/60,minute%60)
    case .Open: return "Đang mở | Đài phun nước"
    case .Closed: return "Đã đóng | Hẹn gặp lại mùa sau"
    case .Off_Day: return fmt.tprintf("Còn %d ngày đến lễ hội",festival_days_until(g))
    case .Invalid: return "Chưa có lịch lễ hội"
    }
    return "Chưa có lịch lễ hội"
}

festival_vi_date :: proc(g:^Game)->string {
    next:=festival_next_day(g)
    if next<1 do return "Chưa xác định ngày lễ hội tiếp theo."
    return fmt.tprintf("Hôm nay: ngày %d | Lễ hội tiếp theo: ngày %d",g.day,next)
}

festival_board_draw :: proc(s:^Session) {
    g:=&s.game
    sx,sy:=rl.GetScreenWidth(),rl.GetScreenHeight()
    x,y:=(sx-850)/2,(sy-448)/2
    rl.DrawRectangle(0,0,sx,sy,{22,30,23,168})
    rl.DrawRectangleRounded({f32(x),f32(y),850,448},0.045,12,BAG_CREAM)
    rl.DrawRectangleRounded({f32(x+22),f32(y+20),806,97},0.17,12,BAG_DEEP)
    if g.vi_ui {
        vi_draw(FESTIVAL_VI_HEADER,x+41,y+23,17,BAG_CREAM)
        vi_draw(FESTIVAL_VI_PARTIAL,x+806-vi_width(FESTIVAL_VI_PARTIAL,14),y+25,14,BAG_CREAM)
    } else {
        rl.DrawText("SEASONAL FESTIVALS",x+41,y+32,17,BAG_CREAM)
    }
    rl.DrawText(festival_title(g),x+41,y+61,29,BAG_CREAM)
    if g.vi_ui {
        vi_draw(festival_vi_status(g),x+32,y+128,20,BAG_INK)
        vi_draw(festival_vi_schedule(),x+32,y+161,18,BAG_DEEP)
        vi_draw(festival_vi_date(g),x+32,y+188,17,BAG_DEEP)
    } else {
        rl.DrawText(festival_status(g),x+32,y+137,20,BAG_INK)
        rl.DrawText("Last day of each season  |  09:30 to 18:15  |  Town fountain",x+32,y+170,18,BAG_DEEP)
        rl.DrawText(fmt.ctprintf("Calendar day %d  /  Next finale: day %d",g.day,festival_next_day(g)),x+32,y+197,17,BAG_DEEP)
    }
    rl.DrawRectangleRounded({f32(x+26),f32(y+226),798,145},0.12,10,BAG_SOFT)
    quotes:=festival_lore(g)
    rl.DrawText(fmt.ctprintf("Mira: %s",quotes[0]),x+43,y+239,17,BAG_INK)
    rl.DrawText(fmt.ctprintf("Theo: %s",quotes[1]),x+43,y+270,17,BAG_INK)
    rl.DrawText(festival_farm_tip(g),x+43,y+304,18,BAG_DEEP)
    rl.DrawText(festival_market_tip(g),x+43,y+336,18,BAG_DEEP)
    if g.vi_ui {
        vi_draw(FESTIVAL_VI_NOTE,x+32,y+377,17,BAG_INK)
        vi_draw(FESTIVAL_VI_CLOSE,x+32,y+408,16,BAG_DEEP)
    } else {
        rl.DrawText("Optional visit. No fee, new prices, or purchases here.",x+32,y+386,17,BAG_INK)
        rl.DrawText("U or Esc/B: close  |  Controller from world: hold LB + tap RB",x+32,y+417,16,BAG_DEEP)
    }
}

test_locale_festival :: proc() {
    g:=new_game()
    g.day=28;g.clock=FESTIVAL_OPEN-0.001
    before,english:=festival_vi_status(&g),string(festival_status(&g))
    schedule:=festival_vi_schedule()
    test_require(!g.vi_ui && before=="Hôm nay | Mở lúc 09:30" && english=="TODAY  /  Opens at 09:30" &&
        schedule=="Ngày cuối mùa | 09:30 - 18:15 | Đài phun nước thị trấn",
        "Vietnamese Festival board uses the exact existing 09:30 to 18:15 schedule and keeps English default")

    g.clock=FESTIVAL_OPEN
    active:=festival_vi_status(&g)
    g.clock=FESTIVAL_CLOSE-0.001
    just_before_close:=festival_vi_status(&g)
    g.clock=FESTIVAL_CLOSE
    closed,date:=festival_vi_status(&g),festival_vi_date(&g)
    g.day=29
    off_day:=festival_vi_status(&g)
    bad_day:=festival_vi_date(nil)
    invalid:=festival_vi_status(nil)
    test_require(active=="Đang mở | Đài phun nước" && just_before_close==active &&
        closed=="Đã đóng | Hẹn gặp lại mùa sau" && date=="Hôm nay: ngày 28 | Lễ hội tiếp theo: ngày 35" &&
        off_day=="Còn 6 ngày đến lễ hội" && invalid=="Chưa có lịch lễ hội" &&
        bad_day=="Chưa xác định ngày lễ hội tiếp theo.",
        "Vietnamese Festival statuses respect exact start/end and winter rollover without fabricated dates")

    headings:=[2]string{FESTIVAL_VI_HEADER,FESTIVAL_VI_PARTIAL}
    body:=[8]string{before,active,closed,off_day,invalid,schedule,date,FESTIVAL_VI_NOTE}
    fits:=vi_supported(FESTIVAL_VI_CLOSE) && vi_width(FESTIVAL_VI_CLOSE,16)<=786
    for text in headings {fits=fits && vi_supported(text) && vi_width(text,17)<=370}
    for text in body {fits=fits && vi_supported(text) && vi_width(text,20)<=786}
    test_require(fits,"Vietnamese Festival labels fit the existing banner and board geometry")
}
test_festival_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.day=7;g.clock=200;g.area=.Town;g.player=FOUNTAIN_POS
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3}
    qa_press_key(&s,.U)
    test_require(s.game.panel==.Festival && festival_active(&s.game),"U opens the festival board while finale is active")
    test_require(s.game.day==g.day && s.game.clock==g.clock && s.game.player==g.player,"opening board holds clock and player")
    test_require(s.game.inv==g.inv && s.game.plots==g.plots,"festival board makes no trade or farm change")
    test_require(profile_entry_status(SAVE_FILE,false)==.Missing,"viewing festival does not create a save")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.None,"Escape closes board back to town")
    s.game.day=8
    qa_press_key(&s,.U)
    test_require(s.game.panel==.Festival && !festival_active(&s.game),"board stays readable on the next season's off day")
    fmt.println("QA_TEST_PASS")
}

capture_festival :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.day=7;g.clock=242;g.area=.Town;g.player=FOUNTAIN_POS
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3.1}
    qa_render_panel(&s,"qa-festival-plaza.png")
    s.game.panel=.Festival
    qa_render_panel(&s,"qa-festival-board.png")
    s.game.day=28
    qa_render_panel(&s,"qa-festival-winter.png")
}
