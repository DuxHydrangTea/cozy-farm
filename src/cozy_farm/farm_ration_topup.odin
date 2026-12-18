package cozy_farm_runtime

import "core:fmt"

RATION_TOPUP_RATE :: f32(0.20)
Ration_Topup :: struct {valid:bool, index:int, item:Item, after, saved:f32}

farm_ration_topup_plan :: proc(g:^Game,b:Beast,choice:Item)->(p:Ration_Topup) {
    if g==nil || !care_beast_valid(b) || g.level<beast_unlock(b) || night(g.clock) ||
        !favorite_ration(b,choice) || !has(g,choice,1) {return}
    best:=f32(0)
    for a,i in g.animals {
        if a.kind!=b {continue}
        if a.progress>=1 || !animal_ration_pending(a) {return Ration_Topup{}}
        if a.feed>0 && (!p.valid || a.feed<best) {
            best=a.feed
            p.valid,p.index,p.item=true,i,choice
        }
    }
    if p.valid {
        p.saved=min(best,RATION_TOPUP_RATE*beast_feed_seconds(b))
        p.after=max(0,best-p.saved)
    }
    return
}

farm_ration_topup :: proc(g:^Game,b:Beast,choice:Item)->bool {
    plan:=farm_ration_topup_plan(g,b,choice)
    if !plan.valid || !spend(g,plan.item,1) {return false}
    a:=&g.animals[plan.index]
    a.feed=plan.after
    a.progress=1 if a.feed<=0 else min(0.99999994,max(a.progress,1-a.feed/beast_feed_seconds(b)))
    g.timing.rations[plan.index]={}
    if a.feed<=0 {
        tell(g,"Đã thêm một phần thức ăn. Có thể thu sản phẩm." if g.vi_ui else
            "Added a favorite ration. The product is now ready.")
    } else {
        tell(g,fmt.tprintf("Đã thêm một phần thức ăn, giảm %.1f giây.",plan.saved) if g.vi_ui else
            fmt.tprintf("Added a favorite ration, saving %.1f seconds.",plan.saved))
    }
    return true
}

pen_topup_copy :: proc(v:Farm_Pen_Prompt,vi:bool)->string {
    if v.eta.seconds==0 {
        return fmt.tprintf("Thêm 1 %s để thu ngay",chest_vi_item(v.food)) if vi else
            fmt.tprintf("Add 1 %s | ready now",item_name(v.food))
    }
    return fmt.tprintf("Thêm 1 %s | %s",chest_vi_item(v.food),farm_work_eta_copy(v.eta,true)) if vi else
        fmt.tprintf("Top up 1 %s | %s",item_name(v.food),farm_work_eta_copy(v.eta,false))
}

test_farm_ration_topup :: proc() {
    g:=new_game()
    g.level=1
    g.animals[0]={kind=.Duck,feed=30,progress=0.6}
    g.animals[1]={kind=.Duck,feed=10,progress=0.85}
    g.inv[.Melon]=3
    g.clock=DUSK
    before:=g.animals
    farm_animals(&g,.Duck,.Melon)
    test_require(g.inv[.Melon]==3 && g.animals==before && !farm_ration_topup_plan(&g,.Duck,.Melon).valid,
        "Farm R3 top-up never charges at night")
    g.clock=DUSK-2
    marked:=farm_pen_prompt(&g,.Duck,.Melon)
    test_require(marked.kind==.Top_Up && marked.eta.seconds==0 &&
        farm_pen_prompt(&g,.Duck,.Wheat).kind==.Producing,
        "Farm R3 only explicit favorite feed previews an optional same-day completion")
    farm_animals(&g,.Duck,.Melon,true)
    test_require(g.inv[.Melon]==3 && g.animals==before,"Farm R3 batch action never buys a discretionary top-up")
    farm_animals(&g,.Duck,.Melon)
    test_require(g.inv[.Melon]==2 && g.animals[0]==before[0] && g.animals[1].progress==1 &&
        g.animals[1].feed==0 && g.inv[.Duck_Egg]==0,
        "Farm R3 top-up finishes only the earliest paid ration and leaves collection to its original action")
    farm_animals(&g,.Duck,.Melon)
    test_require(g.inv[.Duck_Egg]==1 && g.inv[.Fertilizer]==1 && g.inv[.Melon]==2,
        "Farm R3 ready product collection always takes priority without spending feed")
    farm_animals(&g,.Duck,.Melon)
    test_require(g.inv[.Melon]==1 && g.animals[1].feed==76*FAVORITE_RATION_RATE && g.animals[0]==before[0],
        "Farm R3 hungry pen member is fed before a paid member can be topped up")
    farm_animals(&g,.Duck,.Melon)
    payload,status:=save_payload(&g)
    defer if payload!=nil {delete(payload)}
    restored:=new_game()
    test_require(status==.OK && save_apply(&restored,payload)==.OK && restored.animals==g.animals &&
        restored.animals[0].feed==30-76*RATION_TOPUP_RATE && g.inv[.Melon]==0 && g.inv[.Duck_Egg]==1,
        "Farm R3 partial top-up persists exact progress and cannot mint another product")
}
