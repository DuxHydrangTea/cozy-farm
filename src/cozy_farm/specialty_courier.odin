package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

SPECIALTY_ORDER_LEVEL :: 4
SPECIALTY_COURIER_MARKER :: -1

Specialty_Parcel :: struct {status:Order_Status, goods:[2]Item, value,reward:int}

specialty_parcel :: proc(g:^Game)->(p:Specialty_Parcel) {
    if g==nil || !playable_day(g.day) || g.day<ORDER_OPEN_DAY || g.level<SPECIALTY_ORDER_LEVEL {return}
    p.goods={.Sunflower_Crunch,.Honey} if g.day%2==1 else {.Moon_Preserve,.Wool}
    for item in p.goods {p.value+=sell_price(g,item)}
    p.reward=p.value+(p.value*8+99)/100
    if g.order_claim_day>=g.day {p.status=.Claimed}
    else if !has(g,p.goods[0],1) || !has(g,p.goods[1],1) {p.status=.Missing_Stock}
    else if g.coins<0 || g.coins>TRADE_COIN_LIMIT-p.reward {p.status=.Pouch_Full}
    else {p.status=.Ready}
    return
}

specialty_turn_in :: proc(g:^Game)->bool {
    p:=specialty_parcel(g)
    if p.status!=.Ready || !order_at_market(g) {return false}
    for item in p.goods {_=spend(g,item,1)}
    g.coins+=p.reward
    g.order_claim_day=g.day
    tell(g,"Specialty basket delivered.")
    return true
}

specialty_accept :: proc(s:^Session) {
    g:=&s.game
    if !s.order_specialty || specialty_parcel(g).status!=.Ready || !order_at_market(g) {
        s.order_armed=false
        return
    }
    if !s.order_armed {s.order_armed=true;return}
    s.order_armed=false
    before:=log_probe(g)
    if specialty_turn_in(g) {
        log_change(s,before,.Quest)
        log_entry(&s.journey,{kind=.Courier_Delivered,source=.Quest,item=.None,delta=2,
            day=g.day,minute=log_minute(g),neighbor=SPECIALTY_COURIER_MARKER})
    }
}

order_pick_index :: proc(s:^Session)->int {
    if s.order_specialty {return 2}
    return 1 if s.order_breakfast else 0
}

order_step_selection :: proc(s:^Session,delta:int) {
    count:=3 if s.game.level>=SPECIALTY_ORDER_LEVEL else 2
    pick:=min(order_pick_index(s),count-1)
    next:=(pick+count+clamp(delta,-1,1))%count
    s.order_breakfast=next==1
    s.order_specialty=next==2
    s.order_pay_mix=false
    s.order_armed=false
}

specialty_conditions :: proc(g:^Game,p:Specialty_Parcel,vi:bool)->string {
    switch p.status {
    case .Unavailable: return "Cần nông trại cấp 4." if vi else "Requires farm level 4."
    case .Claimed: return "Hôm nay đã giao một đơn." if vi else "One delivery already completed today."
    case .Ready: return "Đủ hai món trong túi." if vi else "Both goods are ready in your bag."
    case .Pouch_Full:
        need:=p.reward-(TRADE_COIN_LIMIT-g.coins)
        return fmt.tprintf("Cần thêm chỗ cho %d xu.",need) if vi else fmt.tprintf("Make room for %d more coins.",need)
    case .Missing_Stock:
        a,b:=p.goods[0],p.goods[1]
        return fmt.tprintf("Trong túi: %s %d/1 | %s %d/1",chest_vi_item(a),min(1,g.inv[a]),chest_vi_item(b),min(1,g.inv[b])) if vi else
            fmt.tprintf("In bag: %s %d/1 | %s %d/1",item_name(a),min(1,g.inv[a]),item_name(b),min(1,g.inv[b]))
    case .Too_Far: return "Giao tại Harvest Market." if vi else "Deliver at the Harvest Market."
    }
    return ""
}

order_draw_specialty :: proc(s:^Session,r:rl.Rectangle,p:Specialty_Parcel,paper,ink,deep,soft:rl.Color) {
    g:=&s.game;vi:=g.vi_ui
    field_draft_text(vi,"COURIER ORDERS","ĐƠN GIAO HÀNG",r.x+113,r.y+36,590,25,paper)
    field_draft_text(vi,"Specialty basket | One shared delivery per day","Giỏ đặc sản | Mỗi ngày chỉ giao một đơn",r.x+114,r.y+72,620,18,paper)
    if p.goods[0]!=.None {
        a,b:=p.goods[0],p.goods[1]
        field_draft_text(vi,fmt.tprintf("1 %s + 1 %s",item_name(a),item_name(b)),
            fmt.tprintf("1 %s + 1 %s",chest_vi_item(a),chest_vi_item(b)),r.x+35,r.y+133,705,23,ink)
        field_draft_text(vi,fmt.tprintf("Earn %d coins | Selling separately: %d",p.reward,p.value),
            fmt.tprintf("Nhận %d xu | Bán riêng: %d xu",p.reward,p.value),r.x+37,r.y+168,700,18,ink)
    }
    field_draft_text(vi,"This basket alternates ingredients on odd and even days.","Giỏ đổi nguyên liệu theo ngày lẻ và ngày chẵn.",
        r.x+37,r.y+197,700,16,deep)
    rl.DrawRectangleRounded({r.x+32,r.y+233,722,76},0.13,10,soft)
    status:=specialty_conditions(g,p,vi)
    field_draft_text(vi,status,status,r.x+50,r.y+247,680,17,ink)
    field_draft_text(vi,"Deliver at the Harvest Market counter in Shop Town.","Giao tại quầy Harvest Market trong thị trấn.",
        r.x+50,r.y+277,680,17,deep)
    enabled:=p.status==.Ready && order_at_market(g)
    b:=order_button(r)
    rl.DrawRectangleRounded(b,0.25,8,deep if enabled else soft)
    en,vn:="Hand-in unavailable here or now","Chưa thể giao ở đây hoặc lúc này"
    if enabled {
        en,vn="Enter / A: review basket","Enter / A: xem lại giỏ"
        if s.order_armed {en,vn="Enter / A again: confirm basket","Enter / A lần nữa: xác nhận giao"}
    }
    field_draft_text(vi,en,vn,b.x+14,b.y+14,b.width-28,16,paper if enabled else ink)
    field_draft_text(vi,"This uses the same daily slot as crop and breakfast orders.","Giỏ dùng chung lượt giao với đơn nông sản và giỏ bữa sáng.",
        r.x+36,r.y+412,715,16,deep)
    field_draft_text(vi,"G or Esc/B: close","G hoặc Esc/B: đóng",r.x+36,r.y+480,715,14,deep)
}

test_specialty_parcel :: proc() {
    g:=new_game();g.day=ORDER_OPEN_DAY;g.level=2;g.area=.Town;g.player=STALL_POS[3]+{0,62}
    s:=Session{game=g}
    order_step_selection(&s,1)
    s.order_armed=true;order_step_selection(&s,1)
    test_require(!s.order_specialty && !s.order_breakfast && !s.order_armed &&
        specialty_parcel(&s.game).status==.Unavailable,
        "Courier specialty leaves two options and the same arm reset below level four")
    s.game.level=4
    order_step_selection(&s,-1)
    even:=specialty_parcel(&s.game)
    s.game.day+=1
    odd:=specialty_parcel(&s.game)
    test_require(s.order_specialty && even.goods==[2]Item{.Moon_Preserve,.Wool} &&
        odd.goods==[2]Item{.Sunflower_Crunch,.Honey} &&
        even.reward==(even.value*108+99)/100 && odd.reward==(odd.value*108+99)/100,
        "Courier specialty alternates the advertised ingredients and exactly rounds the eight-percent payout")
    s.game.inv[.Sunflower_Crunch]=1;s.game.stash[.Honey]=15
    before:=s.game
    specialty_accept(&s)
    test_require(!s.order_armed && s.game==before,"Courier specialty missing one good cannot use the chest or spend the other")
    s.game.inv[.Honey]=1
    s.game.coins=TRADE_COIN_LIMIT-odd.reward+1
    before=s.game
    test_require(!specialty_turn_in(&s.game) && s.game==before,"Courier specialty never partially delivers at one coin short")
    s.game.coins-=1
    specialty_accept(&s)
    test_require(s.order_armed && s.game.order_claim_day==0,"Courier specialty first action reviews but does not claim")
    order_step_selection(&s,1)
    test_require(!s.order_armed && !s.order_specialty,"Courier switching away clears the specialty arm")
    order_step_selection(&s,-1)
    specialty_accept(&s);specialty_accept(&s)
    test_require(s.game.inv[.Sunflower_Crunch]==0 && s.game.inv[.Honey]==0 &&
        s.game.stash[.Honey]==15 && s.game.coins==TRADE_COIN_LIMIT &&
        s.game.order_claim_day==s.game.day && s.journey.count==4 && breakfast_parcel(&s.game).status==.Claimed,
        "Courier specialty pays once, logs both goods and consumes the shared daily slot")
    bytes,enc:=save_payload(&s.game)
    defer if bytes!=nil {delete(bytes)}
    reopened:=new_game()
    dec:=save_apply(&reopened,bytes)
    test_require(enc==.OK && dec==.OK && specialty_parcel(&reopened).status==.Claimed &&
        breakfast_parcel(&reopened).status==.Claimed && order_offer(&reopened).status==.Claimed,
        "Courier specialty claim survives the unchanged save format and closes all options together")
}

test_specialty_ui :: proc() {
    g:=new_game()
    g.day=2;g.level=4;g.area=.Town;g.player=STALL_POS[3]+{0,62}
    g.inv[.Moon_Preserve]=1;g.inv[.Wool]=2
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.G)
    qa_press_key(&s,.LEFT)
    qa_press_key(&s,.ENTER)
    test_require(s.order_specialty && s.order_armed && s.game.inv==g.inv,
        "native Courier specialty wraps left from the default and requires review")
    qa_press_key(&s,.ENTER)
    test_require(s.game.order_claim_day==g.day && s.game.inv[.Moon_Preserve]==0 &&
        s.game.inv[.Wool]==1 && !s.order_armed,"native Courier specialty hands in both goods")
}
