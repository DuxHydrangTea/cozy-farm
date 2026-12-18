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
FESTIVAL_VI_NOTE :: "Ghé miễn phí. Không mua bán hay tự di chuyển."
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
    if next==g.day {return fmt.tprintf("Ngày %d | Lễ hội diễn ra hôm nay",g.day)}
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
festival_headline :: proc(g:^Game,vi:bool)->string {
    next:=festival_next_day(g)
    if next<1 {return "LỊCH LỄ HỘI" if vi else "FESTIVAL SCHEDULE"}
    if next==g.day {return "LỄ HỘI HÔM NAY" if vi else "TODAY'S FESTIVAL"}
    return "LỄ HỘI SẮP TỚI" if vi else "UPCOMING FESTIVAL"
}

festival_board_draw :: proc(s:^Session) {
    g:=&s.game
    r:=festival_board_rect()
    x,y:=r.x,r.y
    vi,pad:=g.vi_ui,pad_hint_ready()
    c:=save_ui_palette(g.high_contrast)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,168})
    art_round(x,y,r.width,r.height,0.065,c.paper)
    art_round(x+22,y+15,r.width-94,83,0.17,c.ink)
    field_draft_text(vi,festival_headline(g,false),festival_headline(g,true),x+39,y+26,686,15,c.paper)
    next:=festival_next_day(g)
    if next>0 {
        lore:=festival_lore_for_day(next)
        local:=FESTIVAL_LORE_VI[season(next)]
        field_draft_text(vi,string(lore.title),local.title,x+39,y+49,686,25,c.paper)
    } else {
        field_draft_text(vi,"No upcoming festival","Không còn lễ hội",x+39,y+49,678,25,c.paper)
    }
    field_draft_text(vi,string(festival_status(g)),festival_vi_status(g),x+30,y+111,550,18,c.ink)
    en_count,vn_count:=festival_countdown(g,false),festival_countdown(g,true)
    if en_count!="" {field_draft_text(vi,en_count,vn_count,x+570,y+116,257,13,c.muted)}
    field_draft_text(vi,"Season finale | 09:30 - 18:15 | Town fountain",festival_vi_schedule(),x+30,y+138,784,15,c.muted)
    date:=fmt.tprintf("Today: day %d | No later festival",g.day)
    if next==g.day {date=fmt.tprintf("Day %d | Festival is today",g.day)}
    else if next>0 {date=fmt.tprintf("Today: day %d | Festival: day %d",g.day,next)}
    field_draft_text(vi,date,festival_vi_date(g),x+30,y+159,784,14,c.ink)
    travel_en,travel_vi:=festival_arrival_copy(g,s.festival_visit,false),festival_arrival_copy(g,s.festival_visit,true)
    if travel_en!="" {
        field_draft_text(vi,travel_en,travel_vi,x+30,y+180,790,15,c.ink)
        field_draft_text(vi,"Direct route estimate. Game time pauses while you read.",
            "Ước tính đi thẳng. Giờ trong trò chơi dừng khi đọc.",x+30,y+201,790,13,c.muted)
    } else if next>0 {
        field_draft_text(vi,"Game time pauses while you read. Return on the festival date.",
            "Giờ dừng khi đọc. Hãy quay lại vào ngày lễ hội.",x+30,y+190,790,13,c.muted)
    } else {
        field_draft_text(vi,"Game time pauses. The farm and Market notes below are for today.",
            "Giờ dừng khi đọc. Các mẹo bên dưới chỉ nói về hôm nay.",x+30,y+190,790,13,c.muted)
    }
    art_round(x+24,y+223,r.width-48,140,0.12,c.soft)
    if next>0 {
        lore:=festival_lore_for_day(next)
        local:=FESTIVAL_LORE_VI[season(next)]
        people:=[2]string{"Mira","Theo"}
        for who,i in people {
            field_draft_text(vi,fmt.tprintf("%s: %s",who,lore.lines[i]),fmt.tprintf("%s: %s",who,local.lines[i]),
                x+40,y+236+f32(i)*24,756,15,c.ink)
        }
    }
    field_draft_text(vi,fmt.tprintf("Farm today: %s",festival_field_copy(g,false)),
        fmt.tprintf("Nông trại hôm nay: %s",festival_field_copy(g,true)),x+40,y+291,756,14,c.ink)
    field_draft_text(vi,fmt.tprintf("Market today: %s",festival_market_copy(g,false)),
        fmt.tprintf("Chợ hôm nay: %s",festival_market_copy(g,true)),x+40,y+321,756,14,c.ink)
    field_draft_text(vi,"Free visit. No purchase or automatic travel.",FESTIVAL_VI_NOTE,x+30,y+383,555,14,c.ink)
    field_draft_text(vi,"B / X: close" if pad else "U / Esc / X: close",
        "B / X: đóng" if pad else "U / Esc / X: đóng",x+30,y+418,694,14,c.muted)
    pin:=festival_pin_rect(r)
    en,vn:="Pin plaza (A)" if pad else "Pin plaza (Enter)",festival_pin_caption_vi(pad,g.guide.pin==.Plaza)
    if g.guide.pin==.Plaza {en="Plaza pinned"}
    field_draft_button(g,pin,en,vn,c.ink,c.paper)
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

    headings:=[2]string{FESTIVAL_VI_HEADER,"LỄ HỘI SẮP TỚI"}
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
    test_festival_visit_model()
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
    qa_press_key(&s,.ESCAPE)
    test_festival_bulletin_native(&s)
    fmt.println("QA_TEST_PASS")
}

capture_festival :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.day=7;g.clock=242;g.area=.Town;g.player=FESTIVAL_PLAZA_POINT+{24,22}
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3.1}
    qa_render_panel(&s,"qa-festival-plaza.png")
    s.game.panel=.Festival
    festival_visit_pump(&s)
    qa_render_panel(&s,"qa-festival-board.png")
    s.game.day=28
    qa_render_panel(&s,"qa-festival-winter.png")
    s.game.clock=FESTIVAL_CLOSE
    qa_render_panel(&s,"qa-festival-next-after-close.png")
    s.game.clock=FESTIVAL_OPEN-1;s.game.vi_ui=true
    s.game.inv[.Snow_Turnip]=0;s.game.stash[.Snow_Turnip]=1
    s.game.coins=TRADE_COIN_LIMIT-sell_price(&s.game,.Snow_Turnip)+1
    qa_render_panel(&s,"qa-festival-countdown-vi.png")
    s.game.day=LAST_PLAYABLE_DAY-1;s.game.clock=FESTIVAL_CLOSE
    qa_render_panel(&s,"qa-festival-final-closed-vi.png")
    s.game.day=7;s.game.clock=FESTIVAL_CLOSE-3
    s.game.area=.Farm;s.game.player=GATE_FARM
    s.camera=fit_camera(s.game.player,s.game.player,1)
    festival_visit_pump(&s);festival_visit_pump(&s)
    qa_render_panel(&s,"qa-festival-farm-route-vi.png")
    s.game.panel=.None
    qa_render_panel(&s,"qa-festival-gate-open-vi.png")
    s.game.player=plot_pos(0);s.game.inv[.Berry_Seed]=1;s.game.tool_pin=.Berry_Seed
    s.camera=fit_camera(s.game.player,s.game.player,1)
    qa_render_panel(&s,"qa-season-last-sow-vi.png")
    festival_pin_plaza(&s.game);quest_open_map(&s.game)
    qa_render_panel(&s,"qa-festival-map-pin-vi.png")
    capture_quest_delivery_edges()
}
