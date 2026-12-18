package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

@(rodata) NPC_CONVERSATION_ROLES_VI := [2]string{"Vườn rau nhà bếp","Người chăm vật nuôi"}

neighbor_active_detail_vi :: proc(g:^Game,q:Quest_Record)->string {
    deadline:=quest_playable_deadline(q)
    due:="Ngày cuối" if g.day==LAST_PLAYABLE_DAY && g.day==deadline else
        "Hạn tối nay" if g.day==deadline else fmt.tprintf("Hạn ngày %d",deadline)
    switch quest_delivery_status(g,q) {
    case .Ready: return fmt.tprintf("Có thể giao  |  %s",due)
    case .Pouch_Full: return fmt.tprintf("Cần chỗ cho %d vàng  |  %s",q.reward-(Q_COINS_MAX-g.coins),due)
    case .Bag_Short: return fmt.tprintf("Thiếu %d (%d/%d trong túi)  |  %s",q.qty-g.inv[q.item],g.inv[q.item],q.qty,due)
    case .Expired: return "Đã quá hạn"
    case .Unavailable: return "Không thể giao đơn này"
    }
    return ""
}

neighbor_request_detail_vi :: proc(g:^Game,q:Quest_Record)->string {
    switch q.status {
    case .Empty: return "Hôm nay không có đơn"
    case .Offered:
        if deadline:=quest_offer_deadline(g,q); deadline>0 {return fmt.tprintf("Có đơn  |  Nếu nhận: hạn ngày %d",deadline)}
        if g.day==LAST_PLAYABLE_DAY {return "Ngày cuối: không nhận đơn mới"}
        return "Không còn đơn này"
    case .Active: return neighbor_active_detail_vi(g,q)
    case .Complete: return "Đã giao"
    case .Expired: return "Đã hết hạn"
    }
    return "Không còn đơn này"
}

neighbor_request_summary_vi :: proc(q:Quest_Record)->string {
    return fmt.tprintf("%d x %s  |  %d vàng",q.qty,chest_vi_item(q.item),q.reward)
}

neighbor_draw_button_vi :: proc(r:rl.Rectangle,label:string,enabled:=true) {
    quest_button(r,"",enabled)
    ink:=Q_INK if enabled else Q_MUTED
    vi_draw(label,i32(r.x)+(i32(r.width)-vi_width(label,16))/2,i32(r.y)+(i32(r.height)-16)/2-3,16,ink)
}

neighbor_draw_request_vi :: proc(g:^Game,r:rl.Rectangle,q:Quest_Record,slot:int,ready:bool) {
    y:=i32(r.y)+120+i32(slot)*94
    x:=i32(r.x)+36
    if q.status==.Empty {
        vi_draw(neighbor_request_detail_vi(g,q),x,y+17,20,Q_MUTED)
        return
    }
    detail_color:=Q_MUTED
    if q.status==.Active {detail_color=Q_DARK if ready else Q_RED}
    vi_draw(neighbor_request_summary_vi(q),x,y+10,20,Q_INK)
    vi_draw(neighbor_request_detail_vi(g,q),x,y+38,15,detail_color)
    if q.status==.Active {neighbor_draw_button_vi(quest_button_rect(r,slot),"Giao đơn",ready)}
    else if quest_offer_deadline(g,q)>0 {neighbor_draw_button_vi(quest_button_rect(r,slot),"Nhận đơn")}
}

test_neighbor_request_vi :: proc() {
    g:=new_game()
    g.area=.Town
    q:=Quest_Record{status=.Offered,item=.Wheat,qty=2,reward=30,offer_day=g.day}
    test_require(neighbor_request_summary_vi(q)=="2 x Lúa mì  |  30 vàng" &&
        neighbor_request_detail_vi(&g,q)=="Có đơn  |  Nếu nhận: hạn ngày 2",
        "VN request shows exact item, gold and acceptance deadline")
    q.status,q.deadline=.Active,g.day
    g.inv[.Wheat]=1
    test_require(neighbor_request_detail_vi(&g,q)=="Thiếu 1 (1/2 trong túi)  |  Hạn tối nay",
        "VN request does not advertise delivery with missing items")
    g.inv[.Wheat]=2;g.coins=Q_COINS_MAX-12
    test_require(neighbor_request_detail_vi(&g,q)=="Cần chỗ cho 18 vàng  |  Hạn tối nay",
        "VN request uses real coin-capacity shortfall")
    g.day=LAST_PLAYABLE_DAY;q.deadline=g.day;g.coins=0
    before:=g
    test_require(neighbor_request_detail_vi(&g,q)=="Có thể giao  |  Ngày cuối" && g==before,
        "VN final-day active request remains deliverable without changing the game")
    q.status,q.offer_day=.Offered,g.day
    test_require(neighbor_request_detail_vi(&g,q)=="Ngày cuối: không nhận đơn mới",
        "VN final-day offer cannot create a new request")
    q.status=.Complete
    test_require(neighbor_request_detail_vi(&g,q)=="Đã giao","VN completed request is explicit")
    q.status=.Expired
    test_require(neighbor_request_detail_vi(&g,q)=="Đã hết hạn","VN expired request is explicit")
    test_require(neighbor_request_detail_vi(&g,{})=="Hôm nay không có đơn","VN empty request is explicit")
    // At 960x600 the panel is 760 wide: copy starts x=36, button x=590.
    copy_max:i32=554
    fit:=true
    for npc in 0..<len(QUEST_NPCS) {
        label:=NPC_CONVERSATION_ROLES_VI[npc]
        fit=fit && vi_supported(label) && vi_width(label,16)<copy_max
        for part in Neighbor_Daypart {
            line:=NEIGHBOR_GREETING[npc][part].vi
            fit=fit && vi_supported(line) && vi_width(line,18)<712
        }
    }
    q.status,q.item,q.qty,q.reward=.Active,.Wool_Cake,INV_LIMIT,Q_COINS_MAX
    summary,detail:=neighbor_request_summary_vi(q),neighbor_request_detail_vi(&g,q)
    fit=fit && vi_supported(summary) && vi_supported(detail) &&
        vi_width(summary,20)<copy_max && vi_width(detail,15)<copy_max &&
        vi_width("Giao đơn",16)<132 && vi_width("Nhận đơn",16)<132
    test_require(fit,"VN accent glyphs and copy fit the original 960x600 button and text columns")
}
