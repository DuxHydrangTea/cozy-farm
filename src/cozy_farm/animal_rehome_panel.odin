package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Animal_Rehome_State :: struct {
    open,wait_release:bool,
    species:Beast,
    focus:int,
    consent:Rehome_Intent,
    feedback:Rehome_Status,
}

care_rehome_chip :: proc(panel:rl.Rectangle)->rl.Rectangle {
    return {panel.x+panel.width-409,panel.y+20,174,32}
}

care_rehome_entry :: proc(s:^Session)->bool {
    g:=&s.game
    if g.panel!=.Animal_Care {return false}
    click:=frame_mouse_pressed(.LEFT) && rl.CheckCollisionPointRec(rl.GetMousePosition(),care_rehome_chip(care_rect()))
    pad:=pad_hold(.RIGHT_TRIGGER_2) && pad_press(.RIGHT_FACE_UP)
    if !click && !pad && !rl.IsKeyPressed(.H) {return false}
    s.rehome={open=true,species=Beast(clamp(s.care_index,0,int(Beast.Bee)-1)+1)}
    return true
}

care_rehome_entry_draw :: proc(s:^Session,panel:rl.Rectangle) {
    b:=care_rehome_chip(panel)
    pad:=pad_hint_ready()
    en:cstring="Rehome (RT+Y)" if pad else "Rehome (H)"
    vi:="Tìm nhà mới (RT+Y)" if pad else "Tìm nhà mới (H)"
    save_ui_button(b,s.game.vi_ui,s.game.high_contrast,en,vi)
}

care_rehome_bounds :: proc(w,h:f32)->rl.Rectangle {return {(w-758)*0.5,(h-423)*0.5,758,423}}
care_rehome_rect :: proc()->rl.Rectangle {return care_rehome_bounds(f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()))}
care_rehome_row :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {return {r.x+24,r.y+91+40*f32(i),r.width-48,37}}
care_rehome_preview_button :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+424,r.y+366,307,39}}
// Preview and Confirm do not overlap: a pointer double-click cannot rehome.
care_rehome_confirm_button :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+24,r.y+366,376,39}}
care_rehome_back_button :: proc(r:rl.Rectangle,armed:=false)->rl.Rectangle {
    return {r.x+475,r.y+366,255,39} if armed else {r.x+24,r.y+366,262,39}
}

care_rehome_status_copy :: proc(status:Rehome_Status,vi:bool)->string {
    switch status {
    case .Invalid: return "Không có vật nuôi được chọn." if vi else "No animal selected."
    case .Not_Near: return "Hãy đứng cạnh khu nuôi này." if vi else "Stand at this enclosure first."
    case .Product_Ready: return "Có sản phẩm: hãy thu trước." if vi else "Product ready: collect it first."
    case .Paid_Ration: return "Đã cho ăn: chờ sản phẩm." if vi else "Paid ration: let it finish."
    case .Partial_Product: return "Sản phẩm dở: chờ hoàn tất." if vi else "Unfinished product: finish it first."
    case .Eligible: return "Đang rảnh, chưa cho ăn." if vi else "Idle and unfed."
    case .Stale: return "Đã hủy xác nhận. Vui lòng xem lại." if vi else "Preview expired. Please review again."
    case .Done: return "Đã tìm nhà mới. Trống thêm 1 chỗ." if vi else "Rehomed. One farm space is now open."
    }
    return ""
}

care_rehome_cancel :: proc(s:^Session) {
    if s.rehome.consent.armed {
        s.rehome.consent={}
        s.rehome.wait_release=false
        s.rehome.feedback=.Invalid
    } else {
        s.rehome={}
    }
}

care_rehome_disarm :: proc(s:^Session) {
    if !s.rehome.open {return}
    s.rehome.consent={}
    s.rehome.wait_release=false
    s.rehome.feedback=.Stale
}

care_rehome_update :: proc(s:^Session,viewport_changed:bool) {
    g:=&s.game
    m:=&s.rehome
    if !m.open || g.panel!=.Animal_Care {return}
    if viewport_changed || rl.IsKeyPressed(.F11) || rl.IsKeyPressed(.F4) ||
        rl.IsKeyPressed(.F2) || persistence_frame()!=.None {
        // Do not let save/load, resize, or other window intent double as consent.
        care_rehome_disarm(s)
        return
    }
    r:=care_rehome_rect()
    point:=rl.GetMousePosition()
    click:=frame_mouse_pressed(.LEFT)
    if ui_back() || rl.IsKeyPressed(.H) || rl.IsKeyPressed(.Y) ||
        (click && (rl.CheckCollisionPointRec(point,read_panel_close_rect(r)) ||
                   rl.CheckCollisionPointRec(point,care_rehome_back_button(r,m.consent.armed)))) {
        care_rehome_cancel(s)
        return
    }
    if m.wait_release {
        if !ui_accept_held() && !rl.IsMouseButtonDown(.LEFT) {m.wait_release=false}
        return
    }
    roster:=animal_rehome_roster(g,m.species)
    m.focus=clamp(m.focus,0,max(0,roster.count-1))
    up,down:=ui_up(),ui_down()
    if up || down {
        m.focus=clamp(m.focus+int(down)-int(up),0,max(0,roster.count-1))
        m.consent={};m.feedback=.Invalid
        return
    }
    if click {
        for i in 0..<roster.count {
            if !rl.CheckCollisionPointRec(point,care_rehome_row(r,i)) {continue}
            m.focus=i;m.consent={};m.feedback=.Invalid
            return
        }
    }
    button:=care_rehome_confirm_button(r) if m.consent.armed else care_rehome_preview_button(r)
    if click {
        if !rl.CheckCollisionPointRec(point,button) {return}
    } else if !ui_accept() {return}
    if m.consent.armed {
        species:=m.consent.species
        m.feedback=animal_rehome_confirm(g,&m.consent)
        if m.feedback==.Done {
            log_stock_rehoming(s,species)
            tell(g,care_rehome_status_copy(.Done,g.vi_ui))
            m.focus=clamp(m.focus,0,max(0,roster.count-2))
        }
        return
    }
    if roster.count<=0 {return}
    m.consent,m.feedback=animal_rehome_preview(g,m.species,roster.slots[m.focus])
    m.wait_release=m.consent.armed
}

care_rehome_draw :: proc(s:^Session) {
    g:=&s.game
    m:=&s.rehome
    r:=care_rehome_rect()
    x,y:=i32(r.x),i32(r.y)
    palette:=save_ui_palette(g.high_contrast)
    vi:=g.vi_ui
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,175})
    art_round(r.x,r.y,r.width,r.height,0.06,palette.paper)
    name:=care_beast_vi(m.species) if vi else string(beast_name(m.species))
    title:=fmt.tprintf("TÌM NHÀ MỚI | %s",name) if vi else fmt.tprintf("REHOME | %s",name)
    profile_panel_put(vi,title,x+24,y+16,22,palette.ink)
    read_panel_dismiss_art(read_panel_close_rect(r),rl.GetMousePosition(),g.high_contrast)
    locale_ui_text(vi,"Rehome one idle animal at its enclosure. No payment or items.",
        "Tìm nhà mới cho một con đang rảnh tại khu nuôi. Không nhận xu hay đồ.",x+24,y+56,14,palette.muted)
    roster:=animal_rehome_roster(g,m.species)
    if roster.count==0 {
        locale_ui_text(vi,"No animals in this enclosure.","Khu này chưa có vật nuôi.",x+28,y+110,16,palette.ink)
    }
    for i in 0..<roster.count {
        b:=care_rehome_row(r,i)
        if b.y+b.height>r.y+293 {break} // A valid V5 pen has at most five animals.
        chosen:=i==m.focus
        art_round(b.x,b.y,b.width,b.height,0.20,palette.ink if chosen else palette.soft)
        row_ink:=palette.paper if chosen else palette.ink
        id:=fmt.tprintf("%s %d",name,i+1)
        profile_panel_put(vi,id,i32(b.x)+14,i32(b.y)+4,16,row_ink)
        line:=care_rehome_status_copy(animal_rehome_status(g,m.species,roster.slots[i]),vi)
        profile_panel_put(vi,line,i32(b.x)+233,i32(b.y)+6,14,row_ink)
    }
    if m.consent.armed {
        msg:=fmt.tprintf("Chuyển %s %d sẽ mất con này vĩnh viễn.",name,m.focus+1) if vi else
            fmt.tprintf("Rehome %s %d permanently? This cannot be undone.",name,m.focus+1)
        profile_panel_put(vi,msg,x+27,y+301,16,palette.ink)
        locale_ui_text(vi,"One space opens. No payment, feed or product is returned.",
            "Trống thêm 1 chỗ. Không hoàn xu, thức ăn hay sản phẩm.",x+27,y+329,14,palette.muted)
        save_ui_button(care_rehome_confirm_button(r),vi,g.high_contrast,
            "Confirm rehome (Enter/A)","Xác nhận chuyển (Enter/A)")
        save_ui_button(care_rehome_back_button(r,true),vi,g.high_contrast,"Cancel (Esc/B)","Hủy (Esc/B)")
    } else {
        if m.feedback!=.Invalid {
            profile_panel_put(vi,care_rehome_status_copy(m.feedback,vi),x+27,y+301,16,palette.ink)
        }
        locale_ui_text(vi,"Pick an animal to preview. Selecting never changes the farm.",
            "Chọn một con để xem trước. Chọn không làm đổi nông trại.",x+27,y+330,14,palette.muted)
        save_ui_button(care_rehome_preview_button(r),vi,g.high_contrast,
            "Preview (Enter/A)","Xem trước (Enter/A)")
        save_ui_button(care_rehome_back_button(r),vi,g.high_contrast,"Back (Esc/B)","Quay lại (Esc/B)")
    }
}
