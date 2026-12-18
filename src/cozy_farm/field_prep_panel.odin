package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

field_prep_bounds :: proc(w,h:i32)->rl.Rectangle {return {f32(w-912)*0.5,f32(h-548)*0.5,912,548}}
field_prep_rect :: proc()->rl.Rectangle {return field_prep_bounds(rl.GetScreenWidth(),rl.GetScreenHeight())}
field_prep_keep_rect :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+r.width-231,r.y+19,169,32}}
field_prep_exit_rect :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+r.width-58,r.y+19,34,32}}
field_prep_forget_rect :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+r.width-245,r.y+19,174,32}}
field_prep_row_rect :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {return {r.x+21,r.y+133+f32(i)*39,r.width-42,35}}

field_prep_entry_rect :: proc(g:^Game)->rl.Rectangle {
    if g.panel==.Calendar {
        r:=calendar_window()
        return {r.x+r.width-190,r.y+56,164,32}
    }
    if g.panel==.Chest {
        r:=chest_rect()
        return {r.x+r.width-194,r.y+12,167,30}
    }
    r:=trade_rect()
    return {r.x+r.width-258,r.y+19,183,32}
}
field_prep_button :: proc(g:^Game,r:rl.Rectangle,en,vi:string,active:=true) {
    ink,paper:=BAG_DEEP,BAG_CREAM
    if g.high_contrast {ink,paper=SCENERY_HC_INK,SCENERY_HC_WHITE}
    art_round(r.x,r.y,r.width,r.height,0.25,ink)
    if !active {art_round(r.x+1,r.y+1,r.width-2,r.height-2,0.25,paper)}
    field_draft_text(g.vi_ui,en,vi,r.x+9,r.y+8,r.width-18,14,paper if active else ink)
}
field_prep_show :: proc(s:^Session) {
    s.field_prep.back=s.game.panel
    s.game.panel=.Field_Prep
}
field_prep_try_keep :: proc(s:^Session,clicked:bool,at:rl.Vector2)->bool {
    // Pointer actions own their input frame, just like draft row controls.
    if clicked {
        if !rl.CheckCollisionPointRec(at,field_prep_keep_rect(field_draft_rect())) {return false}
    } else if !rl.IsKeyPressed(.P) && !pad_press(.RIGHT_TRIGGER_2) {return false}
    if field_prep_keep(&s.game,&s.field_draft,&s.field_prep) {field_prep_show(s)}
    return true
}
field_prep_draw_keep :: proc(s:^Session) {
    using_pad:=pad_hint_ready()
    en,vi:="Keep prep / P","Giữ danh sách / P"
    if using_pad {en,vi="Keep prep / RT","Giữ danh sách / RT"}
    field_prep_button(&s.game,field_prep_keep_rect(field_draft_rect()),en,vi,field_prep_keepable(&s.field_draft))
}
field_prep_entry_scope :: proc(s:^Session)->bool {
    if !s.field_prep.kept {return false}
    if s.game.panel==.Chest {
        return farm_chest_near(&s.game) && !s.chest_review.armed
    }
    return s.game.panel==.Calendar || s.game.panel==.Seeds
}
field_prep_try_open :: proc(s:^Session)->bool {
    g:=&s.game
    if !s.field_prep.kept || (g.panel!=.Calendar && g.panel!=.Seeds && g.panel!=.Chest) {return false}
    clicked:=frame_mouse_pressed(.LEFT)
    if clicked {
        if !rl.CheckCollisionPointRec(rl.GetMousePosition(),field_prep_entry_rect(g)) {return false}
    } else if !rl.IsKeyPressed(.T) && !pad_press(.LEFT_TRIGGER_2) {return false}
    if !field_prep_entry_scope(s) {
        // An attempted Prep open during a review neither destroys the armed
        // quote nor combines with an A/Enter on the same frame to commit it.
        return g.panel==.Chest && s.chest_review.armed
    }
    field_prep_show(s)
    return true
}
field_prep_entry_copy :: proc(g:^Game,p:^Field_Prep,pad,vi:bool)->string {
    en,local:="Prep list","Chuẩn bị gieo"
    if g.panel==.Calendar && p.kept && playable_day(g.day) && playable_day(p.day) {
        if p.day<g.day {en,local="Prep: Past","Gieo: quá ngày"}
        else if p.day==g.day {en,local="Prep: Today","Gieo: hôm nay"}
        else if p.day==playable_day_after(g.day,1) {en,local="Prep: Tomorrow","Gieo: ngày mai"}
        else {en,local="Prep: Later","Gieo: sắp tới"}
    }
    return fmt.tprintf("%s / %s",local if vi else en,"LT" if pad else "T")
}
field_prep_draw_entry :: proc(s:^Session) {
    if !field_prep_entry_scope(s) {return}
    g:=&s.game;p:=&s.field_prep;pad:=pad_hint_ready()
    field_prep_button(g,field_prep_entry_rect(g),field_prep_entry_copy(g,p,pad,false),field_prep_entry_copy(g,p,pad,true))
}
field_prep_input :: proc(s:^Session) {
    r:=field_prep_rect();click:=frame_mouse_pressed(.LEFT);pt:=rl.GetMousePosition()
    close:=ui_back() || rl.IsKeyPressed(.T) || pad_press(.LEFT_TRIGGER_2)
    forget:=rl.IsKeyPressed(.DELETE) || pad_press(.RIGHT_FACE_LEFT)
    if click {
        close=rl.CheckCollisionPointRec(pt,field_prep_exit_rect(r))
        forget=rl.CheckCollisionPointRec(pt,field_prep_forget_rect(r))
    }
    if !close && !forget {return}
    s.game.panel=s.field_prep.back
    if forget {s.field_prep={}}
}

field_prep_phase_copy :: proc(v:Field_Prep_View,vi:bool)->string {
    switch v.phase {
    case .Empty: return "No prep list kept." if !vi else "Chưa giữ danh sách."
    case .Future: return fmt.tprintf("Sow on day %d (upcoming)",v.day) if !vi else fmt.tprintf("Gieo ngày %d (sắp tới)",v.day)
    case .Today: return fmt.tprintf("Sow on day %d (today)",v.day) if !vi else fmt.tprintf("Gieo ngày %d (hôm nay)",v.day)
    case .Past: return fmt.tprintf("Day %d passed. Make a new list.",v.day) if !vi else fmt.tprintf("Đã qua ngày %d. Hãy lập danh sách mới.",v.day)
    }
    return ""
}

field_prep_buy_copy :: proc(g:^Game,v:Field_Prep_View,row:Field_Prep_Row,vi:bool)->string {
    if v.phase==.Past {return "Date passed" if !vi else "Đã qua ngày"}
    if row.status==.Locked {return fmt.tprintf("Needs farm level %d",crop_unlock(row.crop)) if !vi else fmt.tprintf("Cần cấp %d",crop_unlock(row.crop))}
    if row.status==.Out_Of_Season {return "Out of season on sow date" if !vi else "Ngày gieo không đúng vụ"}
    if row.harvest<row.plots {
        return fmt.tprintf("Harvest reachable: %d/%d",row.harvest,row.plots) if !vi else fmt.tprintf("Kịp thu: %d/%d ô",row.harvest,row.plots)
    }
    if row.buy==0 {
        if row.fetch>0 {
            return fmt.tprintf("Lấy %d hạt từ rương",row.fetch) if vi else fmt.tprintf("Fetch %d from chest",row.fetch)
        }
        return "Đủ hạt trong túi" if vi else "Ready in bag"
    }
    if row.buy_day==g.day {
        return fmt.tprintf("Now: %d for %d coins",row.buy,row.cost) if !vi else fmt.tprintf("Hôm nay: %d hạt, %d xu",row.buy,row.cost)
    }
    return fmt.tprintf("Day %d: %d for %d coins",row.buy_day,row.buy,row.cost) if !vi else
        fmt.tprintf("Ngày %d: %d hạt, %d xu",row.buy_day,row.buy,row.cost)
}

field_prep_draw :: proc(s:^Session) {
    g:=&s.game;p:=&s.field_prep
    r:=field_prep_rect();x,y:=r.x+21,r.y;v:=field_prep_copy_view(g,p)
    paper,ink,shade:=BAG_CREAM,BAG_INK,BAG_SOFT
    if g.high_contrast {paper,ink,shade=SCENERY_HC_WHITE,SCENERY_HC_INK,SCENERY_HC_WHITE}
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{23,30,22,172})
    art_round(r.x-1,r.y-1,r.width+2,r.height+2,0.043,ink)
    art_round(r.x,r.y,r.width,r.height,0.043,paper)
    field_draft_text(g.vi_ui,"FIELD SOWING PREP LIST","DANH SÁCH CHUẨN BỊ GIEO",x,y+23,615,24,ink)
    read_panel_dismiss_art(field_prep_exit_rect(r),rl.GetMousePosition(),g.high_contrast)
    en,vi:="Forget list / Del","Bỏ danh sách / Del"
    using_pad:=pad_hint_ready()
    if using_pad {en,vi="Forget list / X","Bỏ danh sách / X"}
    field_prep_button(g,field_prep_forget_rect(r),en,vi)
    field_draft_text(g.vi_ui,field_prep_phase_copy(v,false),field_prep_phase_copy(v,true),x,y+64,867,18,ink)
    field_draft_text(g.vi_ui,"Current stock only. Nothing is moved, bought, or planted.",
        "Chỉ tính đồ đang có. Không lấy đồ, mua hay gieo.",x,y+88,875,14,ink)
    field_draft_text(g.vi_ui,"CROP / PLAN","CÂY / Ô DỰ KIẾN",x+9,y+109,220,14,ink)
    field_draft_text(g.vi_ui,"BAG | FROM CHEST","TÚI | LẤY TỪ RƯƠNG",x+248,y+109,223,14,ink)
    field_draft_text(g.vi_ui,"CHECK FIRST" if v.blocked else "NEXT STEP","KIỂM TRA TRƯỚC" if v.blocked else "VIỆC CẦN LÀM",x+471,y+109,252,14,ink)
    field_draft_text(g.vi_ui,"BASKET NOW","GIỎ HÔM NAY",x+747,y+109,108,14,ink)

    i:=0
    for crop in Crop {
        row:=v.rows[crop]
        if crop==.None || row.plots<=0 {continue}
        box:=field_prep_row_rect(r,i);i+=1
        art_round(box.x,box.y,box.width,box.height,0.18,ink)
        art_round(box.x+1,box.y+1,box.width-2,box.height-2,0.18,shade)
        item:=crop_produce(crop)
        field_draft_text(g.vi_ui,fmt.tprintf("%s | %d plots",item_name(item),row.plots),
            fmt.tprintf("%s | %d ô",chest_vi_item(item),row.plots),box.x+9,box.y+10,220,15,ink)
        count:=fmt.tprintf("%d  |  %d",row.bag,row.fetch)
        if v.phase==.Past || row.status!=.Plant_Now {count="-"}
        field_draft_text(g.vi_ui,count,count,box.x+248,box.y+10,213,15,ink)
        field_draft_text(g.vi_ui,field_prep_buy_copy(g,v,row,false),field_prep_buy_copy(g,v,row,true),
            box.x+471,box.y+10,262,15,ink)
        basket:=fmt.tprintf("%d",row.basket) if row.basket>0 else "-"
        field_draft_text(g.vi_ui,basket,basket,box.x+747,box.y+10,108,15,ink)
    }
    if v.phase==.Past {
        field_draft_text(g.vi_ui,"Past date: no shopping or retrieval suggested. Make a new draft with today's conditions.",
            "Đã quá ngày gieo. Không gợi ý mua hoặc lấy đồ; hãy lập nháp mới theo tình trạng hiện tại.",x,y+427,876,15,ink)
    } else {
        if v.blocked {
            field_draft_text(g.vi_ui,
                fmt.tprintf("Adjust first: %d ineligible, %d over plot capacity, %d cannot mature.",v.invalid,v.over,v.unreachable),
                fmt.tprintf("Sửa nháp trước: %d ô không gieo, %d ô vượt sức chứa, %d ô không kịp thu.",v.invalid,v.over,v.unreachable),
                x,y+422,877,15,ink)
        } else {
            focus:=p.plan.focus
            first_en,first_vi:="crop order","thứ tự giống"
            if focus>.None && focus<=.Moon_Plum && v.rows[focus].buy>0 && v.rows[focus].buy_day==g.day {
                first_en=fmt.tprintf("%s first, then crop order",item_name(crop_produce(focus)))
                first_vi=fmt.tprintf("ưu tiên %s, rồi tới các giống khác",chest_vi_item(crop_produce(focus)))
            }
            field_draft_text(g.vi_ui,
                fmt.tprintf("Shared basket: %d seed(s), %d coins | %s.",v.basket_units,v.basket_cost,first_en),
                fmt.tprintf("Giỏ chung: %d hạt, %d xu | %s.",v.basket_units,v.basket_cost,first_vi),
                x,y+422,877,15,ink)
        }
        field_draft_text(g.vi_ui,
            fmt.tprintf("Today: %d seed(s), %d coins, short %d | Later: %d seed(s), %d coins",v.buy_today,v.today_cost,v.today_gap,v.buy_later,v.later_cost),
            fmt.tprintf("Hôm nay: %d hạt, %d xu, thiếu %d | Sau: %d hạt, %d xu",v.buy_today,v.today_cost,v.today_gap,v.buy_later,v.later_cost),
            x,y+448,877,15,ink)
        field_draft_text(g.vi_ui,
            fmt.tprintf("Fertilizer: plan %d, bag %d, fetch %d, still short %d",v.fertilizer,v.fert_bag,v.fert_fetch,v.fert_short),
            fmt.tprintf("Phân bón: cần %d, túi %d, lấy rương %d, thiếu %d",v.fertilizer,v.fert_bag,v.fert_fetch,v.fert_short),
            x,y+474,877,15,ink)
    }
    footer_en,footer_vi:="T or Esc: back | Kept only for this play session.","T hoặc Esc: trở về | Chỉ giữ trong phiên chơi này."
    if using_pad {footer_en,footer_vi="LT or B: back | Kept only for this play session.","LT hoặc B: trở về | Chỉ giữ trong phiên chơi này."}
    field_draft_text(g.vi_ui,footer_en,footer_vi,x,y+516,877,14,ink)
}
