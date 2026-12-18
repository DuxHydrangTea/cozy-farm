package cozy_farm_runtime

import "core:fmt"
import "core:strings"
import rl "vendor:raylib"

order_rect :: proc()->rl.Rectangle {
    return {f32(rl.GetScreenWidth()-790)*0.5,f32(rl.GetScreenHeight()-504)*0.5,790,504}
}
order_button :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+35,r.y+331,366,46}
}

order_update :: proc(s:^Session) {
    g:=&s.game
    r:=order_rect()
    click:=frame_mouse_pressed(.LEFT)
    pointer:=rl.GetMousePosition()
    if !s.order_breakfast && !s.order_specialty && (rl.IsKeyPressed(.T) || pad_press(.LEFT_THUMB) ||
        (click && rl.CheckCollisionPointRec(pointer,courier_mix_rect(r)))) {
        courier_mix_toggle(s)
        return
    }
    left,right:=ui_left(),ui_right()
    switch_click:=click && rl.CheckCollisionPointRec(pointer,order_switch_rect(r))
    if left || right || switch_click {
        delta:=int(right)-int(left)
        if switch_click {delta=1}
        if delta!=0 {order_step_selection(s,delta)}
        return
    }
    hit:=click && rl.CheckCollisionPointRec(pointer,order_button(r))
    if !ui_accept() && !hit {return}
    if s.order_specialty {specialty_accept(s);return}
    if s.order_breakfast {breakfast_accept(s);return}
    offer:=order_offer(g)
    if !courier_payment_ready(courier_payment(g,offer.reward,offer.status,s.order_pay_mix)) || !order_at_market(g) {s.order_armed=false;return}
    if !s.order_armed {s.order_armed=true;return}
    s.order_armed=false
    before:=log_probe(g)
    if order_turn_in(g,s.order_pay_mix) {
        log_change(s,before,.Quest)
        log_courier_delivery(s,offer)
    }
}

Order_VI_Copy :: struct {
    heading,subtitle,goods,recipient,note,condition,location,action,footer:string,
}

order_vi_note :: proc(recipient:string)->string {
    switch recipient {
    case "Cora": return "Đơn cho tiệm bánh. Khi tiện, mang hàng tới chợ."
    case "Rowan": return "Đơn cho chuyến đi của tôi. Gửi hàng ở quầy chợ nhé."
    case "Nessa": return "Đơn cho cửa hàng tôi. Hẹn giao ở quầy chợ."
    case "Bram": return "Đơn cho quán trọ. Xin giao tại quầy chợ."
    case "Ivy": return "Đơn cho vườn của tôi. Có thưởng, giao ở quầy chợ."
    case "Ellis": return "Đơn nhập hàng cho quầy tôi. Mang hàng tới chợ nhé."
    }
    return fmt.tprintf("Đơn có thưởng bắt đầu từ ngày %d.",ORDER_OPEN_DAY)
}

order_vi_copy :: proc(g:^Game,offer:Order_Offer,recipient:cstring,armed:bool)->Order_VI_Copy {
    near:=order_at_market(g)
    enabled:=offer.status==.Ready && near
    name:=""
    if recipient!=nil {name=string(recipient)}
    copy:=Order_VI_Copy{
        heading="ĐƠN GIAO HÀNG",
        subtitle="Mỗi ngày tối đa một đơn có thưởng, không bắt buộc",
        goods="Hôm nay không có đơn cho nông trại này",
        note=order_vi_note(name),
        condition="Xem đơn không làm mất hàng.",
        location="Đến quầy Harvest Market trong thị trấn để giao.",
        action="Chưa thể giao ở đây hoặc lúc này",
    }
    if offer.item!=.None {
        copy.goods=fmt.tprintf("Cần: %d %s  |  Thưởng: %d xu",offer.amount,chest_vi_item(offer.item),offer.reward)
        if len(name)>0 {copy.recipient=fmt.tprintf("Người nhận: %s",name)}
    } else if g.day>=ORDER_OPEN_DAY {
        copy.note="Hãy xem lại bảng khi có đơn phù hợp."
    }
    if offer.required_level>g.level {
        copy.condition=fmt.tprintf("Nông sản hôm nay mở ở cấp nông trại %d.",offer.required_level)
    }
    #partial switch offer.status {
    case .Claimed: copy.condition="Đã giao hôm nay. Ngày mai hãy xem lại bảng."
    case .Missing_Stock,.Pouch_Full,.Ready: copy.condition=courier_conditions(g,offer,courier_plan(g,offer),true)
    }
    if near {copy.location="Bạn đang ở cạnh quầy Harvest Market trong thị trấn."}
    if enabled {copy.action="Enter / A lần nữa: xác nhận giao" if armed else "Enter / A: xem lại đơn"}
    save_rule:="Chơi thử: không lưu" if g.demo_mode else "F5: lưu"
    copy.footer=fmt.tprintf("G / Esc / B: đóng  |  %s  |  LB+Y: mở  |  Có thể nhấp nút",save_rule)
    return copy
}

order_vi_layout_size :: proc(text:string,size,width:i32)->i32 {
    fit:=size
    for fit>13 && vi_width(text,fit)>width {fit-=1}
    return fit
}

order_vi_caption :: proc(text:string,x,y,size,width:i32,ink:rl.Color) {
    fit:=order_vi_layout_size(text,size,width)
    vi_draw(text,x,y-(fit*39+99)/100-2,fit,ink)
}

order_palette :: proc(contrast:bool)->(paper,ink,deep,soft:rl.Color) {
    if contrast {return SCENERY_HC_WHITE,SCENERY_HC_INK,SCENERY_HC_INK,rl.Color{222,227,222,255}}
    return BAG_CREAM,BAG_INK,BAG_DEEP,BAG_SOFT
}

order_draw_vi :: proc(s:^Session,r:rl.Rectangle,offer:Order_Offer,recipient:cstring,pay:Courier_Payment) {
    g:=&s.game
    paper,ink,deep,soft:=order_palette(g.high_contrast)
    x,y:=i32(r.x),i32(r.y)
    copy:=order_vi_copy(g,offer,recipient,s.order_armed)
    if pay.bag_full {copy.condition="Cần chỗ đựng thêm 2 phân.";copy.action="Chưa thể giao"}
    order_vi_caption(copy.heading,x+113,y+35,26,630,paper)
    order_vi_caption(copy.subtitle,x+114,y+72,18,630,paper)
    x_label:=f32(x+35)
    shift:=item_icon_caption_offset(offer.item,x_label,f32(y+139),vi_width(copy.goods,24),425)
    order_vi_caption(copy.goods,i32(x_label+shift),y+133,24,425-i32(shift),ink)
    order_vi_caption(copy.recipient,x+36,y+169,18,698,deep)
    order_vi_caption(copy.note,x+36,y+197,17,698,ink)
    rl.DrawRectangleRounded({r.x+32,r.y+233,722,76},0.13,10,soft)
    order_vi_caption(copy.condition,x+50,y+248,17,683,ink)
    order_vi_caption(copy.location,x+50,y+277,17,683,deep)
    enabled:=courier_payment_ready(pay) && order_at_market(g)
    rl.DrawRectangleRounded(order_button(r),0.25,8,deep if enabled else soft)
    order_vi_caption(copy.action,x+51,y+345,17,333,paper if enabled else ink)
    value,tomorrow:=courier_planning_copy(g,offer,true)
    order_vi_caption(value,x+36,y+395,16,716,ink)
    order_vi_caption(tomorrow,x+36,y+423,16,716,deep)
    order_draw_cofit(g,r,ink,deep)
    order_vi_caption(copy.footer,x+36,y+484,13,716,deep)
}

order_draw :: proc(s:^Session) {
    g:=&s.game
    paper,ink,deep,soft:=order_palette(g.high_contrast)
    r:=order_rect()
    x,y:=i32(r.x),i32(r.y)
    offer:=order_offer(g)
    pay:=courier_payment(g,offer.reward,offer.status,s.order_pay_mix)
    offer.reward,offer.status=pay.coins,pay.status
    recipient,note:=order_lore(g)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,172})
    rl.DrawRectangleRounded(r,0.055,12,paper)
    rl.DrawRectangleRounded({r.x+23,r.y+21,744,87},0.19,12,deep)
    order_draw_stamp(r.x+66,r.y+64,52,g.order_claim_day>=g.day,g.high_contrast)
    panel_pin_draw(s,r)
    order_draw_switch(s,r,paper,deep)
    if !s.order_breakfast && !s.order_specialty {courier_mix_draw(s,r,paper,deep)}
    if s.order_specialty {order_draw_specialty(s,r,specialty_parcel(g),paper,ink,deep,soft);return}
    if s.order_breakfast {order_draw_breakfast(s,r,breakfast_parcel(g),paper,ink,deep,soft);return}
    if g.vi_ui {order_draw_vi(s,r,offer,recipient,pay);return}
    rl.DrawText("COURIER ORDERS",x+113,y+35,26,paper)
    rl.DrawText("One optional paid delivery per day",x+114,y+72,18,paper)
    title:cstring="No order available for this farm today"
    if offer.item!=.None {title=fmt.ctprintf("%d x %s  |  %d coins total",offer.amount,item_name(offer.item),offer.reward)}
    x_label:=r.x+35
    shift:=item_icon_caption_offset(offer.item,x_label,r.y+137,rl.MeasureText(title,24),425)
    trade_fit_text(title,x_label+shift,r.y+133,425-i32(shift),24,ink)
    if recipient!=nil && len(recipient)>0 {rl.DrawText(fmt.ctprintf("To: %s",recipient),x+36,y+169,18,deep)}
    rl.DrawText(note,x+36,y+197,17,ink)
    rl.DrawRectangleRounded({r.x+32,r.y+233,722,76},0.13,10,soft)
    condition:cstring="Requests start on day 2; unavailable items do not cost you anything."
    if offer.required_level>g.level {condition=fmt.ctprintf("Today's crop becomes available at farm level %d.",offer.required_level)}
    #partial switch offer.status {
    case .Claimed: condition="Delivered for today. Next request arrives tomorrow."
    case .Missing_Stock,.Pouch_Full,.Ready:
        condition=fmt.ctprintf("%s",courier_conditions(g,offer,courier_plan(g,offer),false))
    }
    if pay.bag_full {condition="Make room for 2 fertilizer."}
    rl.DrawText(condition,x+50,y+248,17,ink)
    location_hint:cstring="Turn in by the Harvest Market counter in Town."
    if order_at_market(g) {location_hint="You are at the Harvest Market counter."}
    rl.DrawText(location_hint,x+50,y+277,17,deep)
    enabled:=courier_payment_ready(pay) && order_at_market(g)
    rl.DrawRectangleRounded(order_button(r),0.25,8,deep if enabled else soft)
    call:cstring="Enter / A: review hand-in"
    if s.order_armed {call="Enter / A again: confirm delivery"}
    if !enabled {call="Hand-in unavailable here or now"}
    rl.DrawText(call,x+51,y+345,17,paper if enabled else ink)
    value,tomorrow:=courier_planning_copy(g,offer,false)
    rl.DrawText(fmt.ctprintf("%s",value),x+36,y+395,16,ink)
    rl.DrawText(fmt.ctprintf("%s",tomorrow),x+36,y+423,16,deep)
    footer:cstring="G or Esc/B: close  |  F5 saves  |  LB+Y from world opens"
    if g.demo_mode {footer="G or Esc/B: close  |  Demo: no saving  |  LB+Y from world opens"}
    order_draw_cofit(g,r,ink,deep)
    rl.DrawText(footer,x+36,y+480,13,deep)
}

order_draw_cofit :: proc(g:^Game,r:rl.Rectangle,ink,deep:rl.Color) {
    c:=delivery_cofit(g)
    bag,coins:=delivery_cofit_copy(c,false)
    bag_vi,coins_vi:=delivery_cofit_copy(c,true)
    field_draft_text(g.vi_ui,bag,bag_vi,r.x+36,r.y+444,716,14,ink)
    field_draft_text(g.vi_ui,coins,coins_vi,r.x+36,r.y+463,716,13,deep)
}

order_vi_copy_fits :: proc(copy:Order_VI_Copy)->bool {
    lines:=[9]string{copy.heading,copy.subtitle,copy.goods,copy.recipient,copy.note,
        copy.condition,copy.location,copy.action,copy.footer}
    sizes:=[9]i32{26,18,24,18,17,17,17,17,17}
    widths:=[9]i32{630,630,704,698,698,683,683,333,716}
    for line,i in lines {
        fit:=order_vi_layout_size(line,sizes[i],widths[i])
        if !vi_supported(line) || vi_width(line,fit)>widths[i] {return false}
    }
    return true
}

test_locale_orders :: proc() {
    g:=practice_town_setup()
    g.day=ORDER_OPEN_DAY
    offer:=order_offer(&g)
    recipient,_:=order_lore(&g)
    before:=g
    review:=order_vi_copy(&g,offer,recipient,false)
    confirm:=order_vi_copy(&g,offer,recipient,true)
    test_require(offer.status==.Ready && strings.contains(review.goods,fmt.tprintf("Thưởng: %d xu",offer.reward)) &&
        strings.contains(review.condition,fmt.tprintf("%d/%d",offer.stock,offer.amount)) &&
        review.action=="Enter / A: xem lại đơn" && confirm.action=="Enter / A lần nữa: xác nhận giao" &&
        g.inv==before.inv && g.stash==before.stash && g.coins==before.coins && g.order_claim_day==before.order_claim_day &&
        g.save_token==before.save_token,
        "Vietnamese Courier review/confirmation preserve exact offer data and do not deliver")
    g.player=GATE_TOWN
    remote:=order_vi_copy(&g,offer,recipient,true)
    test_require(remote.action=="Chưa thể giao ở đây hoặc lúc này" &&
        strings.contains(remote.location,"Harvest Market") && strings.contains(remote.location,"thị trấn") &&
        strings.contains(remote.footer,"không lưu") && !strings.contains(remote.footer,"F5"),
        "Vietnamese Courier remote and demo prompts show location and temporary progress")

    fit:=order_vi_copy_fits(review) && order_vi_copy_fits(confirm) && order_vi_copy_fits(remote)
    g.demo_mode=false
    for lore in COURIER_LORE {
        for status in Order_Status {
            variant:=Order_Offer{item=.Snow_Turnip,amount=4,reward=159,stock=INV_LIMIT,
                required_level=4,status=status}
            fit=fit && order_vi_copy_fits(order_vi_copy(&g,variant,lore.recipient,true))
        }
    }
    fit=fit && order_vi_copy_fits(order_vi_copy(&g,{},nil,false))
    test_require(fit,"Vietnamese Courier captions and all outcomes use supported glyphs and fit the board")
}

test_orders_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.day=2;g.level=0;g.inv[.Wheat]=12
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.G)
    test_require(s.game.panel==.Orders,"G opens the Courier Orders board")
    qa_press_key(&s,.ENTER)
    test_require(!s.order_armed && s.game.order_claim_day==0,"farm cannot hand over order goods")
    qa_press_key(&s,.G)
    s.game.area=.Town
    p:=STALL_POS
    s.game.player=p[3]+{0,62}
    s.camera=fit_camera(s.game.player,s.game.player,1)
    qa_press_key(&s,.G)
    offer:=order_offer(&s.game)
    test_require(s.game.panel==.Orders && offer.status==.Ready && order_at_market(&s.game),"near market, stocked order is ready")
    before:=s.game
    qa_press_key(&s,.ENTER)
    test_require(s.order_armed && s.game.inv==before.inv && s.game.coins==before.coins,"first accept reviews but does not spend")
    qa_press_key(&s,.ENTER)
    test_require(s.game.order_claim_day==2 && !s.order_armed,"second accept stamps current day")
    test_require(s.game.inv[offer.item]==before.inv[offer.item]-offer.amount && s.game.coins==before.coins+offer.reward,"handoff exchanges the exact advertised values")
    qa_press_key(&s,.ENTER)
    test_require(!s.order_armed && order_offer(&s.game).status==.Claimed,"same day cannot claim twice")
    test_require(profile_entry_status(SAVE_FILE,false)==.Missing,"courier board never automatically saves")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.None,"Escape closes order board")
    test_breakfast_ui()
    test_specialty_ui()
    test_courier_mixed_ui()
    fmt.println("QA_TEST_PASS")
}

capture_orders :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.day=2;g.area=.Town;g.clock=177;g.inv[.Wheat]=14
    pos:=STALL_POS
    g.player=pos[3]+{0,62}
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3}
    s.game.panel=.Orders
    qa_render_panel(&s,"qa-orders-ready.png")
    s.order_armed=true
    s.game.high_contrast=true;s.game.demo_mode=true;s.game.vi_ui=true
    qa_render_panel(&s,"qa-orders-confirm.png")
    s.order_armed=false
    s.game.high_contrast=false;s.game.demo_mode=false;s.game.vi_ui=false
    s.game.order_claim_day=g.day
    qa_render_panel(&s,"qa-orders-claimed.png")
}
