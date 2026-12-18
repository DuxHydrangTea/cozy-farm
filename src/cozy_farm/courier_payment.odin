package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

COURIER_FERTILIZER :: 2

Courier_Payment :: struct {status:Order_Status,coins,fertilizer:int,bag_full:bool}

courier_payment :: proc(g:^Game,cash:int,status:Order_Status,mix:bool)->(p:Courier_Payment) {
    if g==nil {return}
    p.status,p.coins=status,cash
    if mix && cash>0 {
        fee:=COURIER_FERTILIZER*market_quote(.Fertilizer,g.day)
        if fee<=0 || fee>=cash {p.status=.Unavailable;return}
        p.coins-=fee
        p.fertilizer=COURIER_FERTILIZER
    }
    if status!=.Ready && status!=.Pouch_Full {return}
    p.bag_full=p.fertilizer>0 && (g.inv[.Fertilizer]<0 || g.inv[.Fertilizer]>INV_LIMIT-p.fertilizer)
    p.status=.Pouch_Full if g.coins<0 || g.coins>TRADE_COIN_LIMIT-p.coins else .Ready
    return
}

courier_payment_ready :: proc(p:Courier_Payment)->bool {return p.status==.Ready && !p.bag_full}

// Call only after both incoming quantities and all outgoing goods have been checked.
courier_pay :: proc(g:^Game,p:Courier_Payment) {
    g.coins+=p.coins
    g.inv[.Fertilizer]+=p.fertilizer
    g.order_claim_day=g.day
}

courier_mix_rect :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+482,r.y+125,270,30}}

courier_mix_toggle :: proc(s:^Session) {
    if s.order_breakfast || s.order_specialty {s.order_pay_mix=false;return}
    s.order_pay_mix=!s.order_pay_mix
    s.order_armed=false
}

courier_mix_draw :: proc(s:^Session,r:rl.Rectangle,paper,deep:rl.Color) {
    b:=courier_mix_rect(r)
    rl.DrawRectangleRounded(b,0.26,8,deep)
    k:="L3" if pad_hint_ready() else "T"
    en,vi:="Switch: coins + fertilizer","Đổi: xu + phân bón"
    if s.order_pay_mix {en,vi="Payout: coins + 2 fertilizer","Nhận: xu + 2 phân"}
    field_draft_text(s.game.vi_ui,fmt.tprintf("%s / %s",en,k),fmt.tprintf("%s / %s",vi,k),
        b.x+10,b.y+8,b.width-20,15,paper)
}

test_courier_mixed_payout :: proc() {
    g:=new_game();g.day=ORDER_OPEN_DAY;g.level=4;g.area=.Town;g.player=STALL_POS[3]+{0,62}
    crop:=order_offer(&g)
    g.inv[crop.item]=crop.amount
    g.inv[.Bread]=1;g.inv[.Milk]=1;g.inv[.Moon_Preserve]=1;g.inv[.Wool]=1
    fee:=2*market_quote(.Fertilizer,g.day)
    g.inv[.Fertilizer]=INV_LIMIT-1
    g.coins=TRADE_COIN_LIMIT-(crop.reward-fee)
    before:=g
    test_require(!order_turn_in(&g,true) && g==before,"mixed Courier payout refuses all crop goods if the fertilizer stack cannot fit")
    g.inv[.Fertilizer]-=1
    expected:=g.inv;expected[.Fertilizer]+=2;expected[crop.item]-=crop.amount
    test_require(order_turn_in(&g,true) && g.inv==expected && g.coins==TRADE_COIN_LIMIT &&
        g.order_claim_day==g.day && !order_turn_in(&g) && !breakfast_turn_in(&g) && !specialty_turn_in(&g),
        "mixed Courier payout gives the exact crop split and closes all routes at the wallet cap")
    bytes,enc:=save_payload(&g)
    defer if bytes!=nil {delete(bytes)}
    saved:=new_game()
    test_require(enc==.OK && save_apply(&saved,bytes)==.OK && saved.inv==expected && saved.order_claim_day==saved.day &&
        !order_turn_in(&saved,true) && !breakfast_turn_in(&saved) && !specialty_turn_in(&saved),
        "mixed Courier payout survives the unchanged daily claim after reopening")

    s:=Session{game=before,order_armed=true}
    s.game.coins=0
    courier_mix_toggle(&s)
    test_require(s.order_pay_mix && !s.order_armed,"changing payout choice disarms prior crop review")
    s.order_armed=true;order_step_selection(&s,1)
    test_require(s.order_breakfast && !s.order_pay_mix && !s.order_armed,
        "switching into breakfast clears both the crop payout choice and confirmation")
    cash:=breakfast_parcel(&s.game).reward
    old:=s.game
    courier_mix_toggle(&s) // An injected toggle cannot switch a parcel to fertilizer.
    breakfast_accept(&s);breakfast_accept(&s)
    test_require(s.game.coins==old.coins+cash && s.game.inv[.Fertilizer]==old.inv[.Fertilizer] &&
        s.game.inv[.Bread]==0 && s.game.inv[.Milk]==0,
        "breakfast remains its exact cash-only transaction regardless of a prior crop choice")

    s={game=before,order_pay_mix=true,order_armed=true}
    s.game.coins=0
    order_step_selection(&s,-1)
    test_require(s.order_specialty && !s.order_pay_mix && !s.order_armed,
        "switching into specialty clears both the crop payout choice and confirmation")
    cash=specialty_parcel(&s.game).reward
    old=s.game
    courier_mix_toggle(&s)
    specialty_accept(&s);specialty_accept(&s)
    test_require(s.game.coins==old.coins+cash && s.game.inv[.Fertilizer]==old.inv[.Fertilizer] &&
        s.game.inv[.Wool]==0 && s.game.inv[.Moon_Preserve]==0,
        "specialty remains its exact cash-only transaction regardless of a prior crop choice")
}

test_courier_mixed_ui :: proc() {
    g:=new_game();g.day=2;g.area=.Town;g.player=STALL_POS[3]+{0,62}
    o:=order_offer(&g);g.inv[o.item]=o.amount
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.G)
    qa_press_key(&s,.ENTER)
    qa_press_key(&s,.T)
    test_require(s.order_pay_mix && !s.order_armed && s.game.inv==g.inv,"native Courier payout toggle disarms without spending")
    qa_press_key(&s,.ENTER);qa_press_key(&s,.ENTER)
    test_require(s.game.inv[.Fertilizer]==g.inv[.Fertilizer]+2 &&
        s.game.coins==g.coins+o.reward-2*market_quote(.Fertilizer,g.day),"native Courier confirms mixed payout exactly once")
}
