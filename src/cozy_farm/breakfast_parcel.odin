package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

BREAKFAST_PARCEL_LEVEL :: 2

Breakfast_Parcel :: struct {status:Order_Status, bread,milk,value,reward:int}

breakfast_parcel :: proc(g:^Game)->(p:Breakfast_Parcel) {
    if g==nil || !playable_day(g.day) || g.day<ORDER_OPEN_DAY || g.level<BREAKFAST_PARCEL_LEVEL {return}
    p.bread,p.milk=g.inv[.Bread],g.inv[.Milk]
    p.value=market_quote(.Bread,g.day)+market_quote(.Milk,g.day)
    p.reward=p.value+(p.value+9)/10
    if g.order_claim_day>=g.day {p.status=.Claimed}
    else if !has(g,.Bread,1) || !has(g,.Milk,1) {p.status=.Missing_Stock}
    else if g.coins<0 || g.coins>TRADE_COIN_LIMIT-p.reward {p.status=.Pouch_Full}
    else {p.status=.Ready}
    return
}

breakfast_turn_in :: proc(g:^Game)->bool {
    p:=breakfast_parcel(g)
    if p.status!=.Ready || !order_at_market(g) {return false}
    // Both separate input stacks and the whole payout have passed validation.
    _=spend(g,.Bread,1)
    _=spend(g,.Milk,1)
    g.coins+=p.reward
    g.order_claim_day=g.day
    tell(g,"Breakfast basket delivered.")
    return true
}

order_select_other :: proc(s:^Session) {order_step_selection(s,1)}

breakfast_accept :: proc(s:^Session) {
    g:=&s.game
    if !s.order_breakfast || breakfast_parcel(g).status!=.Ready || !order_at_market(g) {
        s.order_armed=false
        return
    }
    if !s.order_armed {s.order_armed=true;return}
    s.order_armed=false
    before:=log_probe(g)
    if breakfast_turn_in(g) {
        log_change(s,before,.Quest)
        // Empty item represents a multi-item parcel: actual item deltas get their own lines.
        log_courier_delivery(s,{amount=2})
    }
}

order_switch_rect :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+419,r.y+331,335,46}}

order_draw_switch :: proc(s:^Session,r:rl.Rectangle,paper,deep:rl.Color) {
    b:=order_switch_rect(r)
    rl.DrawRectangleRounded(b,0.25,8,deep)
    en:="Left/Right or click: breakfast basket"
    vi:="Trái/phải hoặc bấm: giỏ bữa sáng"
    if s.game.level>=SPECIALTY_ORDER_LEVEL {
        pick:=order_pick_index(s)
        next:=(pick+1)%3
        options_en:=[3]string{"crop","breakfast","specialty"}
        options_vi:=[3]string{"nông sản","bữa sáng","đặc sản"}
        en=fmt.tprintf("Offer %d/3 | Next: %s",pick+1,options_en[next])
        vi=fmt.tprintf("Đơn %d/3 | Tiếp: %s",pick+1,options_vi[next])
    } else if s.order_breakfast {
        en="Left/Right or click: daily crop"
        vi="Trái/phải hoặc bấm: đơn nông sản"
    }
    field_draft_text(s.game.vi_ui,en,vi,b.x+13,b.y+14,b.width-26,16,paper)
}

breakfast_condition :: proc(g:^Game,p:Breakfast_Parcel,vi:bool)->string {
    switch p.status {
    case .Unavailable: return "Cần nông trại cấp 2, từ ngày 2." if vi else "Requires farm level 2, from day 2."
    case .Claimed: return "Hôm nay đã giao một đơn; ngày mai có thể giao tiếp." if vi else "One delivery already completed today; check again tomorrow."
    case .Missing_Stock:
        return fmt.tprintf("Trong túi: bánh mì %d/1, sữa %d/1.",min(p.bread,1),min(p.milk,1)) if vi else
            fmt.tprintf("In your bag: bread %d/1, milk %d/1.",min(p.bread,1),min(p.milk,1))
    case .Pouch_Full:
        short:=p.reward-(TRADE_COIN_LIMIT-g.coins)
        return fmt.tprintf("Cần chỗ để nhận thêm %d xu.",short) if vi else fmt.tprintf("Make room for %d more coins.",short)
    case .Ready: return "Đủ cả hai món trong túi." if vi else "Both items are ready in your bag."
    case .Too_Far: return "Giao tại quầy Harvest Market." if vi else "Deliver at the Harvest Market."
    }
    return ""
}

Breakfast_Sharing_Copy :: struct {subtitle,choice,slot:string}

breakfast_sharing_copy :: proc(vi:bool)->Breakfast_Sharing_Copy {
    if vi {return {
        "Mỗi ngày chỉ giao một đơn có thưởng",
        "Không bắt buộc. Chọn một trong các đơn đang mở.",
        "Giao giỏ sẽ dùng lượt chung của các đơn hôm nay.",
    }}
    return {
        "One shared paid delivery per day",
        "Optional. Choose one of today's available offers.",
        "This basket uses the shared daily delivery slot.",
    }
}

order_draw_breakfast :: proc(s:^Session,r:rl.Rectangle,p:Breakfast_Parcel,paper,ink,deep,soft:rl.Color) {
    g:=&s.game
    en_copy,vi_copy:=breakfast_sharing_copy(false),breakfast_sharing_copy(true)
    field_draft_text(g.vi_ui,"COURIER ORDERS","ĐƠN GIAO HÀNG",r.x+113,r.y+36,590,25,paper)
    field_draft_text(g.vi_ui,en_copy.subtitle,vi_copy.subtitle,r.x+114,r.y+72,620,18,paper)
    en_title:="Breakfast basket: 1 bread + 1 milk"
    vi_title:="Giỏ bữa sáng: 1 bánh mì + 1 sữa"
    field_draft_text(g.vi_ui,en_title,vi_title,r.x+35,r.y+133,705,23,ink)
    // Only milk is a verified icon. Keep the entire two-item caption in its
    // original place, with a trailing milk image if there is enough room.
    width:=vi_width(vi_title,23) if g.vi_ui else rl.MeasureText(fmt.ctprintf("%s",en_title),23)
    if width+24<=705 {_=item_icon_draw(.Milk,r.x+43+f32(width),r.y+139)}
    if p.reward>0 {
        field_draft_text(g.vi_ui,fmt.tprintf("Earn %d coins | Selling separately: %d",p.reward,p.value),
            fmt.tprintf("Nhận %d xu | Bán riêng: %d xu",p.reward,p.value),r.x+37,r.y+168,700,18,ink)
    }
    field_draft_text(g.vi_ui,en_copy.choice,vi_copy.choice,r.x+37,r.y+197,700,16,deep)
    rl.DrawRectangleRounded({r.x+32,r.y+233,722,76},0.13,10,soft)
    status:=breakfast_condition(g,p,g.vi_ui)
    field_draft_text(g.vi_ui,status,status,r.x+50,r.y+247,680,17,ink)
    field_draft_text(g.vi_ui,"Deliver at the Harvest Market counter in Shop Town.", "Giao tại quầy Harvest Market trong thị trấn.",
        r.x+50,r.y+277,680,17,deep)
    enabled:=p.status==.Ready && order_at_market(g)
    b:=order_button(r)
    rl.DrawRectangleRounded(b,0.25,8,deep if enabled else soft)
    en,vi:="Hand-in unavailable here or now","Chưa thể giao ở đây hoặc lúc này"
    if enabled {
        en,vi="Enter / A: review basket","Enter / A: xem lại giỏ"
        if s.order_armed {en,vi="Enter / A again: confirm basket","Enter / A lần nữa: xác nhận giao"}
    }
    field_draft_text(g.vi_ui,en,vi,b.x+14,b.y+14,b.width-28,16,paper if enabled else ink)
    field_draft_text(g.vi_ui,en_copy.slot,vi_copy.slot,r.x+36,r.y+412,715,16,deep)
    field_draft_text(g.vi_ui,"G or Esc/B: close","G hoặc Esc/B: đóng",r.x+36,r.y+480,715,14,deep)
}

test_breakfast_sharing_copy :: proc() {
    en,vi:=breakfast_sharing_copy(false),breakfast_sharing_copy(true)
    test_require(en.subtitle=="One shared paid delivery per day" &&
        vi.subtitle=="Mỗi ngày chỉ giao một đơn có thưởng" &&
        vi_supported(vi.subtitle) && vi_supported(vi.choice) && vi_supported(vi.slot) &&
        vi_width(vi.subtitle,18)<=620 && vi_width(vi.choice,16)<=700 && vi_width(vi.slot,16)<=715,
        "Breakfast sharing copy fits and promises one shared claim, not two offers")
    g:=new_game();g.day=ORDER_OPEN_DAY;g.area=.Town;g.player=STALL_POS[3]+{0,62}
    g.inv[.Bread]=2;g.inv[.Milk]=2;g.inv[.Wheat]=12;g.inv[.Moon_Preserve]=2;g.inv[.Wool]=2
    levels:=[3]int{1,BREAKFAST_PARCEL_LEVEL,SPECIALTY_ORDER_LEVEL}
    for level in levels {
        s:=Session{game=g,order_armed=true,order_pay_mix=true}
        s.game.level=level
        order_step_selection(&s,1)
        valid:=order_pick_index(&s)==1 && !s.order_armed && !s.order_pay_mix &&
            (breakfast_parcel(&s.game).status==.Ready)==(level>=BREAKFAST_PARCEL_LEVEL)
        order_step_selection(&s,1)
        valid=valid && order_pick_index(&s)==(2 if level==SPECIALTY_ORDER_LEVEL else 0)
        if level==SPECIALTY_ORDER_LEVEL {order_step_selection(&s,1)}
        test_require(valid && order_pick_index(&s)==0 && s.game.order_claim_day==0,
            "Breakfast sharing wording keeps the real two-or-three-tab route and locked preview")
        if level==SPECIALTY_ORDER_LEVEL {
            order_step_selection(&s,1)
            breakfast_accept(&s);breakfast_accept(&s)
            test_require(s.game.order_claim_day==s.game.day && s.game.inv[.Bread]==1 && s.game.inv[.Milk]==1 &&
                order_offer(&s.game).status==.Claimed && specialty_parcel(&s.game).status==.Claimed &&
                !order_turn_in(&s.game) && !specialty_turn_in(&s.game),
                "Breakfast once at level four consumes the real shared slot for both other offers")
        }
    }
}

test_breakfast_parcel :: proc() {
    test_breakfast_sharing_copy()
    g:=new_game()
    g.day=ORDER_OPEN_DAY;g.area=.Town;g.player=STALL_POS[3]+{0,62}
    g.level=BREAKFAST_PARCEL_LEVEL-1;g.inv[.Bread]=2;g.inv[.Wheat]=8
    test_require(breakfast_parcel(&g).status==.Unavailable && !breakfast_turn_in(&g),
        "breakfast parcel requires the existing level-two dairy milestone")
    g.level+=1;g.stash[.Milk]=5
    before:=g
    test_require(breakfast_parcel(&g).status==.Missing_Stock && !breakfast_turn_in(&g) && g==before,
        "missing one breakfast item never consumes the other or borrows from the chest")
    g.inv[.Milk]=2
    quote:=sell_price(&g,.Bread)+sell_price(&g,.Milk)
    reward:=(quote*11+9)/10
    g.coins=TRADE_COIN_LIMIT-reward+1
    before=g
    test_require(breakfast_parcel(&g).status==.Pouch_Full && !breakfast_turn_in(&g) && g==before,
        "near-full wallet declines the entire breakfast parcel")
    g.coins-=1
    s:=Session{game=g,order_armed=true}
    order_select_other(&s)
    test_require(s.order_breakfast && !s.order_armed,"selecting breakfast cancels a pending crop review")
    before=s.game
    breakfast_accept(&s)
    test_require(s.order_armed && s.game==before && s.journey.count==0,"first breakfast confirmation only reviews")
    order_select_other(&s)
    test_require(!s.order_armed && !s.order_breakfast,"returning to crops invalidates pending breakfast confirmation")
    order_select_other(&s)
    breakfast_accept(&s)
    breakfast_accept(&s)
    breakfast_accept(&s)
    won:=s.game
    summary:=journal_day_summary(&s.journey,g.day)
    test_require(won.inv[.Bread]==1 && won.inv[.Milk]==1 && won.inv[.Wheat]==8 &&
        won.stash==g.stash && won.coins==TRADE_COIN_LIMIT && won.order_claim_day==g.day &&
        summary.courier==1 && summary.coin_in==reward && summary.items.units_out==2 && !s.order_armed,
        "exact wallet space pays once, consumes one bread and milk, and logs one parcel")
    payload,encoded:=save_payload(&won)
    defer if payload!=nil {delete(payload)}
    reopened:=new_game()
    decoded:=save_apply(&reopened,payload)
    test_require(encoded==.OK && decoded==.OK && breakfast_parcel(&reopened).status==.Claimed &&
        order_offer(&reopened).status==.Claimed && !breakfast_turn_in(&reopened) && !order_turn_in(&reopened),
        "the existing save round-trip shares the same once-by-day claim for both routes")
    g.coins=0
    test_require(order_turn_in(&g) && !breakfast_turn_in(&g),"delivering the daily crop also blocks breakfast")
    g.order_claim_day=0;g.area=.Farm
    before=g
    test_require(!breakfast_turn_in(&g) && before==g,"breakfast cannot be delivered from the farm")
}

test_breakfast_ui :: proc() {
    g:=new_game();g.day=2;g.area=.Town;g.level=2;g.inv[.Bread]=2;g.inv[.Milk]=2
    g.player=STALL_POS[3]+{0,62}
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.G)
    b:=order_switch_rect(order_rect())
    qa_click_screen(&s,{b.x+b.width/2,b.y+b.height/2})
    ready:=s.game
    qa_press_key(&s,.ENTER)
    test_require(s.order_breakfast && s.order_armed && s.game.inv==ready.inv && s.game.coins==ready.coins,
        "native input: click switches to breakfast, first Enter reviews without paying")
    qa_press_key(&s,.LEFT)
    test_require(!s.order_breakfast && !s.order_armed,"native input: changing the selected Courier offer disarms")
    qa_press_key(&s,.RIGHT)
    qa_press_key(&s,.ENTER)
    qa_press_key(&s,.ENTER)
    test_require(s.game.inv[.Bread]==1 && s.game.inv[.Milk]==1 && s.game.order_claim_day==g.day,
        "native input: changing back and confirming twice delivers exactly one breakfast")
}
