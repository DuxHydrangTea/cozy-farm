package cozy_farm_runtime

import "core:fmt"
import "core:math"
import rl "vendor:raylib"

town_errand_bounds :: proc(w,h:i32)->rl.Rectangle {return {f32(w-908)*0.5,f32(h-554)*0.5,908,554}}
town_errand_rect :: proc()->rl.Rectangle {return town_errand_bounds(rl.GetScreenWidth(),rl.GetScreenHeight())}
town_errand_map_rect :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+r.width-315,r.y+486,160,31}}
town_errand_exit :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+r.width-59,r.y+19,34,31}}
town_errand_tool :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {return {r.x+22+f32(i)*182,r.y+65,174,32}}
town_errand_left :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {return {r.x+22,r.y+129+f32(i)*50,423,46}}
town_errand_right :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {return {r.x+462,r.y+129+f32(i)*50,424,46}}
town_errand_order_button :: proc(b:rl.Rectangle,later:bool)->rl.Rectangle {return {b.x+b.width-(35 if later else 66),b.y+12,26,24}}

town_errand_pin_rect :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+751,r.y+65,135,32}}

town_errand_next_pin :: proc(d:^Town_Errand)->Quest_Waypoint {
    if d==nil || d.count<1 || d.count>len(d.order) {return .None}
    order,n:=town_errand_remaining(d)
    if n<1 || order[0]<=.None || order[0]>.Recipes {return .None}
    return ROUTE_MARKET_PINS[int(order[0])-1]
}

town_errand_pin_next :: proc(s:^Session)->bool {
    if s.game.panel!=.Town_Errand {return false}
    pin:=town_errand_next_pin(&s.town_errand)
    if pin==.None {return false}
    quest_pin_roadmap(&s.game,{pin=pin,plot=-1})
    s.walk_pin=.None
    s.walk_path={}
    tell(&s.game,map_travel_notice(.Pin_Updated,s.game.vi_ui,pad_hint_ready()))
    return true
}

town_errand_apply_rect :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+r.width-236,r.y+426,211,25}}

town_errand_done_button :: proc(b:rl.Rectangle)->rl.Rectangle {return {b.x+b.width-152,b.y+12,80,24}}

town_errand_is_map :: proc(g:^Game)->bool {
    return g.panel==.Map && !g.guide.show_help && !g.guide.show_roadmap
}

town_errand_entry :: proc(s:^Session)->bool {
    if !town_errand_is_map(&s.game) {return false}
    if !rl.IsKeyPressed(.T) && !pad_press(.LEFT_TRIGGER_2) &&
        !(frame_mouse_pressed(.LEFT) && rl.CheckCollisionPointRec(rl.GetMousePosition(),town_errand_map_rect(quest_panel_rect(true)))) {return false}
    if s.town_errand.focus==.None {s.town_errand.focus=.Seeds}
    town_errand_sync_origin(&s.game,&s.town_errand)
    s.game.panel=.Town_Errand
    return true
}
town_errand_click_stop :: proc(d:^Town_Errand,r:rl.Rectangle,p:rl.Vector2)->bool {
    for i in 0..<TOWN_ERRAND_COUNT {
        if rl.CheckCollisionPointRec(p,town_errand_left(r,i)) {
            town_errand_toggle_stop(d,Town_Errand_Stop(i+1));return true
        }
    }
    for stop,i in d.order[:d.count] {
        b:=town_errand_right(r,i)
        if !rl.CheckCollisionPointRec(p,b) {continue}
        d.focus=stop
        if rl.CheckCollisionPointRec(p,town_errand_done_button(b)) {_=town_errand_mark(d,stop)}
        else if rl.CheckCollisionPointRec(p,town_errand_order_button(b,false)) {town_errand_shift(d,stop,-1)}
        else if rl.CheckCollisionPointRec(p,town_errand_order_button(b,true)) {town_errand_shift(d,stop,1)}
        return true
    }
    return false
}

town_errand_update :: proc(s:^Session) {
    r:=town_errand_rect();d:=&s.town_errand
    p:=rl.GetMousePosition();click:=frame_mouse_pressed(.LEFT)
    if ui_back() || rl.IsKeyPressed(.T) || pad_press(.LEFT_TRIGGER_2) ||
        (click && rl.CheckCollisionPointRec(p,town_errand_exit(r))) {
        s.game.panel=.Map
        return
    }
    defer {_ = town_errand_pump(&s.game,d)}
    pinned_request:=rl.IsKeyPressed(.M) || (pad_hold(.LEFT_TRIGGER_1) && pad_press(.RIGHT_FACE_LEFT)) ||
        (click && rl.CheckCollisionPointRec(p,town_errand_pin_rect(r)))
    if pinned_request { _=town_errand_pin_next(s);return }
    if rl.IsKeyPressed(.W) || pad_press(.LEFT_THUMB) ||
        (click && rl.CheckCollisionPointRec(p,town_errand_tool(r,0))) {d.sprint=!d.sprint;return}
    if rl.IsKeyPressed(.R) || pad_press(.RIGHT_FACE_LEFT) ||
        (click && rl.CheckCollisionPointRec(p,town_errand_tool(r,1))) {
        d.back=Town_Errand_Return((int(d.back)+1)%3);return
    }
    if rl.IsKeyPressed(.S) || (pad_press(.RIGHT_FACE_UP) && !pad_hold(.LEFT_TRIGGER_1)) ||
        (click && rl.CheckCollisionPointRec(p,town_errand_tool(r,2))) {d.shortest=!d.shortest;return}
    if rl.IsKeyPressed(.DELETE) || pad_press(.RIGHT_TRIGGER_2) ||
        (click && rl.CheckCollisionPointRec(p,town_errand_tool(r,3))) {
        if !town_errand_restore_stops(d) {town_errand_clear_stops(d)}
        return
    }
    if rl.IsKeyPressed(.N) || pad_press(.RIGHT_TRIGGER_1) {
        _=town_errand_focus_next(d);return
    }
    apply_key:=rl.IsKeyPressed(.P) || (pad_hold(.LEFT_TRIGGER_1) && pad_press(.RIGHT_FACE_UP))
    if apply_key || (click && d.shortest && rl.CheckCollisionPointRec(p,town_errand_apply_rect(r)) &&
        town_errand_can_apply(town_errand_comparison(&s.game,d,town_errand_trip(&s.game,d,d.order)))) {
        _=town_errand_apply_best(&s.game,d);return
    }
    if click && town_errand_click_stop(d,r,p) {return}
    up,down:=ui_up(),ui_down()
    if up || down {
        d.focus=Town_Errand_Stop(clamp(int(d.focus)+int(down)-int(up),1,TOWN_ERRAND_COUNT))
        return // No add, mark or reorder on an unseen row in the same input frame.
    }
    if rl.IsKeyPressed(.D) || (pad_hold(.LEFT_TRIGGER_1) && pad_press(.RIGHT_FACE_DOWN)) {
        _=town_errand_mark(d,d.focus);return
    }
    if ui_accept() {town_errand_toggle_stop(d,d.focus);return}
    move:=int(ui_right())-int(ui_left())
    if move!=0 {town_errand_shift(d,d.focus,move)}
}

town_errand_stop_label :: proc(stop:Town_Errand_Stop,vi:bool)->string {
    if stop==.None {return ""}
    return map_waypoint_vi(ROUTE_MARKET_PINS[int(stop)-1]) if vi else string(quest_waypoint_label(ROUTE_MARKET_PINS[int(stop)-1]))
}
town_errand_card :: proc(r:rl.Rectangle,ink,paper:rl.Color) {
    art_round(r.x,r.y,r.width,r.height,0.19,ink)
    art_round(r.x+1,r.y+1,r.width-2,r.height-2,0.19,paper)
}
town_errand_button :: proc(g:^Game,b:rl.Rectangle,en,vi:string,ink,paper:rl.Color,size:=i32(14)) {
    art_round(b.x,b.y,b.width,b.height,0.24,ink)
    field_draft_text(g.vi_ui,en,vi,b.x+8,b.y+(b.height-f32(size))*0.5,b.width-15,size,paper)
}
town_errand_draw_map_entry :: proc(s:^Session) {
    g:=&s.game
    if !town_errand_is_map(g) {return}
    r:=quest_panel_rect(true)
    b:=town_errand_map_rect(r)
    ink,paper:=Q_DARK,Q_CREAM
    if g.high_contrast {ink,paper=SCENERY_HC_INK,SCENERY_HC_WHITE}
    tail:="LT" if pad_hint_ready() else "T"
    en,vn:=fmt.tprintf("Town errands / %s",tail),fmt.tprintf("Đi chợ / %s",tail)
    if p,next,ok:=town_errand_next_map_point(r,&s.town_errand);ok {
        // An outer placement hint, not a map pin; the existing marker stays.
        art_rect_outline({p.x-9,p.y-6,18,17},1.7,ink)
        en=fmt.tprintf("Next: %s / %s",town_errand_stop_label(next,false),tail)
        vn=fmt.tprintf("Kế: %s / %s",town_errand_stop_label(next,true),tail)
    }
    town_errand_button(g,b,en,vn,ink,paper,13)
}
town_errand_when :: proc(g:^Game,leg:Town_Errand_Leg,sprint,vi:bool)->string {
    switch leg.state {
    case .Pending: return "Đang dò đường" if vi else "Finding route"
    case .No_Path: return "Không có đường" if vi else "No route found"
    case .Not_Reached: return "Chưa tính sau chặng lỗi" if vi else "Not timed after failed leg"
    case .Found:
        clock,dark:=town_errand_clock(g,leg,sprint)
        if clock>=DAY_LENGTH {return "23:59 | Đồng hồ dừng" if vi else "23:59 | Clock capped"}
        time:=festival_vi_minute(clock)
        if vi {return fmt.tprintf("%02d:%02d | %s",time/60,time%60,"tối" if dark else "còn sáng")}
        return fmt.tprintf("%02d:%02d | %s",time/60,time%60,"after dusk" if dark else "daylight")
    }
    return ""
}
town_errand_visit_copy :: proc(g:^Game,span:Town_Errand_Leg,tick:int,sprint,vi:bool)->string {
    label:=town_errand_when(g,span,sprint,vi)
    if span.state!=.Found || tick<0 {return label}
    clock,_:=town_errand_clock(g,span,sprint)
    if clock>=DAY_LENGTH {
        return fmt.tprintf("23:59 (dừng) | ~%ds",tick) if vi else fmt.tprintf("23:59 (cap) | ~%ds",tick)
    }
    return fmt.tprintf("%s | chặng ~%d giây",label,tick) if vi else fmt.tprintf("%s | leg ~%ds",label,tick)
}
town_errand_return_copy :: proc(g:^Game,back:Town_Errand_Return,trip:Town_Errand_Trip,sprint,vi:bool)->string {
    if back==.Stay {return ""}
    name:="Return to farm" if back==.Farm else "Return to bed"
    if vi {name="Về trại" if back==.Farm else "Về giường"}
    label:=town_errand_when(g,trip.return_leg,sprint,vi)
    if trip.return_leg.state==.Found {
        secs:=town_errand_seconds(trip.return_leg,sprint)
        arrival:=town_errand_when(g,trip.total,sprint,vi)
        return fmt.tprintf("%s: ~%ds; đến %s",name,secs,arrival) if vi else fmt.tprintf("%s: ~%ds; arrive %s",name,secs,arrival)
    }
    return fmt.tprintf("%s: %s",name,label)
}

town_errand_stop_series :: proc(order:[TOWN_ERRAND_COUNT]Town_Errand_Stop,count:int,vi:bool)->string {
    line:=""
    for stop,i in order {
        if i>=count {break}
        line=fmt.tprintf("%s%s%s",line," > " if i>0 else "",town_errand_stop_label(stop,vi))
    }
    return line
}
town_errand_tool_copy :: proc(d:^Town_Errand,tool:int,pad,vi:bool)->string {
    caption,key:="",""
    switch tool {
    case 0:
        caption="Sprint" if d.sprint else "Walk"
        if vi {caption="Chạy" if d.sprint else "Đi bộ"}
        key="L3" if pad else "W"
    case 1:
        switch d.back {
        case .Stay: caption="Ở lại" if vi else "Stay"
        case .Farm: caption="Về trại" if vi else "To farm"
        case .Bed: caption="Về giường" if vi else "To bed"
        }
        key="X" if pad else "R"
    case 2:
        caption="Compare ON" if d.shortest else "Compare"
        if vi {caption="Đang so" if d.shortest else "So đường"}
        key="Y" if pad else "S"
    case 3:
        if d.undo.valid && d.count==0 {caption="Phục hồi" if vi else "Undo clear"}
        else {caption="Xóa điểm" if vi else "Clear stops"}
        key="RT" if pad else "Del"
    }
    return fmt.tprintf("%s / %s",caption,key)
}

town_errand_footer_copy :: proc(pad,vi:bool)->string {
    if pad {
        return "D-pad: chọn/xếp | A: thêm/bỏ | LB+A: xong/bỏ dấu | LT/B: về bản đồ" if vi else
            "D-pad: focus/order | A: add/remove | LB+A: done/undo | LT/B: map"
    }
    return "Mũi tên: chọn/xếp | Enter: thêm/bỏ | D: xong/bỏ dấu | T/Esc: về bản đồ" if vi else
        "Arrows: focus/order | Enter: add/remove | D: done/undo | T/Esc: map"
}

town_errand_draw :: proc(s:^Session) {
    g:=&s.game;d:=&s.town_errand
    r:=town_errand_rect();x,y:=r.x+22,r.y
    paper,ink,soft:=BAG_CREAM,BAG_INK,BAG_SOFT
    if g.high_contrast {paper,ink,soft=SCENERY_HC_WHITE,SCENERY_HC_INK,SCENERY_HC_WHITE}
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{21,34,25,174})
    town_errand_card(r,ink,paper)
    field_draft_text(g.vi_ui,"TOWN ERRAND ROUTE","LỘ TRÌNH ĐI CHỢ",x,y+24,740,25,ink)
    read_panel_dismiss_art(town_errand_exit(r),rl.GetMousePosition(),g.high_contrast)
    field_draft_text(g.vi_ui,"Kept for this play session. No movement, trades or save changes.",
        "Giữ trong phiên chơi này. Không di chuyển, giao dịch hay ghi lưu.",x,y+49,750,14,ink)
    pad:=pad_hint_ready()
    for tool in 0..<4 {
        town_errand_button(g,town_errand_tool(r,tool),town_errand_tool_copy(d,tool,pad,false),
            town_errand_tool_copy(d,tool,pad,true),ink,paper)
    }
    pin:=town_errand_pin_rect(r)
    if town_errand_next_pin(d)!=.None {
        town_errand_button(g,pin,"Pin next / LB+X" if pad else "Pin next / M",
            "Ghim tiếp / LB+X" if pad else "Ghim tiếp / M",ink,paper,13)
    } else {
        town_errand_card(pin,ink,soft)
        field_draft_text(g.vi_ui,"No next stop","Hết điểm ghé",pin.x+8,pin.y+10,pin.width-15,13,ink)
    }
    field_draft_text(g.vi_ui,"COUNTERS / READY NOW","QUẦY / ĐIỀU KIỆN HIỆN TẠI",x+6,y+109,414,15,ink)
    field_draft_text(g.vi_ui,"YOUR STOPS / ESTIMATED ARRIVAL","THỨ TỰ GHÉ / GIỜ ĐẾN DỰ KIẾN",r.x+467,y+109,415,15,ink)
    for i in 0..<TOWN_ERRAND_COUNT {
        stop:=Town_Errand_Stop(i+1);b:=town_errand_left(r,i)
        selected:=town_errand_index(d,stop)>=0
        town_errand_card(b,ink,paper if d.focus==stop else soft)
        marker:="[x]" if d.done[stop] else "[+]" if selected else "[ ]"
        lead:="> " if d.focus==stop else ""
        field_draft_text(g.vi_ui,fmt.tprintf("%s%s %s",lead,marker,town_errand_stop_label(stop,false)),
            fmt.tprintf("%s%s %s",lead,marker,town_errand_stop_label(stop,true)),b.x+10,b.y+8,400,16,ink)
        field_draft_text(g.vi_ui,town_errand_advice(g,stop,false),town_errand_advice(g,stop,true),
            b.x+12,b.y+28,400,13,ink)
    }
    current:=town_errand_trip(g,d,d.order)
    _,left_count:=town_errand_remaining(d)
    if d.count==0 {
        if d.back==.Stay {
            field_draft_text(g.vi_ui,"Pick counters to build your trip.","Chọn quầy để lên thứ tự đi.",r.x+467,y+143,415,16,ink)
        } else {
            field_draft_text(g.vi_ui,"No stops. Direct to bed." if d.back==.Bed else "No stops. Direct to the farm.",
                "Không ghé quầy. Đi thẳng về giường." if d.back==.Bed else "Không ghé quầy. Đi thẳng về trại.",
                r.x+467,y+143,415,16,ink)
        }
    }
    for stop,i in d.order[:d.count] {
        b:=town_errand_right(r,i)
        done:=d.done[stop]
        span,tick:=current.stops[i],town_errand_seconds(current.legs[i],d.sprint)
        town_errand_card(b,ink,paper if d.focus==stop else soft)
        field_draft_text(g.vi_ui,fmt.tprintf("%d. %s",i+1,town_errand_stop_label(stop,false)),
            fmt.tprintf("%d. %s",i+1,town_errand_stop_label(stop,true)),b.x+10,b.y+8,252,16,ink)
        en,vn:=town_errand_visit_copy(g,span,tick,d.sprint,false),town_errand_visit_copy(g,span,tick,d.sprint,true)
        if done {en,vn="Visited; not timed.","Đã ghé; không tính giờ."}
        field_draft_text(g.vi_ui,en,vn,b.x+10,b.y+28,252,13,ink)
        town_errand_button(g,town_errand_done_button(b),"Undo" if done else "Done","Bỏ dấu" if done else "Xong",ink,paper,12)
        if i>0 {town_errand_button(g,town_errand_order_button(b,false),"<","<",ink,paper,12)}
        if i+1<d.count {town_errand_button(g,town_errand_order_button(b,true),">",">",ink,paper,12)}
    }
    if left_count==0 && d.count>0 && d.back==.Stay {
        field_draft_text(g.vi_ui,"All planned stops marked visited.","Đã đánh dấu ghé mọi quầy trong danh sách.",x,y+411,865,15,ink)
    }
    if d.done[.Market] {
        field_draft_text(g.vi_ui,"Market marked visited. Undo it to bring the stop back.",
            "Đã đánh dấu ghé Chợ. Bỏ dấu để tính lại điểm này.",x,y+387,408,14,ink)
    } else if town_errand_index(d,.Market)>=0 {
        field_draft_text(g.vi_ui,town_errand_courier(g,false),town_errand_courier(g,true),x,y+387,408,14,ink)
    } else if d.count>0 || d.back==.Stay {
        field_draft_text(g.vi_ui,"Add Market to preview today's courier order.","Thêm Chợ để xem đơn giao hôm nay.",x,y+387,408,14,ink)
    }
    if d.back!=.Stay {
        field_draft_text(g.vi_ui,town_errand_return_copy(g,d.back,current,d.sprint,false),
            town_errand_return_copy(g,d.back,current,d.sprint,true),r.x+466,y+387,416,14,ink)
    }
    if left_count>0 || d.back!=.Stay {
        w,run:=town_errand_seconds(current.total,false),town_errand_seconds(current.total,true)
        en,vn:=town_errand_when(g,current.total,d.sprint,false),town_errand_when(g,current.total,d.sprint,true)
        slack:=int(math.floor(DUSK-g.clock-current.total.world_units/(SPRINTING_SPEED if d.sprint else WALKING_SPEED)))
        if current.fault.kind!=.None {
            en=town_errand_fault_copy(g,current.fault,false);vn=town_errand_fault_copy(g,current.fault,true)
        } else if current.total.state==.Found {
            finish_en:=fmt.tprintf("%ds before dusk",slack) if slack>=0 else fmt.tprintf("%ds past dusk",-slack)
            finish_vi:=fmt.tprintf("trước tối %d giây",slack) if slack>=0 else fmt.tprintf("sau lúc tối %d giây",-slack)
            if travel,_:=town_errand_clock(g,current.total,d.sprint);travel>=DAY_LENGTH {
                finish_en="Time advances next morning";finish_vi="Giờ chạy lại khi sang ngày mới"
            }
            en=fmt.tprintf("Finish %s | Walk ~%ds / sprint ~%ds | %s",en,w,run,finish_en)
            vn=fmt.tprintf("Kết thúc %s | Đi ~%ds / chạy ~%ds | %s",vn,w,run,finish_vi)
        }
        field_draft_text(g.vi_ui,en,vn,x,y+409,865,15,ink)
    }
    if !d.shortest || left_count==0 {
        // Comparison owns these two lines while it has remaining stops.
        prep:=town_counter_prep(g,d.focus)
        if title,detail:=town_counter_prep_copy(prep,g.vi_ui);title!="" {
            field_draft_text(g.vi_ui,title,title,x,y+433,865,14,ink)
            field_draft_text(g.vi_ui,detail,detail,x,y+454,865,13,ink)
        }
    }
    if d.shortest && left_count>0 {
        comp:=town_errand_comparison(g,d,current)
        field_draft_text(g.vi_ui,town_errand_compare_copy(comp,false),town_errand_compare_copy(comp,true),x,y+433,620,14,ink)
        if town_errand_can_apply(comp) {
            town_errand_button(g,town_errand_apply_rect(r),"Apply order / LB+Y" if pad else "Apply order / P",
                "Áp thứ tự / LB+Y" if pad else "Áp thứ tự / P",ink,paper,13)
        }
        if comp.state==.Alternate || town_errand_can_apply(comp) {
            field_draft_text(g.vi_ui,town_errand_stop_series(comp.best.order,left_count,false),
                town_errand_stop_series(comp.best.order,left_count,true),x,y+454,863,13,ink)
        }
    }
    field_draft_text(g.vi_ui,"Dusk doesn't close counters. Estimates omit stops, menus and gate animation.",
        "Các quầy vẫn mở khi tối. Không tính thời gian dừng, menu và hiệu ứng qua cổng.",x,y+476,865,14,ink)
    field_draft_text(g.vi_ui,
        "RB: focus next pending counter. Uses current position and stock." if pad else
            "N: focus next pending counter. Uses current position and stock.",
        "RB: chọn quầy tiếp theo. Dùng vị trí và hàng đang có." if pad else
            "N: chọn quầy tiếp theo. Dùng vị trí và hàng đang có.",x,y+499,865,14,ink)
    field_draft_text(g.vi_ui,town_errand_footer_copy(pad,false),town_errand_footer_copy(pad,true),x,y+523,865,14,ink)
}
