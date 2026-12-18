package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Pantry_Withdraw_Status :: enum {Unavailable, Remote, Locked, Nothing, Short, Bag_Full, Ready}
Pantry_Withdraw_Plan :: struct {
    status:Pantry_Withdraw_Status,
    output:Item,
    batches,total:int,
    amounts:[Item]int,
}

pantry_withdraw_plan :: proc(g:^Game,recipe_index,batches:int)->(p:Pantry_Withdraw_Plan) {
    if g==nil || g.panel!=.Pantry || recipe_index<0 || recipe_index>=len(TRADE_RECIPES) ||
        batches<1 || batches>PANTRY_PREVIEW_MAX {return}
    recipe:=TRADE_RECIPES[recipe_index]
    p.output,p.batches=recipe.output,batches
    if !farm_chest_near(g) {p.status=.Remote;return}
    if g.level<recipe.level {p.status=.Locked;return}
    if g.inv[recipe.output]>INV_LIMIT-batches {p.status=.Bag_Full;return}
    for ingredient in recipe.materials {
        if ingredient.item!=.None {p.amounts[ingredient.item]+=ingredient.count*batches}
    }
    for item in Item {
        n:=max(0,p.amounts[item]-g.inv[item])
        p.amounts[item]=n
        if n==0 {continue}
        p.total+=n
        if g.stash[item]<n {p.status=.Short;return}
        if storage_transfer_limit(g,item,false)<n {p.status=.Bag_Full;return}
    }
    p.status=.Ready if p.total>0 else .Nothing
    return
}

pantry_withdraw_accept :: proc(s:^Session) {
    g:=&s.game
    plan:=pantry_withdraw_plan(g,s.pantry_index,pantry_preview_count(s))
    if plan.status!=.Ready {s.pantry_withdraw_review={};return}
    if s.pantry_withdraw_review!=plan {
        s.pantry_withdraw_review=plan
        return
    }
    s.pantry_withdraw_review={}
    next:=g^
    for item in Item {
        n:=plan.amounts[item]
        if n>0 && !storage_transfer(&next,item,n,false) {return}
    }
    // Only the successfully validated movement of all inputs is committed.
    g.inv,g.stash=next.inv,next.stash
    tell(g,"Ingredients moved to the bag. Craft at the workshop.")
}

pantry_withdraw_rect :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+480,r.y+253,324,29}}

pantry_withdraw_copy :: proc(plan:Pantry_Withdraw_Plan,armed,vi,pad:bool)->string {
    switch plan.status {
    case .Ready:
        key:="A" if pad else "Enter"
        if armed {
            return fmt.tprintf("%s / bấm: xác nhận lấy %d món",key,plan.total) if vi else
                fmt.tprintf("%s / click: confirm %d from chest",key,plan.total)
        }
        return fmt.tprintf("%s / bấm: xem trước lấy %d món",key,plan.total) if vi else
            fmt.tprintf("%s / click: review %d from chest",key,plan.total)
    case .Remote: return "Đứng cạnh rương để lấy nguyên liệu." if vi else "Stand by the chest to take ingredients."
    case .Locked: return "Món chưa mở khóa." if vi else "This recipe is locked."
    case .Nothing: return "Đủ nguyên liệu trong túi." if vi else "All ingredients already in bag."
    case .Short: return "Rương thiếu nguyên liệu, chưa lấy món nào." if vi else "Not enough in chest for the selected batches."
    case .Bag_Full: return "Không đủ chỗ trong túi." if vi else "Not enough room in the bag."
    case .Unavailable: return ""
    }
    return ""
}

pantry_withdraw_draw :: proc(s:^Session,r:rl.Rectangle,pad:bool) {
    p:=pantry_withdraw_plan(&s.game,s.pantry_index,pantry_preview_count(s))
    b:=pantry_withdraw_rect(r)
    armed:=p.status==.Ready && p==s.pantry_withdraw_review
    fill,ink:=BAG_SOFT,BAG_INK
    if p.status==.Ready {fill,ink=BAG_DEEP,BAG_CREAM}
    rl.DrawRectangleRounded(b,0.29,7,fill)
    caption:=pantry_withdraw_copy(p,armed,s.game.vi_ui,pad)
    field_draft_text(s.game.vi_ui,caption,caption,b.x+10,b.y+8,b.width-20,14,ink)
}

test_pantry_exact_withdraw :: proc() {
    g:=new_game();g.panel=.Pantry;g.area=.Farm;g.level=4;g.player=FARM_CHEST_POS
    g.inv[.Wool]=1;g.inv[.Wheat]=2;g.inv[.Honey]=1
    g.stash[.Wool]=4;g.stash[.Wheat]=7;g.stash[.Honey]=4
    s:=Session{game=g,pantry_index=2,pantry_batches=2}
    preview:=pantry_withdraw_plan(&s.game,2,2)
    pantry_withdraw_accept(&s)
    test_require(preview.status==.Ready && preview.amounts[.Wool]==1 && preview.amounts[.Wheat]==2 &&
        preview.amounts[.Honey]==1 && s.game==g && s.pantry_withdraw_review==preview,
        "Pantry reviews all three exact chest deficits without a transfer")
    pantry_change_count(&s,1)
    test_require(s.pantry_withdraw_review=={} && s.game==g,"Pantry batch changes clear the previous withdrawal confirmation")
    pantry_change_count(&s,-1)
    pantry_withdraw_accept(&s)
    s.game.stash[.Honey]=0
    short:=s.game
    pantry_withdraw_accept(&s)
    test_require(s.game==short && s.pantry_withdraw_review=={},"Pantry shortage cancels all ingredients, never a partial withdrawal")
    s.game.stash[.Honey]=4
    pantry_withdraw_accept(&s);pantry_withdraw_accept(&s)
    test_require(s.game.inv[.Wool]==2 && s.game.inv[.Wheat]==4 && s.game.inv[.Honey]==2 &&
        s.game.inv[.Wool_Cake]==g.inv[.Wool_Cake] && s.game.stash[.Wool]==3 &&
        s.game.stash[.Wheat]==5 && s.game.stash[.Honey]==3 && s.game.coins==g.coins,
        "Pantry confirmed transfer takes only the missing counts and neither crafts nor debits coins")
    s.game.panel=.Processor
    test_require(craft(&s.game,.Wool_Cake,2) && s.game.inv[.Wool_Cake]==g.inv[.Wool_Cake]+2,
        "the next workshop craft consumes the quantities actually requested")
    g.player.x+=FARM_CHEST_RADIUS+0.25
    test_require(pantry_withdraw_plan(&g,2,2).status==.Remote,"Pantry cannot withdraw outside the real chest boundary")
    g.player=FARM_CHEST_POS;g.level=3
    test_require(pantry_withdraw_plan(&g,2,2).status==.Locked,"Pantry cannot withdraw a locked recipe")
    g.level=4;g.inv[.Wool_Cake]=INV_LIMIT
    test_require(pantry_withdraw_plan(&g,2,2).status==.Bag_Full,"Pantry refuses when the chosen output cannot fit")
}

test_pantry_exact_withdraw_ui :: proc() {
    g:=new_game();g.player=FARM_CHEST_POS;g.inv[.Wheat]=1;g.inv[.Egg]=0
    g.stash[.Wheat]=5;g.stash[.Egg]=4
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.J)
    b:=pantry_withdraw_rect(pantry_panel_rect())
    qa_click_screen(&s,{b.x+b.width/2,b.y+b.height/2})
    test_require(s.pantry_withdraw_review.status==.Ready && s.game.inv==g.inv,"native Pantry click reviews exact pickup without moving stock")
    qa_press_key(&s,.RIGHT);qa_press_key(&s,.LEFT)
    test_require(s.pantry_withdraw_review=={},"native Pantry selection change resets pickup confirmation")
    qa_press_key(&s,.ENTER);qa_press_key(&s,.ENTER)
    test_require(s.game.inv[.Wheat]==2 && s.game.inv[.Egg]==1 && s.game.stash[.Wheat]==4 &&
        s.game.stash[.Egg]==3 && s.game.inv[.Bread]==g.inv[.Bread],"native Pantry keyboard confirms one whole withdrawal, never crafts")
}
