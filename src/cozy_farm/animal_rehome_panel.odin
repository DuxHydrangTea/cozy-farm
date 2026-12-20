package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Animal_Rehome_State :: struct {
    open,wait_release:bool,
    species:Beast,
    focus:int,
    consent:Rehome_Intent,
    feedback:Rehome_Status,
    collect_painted:Care_Collect_Fit_Painted,
}

care_rehome_chip :: proc(panel:rl.Rectangle)->rl.Rectangle {
    return {panel.x+panel.width-409,panel.y+20,174,32}
}

care_rehome_entry :: proc(s:^Session)->bool {
    g:=&s.game
    if g.panel!=.Animal_Care {
        s.rehome.collect_painted={}
        return false
    }
    click:=frame_mouse_pressed(.LEFT) && rl.CheckCollisionPointRec(rl.GetMousePosition(),care_rehome_chip(care_rect()))
    pad:=pad_hold(.RIGHT_TRIGGER_2) && pad_press(.RIGHT_FACE_UP)
    if click || pad || rl.IsKeyPressed(.H) {
        // Never open Rehome and collect in the same input frame.
        if care_collect_fit_conflicts_with_rehome(s) {
            s.rehome.collect_painted={}
            return true
        }
        s.rehome={open=true,species=Beast(clamp(s.care_index,0,int(Beast.Bee)-1)+1)}
        return true
    }
    return care_collect_fit_entry(s)
}

care_rehome_entry_draw :: proc(s:^Session,panel:rl.Rectangle) {
    b:=care_rehome_chip(panel)
    pad:=pad_hint_ready()
    en:cstring="Rehome (RT+Y)" if pad else "Rehome (H)"
    vi:="Tìm nhà mới (RT+Y)" if pad else "Tìm nhà mới (H)"
    save_ui_button(b,s.game.vi_ui,s.game.high_contrast,en,vi)
    care_collect_fit_entry_draw(s,panel)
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

care_rehome_pen_button :: proc(r:rl.Rectangle,later:bool)->rl.Rectangle {
    return {r.x+r.width-(108 if later else 160),r.y+20,44,32}
}

care_rehome_find_button :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+r.width-325,r.y+20,155,32}
}

care_rehome_species_step :: proc(g:^Game,from:Beast,delta:int)->Beast {
    if g==nil || delta==0 {return from}
    n:=len(BEAST_RULES)-1
    i:=clamp(int(from)-1,0,n-1)
    step:=-1 if delta<0 else 1
    for _ in 0..<n {
        i=(i+n+step)%n
        target:=Beast(i+1)
        if g.level>=beast_unlock(target) {return target}
    }
    return from
}

care_rehome_clear_review :: proc(m:^Animal_Rehome_State,feedback:=Rehome_Status.Invalid) {
    m.consent={}
    m.wait_release=false
    m.feedback=feedback
}

care_rehome_browse :: proc(s:^Session,delta:int) {
    m:=&s.rehome
    care_rehome_clear_review(m)
    other:=care_rehome_species_step(&s.game,m.species,delta)
    if other==m.species {return}
    m.species,m.focus=other,0
    s.care_index=int(other)-1
}

// Read the actual pen's availability, not the more permissive "idle" label.
care_rehome_next_eligible :: proc(g:^Game,species:Beast,focus:int,roster:Rehome_Roster)->int {
    if roster.count<=0 {return -1}
    first:=clamp(focus,0,roster.count-1)
    for offset in 1..=roster.count {
        i:=(first+offset)%roster.count
        if animal_rehome_status(g,species,roster.slots[i])==.Eligible {return i}
    }
    return -1
}

care_rehome_review_state :: proc(g:^Game,m:^Animal_Rehome_State,roster:Rehome_Roster)->Rehome_Status {
    if !m.consent.armed {return .Invalid}
    if m.focus<0 || m.focus>=roster.count || roster.slots[m.focus]!=m.consent.slot ||
        m.species!=m.consent.species {return .Stale}
    return animal_rehome_review_status(g,m.consent)
}

care_rehome_action_copy :: proc(armed,blocked,pad:bool)->(string,string) {
    key:="A" if pad else "Enter"
    action,vi:="Preview","Xem trước"
    if armed {action,vi="Confirm rehome","Xác nhận chuyển"}
    else if blocked {action,vi="Check why","Xem vì sao"}
    return fmt.tprintf("%s (%s)",action,key),fmt.tprintf("%s (%s)",vi,key)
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
        care_rehome_clear_review(&s.rehome)
    } else {
        s.rehome={}
    }
}

care_rehome_disarm :: proc(s:^Session) {
    if !s.rehome.open {return}
    care_rehome_clear_review(&s.rehome,.Stale)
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
    if click && rl.CheckCollisionPointRec(point,read_panel_close_rect(r)) {
        // The X exits the entire roster; Back/Cancel only retreats one step.
        s.rehome={}
        return
    }
    if ui_back() || rl.IsKeyPressed(.H) || rl.IsKeyPressed(.Y) ||
        (click && rl.CheckCollisionPointRec(point,care_rehome_back_button(r,m.consent.armed))) {
        care_rehome_cancel(s)
        return
    }
    can_browse:=care_rehome_species_step(g,m.species,1)!=m.species
    prev:=ui_left() || (can_browse && click && rl.CheckCollisionPointRec(point,care_rehome_pen_button(r,false)))
    next:=ui_right() || (can_browse && click && rl.CheckCollisionPointRec(point,care_rehome_pen_button(r,true)))
    if prev || next {
        care_rehome_browse(s,int(next)-int(prev))
        m.wait_release=ui_accept_held() || rl.IsMouseButtonDown(.LEFT)
        return // No confirm on the frame we show a different pen.
    }
    roster:=animal_rehome_roster(g,m.species)
    candidate:=care_rehome_next_eligible(g,m.species,m.focus,roster)
    can_jump:=candidate>=0 && candidate!=m.focus
    finds_idle:=rl.IsKeyPressed(.HOME) || pad_press(.LEFT_TRIGGER_1) ||
        (can_jump && click && rl.CheckCollisionPointRec(point,care_rehome_find_button(r)))
    if finds_idle {
        if can_jump {m.focus=candidate}
        care_rehome_clear_review(m)
        m.wait_release=ui_accept_held() || rl.IsMouseButtonDown(.LEFT)
        return
    }
    if m.consent.armed {
        status:=care_rehome_review_state(g,m,roster)
        if status!=.Eligible {
            care_rehome_clear_review(m,status)
            m.wait_release=ui_accept_held() || rl.IsMouseButtonDown(.LEFT)
            return
        }
    }
    if m.wait_release {
        if !ui_accept_held() && !rl.IsMouseButtonDown(.LEFT) {m.wait_release=false}
        return
    }
    m.focus=clamp(m.focus,0,max(0,roster.count-1))
    up,down:=ui_up(),ui_down()
    if up || down {
        m.focus=clamp(m.focus+int(down)-int(up),0,max(0,roster.count-1))
        care_rehome_clear_review(m)
        return
    }
    if click {
        for i in 0..<roster.count {
            if !rl.CheckCollisionPointRec(point,care_rehome_row(r,i)) {continue}
            m.focus=i;care_rehome_clear_review(m)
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
    valid:=care_beast_valid(m.species)
    name:="Pen"
    if valid {name=care_beast_vi(m.species) if vi else string(beast_name(m.species))}
    title:=fmt.tprintf("TÌM NHÀ MỚI | %s",name) if vi else fmt.tprintf("REHOME | %s",name)
    profile_panel_put(vi,title,x+24,y+16,22,palette.ink)
    read_panel_dismiss_art(read_panel_close_rect(r),rl.GetMousePosition(),g.high_contrast)
    pad:=pad_hint_ready()
    roster:=animal_rehome_roster(g,m.species)
    ready_to_change:=care_rehome_species_step(g,m.species,1)!=m.species
    if ready_to_change {
        save_ui_button(care_rehome_pen_button(r,false),vi,g.high_contrast,"<","<")
        save_ui_button(care_rehome_pen_button(r,true),vi,g.high_contrast,">",">")
    }
    eligibility:=care_rehome_next_eligible(g,m.species,m.focus,roster)
    if eligibility>=0 && eligibility!=m.focus {
        save_ui_button(care_rehome_find_button(r),vi,g.high_contrast,
            "Idle (LB)" if pad else "Idle (Home)","Rảnh (LB)" if pad else "Rảnh (Home)")
    }
    unlocked:=valid && g.level>=beast_unlock(m.species)
    if unlocked {
        key:=" | D-pad L/R" if pad else " | Left/Right"
        details:=fmt.tprintf("%d/%d housed%s",roster.count,beast_capacity(g.level),key if ready_to_change else "")
        kn:=" | D-pad trái/phải" if pad else " | Trái/phải"
        viet:=fmt.tprintf("Đang nuôi %d/%d%s",roster.count,beast_capacity(g.level),kn if ready_to_change else "")
        locale_ui_text(vi,fmt.ctprintf("%s",details),viet,x+24,y+56,14,palette.muted)
    } else if valid {
        locale_ui_text(vi,fmt.ctprintf("Pen opens at farm level %d.",beast_unlock(m.species)),
            fmt.tprintf("Mở khu nuôi ở cấp %d.",beast_unlock(m.species)),x+24,y+56,14,palette.muted)
    }
    if unlocked && roster.count==0 {
        locale_ui_text(vi,"No animals in this enclosure.","Khu này chưa có vật nuôi.",x+28,y+110,16,palette.ink)
    }
    for i in 0..<roster.count {
        b:=care_rehome_row(r,i)
        if !unlocked || b.y+b.height>r.y+293 {break} // A valid pen has at most five animals.
        chosen:=i==m.focus
        art_round(b.x,b.y,b.width,b.height,0.20,palette.ink if chosen else palette.soft)
        row_ink:=palette.paper if chosen else palette.ink
        id:=fmt.tprintf("%s %d",name,i+1)
        profile_panel_put(vi,id,i32(b.x)+14,i32(b.y)+4,16,row_ink)
        line:=care_rehome_status_copy(animal_rehome_status(g,m.species,roster.slots[i]),vi)
        profile_panel_put(vi,line,i32(b.x)+233,i32(b.y)+6,14,row_ink)
    }
    reviewing:=care_rehome_review_state(g,m,roster)==.Eligible
    back_key:="B" if pad else "Esc"
    if reviewing {
        msg:=fmt.tprintf("Chuyển %s %d sang nhà mới? Không thể hoàn tác.",name,m.focus+1) if vi else
            fmt.tprintf("Rehome %s %d permanently? This cannot be undone.",name,m.focus+1)
        profile_panel_put(vi,msg,x+27,y+301,16,palette.ink)
        locale_ui_text(vi,"One space opens. No payment, feed or product is returned.",
            "Trống thêm 1 chỗ. Không hoàn xu, thức ăn hay sản phẩm.",x+27,y+329,14,palette.muted)
        en,vn:=care_rehome_action_copy(true,false,pad)
        save_ui_button(care_rehome_confirm_button(r),vi,g.high_contrast,fmt.ctprintf("%s",en),vn)
        save_ui_button(care_rehome_back_button(r,true),vi,g.high_contrast,
            fmt.ctprintf("Cancel (%s)",back_key),fmt.tprintf("Hủy (%s)",back_key))
    } else {
        feedback:=m.feedback
        if m.consent.armed {feedback=.Stale}
        if feedback!=.Invalid {
            profile_panel_put(vi,care_rehome_status_copy(feedback,vi),x+27,y+301,16,palette.ink)
        }
        en:cstring="Choose an idle animal at its pen. Nothing changes until you confirm."
        vn:="Chọn con đang rảnh ở khu nuôi. Chưa thay đổi gì nếu chưa xác nhận."
        if !unlocked {
            en,vn="Browse an unlocked pen or return to Animal Care.","Xem khu nuôi đã mở hoặc quay lại mục Chăm sóc."
        } else if roster.count==0 {
            en,vn="No animal to rehome here. Browse another pen or go back.","Không có con nào để chuyển. Xem khu khác hoặc quay lại."
        } else if !animal_rehome_near(g,m.species) {
            en,vn="You can browse here. To rehome, stand beside this enclosure.","Bạn có thể xem ở đây. Muốn chuyển, hãy đến cạnh khu nuôi này."
        }
        locale_ui_text(vi,en,vn,x+27,y+330,14,palette.muted)
        if m.focus>=0 && m.focus<roster.count && unlocked {
            blocked:=animal_rehome_status(g,m.species,roster.slots[m.focus])!=.Eligible
            en,vn:=care_rehome_action_copy(false,blocked,pad)
            save_ui_button(care_rehome_preview_button(r),vi,g.high_contrast,fmt.ctprintf("%s",en),vn)
        }
        save_ui_button(care_rehome_back_button(r),vi,g.high_contrast,
            fmt.ctprintf("Back (%s)",back_key),fmt.tprintf("Quay lại (%s)",back_key))
    }
}
