package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

festival_status :: proc(g:^Game)->cstring {
    switch festival_phase(g) {
    case .Before_Open: return "TODAY  /  Opens at 09:30"
    case .Open: return "NOW OPEN  /  Fountain Plaza"
    case .Closed: return "CLOSED  /  No later festival" if festival_days_until(g)<0 else "CLOSED  /  See you next season"
    case .Off_Day:
        if days:=festival_days_until(g); days>=0 {return fmt.ctprintf("UP NEXT  /  In %d days",days)}
        return "NO LATER FESTIVAL"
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
    case .Closed: return "Đã đóng | Không còn lễ hội" if festival_days_until(g)<0 else "Đã đóng | Hẹn gặp lại mùa sau"
    case .Off_Day:
        if days:=festival_days_until(g); days>=0 {return fmt.tprintf("Còn %d ngày đến lễ hội",days)}
        return "Không còn lễ hội"
    case .Invalid: return "Chưa có lịch lễ hội"
    }
    return "Chưa có lịch lễ hội"
}

festival_vi_date :: proc(g:^Game)->string {
    next:=festival_next_day(g)
    if next<1 {
        if festival_phase(g)==.Invalid {return "Chưa xác định ngày lễ hội tiếp theo."}
        return fmt.tprintf("Hôm nay: ngày %d | Không còn ngày lễ hội.",g.day)
    }
    return fmt.tprintf("Hôm nay: ngày %d | Lễ hội tiếp theo: ngày %d",g.day,next)
}

// Only event flavor follows the announced next date; live forecasts/prices do not.
festival_board_lore :: proc(g:^Game)->Festival_Lore_Entry {
    next:=festival_next_day(g)
    return festival_lore_for_day(next if next>0 else g.day)
}
festival_countdown_minutes :: proc(g:^Game)->int {
    phase:=festival_phase(g)
    if phase!=.Before_Open && phase!=.Open {return -1}
    limit:=FESTIVAL_OPEN if phase==.Before_Open else FESTIVAL_CLOSE
    return max(1,festival_vi_minute(limit)-festival_vi_minute(g.clock))
}
festival_countdown :: proc(g:^Game,vi:bool)->string {
    minutes:=festival_countdown_minutes(g)
    if minutes<0 {return ""}
    opens:=festival_phase(g)==.Before_Open
    if vi {return fmt.tprintf("%s sau %d phút trong game","Mở" if opens else "Đóng",minutes)}
    return fmt.tprintf("%s in %d in-game min","Opens" if opens else "Closes",minutes)
}
festival_board_draw :: proc(s:^Session) {
    g:=&s.game
    sx,sy:=rl.GetScreenWidth(),rl.GetScreenHeight()
    x,y:=(sx-850)/2,(sy-448)/2
    rl.DrawRectangle(0,0,sx,sy,{22,30,23,168})
    rl.DrawRectangleRounded({f32(x),f32(y),850,448},0.045,12,BAG_CREAM)
    rl.DrawRectangleRounded({f32(x+22),f32(y+20),806,97},0.17,12,BAG_DEEP)
    next:=festival_next_day(g)
    upcoming:=next>0 && festival_phase(g)==.Closed
    if g.vi_ui {
        vi_draw("LỄ HỘI KẾ TIẾP" if upcoming else FESTIVAL_VI_HEADER,x+41,y+23,17,BAG_CREAM)
        vi_draw(FESTIVAL_VI_PARTIAL,x+806-vi_width(FESTIVAL_VI_PARTIAL,14),y+25,14,BAG_CREAM)
    } else {
        rl.DrawText("NEXT SEASONAL FESTIVAL" if upcoming else "SEASONAL FESTIVALS",x+41,y+32,17,BAG_CREAM)
    }
    subject:=festival_board_lore(g)
    if next>0 {rl.DrawText(subject.title,x+41,y+61,29,BAG_CREAM)}
    else {locale_ui_text(g.vi_ui,"No upcoming festival","Không còn lễ hội",x+41,y+61,26,BAG_CREAM)}
    if g.vi_ui {
        vi_draw(festival_vi_status(g),x+32,y+128,20,BAG_INK)
        vi_draw(festival_vi_schedule(),x+32,y+161,18,BAG_DEEP)
        vi_draw(festival_vi_date(g),x+32,y+188,17,BAG_DEEP)
    } else {
        rl.DrawText(festival_status(g),x+32,y+137,20,BAG_INK)
        rl.DrawText("Last day of each season  |  09:30 to 18:15  |  Town fountain",x+32,y+170,18,BAG_DEEP)
        date:=fmt.ctprintf("Calendar day %d  /  Next finale: day %d",g.day,next) if next>0 else
            fmt.ctprintf("Calendar day %d  /  No later festival date",g.day)
        rl.DrawText(date,x+32,y+197,17,BAG_DEEP)
    }
    countdown:=festival_countdown(g,g.vi_ui)
    if len(countdown)>0 {locale_ui_text(g.vi_ui,fmt.ctprintf("%s",countdown),countdown,x+548,y+(132 if g.vi_ui else 140),13,BAG_INK)}
    rl.DrawRectangleRounded({f32(x+26),f32(y+226),798,145},0.12,10,BAG_SOFT)
    quotes:=subject.lines
    if next>0 {
        rl.DrawText(fmt.ctprintf("Mira: %s",quotes[0]),x+43,y+239,17,BAG_INK)
        rl.DrawText(fmt.ctprintf("Theo: %s",quotes[1]),x+43,y+270,17,BAG_INK)
    } else {
        locale_ui_text(g.vi_ui,"The notes below describe today, not a future festival.",
            "Gợi ý bên dưới chỉ nói về hôm nay.",x+43,y+255,17,BAG_INK)
    }
    rl.DrawText(fmt.ctprintf("Today: %s",festival_farm_tip(g)),x+43,y+304,16,BAG_DEEP)
    rl.DrawText(fmt.ctprintf("Today: %s",festival_market_tip(g)),x+43,y+336,16,BAG_DEEP)
    if g.vi_ui {
        vi_draw(FESTIVAL_VI_NOTE if next>0 else "Bảng chỉ để xem, không đổi giá hay mua bán.",x+32,y+377,17,BAG_INK)
        vi_draw(FESTIVAL_VI_CLOSE,x+32,y+408,16,BAG_DEEP)
    } else {
        rl.DrawText("Optional visit. No fee, new prices, or purchases here." if next>0 else
            "Read-only board. No new prices or purchases here.",x+32,y+386,17,BAG_INK)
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
    test_festival_board_lookahead()
}

test_festival_board_lookahead :: proc() {
    g:=Game{day=28,clock=FESTIVAL_OPEN-0.001}
    test_require(festival_countdown_minutes(&g)==1 && string(festival_board_lore(&g).title)=="Frostbell Jubilee",
        "just before opening announces one game minute and the current festival")
    g.clock=FESTIVAL_OPEN
    test_require(festival_countdown_minutes(&g)==525 && festival_phase(&g)==.Open,
        "opening inclusive switches from countdown to exact time remaining")
    g.clock=FESTIVAL_CLOSE-0.001
    test_require(festival_countdown_minutes(&g)==1,"last open tick displays one game minute")
    g.clock=FESTIVAL_CLOSE
    test_require(festival_countdown_minutes(&g)==-1 && festival_next_day(&g)==35 &&
        string(festival_board_lore(&g).title)=="Creekblossom Fair" &&
        festival_market_reference(&g).item==.Snow_Turnip,
        "closing winter previews the spring fair but keeps today's real market quote")
}
test_festival_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.day=7;g.clock=200;g.area=.Town;g.player=FOUNTAIN_POS
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3}
    qa_press_key(&s,.U)
    test_require(s.game.panel==.Festival && festival_active(&s.game),"U opens the festival board while finale is active")
    test_require(s.game.day==g.day && s.game.clock==g.clock && s.game.player==g.player,"opening board holds clock and player")
    time_left:=festival_countdown_minutes(&s.game)
    qa_tick(&s,0.5)
    test_require(festival_countdown_minutes(&s.game)==time_left && s.game.clock==g.clock,
        "festival countdown remains stable while its real panel is open")
    test_require(s.game.inv==g.inv && s.game.plots==g.plots,"festival board makes no trade or farm change")
    test_require(profile_entry_status(SAVE_FILE,false)==.Missing,"viewing festival does not create a save")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.None,"Escape closes board back to town")
    s.game.player=festival_neighbor_point(0)
    qa_press_key(&s,.E)
    test_require(s.game.panel==.NPC && s.game.npc_selected==0,"Mira retains real town interaction during the fair")
    qa_press_key(&s,.ESCAPE)
    s.game.day=8
    qa_press_key(&s,.U)
    test_require(s.game.panel==.Festival && !festival_active(&s.game),"board stays readable on the next season's off day")
    fmt.println("QA_TEST_PASS")
}

capture_festival :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.day=7;g.clock=242;g.area=.Town;g.player=FOUNTAIN_POS+{0,58}
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3.1}
    qa_render_panel(&s,"qa-festival-plaza.png")
    s.game.panel=.Festival
    qa_render_panel(&s,"qa-festival-board.png")
    s.game.day=28
    qa_render_panel(&s,"qa-festival-winter.png")
    s.game.clock=FESTIVAL_CLOSE
    qa_render_panel(&s,"qa-festival-next-after-close.png")
    s.game.clock=FESTIVAL_OPEN-1;s.game.vi_ui=true
    qa_render_panel(&s,"qa-festival-countdown-vi.png")
    s.game.day=LAST_PLAYABLE_DAY-1;s.game.clock=FESTIVAL_CLOSE
    qa_render_panel(&s,"qa-festival-final-closed-vi.png")
    capture_quest_delivery_edges()
}
