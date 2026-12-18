package cozy_farm_runtime

import "core:strings"
import rl "vendor:raylib"

// Deliberately make the produce stack *exactly* sufficient for one due NPC
// and today's Courier together. The second NPC has disjoint stock.
disposition_fixture :: proc()->Game {
    g:=new_game()
    g.demo_mode=true;g.day=ORDER_OPEN_DAY;g.inv={};g.stash={}
    c:=order_offer(&g)
    g.inv[c.item]=c.amount+3
    g.inv[.Egg]=2
    g.quests.records[0][0]=chest_quest_loss_fixture(c.item,3,g.day)
    g.quests.records[1][0]=chest_quest_loss_fixture(.Egg,2,g.day)
    return g
}

test_delivery_disposition :: proc() {
    g:=disposition_fixture()
    offer:=order_offer(&g)
    combined:=offer.reward+50
    g.coins=TRADE_COIN_LIMIT-combined
    exact:=g
    a:=delivery_cofit(&g)
    test_require(a.courier.status==.Ready && a.npc_stock==2 && a.npc_ready==2 && a.npc_with_courier==2 &&
        a.bag_gap==0 && a.coin_gap==0 && a.payout==i64(combined) && g==exact,
        "Courier and two due NPCs co-fit both exact shared bag stock and exact shared reward space")
    g.coins+=1
    b:=delivery_cofit(&g)
    test_require(b.npc_ready==2 && b.npc_with_courier==1 && b.coin_gap==1 && b.bag_gap==0 &&
        b.courier.status==.Ready && strings.contains(delivery_change_copy(delivery_change(&exact,&g),false),"fewer NPC"),
        "one missing pouch coin blocks joint payout, not ready orders individually")
    g=exact;g.inv[offer.item]-=1
    c:=delivery_cofit(&g)
    test_require(c.npc_ready==2 && c.npc_with_courier==1 && c.bag_gap==1 && c.coin_gap==0 &&
        c.courier.status==.Ready && chest_transfer_impact(&exact,offer.item,1,true)=={joint_loss=1} &&
        chest_transfer_impact(&g,offer.item,1,false)=={},
        "one missing shared crop blocks joint readiness and triggers the existing exact deposit review only")

    // Two competing ways to retain one NPC request: the cheaper/disjoint
    // option must fit rather than a greedy reservation of the first record.
    g=exact
    g.quests.records[0][0]=chest_quest_loss_fixture(offer.item,g.inv[offer.item]-1,g.day)
    g.quests.records[1][0]=chest_quest_loss_fixture(offer.item,3,g.day)
    v:=delivery_cofit(&g)
    test_require(v.npc_stock==1 && v.npc_with_courier==1 && v.bag_gap==0 &&
        v.payout==i64(offer.reward+30),"bounded subset preview keeps the true co-fit rather than reserving the first neighbor")

    g=exact;g.panel=.Market;g.coins=TRADE_COIN_LIMIT-offer.reward
    normal:=trade_menu(&g,1)
    bulk:=trade_menu(&g,TRADE_BATCH)
    r1,rs:Trade_Row
    for row in normal.rows[:normal.count] {if row.item==offer.item {r1=row;break}}
    for row in bulk.rows[:bulk.count] {if row.item==offer.item {rs=row;break}}
    old,g_preview:=g,g
    p1,ps:=trade_disposition_preview(&g,r1),trade_disposition_preview(&g,rs)
    receipt:=trade_activate_receipt(&g_preview,rs)
    test_require(p1.receipt.count==1 && p1.receipt.total==sell_price(&g,offer.item) && p1.delivery.courier_loss &&
        rs.count>1 && ps.receipt==receipt && ps.used[offer.item]==rs.count &&
        ps.coin_room==TRADE_COIN_LIMIT-g_preview.coins && g==old,
        "Market preview uses the exact single/Shift count and price, purse and selected stack without selling")

    // A stale mouse over the second visible row must not replace the item
    // Enter exposes as focused on the first row.
    rect:=rl.Rectangle{0,0,770,516}
    hit:=trade_row_rect(rect,1)
    view:=Trade_View{panel=.Market,focus=0}
    test_require(trade_preview_row(&view,&bulk,rect,2,0,{hit.x+1,hit.y+1},false,.Market)==&bulk.rows[0],
        "exact disposition follows the focused transaction instead of a parked pointer")

    g=disposition_fixture();g.panel=.Processor;g.inv[.Bread]=INV_LIMIT-1
    recipe:=trade_menu(&g,TRADE_BATCH)
    selected:Trade_Row
    for row in recipe.rows[:recipe.count] {if row.item==.Bread {selected=row;break}}
    old,g_preview=g,g
    craft:=trade_disposition_preview(&g,selected)
    receipt=trade_activate_receipt(&g_preview,selected)
    test_require(craft.receipt==receipt && receipt.kind==.Craft && receipt.count==1 &&
        craft.used[.Wheat]==2 && craft.used[.Egg]==1 &&
        craft.delivery.npc_loss==1 && g==old,
        "one remaining Workshop output slot caps Shift; both exact ingredients inform lost readiness")
    selected.reason="Bag is full"
    test_require(trade_disposition_preview(&g,selected)=={},"a refused row never forecasts a successful disposition")
}

test_care_and_deed_disposition :: proc() {
    g:=new_game();g.day=ORDER_OPEN_DAY;g.level=1
    g.animals={};g.inv={};g.stash={}
    for i in 0..<3 {g.animals[i]={kind=.Duck}}
    g.inv[.Wheat]=1;g.inv[.Melon]=1;g.inv[.Berry]=1;g.stash[.Melon]=8
    g.quests.records[0][0]=chest_quest_loss_fixture(.Wheat,1,g.day)
    before:=g
    auto,specified:=care_batch_disposition(&g,.Duck,.None),care_batch_disposition(&g,.Duck,.Melon)
    g_preview:=g
    farm_animals(&g_preview,.Duck,.None,true)
    test_require(auto.batch.count==3 && auto.batch.enough && auto.batch.costs[.Wheat]==1 &&
        auto.batch.costs[.Melon]==1 && auto.batch.costs[.Berry]==1 && auto.delivery.npc_loss==1 &&
        g_preview.inv=={} && !specified.batch.enough && specified.batch.costs[.Melon]==1 &&
        specified.delivery=={} && g==before,
        "Care quotes exact automatic rations, honors selected feed priority and never consumes a short batch")

    g=new_game();g.day=2;g.inv[.Wheat]=4;g.inv[.Egg]=2
    g.coins=scaled_trade_price(TRADE_UPGRADES[0].coins)
    g.quests.records[0][0]=chest_quest_loss_fixture(.Egg,1,g.day)
    before=g
    plan:=land_plan_view(&g,1)
    test_require(plan.disposition.receipt.kind==.Upgrade && plan.disposition.receipt.total==-g.coins &&
        plan.disposition.used[.Wheat]==4 && plan.disposition.used[.Egg]==2 &&
        plan.disposition.delivery.npc_loss==1 && g==before,
        "a deed at exact cash feasibility forecasts its true costs and delivery-stock loss without buying")
    g.coins-=1
    test_require(land_plan_view(&g,1).disposition=={} && land_plan_view(&g,2).disposition=={},
        "one coin short and not-yet-selected deeds do not pretend to transact")
}

test_chest_combined_native :: proc() {
    g:=disposition_fixture()
    g.player=FARM_CHEST_POS
    g.coins=24
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    chest_open(&s)
    item:=order_offer(&g).item
    list:=chest_items(&s)
    s.chest_index=chest_index_for_item(&list,item,0)
    qa_press_key(&s,.ENTER)
    test_require(s.chest_review.armed && s.chest_review.impact=={joint_loss=1} &&
        s.game.inv==g.inv && s.game.stash==g.stash,"existing first Chest confirm warns for combined readiness alone")
    qa_press_key(&s,.ENTER)
    test_require(!s.chest_review.armed && s.game.inv[item]==g.inv[item]-1 && s.game.stash[item]==1 &&
        order_offer(&s.game).status==.Ready && quest_due_reserve(&s.game).ready==2 &&
        profile_entry_status(SAVE_FILE,false)==.Missing,"second Chest confirm applies the exact deposit; no change to individual readiness")
}

capture_disposition_panels :: proc() {
    g:=disposition_fixture()
    g.player=FARM_CHEST_POS;g.coins=24
    g.vi_ui=true;g.high_contrast=true
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=2.1}
    chest_open(&s)
    item:=order_offer(&g).item
    rows:=chest_items(&s)
    s.chest_index=chest_index_for_item(&rows,item,0)
    _=chest_review_request(&s,item,1)
    qa_render_panel(&s,"qa-disposition-chest-cofit-vi.png")

    g.area=.Town;g.player=STALL_POS[3]+{0,52};g.panel=.Orders
    stock:=order_offer(&g)
    g.inv[item]-=1
    s={game=g,camera=fit_camera(g.player,g.player,1)}
    qa_render_panel(&s,"qa-disposition-courier-stock-vi.png")
    s.game.inv[item]+=1;s.game.vi_ui=false
    s.game.coins=TRADE_COIN_LIMIT-stock.reward-50+1
    qa_render_panel(&s,"qa-disposition-courier-pouch.png")

    old_trade:=trade_view
    defer {trade_view=old_trade}
    s.game.panel=.Market;s.game.coins=TRADE_COIN_LIMIT-stock.reward
    trade_view={panel=.Market,focus=0,key={kind=.Item,item=item}}
    qa_render_panel(&s,"qa-disposition-market-single.png")
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.LEFT_SHIFT),0,0,0}})
    qa_render_panel(&s,"qa-disposition-market-batch.png")
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.LEFT_SHIFT),0,0,0}})

    s.game.panel=.Processor;s.game.coins=24;s.game.vi_ui=true;s.game.inv[.Bread]=INV_LIMIT-1
    trade_view={panel=.Processor,focus=0,key={kind=.Item,item=.Bread}}
    qa_render_panel(&s,"qa-disposition-workshop-vi.png")

    g=new_game();g.demo_mode=true;g.level=1;g.day=2;g.vi_ui=true;g.high_contrast=true;g.inv={}
    g.animals[0]={kind=.Duck};g.animals[1]={kind=.Duck};g.animals[2]={kind=.Duck}
    g.inv[.Wheat]=1;g.inv[.Melon]=1;g.inv[.Berry]=1
    g.quests.records[0][0]=chest_quest_loss_fixture(.Wheat,1,g.day)
    g.panel=.Animal_Care
    s={game=g,care_index=1,camera=fit_camera(g.player,g.player,1)}
    qa_render_panel(&s,"qa-disposition-duck-feed-vi.png")

    g=new_game();g.demo_mode=true;g.day=2;g.coins=scaled_trade_price(180);g.inv[.Wheat]=4;g.inv[.Egg]=2
    g.quests.records[0][0]=chest_quest_loss_fixture(.Egg,1,g.day)
    g.area=.Town;g.player=STALL_POS[2]+{0,51};g.panel=.Land_Plan
    s={game=g,land_target=1,camera=fit_camera(g.player,g.player,1)}
    qa_render_panel(&s,"qa-disposition-deed.png")
}
