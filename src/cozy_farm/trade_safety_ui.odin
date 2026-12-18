package cozy_farm_runtime

import "core:fmt"
import "core:strings"
import "core:testing"
import rl "vendor:raylib"

// A frame that changes the visible rows is not an activation frame. Latch
// any simultaneous accept press so keeping it held cannot activate later.
trade_navigate_frame :: proc(view:^Trade_View,menu:^Trade_Menu,shown,level,scroll,steer:int,
        navigation_pressed,enter_pressed,enter_down:bool)->bool {
    trade_prepare_focus(view,menu,shown,level,scroll,steer)
    if !navigation_pressed && scroll==0 && steer==0 {return false}
    view.enter_held=enter_down || enter_pressed
    view.refusal=""
    return true
}

trade_wheel_steps :: proc(wheel:f32)->int {
    // Higher-resolution wheels can send fractions; scroll at least one
    // visible row. Non-finite input is ignored rather than cast to an int.
    if !(wheel>=-100 && wheel<=100) || wheel==0 {return 0}
    steps:=int(wheel)
    return steps if steps!=0 else (1 if wheel>0 else -1)
}

trade_seed_offer_hint :: proc(g:^Game,crop:Crop,limits:Trade_Batch_Limits)->cstring {
    gate:=crop_unlock(crop)
    if g.level<gate {return fmt.ctprintf("Farm level %d first",gate)}
    wait:=days_until_crop_season(crop,g.day)
    if wait>0 {
        if playable_day_after(g.day,wait)<0 {return "No later sowing window"}
        return fmt.ctprintf("Opens in %d day%s",wait,"" if wait==1 else "s")
    }
    return trade_batch_hint(limits,"coins","bag room")
}

Trade_Unlock_Preview :: struct {
    level,plots:int,
    seeds,recipes:[Item]bool,
    animals:[Beast]bool,
}

trade_upgrade_unlocks :: proc(level:int)->(p:Trade_Unlock_Preview) {
    if level<1 || level>len(TRADE_UPGRADES) {return}
    p.level,p.plots=level,plot_capacity(level)
    for seed in TRADE_SEEDS {
        if crop_unlock(seed_crop(seed))==level {p.seeds[seed]=true}
    }
    for animal in TRADE_STOCK {
        if beast_unlock(animal)==level {p.animals[animal]=true}
    }
    for recipe in TRADE_RECIPES {
        if recipe.level==level {p.recipes[recipe.output]=true}
    }
    return
}

trade_unlock_names :: proc(p:Trade_Unlock_Preview)->cstring {
    names:=[len(ITEM_NAMES)+len(BEAST_RULES)]string{}
    n:=0
    for seed in TRADE_SEEDS {
        if p.seeds[seed] {names[n]=string(item_name(seed));n+=1}
    }
    for animal in TRADE_STOCK {
        if p.animals[animal] {names[n]=string(beast_name(animal));n+=1}
    }
    for recipe in TRADE_RECIPES {
        if p.recipes[recipe.output] {names[n]=string(item_name(recipe.output));n+=1}
    }
    if n==0 {return "No additional stock or recipes."}
    // Names are constant game catalog strings; result is drawn in this frame.
    label:=""
    for name,i in names[:n] {
        label=fmt.tprintf("%s%s%s",label," | " if i>0 else "",name)
    }
    return fmt.ctprintf("%s",label)
}

Trade_Copy_Rails :: struct {
    left,right:f32,
    title,action,detail:i32,
}

trade_copy_rails :: proc(r:rl.Rectangle)->(rails:Trade_Copy_Rails) {
    span:=max(0,i32(r.width)-24)
    rails.left,rails.right=r.x+12,r.x+r.width-12
    rails.detail=span
    rails.action=(span*54)/100
    rails.title=max(0,span-rails.action-15)
    return
}

trade_fitted_size :: proc(label:cstring,width,normal:i32)->i32 {
    if label==nil || width<=0 {return 0}
    size:=normal
    for size>10 && rl.MeasureText(label,size)>width {size-=1}
    return size if rl.MeasureText(label,size)<=width else 0
}

trade_fit_text :: proc(label:cstring,x,y:f32,width,normal:i32,color:rl.Color) {
    size:=trade_fitted_size(label,width,normal)
    if size>0 {trade_text(label,x,y,size,color)}
}

trade_refusal_vi :: proc(reason:string)->string {
    if reason==TRADE_QUANTITY_CHANGED {return "Số lượng đã đổi. Xem lại rồi chọn lần nữa."}
    switch reason {
    case MARKET_SUPPLY_SOLD: return "Hôm nay đã mua nguyên liệu."
    case COURIER_DEED_CLAIMED: return "Hôm nay đã dùng lượt giao đơn."
    case MARKET_SURPLUS_EMPTY: return "Không còn hàng dư ngoài phần giữ."
    case SEED_BARTER_SHORT: return "Cần hai phần lúa mì trong túi."
    case "Not enough coins": return "Chưa đủ xu."
    case "Bag is full": return "Túi không còn chỗ."
    case "Missing materials": return "Thiếu nguyên liệu."
    case "No room in the enclosure": return "Chuồng đã đầy."
    case "Upgrade your farm first": return "Cần nâng cấp nông trại."
    case "Out of season": return "Chưa đến mùa gieo."
    case "Market only","Workshop only": return "Chỉ làm tại quầy hoặc xưởng phù hợp."
    case "Preview": return "Đây là dòng xem trước."
    case: return "Lượt này không thực hiện được."
    }
}

// root-odin-test: trade_navigation_activation_safety_test
trade_navigation_activation_safety_test :: proc(t:^testing.T) {
    g:=new_game()
    g.panel=.Market
    g.inv[.Wheat]=4;g.inv[.Berry]=4;g.inv[.Melon]=4
    m:=trade_menu(&g)
    start:=g
    view:=Trade_View{panel=.Market,focus=-1}
    testing.expect(t,trade_wheel_steps(0.25)==1 && trade_wheel_steps(-0.25)==-1 &&
        trade_wheel_steps(0)==0,"high-resolution wheel movement is not mistaken for zero")
    if !trade_navigate_frame(&view,&m,1,g.level,-1,0,true,false,false) {
        trade_dispatch(&g,&view,&m,1,1,true,false,false,view.offset)
    }
    testing.expect(t,view.offset==1 && view.focus==-1 && g.inv==start.inv && g.coins==start.coins,
        "scroll+click moves the viewport without selling the row that just appeared")
    if !trade_navigate_frame(&view,&m,1,g.level,0,1,true,true,true) {
        trade_dispatch(&g,&view,&m,1,1,false,true,true,-1)
    }
    testing.expect(t,view.focus==1 && view.enter_held && g.inv==start.inv && g.coins==start.coins,
        "D-pad/arrow+accept moves the correct focus without selling")
    trade_dispatch(&g,&view,&m,1,1,false,true,true,-1)
    testing.expect(t,g.inv==start.inv && g.coins==start.coins,"held acceptance remains blocked")
    trade_dispatch(&g,&view,&m,1,1,false,false,false,-1)
    selected:=m.rows[view.focus].item
    quoted:=sell_price(&g,selected)
    trade_dispatch(&g,&view,&m,1,1,false,true,true,-1)
    testing.expect(t,view.receipt.item==selected && g.inv[selected]==start.inv[selected]-1 &&
        g.coins==start.coins+quoted,"a fresh confirm acts exactly once on the already-viewed row")
}

// root-odin-test: trade_refusal_and_receipt_test
trade_refusal_and_receipt_test :: proc(t:^testing.T) {
    g:=new_game()
    g.panel=.Seeds;g.coins=seed_price(.Wheat_Seed)
    view:=Trade_View{panel=.Seeds,focus=-1}
    m:=trade_menu(&g)
    trade_dispatch(&g,&view,&m,6,1,true,false,false,0)
    bought:=view.receipt
    after:=g
    m=trade_menu(&g)
    trade_dispatch(&g,&view,&m,6,1,true,false,false,0)
    testing.expect(t,bought.kind==.Buy && view.receipt==bought && view.refusal=="Not enough coins" &&
        g.inv==after.inv && g.coins==after.coins,
        "blocked repeat shows a refusal while retaining the last exact receipt without transacting")
    craft_copy:=string(trade_receipt_label({kind=.Craft,item=.Bread,count=4,stock=12}))
    upgrade_copy:=string(trade_receipt_label({kind=.Upgrade,count=1,level=2,total=-80,stock=20}))
    animal_copy:=string(trade_receipt_label({kind=.Stock,beast=.Duck,count=1,total=-30,stock=2}))
    testing.expect(t,strings.contains(craft_copy,"4 x") && strings.contains(craft_copy,"12") &&
        !strings.contains(craft_copy,"g/unit") && strings.contains(upgrade_copy,"level 2") &&
        strings.contains(upgrade_copy,"80 g") && strings.contains(upgrade_copy,"20 plots") &&
        strings.contains(animal_copy,"30 g") && strings.contains(animal_copy,"2 in pen"),
        "each non-commodity receipt names its real transaction rather than fake unit pricing")
}

// root-odin-test: trade_season_unlock_copy_test
trade_season_unlock_copy_test :: proc(t:^testing.T) {
    g:=new_game();g.level=4;g.day=7;g.coins=10000;g.panel=.Seeds
    limits:=Trade_Batch_Limits{10,10}
    before:=g
    testing.expect(t,string(trade_seed_offer_hint(&g,.Melon,limits))=="Opens in 1 day" &&
        seed_reason(&g,.Melon_Seed,1)=="Out of season" && g==before,
        "season preview does not let the player buy early")
    g.day=28
    testing.expect(t,string(trade_seed_offer_hint(&g,.Berry,limits))=="Opens in 1 day",
        "spring opening forecasts across the year boundary")
    g.level=1
    testing.expect(t,string(trade_seed_offer_hint(&g,.Sunflower,limits))=="Farm level 3 first",
        "level gate takes priority over a planting season")
    for i in 1..=len(TRADE_UPGRADES) {
        p:=trade_upgrade_unlocks(i)
        testing.expect(t,p.level==i && p.plots==plot_capacity(i),"preview shows real plot expansion")
        for recipe in TRADE_RECIPES {
            testing.expect(t,p.recipes[recipe.output]==(recipe.level==i),
                "every actual workshop unlock is present at its own level")
        }
        for seed in TRADE_SEEDS {
            testing.expect(t,p.seeds[seed]==(crop_unlock(seed_crop(seed))==i),"seed unlocks are data-driven")
        }
        for animal in TRADE_STOCK {
            testing.expect(t,p.animals[animal]==(beast_unlock(animal)==i),"stock unlocks are data-driven")
        }
        g.level=i-1;g.panel=.Tools
        m:=trade_menu(&g)
        testing.expect(t,m.count==2 && m.rows[1].reason=="Preview" &&
            string(m.rows[1].detail)==string(trade_unlock_names(p)),
            "Tools presents the canonical unlock list as a non-purchase row")
    }
    r:=rl.Rectangle{120,171,726,49}
    q:=trade_copy_rails(r)
    testing.expect(t,q.left+f32(q.title)+15<=q.right-f32(q.action) &&
        q.left>=r.x+10 && q.right<=r.x+r.width-10 && q.detail==702,
        "title, action and detail have distinct inset ranges")
}
