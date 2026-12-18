package cozy_farm_runtime
import rl "vendor:raylib"
import "core:fmt"

PANTRY_PREVIEW_MAX :: 99
pantry_panel_rect :: proc()->rl.Rectangle {return {f32(rl.GetScreenWidth()-838)/2,f32(rl.GetScreenHeight()-493)/2,838,493}}
pantry_panel_row :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {return {r.x+25,r.y+81+28*f32(i),r.width-50,24}}
pantry_quantity_rect :: proc(r:rl.Rectangle,delta:int)->rl.Rectangle {
    return {r.x+252+f32(132 if delta>0 else 0),r.y+255,31,25}
}
pantry_preview_count :: proc(s:^Session)->int {return clamp(s.pantry_batches,1,PANTRY_PREVIEW_MAX)}
pantry_change_count :: proc(s:^Session,delta:int) {
    s.pantry_withdraw_review={}
    s.pantry_batches=clamp(pantry_preview_count(s)+delta,1,PANTRY_PREVIEW_MAX)
}
pantry_panel_update :: proc(s:^Session) {
    count:=len(TRADE_RECIPES)
    move:=int(ui_down())-int(ui_up())
    delta:=int(ui_right())-int(ui_left())
    next:=(clamp(s.pantry_index,0,count-1)+move+count)%count
    if next!=s.pantry_index {
        s.pantry_index=next
        s.pantry_withdraw_review={}
    }
    if delta!=0 {pantry_change_count(s,delta*(5 if bulk_held() else 1))}
    if move!=0 || delta!=0 {return}
    clicked:=frame_mouse_pressed(.LEFT)
    cursor:=rl.GetMousePosition();r:=pantry_panel_rect()
    if clicked {
        if rl.CheckCollisionPointRec(cursor,pantry_quantity_rect(r,-1)) {pantry_change_count(s,-1);return}
        if rl.CheckCollisionPointRec(cursor,pantry_quantity_rect(r,1)) {pantry_change_count(s,1);return}
        for i in 0..<count {
            if rl.CheckCollisionPointRec(cursor,pantry_panel_row(r,i)) {
                s.pantry_index=i;s.pantry_withdraw_review={}
                return
            }
        }
        if rl.CheckCollisionPointRec(cursor,pantry_withdraw_rect(r)) {pantry_withdraw_accept(s);return}
    }
    if ui_accept() {pantry_withdraw_accept(s)}
}

pantry_status_label :: proc(status:Pantry_Status)->cstring {
    switch status {
    case .Ready: return "Ready at workshop"
    case .Short: return "Needs ingredients"
    case .Locked: return "Upgrade needed"
    case .Output_Full: return "Output bag is full"
    case .Unknown_Recipe,.Invalid_Count: return "Unavailable"
    }
    return ""
}
pantry_source_label :: proc(m:Pantry_Ingredient)->cstring {
    switch m.source {
    case .Bag: return "In bag"
    case .Harvest: return "Collect ripe crops"
    case .Growing: return "Already growing"
    case .Sow: return "Plant a seed"
    case .Wait_Season: return fmt.ctprintf("Planting season in %d days",m.days_until_season)
    case .Buy_Seed: return "Seeds at Shop Town"
    case .Free_Plot: return "Free up an unlocked plot"
    case .Recovery_Seed: return "Starter seed recovery"
    case .Collect: return "Collect product at pen"
    case .Producing: return "Fed and producing"
    case .Feed: return "Feed a hungry animal"
    case .Buy_Animal: return "Livestock at Shop Town"
    case .Unlock: return fmt.ctprintf("Unlock at farm level %d",m.unlock_level)
    case .Unknown: return "Find in workshop or trade"
    case .Sow_With_Fertilizer: return "Sow with fertilizer"
    case .Find_Feed: return "Find suitable feed"
    case .Animal_Coins: return fmt.ctprintf("Livestock: %dc short",m.animal_coin_gap)
    case .Animal_Space: return "No livestock space"
    case .Too_Late: return "Too late for this source"
    }
    return ""
}

pantry_source_vi :: proc(m:Pantry_Ingredient)->cstring {
    switch m.source {
    case .Bag: return "Trong túi"
    case .Harvest: return "Thu cây đã chín"
    case .Growing: return "Cây đang lớn"
    case .Sow: return "Gieo hạt"
    case .Wait_Season: return fmt.ctprintf("Còn %d ngày tới vụ",m.days_until_season)
    case .Buy_Seed: return "Mua hạt ở thị trấn"
    case .Free_Plot: return "Chừa ô ruộng trống"
    case .Recovery_Seed: return "Hạt giống cứu trợ"
    case .Collect: return "Thu ở khu nuôi"
    case .Producing: return "Đã ăn, đang làm"
    case .Feed: return "Cho vật nuôi ăn"
    case .Buy_Animal: return "Mua vật nuôi ở thị trấn"
    case .Unlock: return fmt.ctprintf("Mở ở cấp %d",m.unlock_level)
    case .Unknown: return "Tìm ở xưởng hoặc chợ"
    case .Sow_With_Fertilizer: return "Gieo và bón phân"
    case .Find_Feed: return "Tìm thức ăn phù hợp"
    case .Animal_Coins: return fmt.ctprintf("Mua vật nuôi: thiếu %d xu",m.animal_coin_gap)
    case .Animal_Space: return "Hết chỗ nuôi"
    case .Too_Late: return "Quá muộn cho nguồn này"
    }
    return ""
}

pantry_vi_status :: proc(status:Pantry_Status)->string {
    switch status {
    case .Ready: return "Có thể làm ở xưởng"
    case .Short: return "Thiếu nguyên liệu"
    case .Locked: return "Cần nâng cấp"
    case .Output_Full: return "Túi đã đầy món này"
    case .Unknown_Recipe,.Invalid_Count: return "Chưa dùng được"
    }
    return ""
}

pantry_draw_ingredient :: proc(x,y:i32,m:Pantry_Ingredient,vi,pad:bool) {
    if m.item==.None {return}
    copy:=pantry_ingredient_copy(m,vi,pad)
    label:=chest_vi_item(m.item) if vi else string(item_name(m.item))
    width:=vi_width(label,15) if vi else rl.MeasureText(fmt.ctprintf("%s",label),15)
    shift:=item_icon_caption_offset(m.item,f32(x),f32(y+3),width,157)
    field_draft_text(vi,label,label,f32(x)+shift,f32(y),157-shift,15,BAG_DEEP)
    parts:=[6]cstring{copy.need,copy.chest,copy.source,copy.progress,copy.eta_day,copy.eta}
    px:=[6]f32{168,168,415,415,624,624}
    py:=[6]f32{0,15,0,15,0,15}
    widths:=[6]f32{233,233,196,196,148,148}
    for line,i in parts {
        if line==nil {continue}
        txt:=string(line)
        ink:=BAG_DEEP if i==1 || i>=3 else BAG_INK
        size:=i32(14 if i==0 || i==2 else 12)
        field_draft_text(vi,txt,txt,f32(x)+px[i],f32(y)+py[i],widths[i],size,ink)
    }
}
pantry_panel_draw :: proc(s:^Session) {
    r:=pantry_panel_rect();x,y:=i32(r.x),i32(r.y)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,164})
    rl.DrawRectangleRounded(r,0.08,12,BAG_CREAM)
    vi:=s.game.vi_ui
    field_draft_text(vi,"ARTISAN PANTRY","KHO CÔNG THỨC",f32(x+25),f32(y+22),570,29,BAG_INK)
    panel_pin_draw(s,r)
    field_draft_text(vi,"Plan ingredients here. Craft at the workshop.",
        "Xem nguyên liệu ở đây, làm món tại xưởng.",f32(x+25),f32(y+61),768,15,BAG_INK)
    pad:=pad_hint_ready()
    batches:=pantry_preview_count(s)
    selected:=clamp(s.pantry_index,0,len(TRADE_RECIPES)-1)
    plan:Pantry_Plan
    for recipe,i in TRADE_RECIPES {
        row:=pantry_panel_row(r,i);pick:=i==selected
        ink:=BAG_CREAM if pick else BAG_INK
        forecast:=pantry_plan(&s.game,recipe.output,batches,pick)
        if pick {plan=forecast}
        rl.DrawRectangleRounded(row,0.27,7,BAG_DEEP if pick else BAG_SOFT)
        if !item_icon_draw(recipe.output,row.x+12,row.y+4) {
            _=art_artisan_icon(recipe.output,row.x+20,row.y+12,ink)
        }
        field_draft_text(vi,string(item_name(recipe.output)),chest_vi_item(recipe.output),row.x+42,row.y+5,214,16,ink)
        field_draft_text(vi,fmt.tprintf("Level %d",forecast.unlock_level),fmt.tprintf("Cấp %d",forecast.unlock_level),row.x+269,row.y+5,113,14,ink)
        field_draft_text(vi,string(pantry_status_label(forecast.status)),pantry_vi_status(forecast.status),row.x+390,row.y+5,172,14,ink)
        binding:="RT+A" if pad else "Shift+Enter"
        field_draft_text(vi,fmt.tprintf("Total %d | %s %d",forecast.max_batches,binding,forecast.workshop_batch),
            fmt.tprintf("Tổng %d | %s %d",forecast.max_batches,binding,forecast.workshop_batch),row.x+568,row.y+5,204,14,ink)
    }
    field_draft_text(vi,"Ingredient check","Kiểm tra nguyên liệu",f32(x+27),f32(y+259),207,18,BAG_DEEP)
    minus,plus:=pantry_quantity_rect(r,-1),pantry_quantity_rect(r,1)
    rl.DrawRectangleRounded(minus,0.25,6,BAG_SOFT)
    rl.DrawRectangleRounded(plus,0.25,6,BAG_SOFT)
    rl.DrawText("-",i32(minus.x)+11,i32(minus.y)+4,17,BAG_INK)
    rl.DrawText("+",i32(plus.x)+9,i32(plus.y)+4,17,BAG_INK)
    field_draft_text(vi,fmt.tprintf("Plan %d",batches),fmt.tprintf("Mẻ %d",batches),f32(x+290),f32(y+261),86,14,BAG_INK)
    pantry_withdraw_draw(s,r,pad)
    for m,i in plan.ingredients {pantry_draw_ingredient(x+28,y+296+37*i32(i),m,vi,pad)}
    shared,shopping:=pantry_capacity_copy(plan.capacity,vi)
    inputs:=pantry_shared_inputs_copy(plan.capacity,vi)
    if shared=="" && inputs=="" {shared="Forecast dates show the next available unit.";if vi {shared="Mốc dự báo dành cho phần tiếp theo."}}
    if inputs!="" {field_draft_text(vi,inputs,inputs,f32(x+26),f32(y+443),r.width-52,14,BAG_INK)}
    field_draft_text(vi,shared,shared,f32(x+26),f32(y+406),r.width-52,14,BAG_INK)
    if shopping!="" {field_draft_text(vi,shopping,shopping,f32(x+26),f32(y+425),r.width-52,14,BAG_INK)}
    field_draft_text(s.game.vi_ui,
        "D-pad up/down: recipe | left/right: batches | RT + left/right: 5 | B: close" if pad else
            "Up/down: recipe | left/right: batches | Shift + left/right: 5 | J/Esc: close",
        "D-pad lên/xuống: món | trái/phải: số mẻ | RT + trái/phải: 5 | B: đóng" if pad else
            "Lên/xuống: món | trái/phải: số mẻ | Shift + trái/phải: 5 | J/Esc: đóng",
        f32(x+26),f32(y+463),r.width-52,14,BAG_INK)
}
capture_artisan_panels :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    if o.qa_farm_structures {fmt.printf("QA_WORKSHOP_BAKE=%v\n",workshop_bake_assets_open())}
    defer workshop_bake_assets_close()
    g:=new_game();g.level=4;g.day=11;g.clock=225;g.demo_mode=true
    g.player=PROCESS_POS;g.inv[.Berry]=3;g.inv[.Egg]=5;g.inv[.Wheat]=7
    g.inv[.Sunflower]=3;g.inv[.Moon_Plum]=2;g.inv[.Pumpkin]=2
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3,pantry_index=4,pantry_batches=3}
    s.game.panel=.Pantry
    qa_render_panel(&s,"qa-artisan-pantry.png")
    s.pantry_index=0; s.pantry_batches=5
    s.game.stash[.Wheat]=2; s.game.plots[0]={crop=.Wheat,growth=1}
    s.game.plots[1]={crop=.Wheat,growth=0.5};s.game.animals[0]={kind=.Chicken,feed=32,progress=0.5}
    qa_render_panel(&s,"qa-artisan-pantry-short.png")
    s.game.panel=.Processor
    qa_render_panel(&s,"qa-artisan-workshop.png")

    g=new_game();g.level=2;g.day=9;g.vi_ui=true;g.demo_mode=true;g.high_contrast=true
    g.inv={};g.stash={};g.inv[.Fertilizer]=INV_LIMIT-1
    g.animals[0]={kind=.Cow,progress=1};g.animals[1]={kind=.Chicken,progress=1}
    g.panel=.Pantry;g.player=PROCESS_POS
    s={game=g,camera=fit_camera(g.player,g.player,1),pantry_index=1,pantry_batches=1}
    qa_render_panel(&s,"qa-pantry-shared-fertilizer-vi.png")
    s.game.animals={};s.game.coins=animal_price(.Cow);s.game.vi_ui=false
    qa_render_panel(&s,"qa-pantry-shared-livestock-en.png")

    s.game.level=3;s.game.vi_ui=true
    s.game.inv[.Egg]=1;s.game.inv[.Wheat_Seed]=1;s.game.inv[.Sunflower_Seed]=1
    s.pantry_index=4
    for i in 0..<plot_capacity(s.game.level)-1 {s.game.plots[i]={crop=.Berry,growth=0.25}}
    qa_render_panel(&s,"qa-pantry-shared-plots-vi.png")

    g=new_game();g.day=LAST_PLAYABLE_DAY;g.clock=DUSK;g.demo_mode=true;g.vi_ui=true;g.player=PROCESS_POS
    g.animals[0]={kind=.Chicken,feed=1};g.panel=.Pantry
    s={game=g,camera=fit_camera(g.player,g.player,1),pantry_index=0,pantry_batches=1}
    qa_render_panel(&s,"qa-pantry-final-day-vi.png")

    g=pantry_shared_feed_fixture()
    g.demo_mode=true;g.panel=.Pantry;g.player=PROCESS_POS
    s={game=g,camera=fit_camera(g.player,g.player,1),pantry_index=1,pantry_batches=1}
    qa_render_panel(&s,"qa-pantry-shared-feed-en.png")
    s.game.vi_ui=true;s.game.high_contrast=true
    s.game.quests.records[0][0]=chest_quest_loss_fixture(.Wheat,1,s.game.day)
    qa_render_panel(&s,"qa-pantry-feed-held-vi.png")
    g=pantry_late_amend_fixture()
    g.demo_mode=true;g.panel=.Pantry;g.player=PROCESS_POS;g.vi_ui=true
    s={game=g,camera=fit_camera(g.player,g.player,1),pantry_index=4,pantry_batches=1}
    qa_render_panel(&s,"qa-pantry-shared-amendment-vi.png")
    if o.qa_farm_structures {capture_workshop_bake_receipt()}
}


// A real pair of dispatches in a disposable crafting session, not invented receipts.
capture_workshop_bake_receipt :: proc() {
    saved:=trade_view
    defer trade_view=saved
    g:=new_game();g.demo_mode=true;g.panel=.Processor;g.level=4;g.day=12;g.clock=152
    g.player=PROCESS_POS;g.inv[.Wheat]=2;g.inv[.Egg]=1
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=0}
    trade_view={panel=.Processor,focus=-1}
    m:=trade_menu(&s.game)
    r:=trade_dispatch(&s.game,&trade_view,&m,6,1,true,false,false,0)
    test_require(r.kind==.Craft && r.item==.Bread && r.count==1 && s.game.inv[.Bread]==1 &&
        workshop_bake_receipt_visible(&s.game,&trade_view),"Farm R5 native bake badge follows an actual bread craft")
    qa_render_panel(&s,"qa-bake-receipt.png")
    m=trade_menu(&s.game)
    r=trade_dispatch(&s.game,&trade_view,&m,6,1,true,false,false,0)
    test_require(r.kind==.None && trade_view.refusal!="" && !workshop_bake_receipt_visible(&s.game,&trade_view),
        "Farm R5 native short ingredients refuse an extra craft without an oven badge")
    qa_render_panel(&s,"qa-bake-short.png")
    s.game.inv[.Bread]=INV_LIMIT;s.game.inv[.Wheat]=2;s.game.inv[.Egg]=1
    m=trade_menu(&s.game)
    r=trade_dispatch(&s.game,&trade_view,&m,6,1,true,false,false,0)
    test_require(r.kind==.None && s.game.inv[.Bread]==INV_LIMIT && s.game.inv[.Wheat]==2 &&
        !workshop_bake_receipt_visible(&s.game,&trade_view),
        "Farm R5 native full output retains original batch guard and no oven badge")
    qa_render_panel(&s,"qa-bake-output-full.png")
    trade_view.refusal=""
    paired_workshop_open(&trade_view.paired)
    qa_render_panel(&s,"qa-bake-paired.png")
    trade_view.paired={}
    s.game.high_contrast=true
    qa_render_panel(&s,"qa-bake-contrast.png")
}

test_artisan_pantry_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.level=3;g.inv[.Sunflower]=1;g.inv[.Egg]=2;g.inv[.Wheat]=3
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.J)
    test_require(s.game.panel==.Pantry && s.pantry_index==0,"J opens read-only artisan pantry")
    before:=s.game
    qa_press_key(&s,.UP)
    test_require(s.pantry_index==len(TRADE_RECIPES)-1,"pantry navigation wraps across all workshop recipes")
    qa_press_key(&s,.UP)
    test_require(TRADE_RECIPES[s.pantry_index].output==.Sunflower_Crunch,"pantry includes the tier three artisan recipe")
    qa_press_key(&s,.RIGHT)
    r:=pantry_panel_rect()
    plus:=pantry_quantity_rect(r,1)
    qa_click_screen(&s,{plus.x+12,plus.y+12})
    test_require(pantry_preview_count(&s)==3 && s.game.inv==before.inv && s.game.stash==before.stash &&
        s.game.clock==before.clock,"keyboard and mouse choose batch count without consumption or time")
    plan:=pantry_plan(&s.game,.Sunflower_Crunch,pantry_preview_count(&s))
    test_require(plan.status==.Short && plan.max_batches==1 && plan.ingredients[0].missing==2,
        "pantry preview tracks the selected batch count and actual inventory")
    first:=pantry_panel_row(r,0)
    qa_click_screen(&s,{first.x+12,first.y+12})
    test_require(s.pantry_index==0 && pantry_preview_count(&s)==3,"recipe clicking keeps requested batch count")
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.LEFT_SHIFT),0,0,0}})
    qa_press_key(&s,.RIGHT)
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.LEFT_SHIFT),0,0,0}})
    test_require(pantry_preview_count(&s)==8,"Shift+Right previews five extra batches")
    pantry_change_count(&s,-10)
    test_require(pantry_preview_count(&s)==1,"batch selection never reaches zero")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.None,"back closes artisan preview")
    test_pantry_exact_withdraw_ui()
    test_paired_workshop_ui()
    fmt.println("QA_TEST_PASS")
}
