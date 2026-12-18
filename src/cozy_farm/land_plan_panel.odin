package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

land_plan_level_copy :: proc(level,current:int,vi:bool)->string {
    if vi {return "Đã mở" if level<=current else "Kế tiếp" if level==current+1 else "Về sau"}
    return "Unlocked" if level<=current else "Next" if level==current+1 else "Later"
}

land_plan_rect :: proc()->rl.Rectangle {
    return {f32(rl.GetScreenWidth()-878)*0.5,f32(rl.GetScreenHeight()-548)*0.5,878,548}
}
land_plan_chip :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+r.width-245,r.y+17,173,34}
}
land_plan_tab :: proc(r:rl.Rectangle,level:int)->rl.Rectangle {
    return {r.x+24+f32(level-1)*209,r.y+63,198,37}
}
land_plan_back :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+r.width-59,r.y+19,34,30}
}
land_plan_open :: proc(s:^Session) {
    if s.game.panel!=.Tools {return}
    s.land_target=min(s.game.level+1,len(TRADE_UPGRADES))
    s.game.panel=.Land_Plan
}
land_plan_entry :: proc(s:^Session)->bool {
    if s.game.panel!=.Tools {return false}
    if rl.IsKeyPressed(.TAB) || pad_press(.RIGHT_TRIGGER_1) ||
        (frame_mouse_pressed(.LEFT) && rl.CheckCollisionPointRec(rl.GetMousePosition(),land_plan_chip(trade_rect()))) {
        land_plan_open(s)
        return true
    }
    return false
}
land_plan_update :: proc(s:^Session) {
    if s.game.panel!=.Land_Plan {return}
    r:=land_plan_rect()
    click:=frame_mouse_pressed(.LEFT)
    p:=rl.GetMousePosition()
    if ui_back() || rl.IsKeyPressed(.TAB) || pad_press(.RIGHT_TRIGGER_1) ||
        (click && rl.CheckCollisionPointRec(p,land_plan_back(r))) {
        s.game.panel=.Tools
        return
    }
    if ui_left() || ui_up() {s.land_target=max(1,s.land_target-1)}
    else if ui_right() || ui_down() {s.land_target=min(len(TRADE_UPGRADES),s.land_target+1)}
    if click {
        for level in 1..=len(TRADE_UPGRADES) {
            if rl.CheckCollisionPointRec(p,land_plan_tab(r,level)) {s.land_target=level;return}
        }
    }
    // Enter/A is intentionally swallowed, even for the next deed. The Land
    // Office's existing transaction/receipt path is the only purchase action.
}

land_line :: proc(g:^Game,en,vi:string,x,y,width:f32,base:i32,ink:rl.Color) {
    size:=base
    if g.vi_ui {
        for size>12 && f32(vi_width(vi,size))>width {size-=1}
        if f32(vi_width(vi,size))<=width {vi_draw(vi,i32(x),i32(y)-3,size,ink)}
    } else {
        cs:=fmt.ctprintf("%s",en)
        for size>12 && f32(rl.MeasureText(cs,size))>width {size-=1}
        if f32(rl.MeasureText(cs,size))<=width {art_text(cs,x,y,size,ink)}
    }
}

land_plan_goal_copy :: proc(g:^Game,goal:Land_Plan_Goal,vi:bool)->string {
    switch goal {
    case .None: return ""
    case .Make_Room: return "Chừa chỗ trong túi xu rồi bán bánh len." if vi else "Make room in the coin pouch, then sell the Wool Cake."
    case .Buy_Bees: return "Bắt đầu nuôi ong để lấy mật." if vi else "Start keeping bees for honey."
    case .Bee_Pen_Full:
        return "Hết chỗ cho ong; xem mục tìm nhà mới." if vi else "No room for bees. See Rehome in Animal Care."
    case .Save_Bee_Coins:
        gap:=max(0,animal_price(.Bee)-g.coins)
        return fmt.tprintf("Thiếu %d xu để mua ong.",gap) if vi else fmt.tprintf("Coins still needed for bees: %d.",gap)
    case .Find_Bee_Feed: return "Tìm lúa mì hoặc quả mọng để cho ong ăn." if vi else "Find wheat or berries to feed the bees."
    case .Free_Fertilizer_Space:
        return "Chừa một chỗ đựng phân bón rồi thu mật." if vi else "Free one fertilizer space in your bag to collect honey."
    case .Fetch_Honey: return "Lấy một phần mật ong từ rương." if vi else "Take one honey from the chest."
    case .Feed_Bees: return "Cho ong ăn để lấy mật." if vi else "Feed the bees to start a honey ration."
    case .Await_Honey: return "Chờ đàn ong làm xong mẻ mật." if vi else "Let the bees finish their honey."
    case .Collect_Honey: return "Thu mật đã sẵn tại tổ ong." if vi else "Collect honey at the apiary."
    case .Gather_Wool: return "Thu len đã sẵn tại chuồng cừu." if vi else "Collect the ready wool at the sheep pen."
    case .Fetch_Cake: return "Lấy bánh len đã làm trong rương." if vi else "Take your finished Wool Cake from the farmhouse chest."
    case .Fetch_Wool: return "Lấy một phần len trong rương." if vi else "Take one wool from the farmhouse chest."
    case .Buy_Sheep: return "Mua cừu để lấy len." if vi else "Buy a sheep to source wool."
    case .Sheep_Pen_Full: return "Đã hết chỗ cho cừu; xem mục tìm nhà mới." if vi else "No room for sheep. See Rehome in Animal Care."
    case .Save_Sheep_Coins:
        gap:=max(0,animal_price(.Sheep)-g.coins)
        return fmt.tprintf("Thiếu %d xu để mua cừu.",gap) if vi else fmt.tprintf("Coins still needed for sheep: %d.",gap)
    case .Find_Sheep_Feed: return "Tìm lúa mì hoặc bí ngô cho cừu." if vi else "Find wheat or another suitable feed for sheep."
    case .Feed_Sheep: return "Cho cừu ăn để lấy len." if vi else "Feed the sheep to start a wool ration."
    case .Await_Wool: return "Chờ cừu đã ăn tạo len." if vi else "Let the paid wool ration finish."
    case .Free_Wool_Fertilizer: return "Chừa một chỗ đựng phân bón rồi thu len." if vi else "Free one fertilizer space before collecting wool."
    case .Fetch_Wheat:
        n:=max(0,2-g.inv[.Wheat])
        return fmt.tprintf("Lấy %d phần lúa mì trong rương.",n) if vi else fmt.tprintf("Take %d wheat from the farmhouse chest.",n)
    case .Harvest_Wheat: return "Chuẩn bị hai phần lúa mì." if vi else "Set aside two wheat for the cake."
    case .Craft_Cake: return "Đã đủ nguyên liệu: làm bánh len ở xưởng." if vi else "Ingredients ready: craft a Wool Cake at the workshop."
    case .Sell_Cake: return "Mang bánh len đến chợ để bán." if vi else "Take the Wool Cake to the Harvest Market."
    }
    return ""
}

land_plan_draw_entry :: proc(g:^Game) {
    r:=trade_rect();b:=land_plan_chip(r)
    paper,ink:=TRADE_CREAM,TRADE_PINE
    if g.high_contrast {paper,ink=SCENERY_HC_WHITE,SCENERY_HC_INK}
    art_round(b.x,b.y,b.width,b.height,0.26,ink)
    land_line(g,"Plan / Tab / RB","Kế hoạch / Tab / RB",b.x+10,b.y+9,b.width-18,15,paper)
    if g.level==len(TRADE_UPGRADES) {
        land_line(g,fmt.tprintf("All four deeds owned | %d plots open",plot_capacity(g.level)),
            fmt.tprintf("Đã đủ bốn giấy đất | mở %d ô",plot_capacity(g.level)),r.x+25,r.y+167,r.width-50,20,ink)
        land_line(g,"Optional goal: Wool Cake","Mục tiêu tùy chọn: Bánh len",r.x+25,r.y+211,r.width-50,17,ink)
        goal:=land_plan_end_goal(g)
        land_line(g,land_plan_goal_copy(g,goal,false),land_plan_goal_copy(g,goal,true),r.x+25,r.y+239,r.width-50,16,ink)
    }
}

land_plan_draw_amounts :: proc(g:^Game,values:^[Item]int,x,y,w:f32,ink:rl.Color) {
    n:=0
    for item in Item {
        if values[item]<=0 {continue}
        col:=n/4;row:=n%4
        land_line(g,fmt.tprintf("%s: %d",item_name(item),values[item]),
            fmt.tprintf("%s: %d",chest_vi_item(item),values[item]),x+f32(col)*w/2,y+f32(row)*23,w/2-10,14,ink)
        n+=1
    }
    if n==0 {land_line(g,"None","Không còn",x,y,w,14,ink)}
}

land_plan_draw :: proc(s:^Session) {
    g:=&s.game;r:=land_plan_rect();v:=land_plan_view(g,s.land_target)
    paper,ink,card:=TRADE_CREAM,TRADE_INK,BAG_SOFT
    if g.high_contrast {paper,ink,card=SCENERY_HC_WHITE,SCENERY_HC_INK,SCENERY_HC_WHITE}
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{26,33,28,174})
    art_round(r.x-2,r.y-2,r.width+4,r.height+4,0.065,ink)
    art_round(r.x,r.y,r.width,r.height,0.065,paper)
    x,y:=r.x+24,r.y
    land_line(g,"LAND OFFICE | PLAN","QUẦY ĐẤT | KẾ HOẠCH",x,y+23,720,23,ink)
    read_panel_dismiss_art(land_plan_back(r),rl.GetMousePosition(),g.high_contrast)
    for level in 1..=len(TRADE_UPGRADES) {
        b:=land_plan_tab(r,level)
        active:=level==v.target
        art_round(b.x,b.y,b.width,b.height,0.22,ink)
        if !active {art_round(b.x+1,b.y+1,b.width-2,b.height-2,0.22,card)}
        land_line(g,fmt.tprintf("%sL%d | %s","> " if active else "",level,land_plan_level_copy(level,g.level,false)),
            fmt.tprintf("%sCấp %d | %s","> " if active else "",level,land_plan_level_copy(level,g.level,true)),
            b.x+11,b.y+10,b.width-18,16,paper if active else ink)
    }
    if !v.valid {return}
    rx:=r.x+454
    land_line(g,fmt.tprintf("L%d | %s",v.target,TRADE_UPGRADES[v.target-1].title),fmt.tprintf("Giấy đất cấp %d",v.target),x,y+119,407,20,ink)
    land_line(g,fmt.tprintf("Deed coins remaining: %d | Short: %d",v.coin_cost,v.coin_gap),
        fmt.tprintf("Tổng xu mua đất còn lại: %d | Thiếu: %d",v.coin_cost,v.coin_gap),x,y+149,405,16,ink)
    if v.achieved {
        land_line(g,"This deed is already unlocked.","Đã mở giấy đất này.",x,y+188,405,17,ink)
        if v.goal!=.None {
            land_line(g,"Optional goal: Wool Cake","Mục tiêu tùy chọn: Bánh len",x,y+222,405,16,ink)
            land_line(g,land_plan_goal_copy(g,v.goal,false),land_plan_goal_copy(g,v.goal,true),x,y+246,405,15,ink)
        }
    } else {
        land_line(g,"Selected deed: bag / requirement","Giấy đang xem: trong túi / yêu cầu",x,y+180,405,15,ink)
        for need,i in v.needs {
            if need.item==.None {continue}
            yy:=y+207+f32(i)*38
            land_line(g,fmt.tprintf("%s: %d/%d | Chest %d | Find %d",item_name(need.item),need.bag,need.required,need.chest,need.seek),
                fmt.tprintf("%s: %d/%d | Lấy rương %d | Kiếm %d",chest_vi_item(need.item),need.bag,need.required,need.chest,need.seek),x,yy,405,15,ink)
            if need.held>0 {
                land_line(g,fmt.tprintf("Reserved %d for delivery; need %d to keep it.",need.held,need.keep_gap),
                    fmt.tprintf("Dành giao %d; cần thêm %d để giữ hàng.",need.held,need.keep_gap),x+5,yy+17,400,13,ink)
            }
        }
    }
    if v.disposition.receipt.kind==.Upgrade {
        cost:=abs(v.disposition.receipt.total)
        land_line(g,fmt.tprintf("If bought: -%dc | %dc left in pouch",cost,g.coins-cost),
            fmt.tprintf("Nếu mua: -%d xu | còn %d xu",cost,g.coins-cost),rx,y+303,399,13,ink)
        warning,local:=delivery_change_copy(v.disposition.delivery,false),delivery_change_copy(v.disposition.delivery,true)
        if warning!="" {land_line(g,warning,local,rx,y+323,399,13,ink)}
    }
    land_line(g,"Current farm -> selected level","Nông trại hiện tại -> cấp đang xem",rx,y+119,398,18,ink)
    land_line(g,fmt.tprintf("Plantable plots: %d -> %d (%+d)",v.plots_now,v.plots_target,v.plots_target-v.plots_now),
        fmt.tprintf("Số ô ruộng: %d -> %d (%+d)",v.plots_now,v.plots_target,v.plots_target-v.plots_now),rx,y+148,396,16,ink)
    land_line(g,fmt.tprintf("Unfertilized wheat: %d -> %d daylight sec.",v.wheat_now,v.wheat_target),
        fmt.tprintf("Lúa mì không bón: %d -> %d giây ban ngày.",v.wheat_now,v.wheat_target),rx,y+172,396,15,ink)
    land_line(g,fmt.tprintf("Shared animal cap: %d -> %d",v.animals_now,v.animals_target),
        fmt.tprintf("Sức chứa chung vật nuôi: %d -> %d",v.animals_now,v.animals_target),rx,y+198,396,16,ink)
    for beast in Beast {
        if beast==.None {continue}
        n:=int(beast)-1
        land_line(g,fmt.tprintf("%s: %d -> %d",beast_name(beast),v.pens_now[beast],v.pens_target[beast]),
            fmt.tprintf("%s: %d -> %d",care_beast_vi(beast),v.pens_now[beast],v.pens_target[beast]),
            rx+f32(n%2)*195,y+227+f32(n/2)*23,179,15,ink)
    }
    left,right:=rl.Rectangle{x,y+338,408,151},rl.Rectangle{rx,y+338,400,151}
    cards:=[2]rl.Rectangle{left,right}
    for rr in cards {
        art_round(rr.x,rr.y,rr.width,rr.height,0.14,ink)
        art_round(rr.x+1,rr.y+1,rr.width-2,rr.height-2,0.14,card)
    }
    land_line(g,"All remaining deed materials","Tổng nguyên liệu giấy đất còn lại",x+12,y+354,384,16,ink)
    land_line(g,"Raw goods still needed (bag stock only)","Còn thiếu đồ thô (chỉ tính đồ trong túi)",rx+12,y+354,377,16,ink)
    land_plan_draw_amounts(g,&v.direct,x+12,y+385,386,ink)
    land_plan_draw_amounts(g,&v.raw,rx+12,y+385,379,ink)
    land_line(g,"Arrows / D-pad / click: level   |   Tab / RB / Esc / B: back   |   Viewing never buys",
        "Mũi tên / D-pad / nhấp: chọn cấp   |   Tab / RB / Esc / B: về quầy   |   Chỉ xem, không mua",x,y+510,825,15,ink)
}

test_land_plan_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.area=.Town;g.player=STALL_POS[2]+{0,53};g.panel=.Tools;g.demo_mode=true
    g.coins=scaled_trade_price(180);g.inv[.Wheat]=4;g.inv[.Egg]=2
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.TAB)
    test_require(s.game.panel==.Land_Plan && s.land_target==1,"Tab opens Land Office planner at next level")
    qa_press_key(&s,.ENTER)
    tab:=land_plan_tab(land_plan_rect(),4)
    qa_click_screen(&s,{tab.x+tab.width/2,tab.y+tab.height/2})
    qa_press_key(&s,.ENTER)
    snapshot:=s.game;snapshot.panel=g.panel
    test_require(s.game.panel==.Land_Plan && s.land_target==4 && snapshot==g,
        "Land Office planner Enter cannot buy either the next or a distant deed or mutate farming state")
    qa_press_key(&s,.LEFT)
    test_require(s.land_target==3,"Land Office planner keys browse levels")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game==g && profile_entry_status(SAVE_FILE,false)==.Missing,
        "Land Office planner returns to counter without creating a progress file")
    s.game.level=4;s.game.coins=animal_price(.Bee)
    b:=land_plan_chip(trade_rect());qa_click_screen(&s,{b.x+b.width/2,b.y+b.height/2})
    test_require(s.game.panel==.Land_Plan && s.land_target==4 && land_plan_view(&s.game,4).goal==.Buy_Bees,
        "Max farm can open a read-only planner by mouse and see its optional goal")
    fmt.println("QA_TEST_PASS")
}

capture_land_plan :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.area=.Town;g.panel=.Tools;g.player=STALL_POS[2]+{0,53}
    g.day=2;g.inv[.Wheat]=4;g.inv[.Egg]=2
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=2.5}
    land_plan_open(&s)
    qa_render_panel(&s,"qa-land-next.png")
    s.land_target=4;s.game.vi_ui=true;s.game.high_contrast=true
    qa_render_panel(&s,"qa-land-future-vi.png")
    s.game.panel=.Tools;s.game.level=4;s.game.inv[.Wool_Cake]=1
    qa_render_panel(&s,"qa-land-max-vi.png")
    s.game.inv[.Wool_Cake]=0;s.game.inv[.Fertilizer]=INV_LIMIT
    s.game.animals[0]={kind=.Bee,progress=1}
    land_plan_open(&s)
    qa_render_panel(&s,"qa-land-honey-blocked-vi.png")
    s.game.vi_ui=false;s.game.high_contrast=false
    s.game.animals={};s.game.coins=animal_price(.Bee)-1
    qa_render_panel(&s,"qa-land-bee-budget-en.png")
}
