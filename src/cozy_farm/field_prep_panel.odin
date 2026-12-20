package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

field_prep_bounds :: proc(w,h:i32)->rl.Rectangle {return {f32(w-912)*0.5,f32(h-548)*0.5,912,548}}
field_prep_rect :: proc()->rl.Rectangle {return field_prep_bounds(rl.GetScreenWidth(),rl.GetScreenHeight())}
field_prep_keep_rect :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+r.width-231,r.y+19,169,32}}
field_prep_clone_rect :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+r.width-442,r.y+19,180,32}}
field_prep_mark_rect :: proc(row:rl.Rectangle,i:int)->rl.Rectangle {return {row.x+321+37*f32(i),row.y+5,32,24}}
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
    field_prep_pickup_cancel(s)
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
    if field_prep_pickup_armed(s) {
        if close || (click && rl.CheckCollisionPointRec(pt,field_prep_pickup_cancel_rect(r))) {
            field_prep_pickup_cancel(s)
            return
        }
        _=field_prep_pickup_input(s,r,pt,click,true)
        return
    }
    if close || forget {
        s.game.panel=s.field_prep.back
        if forget {s.field_prep={}}
        return
    }
    if field_prep_pickup_input(s,r,pt,click,false) {return}
    p:=&s.field_prep;g:=&s.game
    if p.day<g.day {
        copy:=rl.IsKeyPressed(.R) || pad_press(.RIGHT_FACE_DOWN)
        if click {copy=rl.CheckCollisionPointRec(pt,field_prep_clone_rect(r))}
        if copy && field_prep_new_draft(g,p,&s.field_draft) {p.draft_from_prep=true;g.panel=.Field_Draft}
        return
    }
    if p.day!=g.day {return}
    picks:[int(Crop.Moon_Plum)]Crop
    n,focus:=0,0
    for crop in Crop {
        if crop==.None || p.plan.plots[crop]<=0 {continue}
        picks[n]=crop
        if crop==p.selected || (p.selected==.None && crop==p.plan.focus) {focus=n}
        n+=1
    }
    if n==0 {return}
    if click {
        for i in 0..<n {
            row:=field_prep_row_rect(r,i)
            if !rl.CheckCollisionPointRec(pt,row) {continue}
            p.selected=picks[i]
            for op in 0..<4 {
                if rl.CheckCollisionPointRec(pt,field_prep_mark_rect(row,op)) {
                    _=field_prep_mark(g,p,p.selected,op>=2,1 if op%2==1 else -1)
                    break
                }
            }
            return
        }
        return
    }
    up,down:=ui_up(),ui_down()
    if up || down {
        next:=clamp(focus+int(down)-int(up),0,n-1)
        p.selected=picks[next]
        return
    }
    more:=rl.IsKeyPressed(.SPACE) || pad_press(.RIGHT_FACE_DOWN)
    less:=rl.IsKeyPressed(.BACKSPACE) || pad_press(.RIGHT_FACE_UP)
    if more==less {return}
    p.selected=picks[focus]
    amended:=shift_held() || pad_hold(.LEFT_TRIGGER_1)
    _=field_prep_mark(g,p,p.selected,amended,1 if more else -1)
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
    if row.left==0 {return "Marked done" if !vi else "Đã đánh dấu xong"}
    if row.status==.Locked {return fmt.tprintf("Needs farm level %d",crop_unlock(row.crop)) if !vi else fmt.tprintf("Cần cấp %d",crop_unlock(row.crop))}
    if row.status==.Out_Of_Season {return "Out of season on sow date" if !vi else "Ngày gieo không đúng vụ"}
    if row.harvest<row.left {
        return fmt.tprintf("Harvest reachable: %d/%d",row.harvest,row.left) if !vi else fmt.tprintf("Kịp thu: %d/%d ô",row.harvest,row.left)
    }
    if row.recovery>0 {
        if row.buy==0 {return "1 recovery Wheat plot" if !vi else "1 ô lúa mì cứu trợ"}
        return fmt.tprintf("Recovery 1 | buy %d",row.buy) if !vi else fmt.tprintf("Cứu trợ 1 | mua %d",row.buy)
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
    if field_prep_pickup_armed(s) {
        if field_prep_pickup_review_visible(s.field_prep.pickup.plan) {
            field_prep_pickup_review_draw(s,r,ink,shade)
            return
        }
    }
    field_draft_text(g.vi_ui,"FIELD SOWING PREP LIST","DANH SÁCH CHUẨN BỊ GIEO",x,y+23,615,24,ink)
    read_panel_dismiss_art(field_prep_exit_rect(r),rl.GetMousePosition(),g.high_contrast)
    en,vi:="Forget list / Del","Bỏ danh sách / Del"
    using_pad:=pad_hint_ready()
    if using_pad {en,vi="Forget list / X","Bỏ danh sách / X"}
    field_prep_button(g,field_prep_forget_rect(r),en,vi)
    if v.phase==.Past {
        field_prep_button(g,field_prep_clone_rect(r),"New draft / A" if using_pad else "New draft / R",
            "Nháp mới / A" if using_pad else "Nháp mới / R")
    }
    field_draft_text(g.vi_ui,field_prep_phase_copy(v,false),field_prep_phase_copy(v,true),x,y+64,615,18,ink)
    field_prep_pickup_entry_draw(s,r,using_pad)
    en,vi="Preview only. This list does not buy or sow.","Chỉ xem trước. Danh sách không mua hay gieo."
    if v.phase==.Today {
        en,vi="Mark plots after sowing. Chest pickup needs a separate review.",
            "Gieo xong rồi đánh dấu. Xem và xác nhận riêng khi lấy đồ từ rương."
    }
    field_draft_text(g.vi_ui,en,vi,x,y+88,875,14,ink)
    field_draft_text(g.vi_ui,"CROP / DONE / PLAN","CÂY / XONG / DỰ KIẾN",x+9,y+109,220,14,ink)
    field_draft_text(g.vi_ui,"BAG | FROM CHEST","TÚI | LẤY TỪ RƯƠNG",x+248,y+109,223,14,ink)
    field_draft_text(g.vi_ui,"CHECK FIRST" if v.blocked else "NEXT STEP","KIỂM TRA TRƯỚC" if v.blocked else "VIỆC CẦN LÀM",x+471,y+109,252,14,ink)
    field_draft_text(g.vi_ui,"BASKET NOW","GIỎ HÔM NAY",x+747,y+109,108,14,ink)

    i:=0
    selected:=p.selected if p.selected!=.None else p.plan.focus
    if selected<=.None || selected>.Moon_Plum || p.plan.plots[selected]<=0 {
        for crop in Crop {if crop!=.None && p.plan.plots[crop]>0 {selected=crop;break}}
    }
    for crop in Crop {
        row:=v.rows[crop]
        if crop==.None || row.plots<=0 {continue}
        box:=field_prep_row_rect(r,i);i+=1
        active:=v.phase==.Today && crop==selected
        border:=i32(3 if active else 1)
        b:=f32(border)
        art_round(box.x,box.y,box.width,box.height,0.18,ink)
        art_round(box.x+b,box.y+b,box.width-2*b,box.height-2*b,0.18,shade)
        item:=crop_produce(crop)
        field_draft_text(g.vi_ui,fmt.tprintf("%s | %d/%d",item_name(item),row.done,row.plots),
            fmt.tprintf("%s | %d/%d",chest_vi_item(item),row.done,row.plots),box.x+9,box.y+10,220,15,ink)
        if v.phase==.Today {
            labels_en:=[4]string{"-","+","F-","F+"}
            labels_vi:=[4]string{"-","+","P-","P+"}
            for op in 0..<4 {
                marked,total:=field_prep_mark_bounds(p,crop,op>=2)
                enabled:=marked<total if op%2==1 else marked>0
                button:=field_prep_mark_rect(box,op)
                art_round(button.x,button.y,button.width,button.height,0.28,ink)
                if !enabled {art_round(button.x+1,button.y+1,button.width-2,button.height-2,0.28,paper)}
                field_draft_text(g.vi_ui,labels_en[op],labels_vi[op],button.x+8,button.y+5,23,14,paper if enabled else ink)
            }
        }
        count:=fmt.tprintf("%d  |  %d",row.bag,row.fetch)
        if v.phase==.Past || row.status!=.Plant_Now || row.left==0 {count="-"}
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
    if v.recovery>0 {
        field_draft_text(g.vi_ui,"One recovery Wheat plot, if still eligible at sowing. No seed is granted here.",
            "Một ô lúa mì cứu trợ nếu vẫn đủ điều kiện lúc gieo; không nhận hạt tại đây.",x,y+493,877,13,ink)
    }
    footer_en,footer_vi:="T or Esc: back | Kept only for this play session.","T hoặc Esc: trở về | Chỉ giữ trong phiên chơi này."
    if using_pad {footer_en,footer_vi="LT or B: back | Kept only for this play session.","LT hoặc B: trở về | Chỉ giữ trong phiên chơi này."}
    if v.phase==.Today {
        footer_en,footer_vi="Up/down: crop | Space / Backspace: mark / undo | Shift: fertilized | Esc: back", "Lên/xuống: cây | Space / Backspace: đánh dấu / bỏ | Shift: ô bón phân | Esc: về"
        if using_pad {footer_en,footer_vi="D-pad: crop | A / Y: mark / undo | LB: fertilized | B: back","D-pad: cây | A / Y: đánh dấu / bỏ | LB: ô bón phân | B: về"}
    }
    field_draft_text(g.vi_ui,footer_en,footer_vi,x,y+516,877,14,ink)
}
