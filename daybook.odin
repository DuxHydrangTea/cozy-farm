package cozy_farm
import rl "vendor:raylib"
import "core:fmt"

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

log_panel_rect :: proc() -> rl.Rectangle {
    return {f32(rl.GetScreenWidth()-648)/2,f32(rl.GetScreenHeight()-482)/2,648,482}
}
LOG_LABELS :: [Journal_Filter]cstring{.All="All",.Farm="Farm",.Trade="Trade",.Quest="Quests"}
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
    log.offset=clamp(log.offset+step,0,max(0,n-9))
}
draw_journey :: proc(s:^Session) {
    log:=&s.journey
    r:=log_panel_rect()
    x,y:=i32(r.x),i32(r.y)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,155})
    rl.DrawRectangleRounded(r,0.08,12,BAG_CREAM)
    rl.DrawText("FARM DAYBOOK",x+24,y+24,28,BAG_INK)
    summary:=journal_summary_chip(r)
    rl.DrawRectangleRounded(summary,0.27,7,BAG_DEEP)
    locale_ui_text(s.game.vi_ui,"T / RB: Summary","T/RB: Tổng kết",i32(summary.x)+10,i32(summary.y)+6,14,BAG_CREAM)
    rl.DrawRectangleRounded(log_x(r),0.28,7,BAG_DEEP)
    rl.DrawText("X",x+i32(r.width)-46,y+27,18,BAG_CREAM)
    labels:=LOG_LABELS
    for i in 0..<4 {
        tab:=log_tab(r,i);active:=int(log.filter)==i
        rl.DrawRectangleRounded(tab,0.28,7,BAG_DEEP if active else BAG_SOFT)
        rl.DrawText(labels[Journal_Filter(i)],i32(tab.x)+14,i32(tab.y)+7,18,BAG_CREAM if active else BAG_INK)
    }
    items,n:=log_visible(log)
    offset:=clamp(log.offset,0,max(0,n-9))
    for i in 0..<min(n-offset,9) {
        evt:=items[i+offset];y2:=y+128+i32(i)*33
        if i%2==0 {rl.DrawRectangleRounded({r.x+24,f32(y2)-4,r.width-48,30},0.23,7,BAG_SOFT)}
        rl.DrawText(fmt.ctprintf("Day %d  %02d:%02d",evt.day,evt.minute/60,evt.minute%60),x+35,y2+2,16,BAG_INK)
        rl.DrawText(log_event_text(evt),x+222,y2+1,18,BAG_DEEP)
    }
    if n==0 {rl.DrawText("Nothing to show here yet. This visit's activity stays in this daybook.",x+25,y+152,17,BAG_INK)}
    rl.DrawText("Tab: filter   |   Up / Down or wheel: scroll   |   L / Esc: close",x+24,y+443,16,BAG_INK)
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
}




