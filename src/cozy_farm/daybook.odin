package cozy_farm_runtime
import rl "vendor:raylib"
import "core:fmt"
import "core:strings"

Journal_Source :: enum {Farm,Trade,Quest,Travel}
Journal_Kind :: enum {Item,Coins,Level,Sleep,Gate,Season,Quest_Accepted,Quest_Delivered,Quest_Expired,Courier_Delivered,Animal_Arrived,Animal_Rehomed}
Journal_Filter :: enum {All,Farm,Trade,Quest,Travel}
Journal_Event :: struct {kind:Journal_Kind,source:Journal_Source,item:Item,delta,day,minute,neighbor:int,beast:Beast}
Journey_Log :: struct {rows:[36]Journal_Event,head,count,offset:int,filter:Journal_Filter,neighbor_scope:Journal_Neighbor,truncated:bool}
Journal_Probe :: struct {stock:[Item]int,coins,level,day:int,area:Area,quests:Quest_State}
log_probe :: proc(g:^Game)->Journal_Probe {return {stock=g.inv,coins=g.coins,level=g.level,day=g.day,area=g.area,quests=g.quests}}
log_minute :: proc(g:^Game)->int {
    return clamp((1200+int((g.clock-DUSK)*2) if night(g.clock) else 360+int(g.clock*1.75)),360,1439)
}
log_neighbor_label :: proc(neighbor:int)->string {
    labels:=QUEST_NPCS
    return string(labels[neighbor].name) if neighbor>=0 && neighbor<len(labels) else "?"
}
log_entry :: proc(log:^Journey_Log,e:Journal_Event) {
    if log.count>=len(log.rows) {log.truncated=true}
    log.rows[log.head]=e
    log.head=(log.head+1)%len(log.rows)
    log.count=min(log.count+1,len(log.rows))
}
log_change :: proc(s:^Session,before:Journal_Probe,source:Journal_Source) {
    g:=&s.game
    evt:=Journal_Event{source=source,day=g.day,minute=log_minute(g)}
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
    log_quest_changes(s,before.quests,evt.minute)
}
log_quest_changes :: proc(s:^Session,before:Quest_State,minute:int) {
    g:=&s.game
    if g.quests==before {return}
    for board,npc in g.quests.records {
        for q,slot in board {
            old:=before.records[npc][slot]
            if old.offer_day!=q.offer_day || old.item!=q.item || old.status==q.status {continue}
            evt:=Journal_Event{source=.Quest,item=q.item,delta=q.qty,day=g.day,minute=minute,neighbor=npc}
            if old.status==.Offered && q.status==.Active {evt.kind=.Quest_Accepted}
            else if old.status==.Active && q.status==.Complete {evt.kind=.Quest_Delivered}
            else if old.status==.Active && q.status==.Expired {evt.kind=.Quest_Expired}
            else {continue}
            log_entry(&s.journey,evt)
        }
    }
}
log_courier_delivery :: proc(s:^Session,offer:Order_Offer) {
    log_entry(&s.journey,{kind=.Courier_Delivered,source=.Quest,item=offer.item,
        delta=offer.amount,day=s.game.day,minute=log_minute(&s.game)})
}
log_stock_arrival :: proc(s:^Session,r:Trade_Receipt) {
    if r.kind!=.Stock || !care_beast_valid(r.beast) {return}
    log_entry(&s.journey,{kind=.Animal_Arrived,source=.Trade,beast=r.beast,
        day=s.game.day,minute=log_minute(&s.game)})
}
log_stock_rehoming :: proc(s:^Session,species:Beast) {
    if !care_beast_valid(species) {return}
    log_entry(&s.journey,{kind=.Animal_Rehomed,source=.Farm,beast=species,
        day=s.game.day,minute=log_minute(&s.game)})
}
log_visible :: proc(log:^Journey_Log)->([36]Journal_Event,int) {
    result:[36]Journal_Event
    n:=0
    for i in 0..<log.count {
        evt:=log.rows[(log.head+len(log.rows)-1-i)%len(log.rows)]
        if log.filter==.Farm && evt.source!=.Farm && evt.source!=.Travel {continue}
        if log.filter==.Trade && evt.source!=.Trade {continue}
        if log.filter==.Quest && (evt.source!=.Quest || !journal_neighbor_matches(log.neighbor_scope,evt)) {continue}
        if log.filter==.Travel && (evt.source!=.Travel || evt.kind!=.Gate) {continue}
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
    case .Quest_Accepted: return fmt.ctprintf("%s: accepted %d %s",log_neighbor_label(e.neighbor),e.delta,item_name(e.item))
    case .Quest_Delivered: return fmt.ctprintf("%s: delivered %d %s",log_neighbor_label(e.neighbor),e.delta,item_name(e.item))
    case .Quest_Expired: return fmt.ctprintf("%s: %s order expired",log_neighbor_label(e.neighbor),item_name(e.item))
    case .Courier_Delivered:
        if e.item==.None && e.neighbor==SPECIALTY_COURIER_MARKER {return "Courier: specialty basket delivered"}
        if e.item==.None {return "Courier: breakfast basket delivered"}
        return fmt.ctprintf("Courier: delivered %d %s",e.delta,item_name(e.item))
    case .Animal_Arrived: return fmt.ctprintf("Arrived on the farm: %s",beast_name(e.beast))
    case .Animal_Rehomed: return fmt.ctprintf("Found a new home: %s",beast_name(e.beast))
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
    case .Quest_Accepted: return fmt.tprintf("%s: nhận đơn %d %s",log_neighbor_label(e.neighbor),e.delta,chest_vi_item(e.item))
    case .Quest_Delivered: return fmt.tprintf("%s: giao %d %s",log_neighbor_label(e.neighbor),e.delta,chest_vi_item(e.item))
    case .Quest_Expired: return fmt.tprintf("%s: đơn %s hết hạn",log_neighbor_label(e.neighbor),chest_vi_item(e.item))
    case .Courier_Delivered:
        if e.item==.None && e.neighbor==SPECIALTY_COURIER_MARKER {return "Giao hàng: đã giao giỏ đặc sản"}
        if e.item==.None {return "Giao hàng: đã giao giỏ bữa sáng"}
        return fmt.tprintf("Giao hàng: gửi %d %s",e.delta,chest_vi_item(e.item))
    case .Animal_Arrived: return fmt.tprintf("Về nông trại: %s",care_beast_vi(e.beast))
    case .Animal_Rehomed: return fmt.tprintf("Đã tìm nhà mới: %s",care_beast_vi(e.beast))
    }
    return ""
}

log_panel_rect :: proc() -> rl.Rectangle {
    return {f32(rl.GetScreenWidth()-648)/2,f32(rl.GetScreenHeight()-482)/2,648,482}
}
@(rodata) LOG_LABELS := [Journal_Filter]cstring{.All="All",.Farm="Farm",.Trade="Trade",.Quest="Quests",.Travel="Travel"}
@(rodata) LOG_LABELS_VI := [Journal_Filter]string{.All="Tất cả",.Farm="Nông trại",.Trade="Mua bán",.Quest="Nhiệm vụ",.Travel="Chuyến đi"}
LOG_PAGE_SIZE :: 9
LOG_TAB_WIDTH :: 90
LOG_TAB_STRIDE :: 94
LOG_TAB_TEXT_WIDTH :: LOG_TAB_WIDTH-18

journey_scroll :: proc(offset,n,steps:int,first,last:bool)->int {
    limit:=max(0,n-LOG_PAGE_SIZE)
    if first {return 0}
    if last {return limit}
    return clamp(offset+steps,0,limit)
}

journal_list_status :: proc(log:^Journey_Log,visible:int,vi:bool)->(empty,retention:string) {
    if visible==0 && log.filter==.Travel {
        empty="Chưa ghi chuyến qua cổng trong phiên này." if vi else "No gate crossings this session."
    } else if visible==0 && log.count>0 {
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
log_tab :: proc(r:rl.Rectangle,i:int) -> rl.Rectangle {return {r.x+24+f32(i)*LOG_TAB_STRIDE,r.y+78,LOG_TAB_WIDTH,33}}
log_x :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+r.width-57,r.y+21,33,30}}
journey_filter_size :: proc(filter:Journal_Filter,vi:bool)->i32 {
    return map_vi_size(LOG_LABELS_VI[filter],LOG_TAB_TEXT_WIDTH,15) if vi else 15
}

journey_select_filter :: proc(log:^Journey_Log,filter:Journal_Filter) {
    log.filter,log.offset=filter,0
}

journey_cycle_filter :: proc(log:^Journey_Log) {
    journey_select_filter(log,Journal_Filter((int(log.filter)+1)%len(Journal_Filter)))
}

journey_update :: proc(s:^Session) {
    log:=&s.journey
    if pad_hold(READ_PANEL_PAD_MOD) {
        up,down:=pad_press(.LEFT_FACE_UP),pad_press(.LEFT_FACE_DOWN)
        left,right:=pad_press(.LEFT_FACE_LEFT),pad_press(.LEFT_FACE_RIGHT)
        if up || down || left || right {
            _,n:=log_visible(log)
            if int(up)+int(down)+int(left)+int(right)==1 {
                step:=LOG_PAGE_SIZE*(int(down)-int(up))
                log.offset=journey_scroll(log.offset,n,step,left,right)
            }
            return
        }
    }
    if rl.IsKeyPressed(.TAB) || pad_press(.LEFT_TRIGGER_1) {journey_cycle_filter(log);return}
    if journal_neighbor_rotate(log,rl.IsKeyPressed(.R) || pad_press(.LEFT_THUMB)) {return}
    if frame_mouse_pressed(.LEFT) {
        r:=log_panel_rect();p:=rl.GetMousePosition()
        if rl.CheckCollisionPointRec(p,log_x(r)) {s.game.panel=.None;return}
        if journal_neighbor_rotate(log,rl.CheckCollisionPointRec(p,journal_neighbor_rect(r))) {return}
        for filter in Journal_Filter {
            if rl.CheckCollisionPointRec(p,log_tab(r,int(filter))) {journey_select_filter(log,filter);break}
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
    if log.filter==.Quest {
        heading_vi:="NHẬT KÝ NÔNG TRẠI"
        locale_ui_text(vi,"FARM DAYBOOK",heading_vi,x+24,y+23,map_vi_size(heading_vi,215,22) if vi else 24,BAG_INK)
        en,vn:=journal_neighbor_label(log.neighbor_scope,pad_hint_ready())
        map_button(&s.game,journal_neighbor_rect(r),en,vn)
    } else {
        locale_ui_text(vi,"FARM DAYBOOK","NHẬT KÝ NÔNG TRẠI",x+24,y+20,26,BAG_INK)
    }
    summary:=journal_summary_chip(r)
    rl.DrawRectangleRounded(summary,0.27,7,BAG_DEEP)
    pad:=pad_hint_ready()
    locale_ui_text(vi,"RB: Summary" if pad else "T: Summary","RB: Tổng kết" if pad else "T: Tổng kết",
        i32(summary.x)+10,i32(summary.y)+6,13 if vi else 14,BAG_CREAM)
    rl.DrawRectangleRounded(log_x(r),0.28,7,BAG_DEEP)
    rl.DrawText("X",x+i32(r.width)-46,y+27,18,BAG_CREAM)
    for filter in Journal_Filter {
        tab:=log_tab(r,int(filter));active:=log.filter==filter
        rl.DrawRectangleRounded(tab,0.28,7,BAG_DEEP if active else BAG_SOFT)
        locale_ui_text(vi,LOG_LABELS[filter],LOG_LABELS_VI[filter],i32(tab.x)+9,i32(tab.y)+5,journey_filter_size(filter,vi),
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
    en,vn:=journal_footer_copy(pad)
    field_draft_text(vi,en,vn,f32(x+24),f32(y+444 if pad else y+447),r.width-48,13,BAG_INK)
    if pad {
        p_en,p_vi:=journal_pad_page_copy()
        field_draft_text(vi,p_en,p_vi,f32(x+24),f32(y+462),r.width-48,13,BAG_INK)
    }
}
journal_footer_copy :: proc(pad:bool)->(string,string) {
    if pad {
        return "LB: filter | D-pad: scroll | B: close","LB: lọc | D-pad: cuộn | B: đóng"
    }
    return "Tab: filter | Arrows/wheel: scroll | PgUp/PgDn, Home/End | L/Esc: close",
        "Tab: lọc | Mũi tên/cuộn: xem | PgUp/PgDn, Home/End | L/Esc: đóng"
}
journal_pad_page_copy :: proc()->(string,string) {
    return "Hold LT: up/down pages | left/right jumps to ends",
        "Giữ LT: lên/xuống lật trang | trái/phải đến đầu/cuối"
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
    test_journey_travel_filter()
    test_journal_neighbors()
    test_journey_pagination()
    test_journal_quest_transitions()
}

test_journey_travel_filter :: proc() {
    r:=rl.Rectangle{156,59,648,482}
    travel_tab:=log_tab(r,int(Journal_Filter.Travel))
    chore_button:=farm_chores_chip(r)
    test_require(travel_tab.x+travel_tab.width+6<=chore_button.x,
        "five Daybook tabs leave the Chores button an independent hit area")
    log:=Journey_Log{filter=.Travel}
    empty,_:=journal_list_status(&log,0,true)
    test_require(empty=="Chưa ghi chuyến qua cổng trong phiên này." && vi_supported(empty),
        "Travel empty text explains which events appear in this visit")
    for i in 0..<40 {
        switch i%4 {
        case 0:
            log_entry(&log,{kind=.Gate,source=.Travel,delta=i,day=1})
        case 1:
            log_entry(&log,{kind=.Coins,source=.Travel,delta=i,day=1})
        case 2:
            log_entry(&log,{kind=.Coins,source=.Trade,delta=i,day=1})
        case 3:
            log_entry(&log,{kind=.Quest_Accepted,source=.Quest,delta=i,day=1})
        }
    }
    a,n:=log_visible(&log)
    test_require(n==9 && a[0].delta==36 && a[8].delta==4 && log.truncated,
        "Travel lists only retained gate events in newest-first order, even after wrap")
    log.offset=5
    journey_cycle_filter(&log)
    _,n=log_visible(&log)
    test_require(log.filter==.All && log.offset==0 && n==36,"filter cycling wraps Travel to All and resets scroll")
    journey_select_filter(&log,.Farm)
    _,n=log_visible(&log)
    test_require(n==18,"existing Farm filter preserves its own broad travel inclusion")
    journey_select_filter(&log,.Trade)
    _,n=log_visible(&log)
    test_require(n==9 && log.offset==0,"existing Trade filter only lists its own entries")
    journey_select_filter(&log,.Quest)
    journey_cycle_filter(&log)
    test_require(log.filter==.Travel && log.offset==0,"Travel follows Quests without changing other filters")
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
        test_require(locale_farm_glyphs_fit(LOG_LABELS_VI[filter],journey_filter_size(filter,true),LOG_TAB_TEXT_WIDTH),"Vietnamese daybook tab label fits")
    }
}
test_daybook_pad_ui :: proc() {
    old_enabled,old_mock,old_frame,old_hint,old_prior:=pad_enabled,pad_mock,pad_frame,pad_last_hint,pad_previous
    defer {pad_enabled,pad_mock,pad_frame,pad_last_hint,pad_previous=old_enabled,old_mock,old_frame,old_hint,old_prior}
    pad_enabled,pad_mock=true,true
    g:=new_game();g.day=6;g.demo_mode=true
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    s.game.panel=.Ledger
    for i in 0..<45 {log_entry(&s.journey,{kind=.Coins,source=.Trade,day=6,minute=240+i,delta=1})}
    qa_pad_simultaneous(&s,.LEFT_TRIGGER_1) // All -> Farm
    qa_pad_simultaneous(&s,.LEFT_TRIGGER_1) // Farm -> Town/Trade
    _,count:=log_visible(&s.journey)
    test_require(s.journey.filter==.Trade && s.journey.offset==0 && s.journey.truncated && count==36,
        "Controller LB still cycles the wrapped, filtered Daybook list")
    qa_pad_simultaneous(&s,READ_PANEL_PAD_MOD,.LEFT_FACE_DOWN)
    test_require(s.journey.offset==LOG_PAGE_SIZE,"LT+down pages by the existing report size")
    qa_pad_simultaneous(&s,READ_PANEL_PAD_MOD,.LEFT_FACE_DOWN)
    qa_pad_simultaneous(&s,READ_PANEL_PAD_MOD,.LEFT_FACE_UP)
    test_require(s.journey.offset==LOG_PAGE_SIZE,"LT+up reverses exactly one page")
    qa_pad_simultaneous(&s,READ_PANEL_PAD_MOD,.LEFT_FACE_RIGHT)
    bottom:=count-LOG_PAGE_SIZE
    test_require(s.journey.offset==bottom,"LT+right goes to the oldest retained record page")
    origin:=s.journey
    qa_pad_simultaneous(&s,.RIGHT_TRIGGER_1)
    qa_pad_simultaneous(&s,.LEFT_FACE_RIGHT)
    qa_pad_simultaneous(&s,.RIGHT_FACE_RIGHT)
    test_require(s.game.panel==.Ledger && s.journey==origin && s.game.clock==g.clock,
        "RB and B round-trip through Summary without changing the filter, scroll, history or clock")
    qa_pad_simultaneous(&s,READ_PANEL_PAD_MOD,.LEFT_FACE_LEFT)
    test_require(s.journey.offset==0,"LT+left returns to the latest retained events")
    qa_pad_simultaneous(&s,.LEFT_FACE_DOWN)
    test_require(s.journey.offset==1,"Unmodified D-pad still scrolls precisely one row")
    en,vn:=journal_footer_copy(true)
    pe,pv:=journal_pad_page_copy()
    room:=i32(log_panel_rect().width)-48
    test_require(rl.MeasureText(fmt.ctprintf("%s",en),12)<=room && rl.MeasureText(fmt.ctprintf("%s",pe),12)<=room &&
        vi_supported(vn) && vi_width(vn,12)<=room && vi_supported(pv) && vi_width(pv,12)<=room,
        "Both lines of the actual controller Daybook footer fit both loaded game fonts")
    log_entry(&s.journey,{kind=.Gate,source=.Travel,day=6,delta=int(Area.Town)})
    log_entry(&s.journey,{kind=.Gate,source=.Travel,day=6,delta=int(Area.Farm)})
    qa_pad_simultaneous(&s,.LEFT_TRIGGER_1)
    qa_pad_simultaneous(&s,.LEFT_TRIGGER_1)
    trips,n:=log_visible(&s.journey)
    test_require(s.journey.filter==.Travel && s.journey.offset==0 && n==2 &&
        trips[0].delta==int(Area.Farm) && trips[1].delta==int(Area.Town),
        "LB moves the real Daybook filter to Travel and preserves both crossing directions")
    qa_press_key(&s,.TAB)
    test_require(s.journey.filter==.All,"keyboard Tab wraps the real five-filter view")
    travel:=log_tab(log_panel_rect(),int(Journal_Filter.Travel))
    qa_click_screen(&s,{travel.x+12,travel.y+15})
    test_require(s.game.panel==.Ledger && s.journey.filter==.Travel && s.journey.offset==0,
        "clicking Travel opens its own filtered view without changing the game")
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
    log_entry(&s.journey,{kind=.Quest_Accepted,source=.Quest,item=.Wheat,delta=2,neighbor=0,day=3,minute=469})
    log_entry(&s.journey,{kind=.Quest_Delivered,source=.Quest,item=.Egg,delta=3,neighbor=1,day=3,minute=470})
    log_entry(&s.journey,{kind=.Quest_Expired,source=.Quest,item=.Berry,neighbor=0,day=3,minute=471})
    log_entry(&s.journey,{kind=.Courier_Delivered,source=.Quest,item=.Snow_Turnip,delta=4,day=3,minute=472})
    qa_render_panel(&s,"qa-daybook-quests-vi.png")
    s.game.vi_ui=false;s.game.day=2;s.game.clock=DUSK;s.game.demo_mode=true
    s.game.quests.records[0][0]={status=.Active,item=.Wheat,qty=2,reward=30,offer_day=1,deadline=2}
    s.game.inv[.Wheat]=1;s.game.stash[.Wheat]=1
    quest_open_map(&s.game)
    qa_render_panel(&s,"qa-daily-guide-chest-order.png")
    s.game.panel=.Ledger;s.game.vi_ui=true;s.journey.filter=.All
    pad_enabled,pad_mock,pad_last_hint=true,true,true
    pad_frame={connected=true}
    qa_render_panel(&s,"qa-daybook-controller-vi.png")
}




