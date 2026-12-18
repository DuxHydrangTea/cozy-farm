package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

// Market chooses the actual Shift/RT count from bag stock and pouch room.
// Do not suggest that key when it would sell more than the planned surplus.
quest_milestone_sale :: proc(g:^Game,route:Quest_Milestone_Route,goal_gap:int)->(plan:Quest_Milestone_Sale) {
    if route.action!=.Sell || route.count<=0 {return}
    unit:=sell_price(g,route.item)
    limits:=trade_stock_limits(g,route.item,unit)
    if min(limits.supply,limits.room)<route.count {return}
    plan.unit,plan.gain=unit,unit*route.count
    plan.remaining=max(0,goal_gap-plan.gain)
    moved:=0
    for route.count-moved>1 {
        count:=min(TRADE_BATCH,limits.supply-moved,limits.room-moved)
        if count<=1 || count>route.count-moved {break}
        moved+=count
        plan.bulk+=1
    }
    plan.single=route.count-moved
    return
}

roadmap_need_copy :: proc(n:Quest_Milestone_Need,vi:bool)->(first,second:string) {
    if vi {
        first=fmt.tprintf("Túi %d/%d | Dành %d cho đơn | Dùng được %d",n.owned,n.required,n.held,n.spendable) if n.held>0 else
            fmt.tprintf("%d/%d trong túi",n.owned,n.required)
        if n.short==0 {return first,"Đủ phần dùng được"}
        return first,fmt.tprintf("Thiếu %d | Rương %d | Tìm thêm %d",n.short,n.chest,n.seek)
    }
    first=fmt.tprintf("Bag %d/%d | %d held for orders | %d usable",n.owned,n.required,n.held,n.spendable) if n.held>0 else
        fmt.tprintf("Bag %d/%d",n.owned,n.required)
    if n.short==0 {return first,"Enough unreserved stock"}
    return first,fmt.tprintf("Short %d | Chest %d | Still need %d",n.short,n.chest,n.seek)
}

roadmap_level_name :: proc(level:int,vi:bool)->string {
    if level<1 || level>len(TRADE_UPGRADES) {return ""}
    if !vi {return string(TRADE_UPGRADES[level-1].title)}
    names:=[4]string{"Đất ven suối","Đồng cỏ","Đất sườn đồi","Nông trại Thung Lũng"}
    return names[level-1]
}

roadmap_route_copy :: proc(m:Quest_Milestone,pad,vi:bool)->(first,second:string) {
    r:=m.route
    item:=chest_vi_item(r.item) if vi else string(item_name(r.item))
    supply:=chest_vi_item(r.supply) if vi else string(item_name(r.supply))
    beast:=care_beast_vi(r.beast) if vi else string(beast_name(r.beast))
    switch r.action {
    case .None: return ("Chưa có nguồn phù hợp. Kiểm tra kho hoặc chờ." if vi else "No viable source now. Check stock or let the farm grow."),""
    case .Upgrade: return ("Đủ xu và nguyên liệu. Hãy ghé quầy Dụng cụ." if vi else "Materials and coins ready. Visit the Tools stall."),""
    case .Deliver: return ("Giao đơn đã giữ hàng trước. Giấy đất có thể chờ." if vi else "Deliver the reserved order first. The deed can wait."),""
    case .Harvest: first=fmt.tprintf("Thu hoạch %s đã chín.",item) if vi else fmt.tprintf("Harvest ripe %s.",item)
    case .Plant: first=fmt.tprintf("Gieo %s ở ô đất trống.",supply) if vi else fmt.tprintf("Plant %s in an open plot.",supply)
    case .Grow: first=fmt.tprintf("Chờ %s chín rồi thu hoạch.",item) if vi else fmt.tprintf("Check your growing %s when it ripens.",item)
    case .Seeds: first=fmt.tprintf("Mua %s ở quầy Hạt giống.",supply) if vi else fmt.tprintf("Buy %s at the Seeds stall.",supply)
    case .Collect: first=fmt.tprintf("Thu %s ở khu nuôi %s.",item,beast) if vi else fmt.tprintf("Collect %s at the %s enclosure.",item,beast)
    case .Feed: first=fmt.tprintf("Chọn %s dư để cho %s ăn.",supply,beast) if vi else fmt.tprintf("Equip spare %s to feed %s.",supply,beast)
    case .Await_Pen: first=fmt.tprintf("Chờ %s cho %s trong ngày.",beast,item) if vi else fmt.tprintf("Check the fed %s for %s after some daylight.",beast,item)
    case .Buy_Animal: first=fmt.tprintf("Mua %s để lấy %s.",beast,item) if vi else fmt.tprintf("Buy a %s to produce %s.",beast,item)
    case .Kitchen: first=fmt.tprintf("Làm %s tại bếp nông trại.",item) if vi else fmt.tprintf("Make %s in the farm kitchen.",item)
    case .Fetch_Ingredient:
        first=fmt.tprintf("Lấy %d %s từ rương trong nhà.",r.count,item) if vi else fmt.tprintf("Take %d %s from the farmhouse chest.",r.count,item)
    case .Compost:
        blend:=compost_recipe(r.blend).title
        if vi {
            name:="phân ủ ruộng" if r.blend==.Field_Mulch else "phân ủ vườn"
            return fmt.tprintf("Làm %d mẻ %s ở xưởng.",r.count,name),"Phím K: mở mục Ủ phân."
        }
        return fmt.tprintf("Make %d %s batch%s at the workshop.",r.count,blend,"" if r.count==1 else "es"),"Keyboard K opens Compost."
    case .Sell:
        first=fmt.tprintf("Bán %d %s dư ở Chợ.",r.count,item) if vi else fmt.tprintf("Sell %d spare %s at the Market.",r.count,item)
        sale:=m.sale
        if sale.unit>0 {
            if vi {
                second=fmt.tprintf("%d xu/món | Thu +%d | Còn thiếu %d",sale.unit,sale.gain,sale.remaining)
                if sale.bulk>0 {second=fmt.tprintf("%s | %s x%d",second,"Giữ RT: A" if pad else "Giữ Shift: Enter",sale.bulk)}
                if sale.single>0 {second=fmt.tprintf("%s | %s lẻ x%d",second,"A" if pad else "Enter",sale.single)}
            } else {
                second=fmt.tprintf("%d g each | +%d g | Short %d g",sale.unit,sale.gain,sale.remaining)
                if sale.bulk>0 {second=fmt.tprintf("%s | %s x%d",second,"Hold RT: A" if pad else "Hold Shift: Enter",sale.bulk)}
                if sale.single>0 {second=fmt.tprintf("%s | %s single x%d",second,"A" if pad else "Enter",sale.single)}
            }
        }
    }
    return
}

roadmap_artisan_vi :: proc(row:Quest_Artisan_Row)->string {
    switch row.status {
    case .Locked: return "Chưa mở"
    case .Full: return "Túi đầy"
    case .Held: return "Giữ hàng cho đơn"
    case .Ready: return "Có thể làm"
    case .Needs_Stock: return fmt.tprintf("Thiếu %d %s",row.short_count,chest_vi_item(row.short_item)) if row.short_item!=.None else "Thiếu nguyên liệu"
    }
    return ""
}

quest_roadmap_draw_need :: proc(g:^Game,n:Quest_Milestone_Need,x,y,w:f32) {
    if n.item==.None {return}
    fill:=Q_READY if n.short==0 else Q_PARCHMENT
    rl.DrawRectangleRounded({x,y,w,49},0.21,6,fill)
    field_draft_text(g.vi_ui,string(item_name(n.item)),chest_vi_item(n.item),x+12,y+4,w-24,15,Q_INK)
    en,more:=roadmap_need_copy(n,false)
    vi,vm:=roadmap_need_copy(n,true)
    field_draft_text(g.vi_ui,en,vi,x+12,y+22,w-24,13,Q_MUTED)
    field_draft_text(g.vi_ui,more,vm,x+12,y+34,w-24,12,Q_MUTED)
}

quest_draw_roadmap_levels :: proc(g:^Game,r:rl.Rectangle,x,w:f32) {
    field_draft_text(g.vi_ui,"FARM MILESTONES","MỐC NÔNG TRẠI",x+2,r.y+92,w-4,16,Q_MUTED)
    pens:=[4]string{"Duck pond","Dairy barn","Sheepfold","Apiary"}
    pens_vi:=[4]string{"Ao vịt","Chuồng bò","Chuồng cừu","Khu nuôi ong"}
    for i in 0..<len(TRADE_UPGRADES) {
        level:=i+1
        y:=r.y+115+f32(i)*49
        fill:=Q_READY if level<=g.level else Q_GOLD if level==g.level+1 else Q_PARCHMENT
        rl.DrawRectangleRounded({x,y,w,43},0.21,6,fill)
        field_draft_text(g.vi_ui,fmt.tprintf("L%d  %s",level,roadmap_level_name(level,false)),
            fmt.tprintf("Cấp %d  %s",level,roadmap_level_name(level,true)),x+11,y+6,w-22,15,Q_INK)
        state:=land_plan_level_copy(level,g.level,g.vi_ui)
        field_draft_text(g.vi_ui,fmt.tprintf("%d plots | %s | %s",plot_capacity(level),pens[i],state),
            fmt.tprintf("%d ô | %s | %s",plot_capacity(level),pens_vi[i],state),x+11,y+24,w-22,14,Q_INK)
    }
}

quest_draw_roadmap :: proc(g:^Game,r:rl.Rectangle) {
    m:=quest_milestone(g)
    vi,pad:=g.vi_ui,pad_hint_ready()
    x,w:=r.x+24,(r.width-65)*0.51
    right_x,right_w:=x+w+17,r.width-w-65
    ink:=Q_INK
    route_fill,route_ink:=Q_DARK,Q_CREAM
    if g.high_contrast {route_fill,route_ink=SCENERY_HC_INK,SCENERY_HC_WHITE}
    field_draft_text(vi,"Farm roadmap","Lộ trình nông trại",x,r.y+21,r.width-192,30,ink)
    field_draft_text(vi,"Expansion goals are separate from today's chores.",
        "Mục tiêu mở rộng tách riêng việc hôm nay.",x,r.y+57,r.width-50,16,Q_MUTED)
    quest_draw_roadmap_levels(g,r,right_x,right_w)
    quest_draw_artisan_progress(g,r,right_x,right_w)
    if m.next_level==0 {
        field_draft_text(vi,"All four expansions are unlocked.","Đã mở cả bốn phần đất.",x,r.y+121,w,21,ink)
    } else {
        field_draft_text(vi,"NEXT LEVEL","CẤP TIẾP THEO",x,r.y+92,w,16,Q_MUTED)
        field_draft_text(vi,fmt.tprintf("L%d  %s",m.next_level,roadmap_level_name(m.next_level,false)),
            fmt.tprintf("Cấp %d  %s",m.next_level,roadmap_level_name(m.next_level,true)),x,r.y+120,w,24,ink)
        field_draft_text(vi,fmt.tprintf("%d / %d coins | %d missing",g.coins,m.quote,m.coins_missing),
            fmt.tprintf("%d / %d xu | Thiếu %d",g.coins,m.quote,m.coins_missing),x,r.y+158,w,16,ink)
        for need,i in m.needs {
            quest_roadmap_draw_need(g,need,x,r.y+201+f32(i)*53,w)
        }
        y:=r.y+414
        rl.DrawRectangleRounded({x,y,r.width-48,51},0.23,6,route_fill)
        pin:=quest_roadmap_route_rect(r)
        en,money:=roadmap_route_copy(m,pad,false)
        vn,vnd:=roadmap_route_copy(m,pad,true)
        field_draft_text(vi,en,vn,x+13,y+(15 if money=="" && vnd=="" else 5),pin.x-x-23,15,route_ink)
        if money!="" || vnd!="" {field_draft_text(vi,money,vnd,x+13,y+27,pin.x-x-23,14,route_ink)}
        map_button(g,pin,"Pin route","Ghim đường",m.route.pin!=.None)
    }
    en:="A: pin route | L3: back | B: close" if pad else "Enter: pin route | R: back | Esc: close"
    vn:="A: ghim đường | L3: quay lại | B: đóng" if pad else "Enter: ghim đường | R: quay lại | Esc: đóng"
    if m.next_level==0 {
        en="L3: back | B: close" if pad else "R: back | Esc: close"
        vn="L3: quay lại | B: đóng" if pad else "R: quay lại | Esc: đóng"
    }
    field_draft_text(vi,en,vn,x,r.y+492,r.width-180,15,Q_MUTED)
}
