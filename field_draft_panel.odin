package cozy_farm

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
        !(rl.IsMouseButtonPressed(.LEFT) && rl.CheckCollisionPointRec(rl.GetMousePosition(),field_draft_chip(calendar_window()))) {return false}
    s.field_draft={focus=.Wheat}
    s.game.panel=.Field_Draft
    return true
}

field_draft_input :: proc(s:^Session) {
    d:=&s.field_draft
    r:=field_draft_rect()
    at:=rl.GetMousePosition()
    click:=rl.IsMouseButtonPressed(.LEFT)
    if ui_back() || rl.IsKeyPressed(.TAB) || rl.IsKeyPressed(.C) || pad_press(.RIGHT_TRIGGER_1) ||
        (click && rl.CheckCollisionPointRec(at,field_draft_close_button(r))) {
        d^={}
        s.game.panel=.Calendar
        return
    }
    if ui_accept() || (click && rl.CheckCollisionPointRec(at,field_draft_stage(r,0))) {
        d.tomorrow=!d.tomorrow && s.game.day<FIELD_DRAFT_LAST_DAY
        return
    }
    if rl.IsKeyPressed(.HOME) || pad_press(.RIGHT_FACE_UP) ||
        (click && rl.CheckCollisionPointRec(at,field_draft_stage(r,1))) {
        field_draft_starter(&s.game,d)
        return
    }
    if rl.IsKeyPressed(.DELETE) || pad_press(.RIGHT_FACE_LEFT) ||
        (click && rl.CheckCollisionPointRec(at,field_draft_stage(r,2))) {
        d^={focus=.Wheat}
        return
    }
    d.focus=Crop(clamp(int(d.focus)+int(ui_down())-int(ui_up()),1,int(Crop.Moon_Plum)))
    if click {
        for i in 0..<int(Crop.Moon_Plum) {
            row:=field_draft_row_rect(r,i)
            if !rl.CheckCollisionPointRec(at,row) {continue}
            d.focus=Crop(i+1)
            for op in 0..<4 {
                if rl.CheckCollisionPointRec(at,field_draft_adjust_rect(row,op)) {
                    field_draft_adjust(d,d.focus,1 if op%2==1 else -1,op>=2)
                    return
                }
            }
            return
        }
    }
    delta:=int(ui_right())-int(ui_left())
    if delta!=0 {field_draft_adjust(d,d.focus,delta,shift_held() || pad_hold(.LEFT_TRIGGER_1))}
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
field_draft_calendar_chip :: proc(s:^Session) {
    b:=field_draft_chip(calendar_window())
    field_draft_button(&s.game,b,"Sowing draft / Tab","Nháp gieo / Tab",BAG_DEEP,BAG_CREAM)
}

field_draft_when :: proc(row:Field_Draft_Row,vi:bool)->string {
    if row.plots<=0 || row.status!=.Can_Sow {return "-"}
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
        art_round(b.x,b.y,b.width,b.height,0.24,ink)
        art_center(fmt.ctprintf("%s",glyph),b.x+b.width/2,b.y+4,14,paper)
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
    field_draft_text(g.vi_ui,"Preview only. No planting, transfers, or purchases.","Chỉ xem. Không gieo, chuyển đồ hay mua.",
        x,y+49,670,14,ink)
    read_panel_dismiss_art(field_draft_close_button(r),rl.GetMousePosition(),g.high_contrast)
    if !v.valid {return}
    field_draft_button(g,field_draft_stage(r,0),"Date / Enter / A","Ngày / Enter / A",ink,paper)
    field_draft_button(g,field_draft_stage(r,1),"Wheat / Home / Y","Lúa / Home / Y",ink,paper)
    field_draft_button(g,field_draft_stage(r,2),"Clear / Del / X","Xóa / Del / X",ink,paper)
    field_draft_text(g.vi_ui,fmt.tprintf("%s: day %d", "Tomorrow at dawn" if v.tomorrow else "Today",v.day),
        fmt.tprintf("%s: ngày %d","Ngày mai lúc sáng sớm" if v.tomorrow else "Hôm nay",v.day),
        x+521,y+75,300,16,ink)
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
        fmt.tprintf("Plots %d/%d | Over %d | Invalid %d | Fertilizer %d/%d | Over %d",v.requested,v.free,v.plot_over,v.invalid,v.fertilizer,v.fertilizer_room,v.fertilizer_over),
        fmt.tprintf("Ô %d/%d | Vượt %d | Không gieo %d | Phân %d/%d | Vượt %d",v.requested,v.free,v.plot_over,v.invalid,v.fertilizer,v.fertilizer_room,v.fertilizer_over),
        x,y+429,870,15,ink)
    field_draft_text(g.vi_ui,
        fmt.tprintf("Seed quote after chest: %d coins (%d today) | Short %d | %d seeds not sold today",v.cost,v.can_buy_now,v.coin_gap,v.seed_deferred),
        fmt.tprintf("Giá hạt sau khi lấy rương: %d xu (%d hôm nay) | Thiếu %d | %d hạt chưa bán",v.cost,v.can_buy_now,v.coin_gap,v.seed_deferred),
        x,y+451,870,15,ink)
    field_draft_text(g.vi_ui,fmt.tprintf("Conditional harvest: %d units, one per legal plot | Free %d bag spaces",
        v.legal,v.bag_over),fmt.tprintf("Thu nếu đủ điều kiện: %d món, mỗi ô hợp lệ một món | Chừa %d chỗ trong túi",v.legal,v.bag_over),
        x,y+476,870,14,ink)
    if v.recovery_hint {
        field_draft_text(g.vi_ui,"Same empty plots and stock tomorrow. One recovery wheat seed is separate.",
            "Ngày mai vẫn tính ô trống và kho hôm nay. Hạt lúa cứu trợ được gieo riêng.",x,y+500,870,14,ink)
    } else {
        field_draft_text(g.vi_ui,"Tomorrow uses today's empty plots and stock. Dates assume the full plan.",
            "Ngày mai vẫn tính ô trống và kho hôm nay. Ngày thu tính theo bản nháp khi đủ vật tư.",x,y+500,873,14,ink)
    }
    field_draft_text(g.vi_ui,
        "Up/Down: crop | Left/Right: plots | Shift/LB + Left/Right: fertilizer | Tab/RB or Esc/B: back",
        "Lên/xuống: cây | Trái/phải: ô | Shift/LB + trái/phải: phân | Tab/RB hoặc Esc/B: về lịch",
        x,y+529,876,14,ink)
}
