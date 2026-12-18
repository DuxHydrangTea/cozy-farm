package cozy_farm
import rl "vendor:raylib"
import "core:fmt"
import "core:strings"

Journal_Source :: enum {Farm,Trade,Quest,Travel}
Journal_Kind :: enum {Item,Coins,Level,Sleep,Gate,Season}
Journal_Filter :: enum {All,Farm,Trade,Quest}
Journal_Event :: struct {kind:Journal_Kind,source:Journal_Source,item:Item,delta,day,minute:int}
Journey_Log :: struct {rows:[36]Journal_Event,head,count,offset:int,filter:Journal_Filter,truncated:bool}
Journal_Probe :: struct {stock:[Item]int,coins,level,day:int,area:Area}
log_probe :: proc(g:^Game)->Journal_Probe {return {g.inv,g.coins,g.level,g.day,g.area}}
log_entry :: proc(log:^Journey_Log,e:Journal_Event) {
    if log.count>=len(log.rows) {log.truncated=true}
    log.rows[log.head]=e
    log.head=(log.head+1)%len(log.rows)
    log.count=min(log.count+1,len(log.rows))
}
log_change :: proc(s:^Session,before:Journal_Probe,source:Journal_Source) {
    g:=&s.game
    mins:=clamp((1200+int((g.clock-DUSK)*2) if night(g.clock) else 360+int(g.clock*1.75)),360,1439)
    evt:=Journal_Event{source=source,day=g.day,minute=mins}
    if g.day!=before.day {
        evt.kind=.Sleep;evt.delta=g.day-before.day;log_entry(&s.journey,evt)
        if season(g.day)!=season(before.day) {evt.kind=.Season;evt.delta=season(g.day);log_entry(&s.journey,evt)}
    }
    if g.area!=before.area {
        evt.kind=.Gate;evt.delta=int(g.area);log_entry(&s.journey,evt)
    }
    if g.level!=before.level {
        evt.kind=.Level;evt.delta=g.level;log_entry(&s.journey,evt)
    }
    if g.coins!=before.coins {
        evt.kind=.Coins;evt.delta=g.coins-before.coins;log_entry(&s.journey,evt)
    }
    for i in 1..<len(g.inv) {
        item:=Item(i);delta:=g.inv[item]-before.stock[item]
        if delta!=0 {evt.kind=.Item;evt.item=item;evt.delta=delta;log_entry(&s.journey,evt)}
    }
}
log_visible :: proc(log:^Journey_Log)->([36]Journal_Event,int) {
    result:[36]Journal_Event
    n:=0
    for i in 0..<log.count {
        evt:=log.rows[(log.head+len(log.rows)-1-i)%len(log.rows)]
        if log.filter==.Farm && evt.source!=.Farm && evt.source!=.Travel {continue}
        if log.filter==.Trade && evt.source!=.Trade {continue}
        if log.filter==.Quest && evt.source!=.Quest {continue}
        result[n]=evt;n+=1
    }
    return result,n
}
log_event_text :: proc(e:Journal_Event)->cstring {
    switch e.kind {
    case .Item: return fmt.ctprintf("%+d %s",e.delta,item_name(e.item))
    case .Coins: return fmt.ctprintf("%+d coins",e.delta)
    case .Level: return fmt.ctprintf("Farm expanded to level %d",e.delta)
    case .Sleep: return "Rested until morning"
    case .Season: seasons:=[4]cstring{"Spring began","Summer began","Autumn began","Winter began"};return seasons[clamp(e.delta,0,3)]
    case .Gate: return "Arrived in Shop Town" if e.delta==int(Area.Town) else "Returned to the farm"
    }
    return ""
}

log_event_text_vi :: proc(e:Journal_Event)->string {
    switch e.kind {
    case .Item: return fmt.tprintf("%+d %s",e.delta,chest_vi_item(e.item))
    case .Coins: return fmt.tprintf("%+d xu",e.delta)
    case .Level: return fmt.tprintf("Nông trại lên cấp %d",e.delta)
    case .Sleep: return "Đã ngủ đến sáng"
    case .Season: return fmt.tprintf("%s bắt đầu",LOCALE_FARM_SEASONS[clamp(e.delta,0,3)])
    case .Gate: return "Đã đến thị trấn" if e.delta==int(Area.Town) else "Đã về nông trại"
    }
    return ""
}

log_panel_rect :: proc() -> rl.Rectangle {
    return {f32(rl.GetScreenWidth()-648)/2,f32(rl.GetScreenHeight()-482)/2,648,482}
}
@(rodata) LOG_LABELS := [Journal_Filter]cstring{.All="All",.Farm="Farm",.Trade="Trade",.Quest="Quests"}
@(rodata) LOG_LABELS_VI := [Journal_Filter]string{.All="Tất cả",.Farm="Nông trại",.Trade="Mua bán",.Quest="Nhiệm vụ"}
LOG_PAGE_SIZE :: 9

journey_scroll :: proc(offset,n,steps:int,first,last:bool)->int {
    limit:=max(0,n-LOG_PAGE_SIZE)
    if first {return 0}
    if last {return limit}
    return clamp(offset+steps,0,limit)
}

journal_list_status :: proc(log:^Journey_Log,visible:int,vi:bool)->(empty,retention:string) {
    if visible==0 && log.count>0 {
        empty="Không có sự kiện nào khớp bộ lọc." if vi else "No events match this filter."
    } else if visible==0 {
        empty="Phiên này chưa ghi sự kiện nào." if vi else "No events recorded in this session yet."
    }
    if log.truncated {
        capacity:=len(log.rows)
        retention=fmt.tprintf("Nhật ký chỉ giữ %d sự kiện mới nhất.",capacity) if vi else
            fmt.tprintf("Only the latest %d events are kept.",capacity)
    }
    return
}
log_tab :: proc(r:rl.Rectangle,i:int) -> rl.Rectangle {return {r.x+24+f32(i)*118,r.y+78,105,33}}
log_x :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+r.width-57,r.y+21,33,30}}
journey_update :: proc(s:^Session) {
    log:=&s.journey
    if rl.IsKeyPressed(.TAB) || pad_press(.LEFT_TRIGGER_1) {log.filter=Journal_Filter((int(log.filter)+1)%4);log.offset=0}
    if rl.IsMouseButtonPressed(.LEFT) {
        r:=log_panel_rect();p:=rl.GetMousePosition()
        if rl.CheckCollisionPointRec(p,log_x(r)) {s.game.panel=.None;return}
        for i in 0..<4 {
            if rl.CheckCollisionPointRec(p,log_tab(r,i)) {log.filter=Journal_Filter(i);log.offset=0}
        }
    }
    _,n:=log_visible(log)
    step:=int(ui_down())-int(ui_up())-int(rl.GetMouseWheelMove())
    step+=LOG_PAGE_SIZE*(int(rl.IsKeyPressed(.PAGE_DOWN))-int(rl.IsKeyPressed(.PAGE_UP)))
    log.offset=journey_scroll(log.offset,n,step,rl.IsKeyPressed(.HOME),rl.IsKeyPressed(.END))
}
draw_journey :: proc(s:^Session) {
    log:=&s.journey
    r:=log_panel_rect()
    x,y:=i32(r.x),i32(r.y)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,155})
    rl.DrawRectangleRounded(r,0.08,12,BAG_CREAM)
    vi:=s.game.vi_ui
    locale_ui_text(vi,"FARM DAYBOOK","NHẬT KÝ NÔNG TRẠI",x+24,y+20,26,BAG_INK)
    summary:=journal_summary_chip(r)
    rl.DrawRectangleRounded(summary,0.27,7,BAG_DEEP)
    locale_ui_text(vi,"T / RB: Summary","T/RB: Tổng kết",i32(summary.x)+10,i32(summary.y)+6,13 if vi else 14,BAG_CREAM)
    rl.DrawRectangleRounded(log_x(r),0.28,7,BAG_DEEP)
    rl.DrawText("X",x+i32(r.width)-46,y+27,18,BAG_CREAM)
    for filter in Journal_Filter {
        tab:=log_tab(r,int(filter));active:=log.filter==filter
        rl.DrawRectangleRounded(tab,0.28,7,BAG_DEEP if active else BAG_SOFT)
        locale_ui_text(vi,LOG_LABELS[filter],LOG_LABELS_VI[filter],i32(tab.x)+9,i32(tab.y)+5,15,
            BAG_CREAM if active else BAG_INK)
    }
    items,n:=log_visible(log)
    offset:=journey_scroll(log.offset,n,0,false,false)
    for i in 0..<min(n-offset,LOG_PAGE_SIZE) {
        evt:=items[i+offset];y2:=y+128+i32(i)*33
        if i%2==0 {rl.DrawRectangleRounded({r.x+24,f32(y2)-4,r.width-48,30},0.23,7,BAG_SOFT)}
        locale_ui_text(vi,fmt.ctprintf("Day %d  %02d:%02d",evt.day,evt.minute/60,evt.minute%60),
            fmt.tprintf("Ngày %d  %02d:%02d",evt.day,evt.minute/60,evt.minute%60),x+35,y2,15,BAG_INK)
        locale_ui_text(vi,log_event_text(evt),log_event_text_vi(evt),x+222,y2,16,BAG_DEEP)
    }
    empty,retention:=journal_list_status(log,n,vi)
    if len(empty)>0 {locale_ui_text(vi,fmt.ctprintf("%s",empty),empty,x+25,y+150,16,BAG_INK)}
    if len(retention)>0 {locale_ui_text(vi,fmt.ctprintf("%s",retention),retention,x+24,y+421,13,BAG_DEEP)}
    locale_ui_text(vi,"Tab: filter | Arrows/wheel: scroll | PgUp/PgDn, Home/End | L / Esc: close",
        "Tab: lọc | Mũi tên/cuộn: xem | PgUp/PgDn, Home/End | L hoặc Esc: đóng",
        x+24,y+447,13,BAG_INK)
}
test_journey_log :: proc() {
    g:=new_game()
    s:=Session{game=g}
    before:=log_probe(&s.game)
    s.game.coins+=7;s.game.inv[.Wheat]+=2;s.game.level=1
    log_change(&s,before,.Trade)
    a,n:=log_visible(&s.journey)
    test_require(n==3 && a[0].kind==.Item && a[0].item==.Wheat && a[0].delta==2,"daybook records exact resource and coin deltas")
    log_change(&s,log_probe(&s.game),.Trade)
    test_require(s.journey.count==3,"daybook doesn't log no-op or repeat sold stock")
    s.journey.filter=.Farm
    _,n=log_visible(&s.journey)
    test_require(n==0,"daybook filter hides unrelated trade")
    before=log_probe(&s.game)
    swap_area(&s.game);log_change(&s,before,.Travel)
    a,n=log_visible(&s.journey)
    test_require(n==1 && a[0].kind==.Gate,"daybook records arrival and home return")
    for i in 1..=50 {log_entry(&s.journey,{kind=.Coins,source=.Farm,delta=i,day=1})}
    a,n=log_visible(&s.journey)
    test_require(n==36 && a[0].delta==50 && a[35].delta==15,"daybook ring holds recent entries in exact reverse order")
    test_journey_pagination()
}

test_journey_pagination :: proc() {
    test_require(journey_scroll(0,36,LOG_PAGE_SIZE,false,false)==9 &&
        journey_scroll(9,36,-LOG_PAGE_SIZE,false,false)==0 &&
        journey_scroll(9,36,0,false,true)==27 && journey_scroll(27,36,0,true,false)==0 &&
        journey_scroll(9,0,LOG_PAGE_SIZE,false,false)==0,
        "daybook page and edge movement is bounded even for an empty filter")
    log:Journey_Log
    empty,_:=journal_list_status(&log,0,false)
    test_require(strings.contains(empty,"No events recorded"),
        "empty visit starts distinct from a filter with no matching events")
    log_entry(&log,{kind=.Coins,source=.Trade,delta=1,day=7})
    empty,_=journal_list_status(&log,0,true)
    test_require(strings.contains(empty,"khớp bộ lọc"),"localized daybook distinguishes an empty filter")
    for _ in 0..<len(log.rows) {log_entry(&log,{kind=.Item,item=.Snow_Turnip,delta=1,day=8})}
    retention:string
    empty,retention=journal_list_status(&log,0,true)
    test_require(strings.contains(empty,"khớp bộ lọc") && strings.contains(retention,"36") &&
        locale_farm_glyphs_fit(retention,13,600) &&
        locale_farm_glyphs_fit(log_event_text_vi({kind=.Item,item=.Snow_Turnip,delta=999}),16,398),
        "retention note and translated item event fit after log wraps")
    for filter in Journal_Filter {
        test_require(locale_farm_glyphs_fit(LOG_LABELS_VI[filter],15,88),"Vietnamese daybook tab label fits")
    }
}
capture_daybook :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game()
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=2}
    s.game.panel=.Ledger
    s.game.day=3
    log_entry(&s.journey,{kind=.Sleep,source=.Farm,day=3,minute=360})
    log_entry(&s.journey,{kind=.Item,source=.Farm,item=.Snow_Turnip,delta=4,day=3,minute=419})
    log_entry(&s.journey,{kind=.Coins,source=.Trade,delta=117,day=3,minute=602})
    log_entry(&s.journey,{kind=.Item,source=.Trade,item=.Wheat_Seed,delta=5,day=3,minute=611})
    log_entry(&s.journey,{kind=.Level,source=.Trade,delta=2,day=3,minute=624})
    qa_render_panel(&s,"qa-daybook.png")
    s.game.vi_ui=true
    for i in 0..<36 {log_entry(&s.journey,{kind=.Item,source=.Farm,item=.Snow_Turnip,delta=1,day=3,minute=420+i})}
    log_entry(&s.journey,{kind=.Season,source=.Farm,delta=1,day=3,minute=461})
    log_entry(&s.journey,{kind=.Coins,source=.Trade,delta=-50,day=3,minute=462})
    log_entry(&s.journey,{kind=.Gate,source=.Travel,delta=int(Area.Town),day=3,minute=463})
    qa_render_panel(&s,"qa-daybook-vi.png")
    qa_press_key(&s,.PAGE_DOWN)
    test_require(s.journey.offset==LOG_PAGE_SIZE,"daybook Page Down moves the active view")
    qa_press_key(&s,.END)
    test_require(s.journey.offset==len(s.journey.rows)-LOG_PAGE_SIZE,"daybook End reaches the oldest retained page")
    qa_press_key(&s,.HOME)
    test_require(s.journey.offset==0,"daybook Home returns to the latest events")
    s.journey.filter=.Quest
    qa_render_panel(&s,"qa-daybook-filter-vi.png")
}




