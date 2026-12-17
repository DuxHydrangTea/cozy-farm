package cozy_farm
import rl "vendor:raylib"
import "core:fmt"

ARTISAN_OUTPUTS :: [3]Item{.Berry_Tart,.Sunflower_Crunch,.Moon_Preserve}
pantry_panel_rect :: proc()->rl.Rectangle {return {f32(rl.GetScreenWidth()-838)/2,f32(rl.GetScreenHeight()-475)/2,838,475}}
pantry_panel_row :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {return {r.x+25,r.y+92+42*f32(i),r.width-50,36}}
pantry_panel_update :: proc(s:^Session) {
    s.pantry_index=(clamp(s.pantry_index,0,2)+int(ui_down())-int(ui_up())+3)%3
    if !rl.IsMouseButtonPressed(.LEFT) {return}
    cursor:=rl.GetMousePosition();r:=pantry_panel_rect()
    for i in 0..<3 {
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
    rl.DrawText(item_name(m.item),x,y,16,BAG_INK)
    rl.DrawText(fmt.ctprintf("%d/%d in bag",m.held,m.needed),x+187,y,16,BAG_INK)
    rl.DrawText(pantry_source_label(m),x+314,y,16,BAG_INK)
    if m.next_day>=0 {
        rl.DrawText(fmt.ctprintf("Next unit day %d +%ds",m.next_day,m.next_clock_seconds),x+565,y,14,BAG_INK)
    }
}
pantry_panel_draw :: proc(s:^Session) {
    r:=pantry_panel_rect();x,y:=i32(r.x),i32(r.y)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,164})
    rl.DrawRectangleRounded(r,0.08,12,BAG_CREAM)
    rl.DrawText("ARTISAN PANTRY",x+25,y+22,29,BAG_INK)
    panel_pin_draw(s,r)
    rl.DrawText("Plan ingredients here; make finished goods at the farm workshop.",x+25,y+61,17,BAG_INK)
    outputs:=ARTISAN_OUTPUTS
    for i in 0..<3 {
        row:=pantry_panel_row(r,i);pick:=i==s.pantry_index
        ink:=BAG_CREAM if pick else BAG_INK
        forecast:=pantry_plan(&s.game,outputs[i])
        rl.DrawRectangleRounded(row,0.27,7,BAG_DEEP if pick else BAG_SOFT)
        _=art_artisan_icon(outputs[i],row.x+20,row.y+17,ink)
        rl.DrawText(item_name(outputs[i]),i32(row.x)+42,i32(row.y)+8,17,ink)
        rl.DrawText(fmt.ctprintf("Level %d",forecast.unlock_level),i32(row.x)+269,i32(row.y)+9,15,ink)
        rl.DrawText(pantry_status_label(forecast.status),i32(row.x)+390,i32(row.y)+8,16,ink)
        rl.DrawText(fmt.ctprintf("Up to %d",forecast.max_batches),i32(row.x)+653,i32(row.y)+9,15,ink)
    }
    plan:=pantry_plan(&s.game,outputs[clamp(s.pantry_index,0,2)])
    rl.DrawText("Ingredient check for one batch",x+27,y+244,18,BAG_DEEP)
    for m,i in plan.ingredients {pantry_draw_ingredient(x+28,y+282+32*i32(i),m)}
    rl.DrawText("When shown, the time is for the next extra unit, not the whole order.",x+26,y+389,15,BAG_INK)
    rl.DrawText("Up/Down, D-pad or click: select  /  J or Esc/B: close",x+26,y+438,15,BAG_INK)
}
capture_artisan_panels :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.level=4;g.day=11;g.clock=225;g.demo_mode=true
    g.player=PROCESS_POS;g.inv[.Berry]=3;g.inv[.Egg]=5;g.inv[.Wheat]=7
    g.inv[.Sunflower]=3;g.inv[.Moon_Plum]=2;g.inv[.Pumpkin]=2
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3,pantry_index=1}
    s.game.panel=.Pantry
    qa_render_panel(&s,"qa-artisan-pantry.png")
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
    qa_press_key(&s,.DOWN)
    test_require(s.pantry_index==1 && s.game.inv==before.inv && s.game.clock==before.clock,"artisan preview can change rows without consumption or time")
    plan:=pantry_plan(&s.game,.Sunflower_Crunch)
    test_require(plan.status==.Ready && plan.max_batches==1,"artisan forecast matches available ingredients")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.None,"back closes artisan preview")
    fmt.println("QA_TEST_PASS")
}
