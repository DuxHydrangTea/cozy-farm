package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

journal_summary_open :: proc(s:^Session) {
    if s.game.panel!=.Ledger {return}
    s.game.panel=.Ledger_Summary
    s.journal_yesterday=false
}
journal_summary_pick :: proc(s:^Session,yesterday:bool) {
    if s.game.panel!=.Ledger_Summary {return}
    s.journal_yesterday=yesterday && s.game.day>1
}
journal_summary_close :: proc(s:^Session) {
    if s.game.panel==.Ledger_Summary {
        s.game.panel=.Ledger
        s.journal_yesterday=false
    }
}
journal_summary_rect :: proc()->rl.Rectangle {
    return {f32(rl.GetScreenWidth()-800)*0.5,f32(rl.GetScreenHeight()-473)*0.5,800,473}
}
journal_summary_tab :: proc(r:rl.Rectangle,yesterday:bool)->rl.Rectangle {
    return {r.x+(223 if yesterday else 26),r.y+77,181,36}
}
journal_summary_chip :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+r.width-211,r.y+21,147,31}
}
journal_summary_update :: proc(s:^Session) {
    if ui_left() {journal_summary_pick(s,false)}
    if ui_right() {journal_summary_pick(s,true)}
    if frame_mouse_pressed(.LEFT) {
        r:=journal_summary_rect();p:=rl.GetMousePosition()
        if rl.CheckCollisionPointRec(p,log_x(r)) {journal_summary_close(s);return}
        if rl.CheckCollisionPointRec(p,journal_summary_tab(r,false)) {journal_summary_pick(s,false)}
        if rl.CheckCollisionPointRec(p,journal_summary_tab(r,true)) {journal_summary_pick(s,true)}
    }
}

journal_summary_draw :: proc(s:^Session) {
    g:=&s.game
    day:=g.day-int(s.journal_yesterday && s.game.day>1)
    result:=journal_day_summary(&s.journey,day)
    r:=journal_summary_rect();x,y:=i32(r.x),i32(r.y);vi:=g.vi_ui
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,164})
    rl.DrawRectangleRounded(r,0.05,11,BAG_CREAM)
    locale_ui_text(vi,"DAYBOOK SUMMARY","TỔNG KẾT NHẬT KÝ",x+26,y+(12 if vi else 18),26,BAG_INK)
    locale_ui_text(vi,"Recent activity recorded in this session only","Chỉ gồm các sự kiện đã ghi trong phiên này",
        x+27,y+(49 if vi else 54),16,BAG_DEEP)
    back:=log_x(r)
    rl.DrawRectangleRounded(back,0.28,8,SCENERY_HC_INK if g.high_contrast else BAG_DEEP)
    art_center("X",back.x+back.width*0.5,back.y+6,18,SCENERY_HC_WHITE if g.high_contrast else BAG_CREAM)
    for i in 0..<2 {
        is_previous:=i==1
        disabled:=is_previous && g.day<=1
        t:=journal_summary_tab(r,is_previous);active:=!disabled && s.journal_yesterday==is_previous
        tab_fill,tab_ink:=BAG_SOFT,BAG_INK
        if active {tab_fill,tab_ink=BAG_DEEP,BAG_CREAM}
        if g.high_contrast {
            tab_fill,tab_ink=SCENERY_HC_WHITE,SCENERY_HC_INK
            if active {tab_fill,tab_ink=SCENERY_HC_INK,SCENERY_HC_WHITE}
        }
        if disabled {
            rl.DrawRectangleRounded(t,0.28,8,tab_ink)
            art_round(t.x+1.5,t.y+1.5,t.width-3,t.height-3,0.28,BAG_CREAM)
            locale_ui_text(vi,"Yesterday unavailable","Hôm qua: chưa có",
                i32(t.x)+13,i32(t.y)+(4 if vi else 10),14,tab_ink)
        } else {
            rl.DrawRectangleRounded(t,0.28,8,tab_fill)
            locale_ui_text(vi,"Yesterday" if is_previous else "Today","Hôm qua" if is_previous else "Hôm nay",
                i32(t.x)+13,i32(t.y)+(3 if vi else 8),18,tab_ink)
        }
    }
    journal_summary_cards({r.x+25,r.y+126,750,243},&result,vi,g.high_contrast)
    first,second:=journal_summary_caption(&result,vi)
    locale_ui_text(vi,fmt.ctprintf("%s",first),first,x+27,y+385,16,BAG_INK)
    locale_ui_text(vi,fmt.ctprintf("%s",second),second,x+27,y+412,15,BAG_DEEP)
    if pad_hint_ready() {
        locale_ui_text(vi,"D-pad left/right: date | RB/B: back","D-pad trái/phải: đổi ngày | RB/B: về nhật ký",
            x+27,y+(444 if vi else 449),15,BAG_DEEP)
    } else {
        locale_ui_text(vi,"Left/right: date | Click X or T/Esc: back","Trái/phải: đổi ngày | Nhấp X hoặc T/Esc: về nhật ký",
            x+27,y+(444 if vi else 449),15,BAG_DEEP)
    }
}
test_journal_summary_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.day=6;g.demo_mode=true
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    log_entry(&s.journey,{kind=.Coins,source=.Trade,delta=17,day=6})
    log_entry(&s.journey,{kind=.Item,source=.Farm,item=.Wheat,delta=4,day=6})
    log_entry(&s.journey,{kind=.Coins,source=.Trade,delta=-5,day=5})
    s.journey.filter=.Trade
    qa_press_key(&s,.L)
    qa_press_key(&s,.T)
    today:=journal_day_summary(&s.journey,6)
    test_require(s.game.panel==.Ledger_Summary && !s.journal_yesterday && today.events==2 && today.coin_in==17,
        "T from Daybook opens the actual recorded Today summary")
    qa_press_key(&s,.RIGHT)
    yesterday:=journal_day_summary(&s.journey,5)
    test_require(s.journal_yesterday && yesterday.coin_out==5 && yesterday.events==1,
        "Right shows exactly the previous recorded day")
    qa_press_key(&s,.LEFT)
    test_require(!s.journal_yesterday && s.game.clock==g.clock,"date selection never advances the clock")
    qa_press_key(&s,.ENTER)
    test_require(s.game.panel==.Ledger_Summary && s.game.coins==g.coins && s.game.inv==g.inv,
        "confirming read-only summary cannot trade")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.Ledger && s.journey.filter==.Trade && s.journey.count==3,
        "Escape returns to exact prior entries/filter")
    chip:=journal_summary_chip(log_panel_rect())
    qa_click_screen(&s,{chip.x+chip.width*0.5,chip.y+chip.height*0.5})
    test_require(s.game.panel==.Ledger_Summary && !s.journal_yesterday && s.journey.filter==.Trade,
        "mouse Summary chip reopens Today without altering the entries filter")
    back:=log_x(journal_summary_rect())
    qa_click_screen(&s,{back.x+back.width*0.5,back.y+back.height*0.5})
    test_require(s.game.panel==.Ledger && s.journey.filter==.Trade && s.journey.count==3,
        "Summary X returns by mouse to the same entries and filter")
    s.game.day=1
    qa_click_screen(&s,{chip.x+chip.width*0.5,chip.y+chip.height*0.5})
    unavailable:=journal_summary_tab(journal_summary_rect(),true)
    qa_click_screen(&s,{unavailable.x+unavailable.width*0.5,unavailable.y+unavailable.height*0.5})
    test_require(s.game.panel==.Ledger_Summary && !s.journal_yesterday && s.game.day==1 && s.game.clock==g.clock,
        "day one Yesterday is disabled and cannot replace Today")
    test_daybook_pad_ui()
    test_require(profile_entry_status(SAVE_FILE,false)==.Missing,"reading the summary creates no progress file")
    fmt.println("QA_TEST_PASS")
}
capture_journal_summary :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.day=6;g.demo_mode=true;g.clock=205
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=2.4}
    log_entry(&s.journey,{kind=.Coins,source=.Trade,delta=27,day=6})
    log_entry(&s.journey,{kind=.Item,source=.Farm,item=.Wheat,delta=8,day=6})
    log_entry(&s.journey,{kind=.Gate,source=.Travel,delta=1,day=6})
    log_entry(&s.journey,{kind=.Coins,source=.Trade,delta=-12,day=5})
    s.game.panel=.Ledger
    journal_summary_open(&s)
    qa_render_panel(&s,"qa-journal-summary-today.png")
    journal_summary_pick(&s,true)
    qa_render_panel(&s,"qa-journal-summary-yesterday.png")
    s.game.day=3;s.journey.truncated=true
    qa_render_panel(&s,"qa-journal-summary-empty.png")
    pad_enabled,pad_mock,pad_last_hint=true,true,true
    pad_frame={connected=true}
    s.game.vi_ui=true
    qa_render_panel(&s,"qa-journal-summary-controller-vi.png")
}
