package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

journal_summary_art_rect :: proc(r:rl.Rectangle,i:int) -> rl.Rectangle {
    gap:f32=12
    w,h:=(r.width-gap)*0.5,(r.height-gap)*0.5
    return {r.x+f32(i%2)*(w+gap),r.y+f32(i/2)*(h+gap),w,h}
}

journal_summary_art_flow :: proc(amount:int,outgoing:=false) -> string {
    if amount==0 {return "0"}
    if outgoing && amount>0 {return fmt.tprintf("-%d",amount)}
    return fmt.tprintf("%+d",amount)
}

journal_summary_art_fit :: proc(line:string,x,y,width:f32,size:i32,vi:bool,ink:rl.Color,right:=false) {
    n:=size
    if vi {
        w:=vi_width(line,n)
        for n>11 && f32(w)>width {n-=1;w=vi_width(line,n)}
        if f32(w)>width {return}
        left:=x-f32(w) if right else x
        vi_draw(line,i32(left),i32(y),n,ink)
        return
    }
    label:=fmt.ctprintf("%s",line)
    w:=rl.MeasureText(label,n)
    for n>11 && f32(w)>width {n-=1;w=rl.MeasureText(label,n)}
    if f32(w)>width {return}
    art_text(label,x-f32(w) if right else x,y,n,ink)
}

journal_summary_art_title :: proc(r:rl.Rectangle,en,local:string,vi,contrast:bool) -> rl.Color {
    ink,paper:=BAG_INK,BAG_SOFT
    if contrast {ink,paper=SCENERY_HC_INK,SCENERY_HC_WHITE}
    art_round(r.x,r.y,r.width,r.height,0.19,ink)
    art_round(r.x+1.5,r.y+1.5,r.width-3,r.height-3,0.19,paper)
    journal_summary_art_fit(local if vi else en,r.x+13,r.y+(4 if vi else 7),r.width-26,15,vi,ink)
    art_line(r.x+13,r.y+31,r.x+r.width-13,r.y+31,1,ink)
    return ink
}

journal_summary_art_column :: proc(r:rl.Rectangle,i,n:int,en,local,value:string,vi:bool,ink:rl.Color) {
    slot:=(r.width-26)/f32(n)
    x:=r.x+13+f32(i)*slot
    width:=slot-5
    journal_summary_art_fit(local if vi else en,x,r.y+34,width,13,vi,ink)
    journal_summary_art_fit(value,x,r.y+54,width,21,vi,ink)
}

journal_summary_art_counter :: proc(r:rl.Rectangle,i:int,en,local:string,value:int,vi:bool,ink:rl.Color) {
    slot:=(r.width-26)*0.5
    left:=r.x+13+f32(i%2)*slot
    y:=r.y+40+f32(i/2)*29
    limit:=slot*0.42
    journal_summary_art_fit(local if vi else en,left,y,limit,14,vi,ink)
    journal_summary_art_fit(fmt.tprintf("%d",value),left+slot-5,y,slot-limit-6,16,vi,ink,true)
}

// Renders retained rows only; the parent caption explains date/filter and retention.
journal_summary_cards :: proc(r:rl.Rectangle,v:^Journal_Day_Summary,vi,contrast:bool) {
    if v==nil || !draw_view_finite(r.x) || !draw_view_finite(r.y) ||
       !draw_view_finite(r.width) || !draw_view_finite(r.height) ||
       r.width<600 || r.height<222 {return}

    coin:=journal_summary_art_rect(r,0)
    coin_ink:=journal_summary_art_title(coin,"COINS RECORDED","VÀNG GHI NHẬN",vi,contrast)
    journal_summary_art_column(coin,0,2,"In","Thu",journal_summary_art_flow(v.coin_in),vi,coin_ink)
    journal_summary_art_column(coin,1,2,"Out","Chi",journal_summary_art_flow(v.coin_out,true),vi,coin_ink)

    travel:=journal_summary_art_rect(r,1)
    travel_ink:=journal_summary_art_title(travel,"TRAVEL & PROGRESS","DI CHUYỂN VÀ TIẾN ĐỘ",vi,contrast)
    journal_summary_art_counter(travel,0,"Gates","Qua cổng",v.gates,vi,travel_ink)
    journal_summary_art_counter(travel,1,"Rests","Nghỉ",v.rests,vi,travel_ink)
    journal_summary_art_counter(travel,2,"Levels","Đổi cấp",v.levels,vi,travel_ink)
    journal_summary_art_counter(travel,3,"Seasons","Đổi mùa",v.seasons,vi,travel_ink)

    bag:=journal_summary_art_rect(r,2)
    bag_ink:=journal_summary_art_title(bag,"BAG CHANGES","BIẾN ĐỘNG TRONG TÚI",vi,contrast)
    items:=v.items
    net:=max(0,items.units_in)-max(0,items.units_out)
    journal_summary_art_column(bag,0,3,"In","Vào",journal_summary_art_flow(items.units_in),vi,bag_ink)
    journal_summary_art_column(bag,1,3,"Out","Ra",journal_summary_art_flow(items.units_out,true),vi,bag_ink)
    journal_summary_art_column(bag,2,3,"Net","Ròng",journal_summary_art_flow(net),vi,bag_ink)
    if items.top!=.None && int(items.top)>0 && int(items.top)<len(ITEM_NAMES) && items.top_delta!=0 {
        name:=string(item_name(items.top))
        if vi {
            local:=chest_vi_item(items.top)
            if local!="" {name=local}
        }
        summary:=fmt.tprintf("Notable: %s",name)
        if vi {summary=name}
        number_width:=min(132,bag.width*0.34)
        journal_summary_art_fit(summary,bag.x+13,bag.y+84,bag.width-number_width-32,13,vi,bag_ink)
        journal_summary_art_fit(journal_summary_art_flow(items.top_delta),
            bag.x+bag.width-13,bag.y+84,number_width,14,vi,bag_ink,true)
    }

    events:=journal_summary_art_rect(r,3)
    events_ink:=journal_summary_art_title(events,"RECORDED EVENTS","MỤC ĐÃ GHI",vi,contrast)
    journal_summary_art_fit(fmt.tprintf("%d",v.events),events.x+13,events.y+36,events.width-26,32,vi,events_ink)
    history:="Entries still in this daybook" if !vi else "Các mục còn trong nhật ký"
    if v.animals_arrived+v.animals_rehomed>0 {
        history=fmt.tprintf("Về trại: %d | Tìm nhà mới: %d",v.animals_arrived,v.animals_rehomed) if vi else
            fmt.tprintf("Animals arrived: %d | Rehomed: %d",v.animals_arrived,v.animals_rehomed)
    }
    journal_summary_art_fit(history,events.x+13,events.y+84,events.width-26,14,vi,events_ink)
}

test_journal_summary_art :: proc() {
    body:=rl.Rectangle{109,190,742,244}
    a,b,c,d:=journal_summary_art_rect(body,0),journal_summary_art_rect(body,1),
        journal_summary_art_rect(body,2),journal_summary_art_rect(body,3)
    plus:=journal_summary_art_flow(int(9999999999))
    minus:=journal_summary_art_flow(int(9999999999),true)
    slot:=(c.width-26)/3-5
    test_require(a.x+a.width<b.x && a.y+a.height<c.y && d.x+d.width==body.x+body.width &&
        d.y+d.height==body.y+body.height && plus=="+9999999999" && minus=="-9999999999" &&
        f32(vi_width(plus,12))<=slot && f32(vi_width(minus,12))<=slot &&
        vi_supported("DI CHUYỂN VÀ TIẾN ĐỘ") && vi_supported("BIẾN ĐỘNG TRONG TÚI"),
        "journal summary geometry never clips 10-digit signed values on its four cards")
    name_space:=c.width-min(132,c.width*0.34)-32
    test_require(f32(vi_width(chest_vi_item(.Sunflower_Crunch),13))<=name_space &&
        f32(vi_width(chest_vi_item(.Berry_Tart),13))<=name_space,
        "the two longest Vietnamese cooked-item names fit beside their signed Daybook delta")
}
