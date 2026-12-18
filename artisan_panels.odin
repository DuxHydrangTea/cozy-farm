package cozy_farm
import rl "vendor:raylib"
import "core:fmt"

PANTRY_PREVIEW_MAX :: 99
pantry_panel_rect :: proc()->rl.Rectangle {return {f32(rl.GetScreenWidth()-838)/2,f32(rl.GetScreenHeight()-475)/2,838,475}}
pantry_panel_row :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {return {r.x+25,r.y+81+28*f32(i),r.width-50,24}}
pantry_quantity_rect :: proc(r:rl.Rectangle,delta:int)->rl.Rectangle {
    return {r.x+252+f32(132 if delta>0 else 0),r.y+255,31,25}
}
pantry_preview_count :: proc(s:^Session)->int {return clamp(s.pantry_batches,1,PANTRY_PREVIEW_MAX)}
pantry_change_count :: proc(s:^Session,delta:int) {
    s.pantry_batches=clamp(pantry_preview_count(s)+delta,1,PANTRY_PREVIEW_MAX)
}
pantry_panel_update :: proc(s:^Session) {
    count:=len(TRADE_RECIPES)
    s.pantry_index=(clamp(s.pantry_index,0,count-1)+int(ui_down())-int(ui_up())+count)%count
    delta:=int(ui_right())-int(ui_left())
    if delta!=0 {pantry_change_count(s,delta*(5 if bulk_held() else 1))}
    if !frame_mouse_pressed(.LEFT) {return}
    cursor:=rl.GetMousePosition();r:=pantry_panel_rect()
    if rl.CheckCollisionPointRec(cursor,pantry_quantity_rect(r,-1)) {pantry_change_count(s,-1);return}
    if rl.CheckCollisionPointRec(cursor,pantry_quantity_rect(r,1)) {pantry_change_count(s,1);return}
    for i in 0..<count {
        if rl.CheckCollisionPointRec(cursor,pantry_panel_row(r,i)) {s.pantry_index=i;return}
    }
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
    }
    return ""
}
pantry_draw_ingredient :: proc(x,y:i32,m:Pantry_Ingredient) {
    if m.item==.None {return}
    copy:=pantry_ingredient_copy(m)
    trade_fit_text(item_name(m.item),f32(x),f32(y),156,16,BAG_INK)
    trade_fit_text(copy.need,f32(x+168),f32(y),233,14,BAG_INK)
    trade_fit_text(copy.chest,f32(x+168),f32(y+15),233,12,BAG_DEEP)
    trade_fit_text(copy.source,f32(x+415),f32(y),196,14,BAG_INK)
    trade_fit_text(copy.progress,f32(x+415),f32(y+15),196,12,BAG_DEEP)
    trade_fit_text(copy.eta,f32(x+624),f32(y),148,12,BAG_INK)
}
pantry_panel_draw :: proc(s:^Session) {
    r:=pantry_panel_rect();x,y:=i32(r.x),i32(r.y)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,164})
    rl.DrawRectangleRounded(r,0.08,12,BAG_CREAM)
    rl.DrawText("ARTISAN PANTRY",x+25,y+22,29,BAG_INK)
    panel_pin_draw(s,r)
    rl.DrawText("Plan ingredients here; make finished goods at the farm workshop.",x+25,y+61,17,BAG_INK)
    pad:=pad_hint_ready()
    batches:=pantry_preview_count(s)
    selected:=clamp(s.pantry_index,0,len(TRADE_RECIPES)-1)
    plan:Pantry_Plan
    for recipe,i in TRADE_RECIPES {
        row:=pantry_panel_row(r,i);pick:=i==selected
        ink:=BAG_CREAM if pick else BAG_INK
        forecast:=pantry_plan(&s.game,recipe.output,batches)
        if pick {plan=forecast}
        rl.DrawRectangleRounded(row,0.27,7,BAG_DEEP if pick else BAG_SOFT)
        _=art_artisan_icon(recipe.output,row.x+20,row.y+12,ink)
        rl.DrawText(item_name(recipe.output),i32(row.x)+42,i32(row.y)+4,16,ink)
        rl.DrawText(fmt.ctprintf("Level %d",forecast.unlock_level),i32(row.x)+269,i32(row.y)+5,14,ink)
        rl.DrawText(pantry_status_label(forecast.status),i32(row.x)+390,i32(row.y)+4,15,ink)
        binding:="RT+A" if pad else "Shift+Enter"
        trade_fit_text(fmt.ctprintf("Total %d | %s %d",forecast.max_batches,binding,forecast.workshop_batch),
            row.x+568,row.y+5,204,14,ink)
    }
    rl.DrawText("Ingredient check",x+27,y+259,18,BAG_DEEP)
    minus,plus:=pantry_quantity_rect(r,-1),pantry_quantity_rect(r,1)
    rl.DrawRectangleRounded(minus,0.25,6,BAG_SOFT)
    rl.DrawRectangleRounded(plus,0.25,6,BAG_SOFT)
    rl.DrawText("-",i32(minus.x)+11,i32(minus.y)+4,17,BAG_INK)
    rl.DrawText("+",i32(plus.x)+9,i32(plus.y)+4,17,BAG_INK)
    trade_fit_text(fmt.ctprintf("Plan %d",batches),f32(x+290),f32(y+261),86,14,BAG_INK)
    for m,i in plan.ingredients {pantry_draw_ingredient(x+28,y+296+37*i32(i),m)}
    rl.DrawText("Planning only. Totals use your bag. Forecasts show the next unit.",x+26,y+410,14,BAG_INK)
    field_draft_text(s.game.vi_ui,
        "D-pad up/down: recipe | left/right: batches | RT + left/right: 5 | B: close" if pad else
            "Up/down: recipe | left/right: batches | Shift + left/right: 5 | J/Esc: close",
        "D-pad lên/xuống: món | trái/phải: số mẻ | RT + trái/phải: 5 | B: đóng" if pad else
            "Lên/xuống: món | trái/phải: số mẻ | Shift + trái/phải: 5 | J/Esc: đóng",
        f32(x+26),f32(y+443),r.width-52,14,BAG_INK)
}
capture_artisan_panels :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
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
    fmt.println("QA_TEST_PASS")
}
