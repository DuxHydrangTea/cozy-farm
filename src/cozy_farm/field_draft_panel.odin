package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

field_draft_bounds :: proc(w,h:i32)->rl.Rectangle {return {f32(w-920)*0.5,f32(h-558)*0.5,920,558}}
field_draft_rect :: proc()->rl.Rectangle {return field_draft_bounds(rl.GetScreenWidth(),rl.GetScreenHeight())}
field_draft_chip :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+r.width-418,r.y+20,178,32}}
field_draft_close_button :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+r.width-58,r.y+19,34,32}}
field_draft_stage :: proc(r:rl.Rectangle,op:int)->rl.Rectangle {return {r.x+21+f32(op)*171,r.y+65,160,32}}
field_draft_row_rect :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {return {r.x+20,r.y+127+f32(i)*42,r.width-40,39}}
field_draft_adjust_rect :: proc(row:rl.Rectangle,op:int)->rl.Rectangle {
    return {row.x+156+f32(op/2)*108+f32(op%2)*64,row.y+8,24,23}
}

field_draft_calendar_entry :: proc(s:^Session)->bool {
    if s.game.panel!=.Calendar {return false}
    if !rl.IsKeyPressed(.TAB) && !pad_press(.RIGHT_TRIGGER_1) &&
        !(frame_mouse_pressed(.LEFT) && rl.CheckCollisionPointRec(rl.GetMousePosition(),field_draft_chip(calendar_window()))) {return false}
    s.field_draft={focus=Crop(clamp(s.calendar_index+1,int(Crop.Wheat),int(Crop.Moon_Plum)))}
    s.game.panel=.Field_Draft
    return true
}

Field_Draft_Control :: enum { Date, Starter, Clear, Undo }
FIELD_DRAFT_UNDO_PAD :: rl.GamepadButton.LEFT_TRIGGER_2
FIELD_DRAFT_UNDO_KEY :: rl.KeyboardKey.Z

field_draft_can_change_date :: proc(g:^Game)->bool {
    return playable_day_after(g.day,1)>0
}
field_draft_control_available :: proc(g:^Game,d:^Field_Draft,op:Field_Draft_Control)->bool {
    switch op {
    case .Date: return field_draft_can_change_date(g)
    case .Undo: return d.undo!=nil
    case .Starter,.Clear: return true
    }
    return false
}

field_draft_input :: proc(s:^Session) {
    d:=&s.field_draft
    r:=field_draft_rect()
    at:=rl.GetMousePosition()
    click:=frame_mouse_pressed(.LEFT)
    if ui_back() || rl.IsKeyPressed(.TAB) || rl.IsKeyPressed(.C) || pad_press(.RIGHT_TRIGGER_1) ||
        (click && rl.CheckCollisionPointRec(at,field_draft_close_button(r))) {
        d^={}
        from_prep:=s.field_prep.draft_from_prep
        s.field_prep.draft_from_prep=false
        s.game.panel=.Field_Prep if from_prep else .Calendar
        return
    }
    if field_prep_try_keep(s,click,at) {return}
    picked:Maybe(Field_Draft_Control)
    if click {
        for op in Field_Draft_Control {
            if rl.CheckCollisionPointRec(at,field_draft_stage(r,int(op))) {picked=op;break}
        }
    }
    // A visible pointer hit owns the frame, then the keyboard/controller's
    // ordered commands. A disabled button never falls through to an edit.
    if picked==nil {
        if ui_accept() {picked=Field_Draft_Control.Date}
        else if rl.IsKeyPressed(.HOME) || pad_press(.RIGHT_FACE_UP) {picked=Field_Draft_Control.Starter}
        else if rl.IsKeyPressed(.DELETE) || pad_press(.RIGHT_FACE_LEFT) {picked=Field_Draft_Control.Clear}
        else if rl.IsKeyPressed(FIELD_DRAFT_UNDO_KEY) || pad_press(FIELD_DRAFT_UNDO_PAD) {picked=Field_Draft_Control.Undo}
    }
    if op,ok:=picked.?;ok {
        if !field_draft_control_available(&s.game,d,op) {return}
        switch op {
        case .Date:
            d.tomorrow=!d.tomorrow
            d.undo=nil
        case .Starter:
            starter:=Field_Draft{tomorrow=d.tomorrow}
            field_draft_starter(&s.game,&starter)
            field_draft_replace(d,starter)
        case .Clear: field_draft_replace(d,{focus=.Wheat})
        case .Undo: field_draft_undo(d)
        }
        return
    }
    if click {
        for i in 0..<int(Crop.Moon_Plum) {
            row:=field_draft_row_rect(r,i)
            if !rl.CheckCollisionPointRec(at,row) {continue}
            d.focus=Crop(i+1)
            for op in 0..<4 {
                if rl.CheckCollisionPointRec(at,field_draft_adjust_rect(row,op)) {
                    field_draft_step(d,op)
                    return
                }
            }
            return
        }
    }
    up,down:=ui_up(),ui_down()
    if up || down {
        d.focus=Crop(clamp(int(d.focus)+int(down)-int(up),int(Crop.Wheat),int(Crop.Moon_Plum)))
        return  // Never edit a different crop on a diagonal D-pad frame.
    }
    delta:=int(ui_right())-int(ui_left())
    if delta!=0 {
        amended:=shift_held() || pad_hold(.LEFT_TRIGGER_1)
        field_draft_step(d,2*int(amended)+int(delta>0))
    }
}

field_draft_text :: proc(vi:bool,en,vn:string,x,y,w:f32,size:i32,ink:rl.Color) {
    fit:=size
    if vi {
        for fit>12 && f32(vi_width(vn,fit))>w {fit-=1}
        if vi_supported(vn) && f32(vi_width(vn,fit))<=w {vi_draw(vn,i32(x),i32(y)-4,fit,ink)}
    } else {
        cs:=fmt.ctprintf("%s",en)
        for fit>12 && f32(rl.MeasureText(cs,fit))>w {fit-=1}
        if f32(rl.MeasureText(cs,fit))<=w {art_text(cs,x,y,fit,ink)}
    }
}
field_draft_button :: proc(g:^Game,b:rl.Rectangle,en,vn:string,ink,paper:rl.Color) {
    art_round(b.x,b.y,b.width,b.height,0.23,ink)
    field_draft_text(g.vi_ui,en,vn,b.x+8,b.y+9,b.width-15,14,paper)
}
field_draft_entry_copy :: proc(pad,vi:bool)->string {
    if vi {return "Nháp gieo / RB" if pad else "Nháp gieo / Tab"}
    return "Sowing draft / RB" if pad else "Sowing draft / Tab"
}

field_draft_calendar_chip :: proc(s:^Session) {
    b:=field_draft_chip(calendar_window())
    pad:=pad_hint_ready()
    field_draft_button(&s.game,b,field_draft_entry_copy(pad,false),field_draft_entry_copy(pad,true),BAG_DEEP,BAG_CREAM)
}

field_draft_control_copy :: proc(op:Field_Draft_Control,pad,vi,tomorrow,available:bool)->string {
    switch op {
    case .Date:
        if !available {return "Ngày cuối" if vi else "Last playable day"}
        label:="Tomorrow" if !tomorrow else "Today"
        if vi {label="Ngày mai" if !tomorrow else "Hôm nay"}
        return fmt.tprintf("%s / %s",label,"A" if pad else "Enter")
    case .Starter: return fmt.tprintf("%s / %s","Thay: lúa" if vi else "Replace: wheat","Y" if pad else "Home")
    case .Clear: return fmt.tprintf("%s / %s","Xóa nháp" if vi else "Clear draft","X" if pad else "Del")
    case .Undo:
        if !available {return "Chưa có bản cũ" if vi else "Nothing to undo"}
        return fmt.tprintf("%s / %s","Hoàn tác" if vi else "Undo reset","LT" if pad else "Z")
    }
    return ""
}

field_draft_help_copy :: proc(pad,vi:bool)->string {
    if pad {
        if vi {return "D-pad lên/xuống: cây | trái/phải: ô | LB + trái/phải: phân | RB/B: bỏ nháp, về lịch"}
        return "D-pad up/down: crop | left/right: plots | LB + left/right: fertilizer | RB/B: discard and return"
    }
    if vi {return "Lên/xuống: cây | trái/phải: ô | Shift + trái/phải: phân | Tab/Esc: bỏ nháp, về lịch"}
    return "Up/down: crop | left/right: plots | Shift + left/right: fertilizer | Tab/Esc: discard and return"
}

field_draft_when :: proc(row:Field_Draft_Row,vi:bool)->string {
    if row.plots<=0 || row.status!=.Can_Sow {return "-"}
    if row.early_day<0 {return "Không kịp thu" if vi else "No reachable harvest"}
    if row.late_day<0 {
        return fmt.tprintf("Ngày %d +%ds (chỉ ô bón phân)",row.early_day,row.early_second) if vi else
            fmt.tprintf("Day %d +%ds (fertilized only)",row.early_day,row.early_second)
    }
    if row.early_day==row.late_day && row.early_second==row.late_second {
        return fmt.tprintf("Ngày %d +%ds",row.early_day,row.early_second) if vi else fmt.tprintf("Day %d +%ds",row.early_day,row.early_second)
    }
    return fmt.tprintf("Ngày %d +%ds  -  %d +%ds",row.early_day,row.early_second,row.late_day,row.late_second) if vi else
        fmt.tprintf("Day %d +%ds  to  %d +%ds",row.early_day,row.early_second,row.late_day,row.late_second)
}

field_draft_draw_row :: proc(g:^Game,box:rl.Rectangle,row:Field_Draft_Row,focus:bool,paper,ink,subtle:rl.Color) {
    fill:=subtle
    if focus {fill=paper}
    art_round(box.x,box.y,box.width,box.height,0.19,ink)
    art_round(box.x+1,box.y+1,box.width-2,box.height-2,0.19,fill)
    if focus {field_draft_text(g.vi_ui,">",">",box.x+5,box.y+9,13,13,ink)}
    crop,item:=row.crop,crop_produce(row.crop)
    field_draft_text(g.vi_ui,string(item_name(item)),chest_vi_item(item),box.x+18,box.y+6,130,14,ink)
    switch row.status {
    case .Can_Sow: field_draft_text(g.vi_ui,"In season","Đúng vụ",box.x+18,box.y+22,130,12,ink)
    case .Locked: field_draft_text(g.vi_ui,fmt.tprintf("Needs L%d",crop_unlock(crop)),fmt.tprintf("Cần cấp %d",crop_unlock(crop)),box.x+18,box.y+22,130,12,ink)
    case .Out_Of_Season: field_draft_text(g.vi_ui,"Out of season","Trái vụ",box.x+18,box.y+22,130,12,ink)
    }
    for op in 0..<4 {
        b:=field_draft_adjust_rect(box,op)
        glyph:="+" if op%2==1 else "-"
        enabled:=field_draft_can_step(row.plots,row.fertilized,op)
        art_round(b.x,b.y,b.width,b.height,0.24,ink)
        if !enabled {art_round(b.x+1,b.y+1,b.width-2,b.height-2,0.24,fill)}
        art_center(fmt.ctprintf("%s",glyph),b.x+b.width/2,b.y+4,14,paper if enabled else ink)
    }
    art_center(fmt.ctprintf("%d",row.plots),box.x+200,box.y+12,15,ink)
    art_center(fmt.ctprintf("%d",row.fertilized),box.x+308,box.y+12,15,ink)
    resources:=fmt.tprintf("%d | %d | %d",row.bag,row.fetch,row.missing)
    if row.status!=.Can_Sow {resources=fmt.tprintf("%d | - | -",row.bag)}
    field_draft_text(g.vi_ui,resources,resources,box.x+376,box.y+7,162,15,ink)
    if row.buy_later>0 {
        field_draft_text(g.vi_ui,"Buy in season","Mua khi vào vụ",box.x+376,box.y+22,162,12,ink)
    } else if row.seed_cost>0 {
        field_draft_text(g.vi_ui,fmt.tprintf("%d coins",row.seed_cost),fmt.tprintf("%d xu",row.seed_cost),
            box.x+376,box.y+22,162,12,ink)
    }
    field_draft_text(g.vi_ui,field_draft_when(row,false),field_draft_when(row,true),box.x+552,box.y+7,310,15,ink)
    if row.bag_over>0 {
        field_draft_text(g.vi_ui,fmt.tprintf("Free room for %d more",row.bag_over),fmt.tprintf("Cần chừa thêm %d chỗ",row.bag_over),
            box.x+552,box.y+22,310,12,ink)
    }
}

field_draft_draw :: proc(s:^Session) {
    g:=&s.game
    r:=field_draft_rect()
    v:=field_draft_view(g,&s.field_draft)
    x,y:=r.x+21,r.y
    paper,ink,subtle:=BAG_CREAM,BAG_INK,BAG_SOFT
    if g.high_contrast {paper,ink,subtle=SCENERY_HC_WHITE,SCENERY_HC_INK,SCENERY_HC_WHITE}
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{23,30,22,175})
    art_round(r.x-2,r.y-2,r.width+4,r.height+4,0.051,ink)
    art_round(r.x,r.y,r.width,r.height,0.051,paper)
    field_draft_text(g.vi_ui,"FIELD SOWING DRAFT","BẢN NHÁP GIEO TRỒNG",x,y+21,650,25,ink)
    field_prep_draw_keep(s)
    field_draft_text(g.vi_ui,"Preview only. No planting, transfers, or purchases.","Chỉ xem. Không gieo, chuyển đồ hay mua.",
        x,y+49,670,14,ink)
    read_panel_dismiss_art(field_draft_close_button(r),rl.GetMousePosition(),g.high_contrast)
    if !v.valid {return}
    pad:=pad_hint_ready()
    for op in Field_Draft_Control {
        b:=field_draft_stage(r,int(op))
        enabled:=field_draft_control_available(g,&s.field_draft,op)
        en,vi:=field_draft_control_copy(op,pad,false,v.tomorrow,enabled),field_draft_control_copy(op,pad,true,v.tomorrow,enabled)
        if enabled {field_draft_button(g,b,en,vi,ink,paper)}
        else {
            art_round(b.x,b.y,b.width,b.height,0.23,ink)
            art_round(b.x+1,b.y+1,b.width-2,b.height-2,0.23,subtle)
            field_draft_text(g.vi_ui,en,vi,b.x+8,b.y+9,b.width-15,14,ink)
        }
    }
    field_draft_text(g.vi_ui,fmt.tprintf("%s: day %d", "Tomorrow" if v.tomorrow else "Today",v.day),
        fmt.tprintf("%s: ngày %d","Ngày mai" if v.tomorrow else "Hôm nay",v.day),
        x+688,y+75,192,15,ink)
    field_draft_text(g.vi_ui,"Crop / sow status","Cây / vụ gieo",x+16,y+107,130,14,ink)
    field_draft_text(g.vi_ui,"Plots","Số ô",x+178,y+107,101,14,ink)
    field_draft_text(g.vi_ui,"Fertilized","Bón phân",x+271,y+107,99,14,ink)
    field_draft_text(g.vi_ui,"Bag | Fetch | Buy","Túi | Lấy rương | Mua",x+374,y+107,176,14,ink)
    field_draft_text(g.vi_ui,"Harvest window (after dawn)","Dự báo thu (sau bình minh)",x+552,y+107,307,14,ink)
    for i in 0..<int(Crop.Moon_Plum) {
        crop:=Crop(i+1)
        field_draft_draw_row(g,field_draft_row_rect(r,i),v.rows[crop],s.field_draft.focus==crop,paper,ink,subtle)
    }
    field_draft_text(g.vi_ui,
        fmt.tprintf("Draft %d | Eligible %d/%d (%d over) | Invalid %d",v.requested,v.legal,v.free,v.legal_over,v.invalid),
        fmt.tprintf("Nháp %d | Hợp lệ %d/%d (%d dư) | Loại %d",v.requested,v.legal,v.free,v.legal_over,v.invalid),
        x,y+429,530,15,ink)
    field_draft_text(g.vi_ui,
        fmt.tprintf("Fertilizer %d/%d | Short %d",v.fertilizer,v.fertilizer_room,v.fertilizer_over),
        fmt.tprintf("Phân %d/%d | Thiếu %d",v.fertilizer,v.fertilizer_room,v.fertilizer_over),
        x+535,y+429,335,15,ink)
    field_draft_text(g.vi_ui,
        fmt.tprintf("Seed quote after chest: %d coins (%d today) | Short %d | %d seeds not sold today",v.cost,v.can_buy_now,v.coin_gap,v.seed_deferred),
        fmt.tprintf("Giá hạt sau khi lấy rương: %d xu (%d hôm nay) | Thiếu %d | %d hạt chưa bán",v.cost,v.can_buy_now,v.coin_gap,v.seed_deferred),
        x,y+451,870,15,ink)
    field_draft_text(g.vi_ui,fmt.tprintf("Conditional harvest: %d units | Too late for harvest: %d plots | Free %d bag spaces",
        v.harvest,v.legal-v.harvest,v.bag_over),fmt.tprintf("Thu nếu đủ vật tư: %d món | Quá muộn để thu: %d ô | Chừa %d chỗ trong túi",
        v.harvest,v.legal-v.harvest,v.bag_over),x,y+476,870,14,ink)
    if g.day==LAST_PLAYABLE_DAY {
        field_draft_text(g.vi_ui,"Final day: only today's remaining daylight can finish a harvest.",
            "Ngày cuối: chỉ thu được nếu cây kịp chín trước tối nay.",x,y+500,870,14,ink)
    } else if v.recovery_hint {
        field_draft_text(g.vi_ui,"Same empty plots and stock tomorrow. One recovery wheat seed is separate.",
            "Ngày mai vẫn tính ô trống và kho hôm nay. Hạt lúa cứu trợ được gieo riêng.",x,y+500,870,14,ink)
    } else {
        field_draft_text(g.vi_ui,"Tomorrow uses today's empty plots and stock. Dates assume the full plan.",
            "Ngày mai vẫn tính ô trống và kho hôm nay. Ngày thu tính theo bản nháp khi đủ vật tư.",x,y+500,873,14,ink)
    }
    field_draft_text(g.vi_ui,field_draft_help_copy(pad,false),field_draft_help_copy(pad,true),x,y+529,876,14,ink)
}
