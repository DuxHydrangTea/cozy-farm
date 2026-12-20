package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

// Left trigger is already the Daybook paging modifier. Opening on it
// would consume the first frame of a deliberate hold-LT then D-pad chord.
FARM_CHORES_ENTRY_PAD :: rl.GamepadButton.RIGHT_TRIGGER_2
@(rodata) FARM_CHORES_TAB_EN := [Farm_Chore_Filter]string{.All="All plots",.Ready="Ripe",.Growing="Growing",.Blocked="Blocked",.Pens="Pens"}
@(rodata) FARM_CHORES_TAB_VI := [Farm_Chore_Filter]string{.All="Tất cả ô",.Ready="Đã chín",.Growing="Đang lớn",.Blocked="Bị chặn",.Pens="Khu nuôi"}
@(rodata) FARM_CHORES_STATE_EN := [Farm_Chore_Plot_State]string{.Locked="LOCKED",.Empty="EMPTY",.Growing="GROWING",.Ready="RIPE",.Blocked="BAG FULL"}
@(rodata) FARM_CHORES_STATE_VI := [Farm_Chore_Plot_State]string{.Locked="ĐÃ KHÓA",.Empty="Ô TRỐNG",.Growing="ĐANG LỚN",.Ready="ĐÃ CHÍN",.Blocked="ĐẦY TÚI"}

farm_chores_bounds :: proc(w,h:i32)->rl.Rectangle {return {f32(w-884)*0.5,f32(h-550)*0.5,884,550}}
farm_chores_rect :: proc()->rl.Rectangle {return farm_chores_bounds(rl.GetScreenWidth(),rl.GetScreenHeight())}
farm_chores_chip :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+497,r.y+78,127,33}}
farm_chores_tab :: proc(r:rl.Rectangle,f:Farm_Chore_Filter)->rl.Rectangle {
    return {r.x+22+f32(f)*100,r.y+84,94,34}
}
farm_chores_tile :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {
    return {r.x+22+f32(i%PLOT_COLUMNS)*57,r.y+141+f32(i/PLOT_COLUMNS)*51,53,46}
}
farm_chores_pen_row :: proc(r:rl.Rectangle,b:Beast)->rl.Rectangle {
    return {r.x+22,r.y+140+f32(int(b)-1)*41,509,36}
}
farm_chores_nearest_rect :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+558,r.y+84,302,34}}
farm_chores_visit_rect :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+r.width-330,r.y+20,254,32}}
farm_chores_marker_rect :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+22,r.y+477,242,31}}
farm_chores_clear_rect :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+273,r.y+477,161,31}}

farm_chores_press_lone_rt :: proc()->bool {
    if !pad_press(FARM_CHORES_ENTRY_PAD) {return false}
    for b in rl.GamepadButton {
        if b!=FARM_CHORES_ENTRY_PAD && (pad_press(b) || pad_hold(b)) {return false}
    }
    return true
}

farm_chores_entry :: proc(s:^Session)->bool {
    if s.game.panel!=.Ledger || s.fade>0 {return false}
    if !rl.IsKeyPressed(.H) && !farm_chores_press_lone_rt() &&
       !(frame_mouse_pressed(.LEFT) &&
       rl.CheckCollisionPointRec(rl.GetMousePosition(),farm_chores_chip(log_panel_rect()))) {return false}
    s.game.panel=.Farm_Chores
    farm_transplant_cancel(s)
    if s.chores.pen==.None {s.chores.pen=.Chicken}
    return true
}

farm_chores_jump_nearest :: proc(s:^Session) {
    if s.chores.filter==.Pens {
        pen:=farm_chores_nearest_pen(&s.game)
        if pen!=.None {s.chores.pen=pen}
        return
    }
    i:=farm_chores_nearest(&s.game)
    if i>=0 {s.chores.plot=i;s.chores.filter=.Ready}
}

farm_chores_input :: proc(s:^Session) {
    d:=&s.chores
    r:=farm_chores_rect()
    point:=rl.GetMousePosition()
    click:=frame_mouse_pressed(.LEFT)
    if d.transplant.active {farm_transplant_input(s,r,point,click);return}
    if ui_back() || rl.IsKeyPressed(.H) || rl.IsKeyPressed(.L) || pad_press(.MIDDLE_LEFT) ||
       (click && rl.CheckCollisionPointRec(point,log_x(r))) {
        s.game.panel=.Ledger
        return
    }
    visit_key:=rl.IsKeyPressed(.HOME) && shift_held()
    visit_pad:=pad_press(.RIGHT_FACE_UP) && pad_hold(.LEFT_TRIGGER_1)
    if (click && rl.CheckCollisionPointRec(point,farm_chores_visit_rect(r))) ||
        (!click && (visit_key || visit_pad)) {
        if !farm_chores_visit_apply(s) && s.game.area==.Farm {
            tell(&s.game,"Chưa tìm được đường đến việc có thể thu." if s.game.vi_ui else
                "Couldn't verify a route to a collectible chore.")
        }
        return
    }
    if rl.IsKeyPressed(.G) || pad_press(.LEFT_TRIGGER_2) ||
        (click && rl.CheckCollisionPointRec(point,farm_transplant_button(r))) {
        _=farm_transplant_begin(s)
        return
    }
    // An actual pointer hit, even on a disabled tile, owns the frame. Moving
    // or changing filters never combines with A to mark an unshown target.
    if click {
        if rl.CheckCollisionPointRec(point,farm_chores_direct_rect(r)) {
            _=farm_chores_exit_to_field(s)
            return
        }
        if rl.CheckCollisionPointRec(point,farm_chores_nearest_rect(r)) {farm_chores_jump_nearest(s);return}
        if rl.CheckCollisionPointRec(point,farm_chores_marker_rect(r)) {farm_chores_toggle_marker(s);return}
        if rl.CheckCollisionPointRec(point,farm_chores_clear_rect(r)) {d.marker={};return}
        for f in Farm_Chore_Filter {
            if rl.CheckCollisionPointRec(point,farm_chores_tab(r,f)) {d.filter=f;return}
        }
        if d.filter==.Pens {
            for b in Beast {
                if b!=.None && rl.CheckCollisionPointRec(point,farm_chores_pen_row(r,b)) {d.pen=b;return}
            }
        } else {
            for i in 0..<len(s.game.plots) {
                if !rl.CheckCollisionPointRec(point,farm_chores_tile(r,i)) {continue}
                if farm_chores_match(farm_chores_plot(&s.game,i).state,d.filter) {d.plot=i}
                return
            }
        }
        return
    }
    if rl.IsKeyPressed(.SPACE) || farm_chores_press_lone_rt() {
        _=farm_chores_exit_to_field(s)
        return
    }
    if rl.IsKeyPressed(.TAB) || pad_press(.RIGHT_TRIGGER_1) {
        d.filter=Farm_Chore_Filter((int(d.filter)+1)%len(FARM_CHORES_TAB_EN))
        return
    }
    if rl.IsKeyPressed(.HOME) || pad_press(.RIGHT_FACE_UP) {farm_chores_jump_nearest(s);return}
    if rl.IsKeyPressed(.DELETE) || pad_press(.RIGHT_FACE_LEFT) {d.marker={};return}
    up,down,left,right:=ui_up(),ui_down(),ui_left(),ui_right()
    if farm_chores_filtered(d.filter) {
        page_prev,page_next:=rl.IsKeyPressed(.PAGE_UP),rl.IsKeyPressed(.PAGE_DOWN)
        if pad_hold(.LEFT_TRIGGER_1) {
            page_prev=page_prev || pad_press(.LEFT_FACE_LEFT)
            page_next=page_next || pad_press(.LEFT_FACE_RIGHT)
        }
        if page_prev || page_next {
            view:=farm_chores_survey(&s.game)
            d.plot=farm_chores_cycle_plot(&view,d.filter,d.plot,int(page_next)-int(page_prev))
            return
        }
    }
    if up || down || left || right {
        if d.filter==.Pens {
            d.pen=Beast(clamp(int(d.pen)+int(down)-int(up),int(Beast.Chicken),int(Beast.Bee)))
        } else {
            view:=farm_chores_survey(&s.game)
            dy:=int(down)-int(up)
            dx:=0 if up || down else int(right)-int(left)
            d.plot=farm_chores_next_plot(&view,d.filter,d.plot,dx,dy)
        }
        return
    }
    if ui_accept() {farm_chores_toggle_marker(s)}
}

farm_chores_button :: proc(g:^Game,b:rl.Rectangle,en,vi:string,active,enabled:bool,limit:=i32(14)) {
    ink,paper:=BAG_INK,BAG_SOFT
    if active && enabled {ink,paper=BAG_CREAM,BAG_DEEP}
    if g.high_contrast {
        ink,paper=SCENERY_HC_INK,SCENERY_HC_WHITE
        if active && enabled {ink,paper=SCENERY_HC_WHITE,SCENERY_HC_INK}
    }
    if !enabled {paper=rl.Color{236,231,211,255} if !g.high_contrast else SCENERY_HC_WHITE}
    art_round(b.x,b.y,b.width,b.height,0.22,ink)
    art_round(b.x+1,b.y+1,b.width-2,b.height-2,0.22,paper)
    field_draft_text(g.vi_ui,en,vi,b.x+9,b.y+8,b.width-18,limit,ink)
}

farm_chores_draw_entry :: proc(s:^Session) {
    pad:=pad_hint_ready()
    farm_chores_button(&s.game,farm_chores_chip(log_panel_rect()),
        "Chores / RT" if pad else "Chores / H",
        "Việc trại / RT" if pad else "Việc trại / H",true,true,13)
}

farm_chores_cell :: proc(g:^Game,r:rl.Rectangle,p:Farm_Chore_Plot,index:int,visible,selected:bool) {
    ink,paper:=BAG_INK,BAG_SOFT
    if visible {
        switch p.state {
        case .Ready: paper={188,221,177,255}
        case .Blocked: paper={241,205,169,255}
        case .Growing: paper={201,225,220,255}
        case .Locked: paper={233,224,209,255}
        case .Empty: paper={248,239,210,255}
        }
    } else {paper={240,232,211,255}}
    if g.high_contrast {ink,paper=SCENERY_HC_INK,SCENERY_HC_WHITE}
    if selected {
        art_round(r.x,r.y,r.width,r.height,0.22,ink)
        art_round(r.x+3,r.y+3,r.width-6,r.height-6,0.22,paper)
    } else if g.high_contrast && visible {
        art_round(r.x,r.y,r.width,r.height,0.22,ink)
        art_round(r.x+1,r.y+1,r.width-2,r.height-2,0.22,paper)
    } else {art_round(r.x,r.y,r.width,r.height,0.22,paper)}
    if !visible {
        // Rather than a faded (inaccessible) state label, filtered tiles
        // display only the stable ID and have no interaction.
        ink={115,111,99,255} if !g.high_contrast else SCENERY_HC_INK
        art_center(fmt.ctprintf("%02d",index+1),r.x+r.width*0.5,r.y+17,13,ink)
        return
    }
    art_text(fmt.ctprintf("%02d",index+1),r.x+6,r.y+7,13,ink)
    if p.item!=.None {art_tool_icon(p.item,r.x+35,r.y+15,ink)}
    en:=[Farm_Chore_Plot_State]string{.Locked="LOCK",.Empty="EMPTY",.Growing="GROW",.Ready="RIPE",.Blocked="FULL"}
    vi:=[Farm_Chore_Plot_State]string{.Locked="KHÓA",.Empty="TRỐNG",.Growing="LỚN",.Ready="CHÍN",.Blocked="ĐẦY"}
    field_draft_text(g.vi_ui,en[p.state],vi[p.state],r.x+6,r.y+28,r.width-10,12,ink)
}

farm_chores_item_label :: proc(item:Item,vi:bool)->string {
    return chest_vi_item(item) if vi else string(item_name(item))
}

farm_chores_growth_line :: proc(g:^Game,p:Farm_Chore_Plot,vi:bool)->string {
    if p.day<0 {
        return "Không kịp chín trước hết ngày cuối." if vi else "Will not ripen before the final day ends."
    }
    forecast:=Game{clock=f32(p.second)}
    minute:=log_minute(&forecast)
    label:=""
    if vi {
        label="Hôm nay" if p.day==g.day else "Ngày mai" if p.day==g.day+1 else fmt.tprintf("Ngày %d",p.day)
        return fmt.tprintf("Dự kiến chín: %s, %02d:%02d (theo tốc độ hiện tại)",label,minute/60,minute%60)
    }
    label="Today" if p.day==g.day else "Tomorrow" if p.day==g.day+1 else fmt.tprintf("Day %d",p.day)
    return fmt.tprintf("Ripens: %s, %02d:%02d (current growth rate)",label,minute/60,minute%60)
}

farm_chores_batch_ids :: proc(b:Farm_Chore_Batch)->string {
    if b.count==0 {return ""}
    items:=""
    for i in 0..<b.count {
        items=fmt.tprintf("%s%s%02d",items,", " if i>0 else "",b.tiles[i]+1)
    }
    return items
}

farm_chores_nearest_copy :: proc(g:^Game,pad,near,vi:bool,pens:=false)->string {
    if pens {
        if g.area!=.Farm {return "Chỉ tìm khu nuôi ở trại" if vi else "Nearest pen: farm only"}
        if !near {return "Chưa có khu nào thu được" if vi else "No collectible pen"}
        if vi {return "Khu thu được gần nhất / Y" if pad else "Khu thu được gần nhất / Home"}
        return "Nearest collectible pen / Y" if pad else "Nearest collectible pen / Home"
    }
    if !near {
        if g.area==.Town {return "Chỉ tìm ô ở nông trại" if vi else "Nearest plot: farm only"}
        return "Chưa có ô chín thu được" if vi else "No ripe plot fits in the bag"
    }
    if vi {return "Ô thu được gần nhất / Y" if pad else "Ô thu được gần nhất / Home"}
    return "Nearest ripe plot / Y" if pad else "Nearest ripe plot / Home"
}

farm_chores_pens_total :: proc(v:^Farm_Chore_Survey,vi:bool)->string {
    if vi {return fmt.tprintf("Thu tổng: %d/%d sản phẩm",v.animal_collectible,v.animal_ready)}
    return fmt.tprintf("All pens: %d/%d products fit",v.animal_collectible,v.animal_ready)
}

farm_chores_sidebar :: proc(g:^Game,r:rl.Rectangle,v:^Farm_Chore_Survey,pens:bool,ink,paper:rl.Color) {
    x,y:=r.x+552,r.y+140
    art_round(x,y,310,204,0.08,paper)
    if pens {
        field_draft_text(g.vi_ui,"Shared fertilizer room","Chỗ chứa phân bón dùng chung",x+13,y+14,286,17,ink)
        field_draft_text(g.vi_ui,fmt.tprintf("Fertilizer slots: %d",v.fertilizer_room),
            fmt.tprintf("Túi còn %d chỗ chứa phân bón",v.fertilizer_room),x+13,y+48,286,15,ink)
        field_draft_text(g.vi_ui,farm_chores_pens_total(v,false),farm_chores_pens_total(v,true),x+13,y+77,286,15,ink)
        field_draft_text(g.vi_ui,"Each pickup adds 1 fertilizer.","Mỗi lần thu thêm 1 phân bón.",x+13,y+118,286,14,ink)
        field_draft_text(g.vi_ui,"Do not add the per-pen counts.","Không cộng số thu từng khu.",x+13,y+146,286,14,ink)
        return
    }
    field_draft_text(g.vi_ui,"Ripe crops and bag room","Cây đã chín và chỗ trong túi",x+13,y+12,285,17,ink)
    field_draft_text(g.vi_ui,fmt.tprintf("%d/%d fit in bag  |  %d growing",v.collectible,v.ready,v.growing),
        fmt.tprintf("Túi chứa %d/%d  |  %d đang lớn",v.collectible,v.ready,v.growing),x+13,y+40,280,14,ink)
    row:=0
    for crop in Crop {
        if crop==.None {continue}
        item:=crop_produce(crop);stock:=v.crops[item]
        if stock.ready==0 {continue}
        dy:=y+67+f32(row)*18
        field_draft_text(g.vi_ui,farm_chores_item_label(item,false),farm_chores_item_label(item,true),x+13,dy,142,13,ink)
        field_draft_text(g.vi_ui,fmt.tprintf("%d/%d fit | room %d",stock.collectible,stock.ready,stock.room),
            fmt.tprintf("Chứa %d/%d | trống %d",stock.collectible,stock.ready,stock.room),x+159,dy,144,13,ink)
        row+=1
    }
    if row==0 {
        field_draft_text(g.vi_ui,"No ripe crops right now.","Chưa có cây nào chín.",x+13,y+72,280,14,ink)
    }
}

farm_chores_space_draw :: proc(g:^Game,r:rl.Rectangle,needs:[Item]int,ink:rl.Color) {
    column:=0
    for take,item in needs {
        if take<=0 {continue}
        short:=farm_chores_space(g,item,take)
        if short.needed==0 {continue}
        x:=r.x+35+f32(column)*164
        field_draft_text(g.vi_ui,farm_chores_item_label(item,false),farm_chores_item_label(item,true),x,r.y+419,153,14,ink)
        field_draft_text(g.vi_ui,fmt.tprintf("Free %d / at chest %d",short.needed,short.can_store),
            fmt.tprintf("Dọn %d / tại rương %d",short.needed,short.can_store),x,r.y+440,153,13,ink)
        column+=1
    }
}

farm_chores_pen_detail :: proc(g:^Game,r:rl.Rectangle,v:^Farm_Chore_Survey,b:Beast,ink:rl.Color) {
    x,y:=r.x+35,r.y+366
    if !care_beast_valid(b) {return}
    p:=v.pens[b]
    field_draft_text(g.vi_ui,string(beast_name(b)),care_beast_vi(b),x,y,810,18,ink)
    if g.level<beast_unlock(b) {
        field_draft_text(g.vi_ui,fmt.tprintf("Pen opens at farm level %d.",beast_unlock(b)),
            fmt.tprintf("Khu nuôi mở ở cấp %d.",beast_unlock(b)),x,y+24,810,15,ink)
        return
    }
    if p.ready<=0 {
        field_draft_text(g.vi_ui,"Nothing ready to collect from this pen.","Khu này chưa có gì để thu.",x,y+24,810,15,ink)
        return
    }
    needs:[Item]int
    needs[p.product],needs[.Fertilizer]=p.ready,p.ready
    en:=fmt.tprintf("%d/%d fit in this pen alone. Bag room: %d %s + %d fertilizer.",
        p.collectible,p.ready,p.product_room,item_name(p.product),p.fertilizer_room)
    vi:=fmt.tprintf("Thu riêng khu này: %d/%d. Túi còn %d chỗ cho %s + %d chỗ cho phân.",
        p.collectible,p.ready,p.product_room,farm_chores_item_label(p.product,true),p.fertilizer_room)
    field_draft_text(g.vi_ui,en,vi,x,y+24,810,15,ink)
    if p.collectible<p.ready {farm_chores_space_draw(g,r,needs,ink)}
}

farm_chores_blocked_copy :: proc(v:^Farm_Chore_Survey,vi:bool)->string {
    if v.blocked>0 {return ""}
    if v.ready==0 {return "Chưa có cây chín để thu." if vi else "No ripe plots to collect."}
    short:=max(0,v.ready-v.collectible)
    if short==0 {return "Tất cả cây chín đều đủ chỗ trong túi." if vi else "All ripe crops fit in the bag."}
    return fmt.tprintf("Thu lẻ ô chín nào cũng được, nhưng túi thiếu chỗ cho %d cây.",short) if vi else
        fmt.tprintf("Any one ripe plot fits, but %d ripe crops won't all fit together.",short)
}

farm_chores_plot_detail :: proc(g:^Game,r:rl.Rectangle,v:^Farm_Chore_Survey,d:^Farm_Chores,ink:rl.Color) {
    x,y:=r.x+35,r.y+366
    i:=d.plot
    p:=v.plots[i]
    row,col:=i/PLOT_COLUMNS+1,i%PLOT_COLUMNS+1
    en:=fmt.tprintf("Plot %02d (row %d, column %d) | %s",i+1,row,col,FARM_CHORES_STATE_EN[p.state])
    vi:=fmt.tprintf("Ô %02d (hàng %d, cột %d) | %s",i+1,row,col,FARM_CHORES_STATE_VI[p.state])
    if p.crop!=.None {
        en=fmt.tprintf("%s | %s",en,farm_chores_item_label(p.item,false))
        vi=fmt.tprintf("%s | %s",vi,farm_chores_item_label(p.item,true))
    }
    field_draft_text(g.vi_ui,en,vi,x,y,809,18,ink)
    if d.filter==.Blocked && v.blocked==0 {
        field_draft_text(g.vi_ui,farm_chores_blocked_copy(v,false),farm_chores_blocked_copy(v,true),x,y+24,809,15,ink)
        return
    }
    if !farm_chores_match(p.state,d.filter) {
        field_draft_text(g.vi_ui,"This plot is hidden by the filter. Selection stays here.",
            "Bộ lọc ẩn ô này. Ô đang chọn không đổi.",x,y+24,809,15,ink)
        return
    }
    switch p.state {
    case .Locked:
        field_draft_text(g.vi_ui,"Locked plots do not count toward farm work.","Ô khóa không tính vào việc nông trại.",x,y+24,809,15,ink)
    case .Empty:
        field_draft_text(g.vi_ui,"This unlocked plot has no crop.","Ô đã mở này chưa có cây.",x,y+24,809,15,ink)
    case .Growing:
        field_draft_text(g.vi_ui,farm_chores_growth_line(g,p,false),farm_chores_growth_line(g,p,true),x,y+24,809,15,ink)
    case .Ready,.Blocked:
        b:=farm_chores_batch(g,i)
        needs:=b.items
        if b.count==0 {needs[p.item]=1}
        single_en:="Single fits" if p.state==.Ready else "Single blocked"
        single_vi:="Thu lẻ được" if p.state==.Ready else "Không thu lẻ được"
        en=fmt.tprintf("%s | No nearby batch.",single_en)
        vi=fmt.tprintf("%s | Không có nhóm ô cạnh.",single_vi)
        if b.count>0 {
            en=fmt.tprintf("%s | Batch %s (all-or-nothing): %s",single_en,"fits" if b.fits else "blocked",farm_chores_batch_ids(b))
            vi=fmt.tprintf("%s | %s (thu cả nhóm): %s",single_vi,"Đủ chỗ" if b.fits else "Thiếu chỗ",farm_chores_batch_ids(b))
        }
        field_draft_text(g.vi_ui,en,vi,x,y+24,810,15,ink)
        farm_chores_space_draw(g,r,needs,ink)
    }
}

farm_chores_draw :: proc(s:^Session) {
    g:=&s.game;d:=&s.chores
    r:=farm_chores_rect();x,y:=r.x,r.y
    ink,paper,card:=BAG_INK,BAG_CREAM,BAG_SOFT
    if g.high_contrast {ink,paper,card=SCENERY_HC_INK,SCENERY_HC_WHITE,SCENERY_HC_WHITE}
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,170})
    art_round(x,y,r.width,r.height,0.06,paper)
    field_draft_text(g.vi_ui,"FARM CHORES","VIỆC NÔNG TRẠI",x+22,y+17,500,27,ink)
    field_draft_text(g.vi_ui,"Plan here. Collect or store items yourself on the farm.",
        "Chỉ để xem. Hãy tự thu hoạch hoặc cất đồ ở nông trại.",x+23,y+54,787,15,ink)
    farm_chores_button(g,log_x(r),"X","X",true,true,15)
    for f in Farm_Chore_Filter {
        farm_chores_button(g,farm_chores_tab(r,f),FARM_CHORES_TAB_EN[f],FARM_CHORES_TAB_VI[f],d.filter==f,true)
    }
    pad:=pad_hint_ready()
    pens:=d.filter==.Pens
    near:=farm_chores_nearest_pen(g)!=.None if pens else farm_chores_nearest(g)>=0
    if !d.transplant.active {
        visit_en:="Temp mark & return / LB+Y" if pad else "Temp mark & return / Shift+Home"
        visit_vi:="Dấu tạm + về / LB+Y" if pad else "Dấu tạm + về / Shift+Home"
        farm_chores_button(g,farm_chores_visit_rect(r),visit_en,visit_vi,true,near,12)
    }
    farm_chores_button(g,farm_chores_nearest_rect(r),farm_chores_nearest_copy(g,pad,near,false,pens),
        farm_chores_nearest_copy(g,pad,near,true,pens),true,near)
    if near {
        field_draft_text(g.vi_ui,"Straight-line distance","Theo đường thẳng",x+568,y+123,287,12,ink)
    }
    en,vi:="",""
    v:=farm_chores_survey(g)
    if d.filter==.Pens {
        for b in Beast {
            if b==.None {continue}
            p:=v.pens[b]
            bx:=farm_chores_pen_row(r,b)
            if g.level<beast_unlock(b) {
                en=fmt.tprintf("%s | Locked at level %d",beast_name(b),beast_unlock(b))
                vi=fmt.tprintf("%s | Mở ở cấp %d",care_beast_vi(b),beast_unlock(b))
            } else {
                en=fmt.tprintf("%s | %d ready, %d fit if this pen goes first",beast_name(b),p.ready,p.collectible)
                vi=fmt.tprintf("%s | %d sẵn sàng, thu được %d nếu chọn khu này trước",care_beast_vi(b),p.ready,p.collectible)
            }
            farm_chores_button(g,bx,en,vi,d.pen==b,true,15)
        }
    } else {
        for p,i in v.plots {
            visible:=farm_chores_match(p.state,d.filter)
            farm_chores_cell(g,farm_chores_tile(r,i),p,i,visible,d.plot==i)
        }
    }
    farm_chores_sidebar(g,r,&v,d.filter==.Pens,ink,card)
    art_round(x+22,y+355,840,111,0.10,card)
    if d.transplant.active {farm_transplant_draw(s,r,ink,pad);return}
    if d.filter==.Pens {farm_chores_pen_detail(g,r,&v,d.pen,ink)}
    else {farm_chores_plot_detail(g,r,&v,d,ink)}
    move_ok:=farm_transplant_proposal(s).active
    farm_chores_button(g,farm_transplant_button(r),"Move crop / LT" if pad else "Move crop / G",
        "Dời cây / LT" if pad else "Dời cây / G",false,move_ok)
    m:=farm_chores_selected_marker(g,d)
    marking:=m.target.kind!=.None
    en="Mark temporarily / A" if pad else "Mark temporarily / Enter"
    vi="Đặt dấu tạm / A" if pad else "Đặt dấu tạm / Enter"
    if marking && m==d.marker {
        en="Remove this marker / A" if pad else "Remove this marker / Enter"
        vi="Bỏ dấu tạm này / A" if pad else "Bỏ dấu tạm này / Enter"
    } else if !marking {
        en="Pick a farm crop or ready pen";vi="Chọn cây hoặc khu có đồ thu"
    }
    farm_chores_button(g,farm_chores_marker_rect(r),en,vi,true,marking)
    farm_chores_button(g,farm_chores_clear_rect(r),"Clear marker / X" if pad else "Clear marker / Del",
        "Xóa dấu tạm / X" if pad else "Xóa dấu tạm / Del",false,d.marker.target.kind!=.None)
    _,marked:=farm_chores_marker_point(g,d.marker)
    farm_chores_button(g,farm_chores_direct_rect(r),
        "Back to farm / RT" if pad else "Back to farm / Space",
        "Về cảnh trại / RT" if pad else "Về cảnh trại / Space",false,marked)
    en="D-pad: select | RB: tabs | B: Daybook" if pad else "Arrows: select | Tab: tabs | Esc: Daybook"
    vi="D-pad: chọn | RB: đổi thẻ | B: về nhật ký" if pad else "Mũi tên: chọn | Tab: đổi thẻ | Esc: về nhật ký"
    if farm_chores_filtered(d.filter) {
        en="D-pad: select | LB + left/right: cycle matches | RB: tabs | B: Daybook" if pad else
            "Arrows: select | PgUp/PgDn: cycle matches | Tab: tabs | Esc: Daybook"
        vi="D-pad: chọn | LB + trái/phải: ô khớp | RB: đổi thẻ | B: về" if pad else
            "Mũi tên: chọn | PgUp/PgDn: ô khớp | Tab: đổi thẻ | Esc: về"
    }
    field_draft_text(g.vi_ui,en,vi,x+22,y+523,835,14,ink)
}
