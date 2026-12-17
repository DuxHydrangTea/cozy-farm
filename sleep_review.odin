package cozy_farm
import rl "vendor:raylib"
import "core:fmt"

sleep_review_needed :: proc(g:^Game) -> bool {
    report:=farm_dusk_report(g)
    due,_:=quest_due_today(g)
    return due>0 || report.plots_ready>0 || report.animals_ready>0
}
start_sleep :: proc(g:^Game) {
    if !night(g.clock) {tell(g,"Come back after dusk to sleep.");return}
    if sleep_review_needed(g) {
        g.panel=.Sleep_Check
        return
    }
    finish_sleep(g)
}
finish_sleep :: proc(g:^Game) {
    if !night(g.clock) {return}
    g.panel=.None
    old_season:=season(g.day)
    advance_day(g)
    npc_update(g,0)
    if g.demo_mode {tell(g,"A new morning. Demo did not access your save.")}
    else {
        save_morning(g)
        if old_season!=season(g.day) && g.notice=="A new morning. Progress saved." {
            labels:=[4]string{"Spring begins. Progress saved.","Summer begins. Progress saved.","Autumn begins. Progress saved.","Winter begins. Progress saved."}
            tell(g,labels[season(g.day)])
        }
    }
}
sleep_rect :: proc() -> rl.Rectangle {
    return {f32(rl.GetScreenWidth()-654)/2,f32(rl.GetScreenHeight()-420)/2,654,420}
}
sleep_buttons :: proc(r:rl.Rectangle) -> (rl.Rectangle,rl.Rectangle) {
    return {r.x+25,r.y+r.height-72,285,43},{r.x+332,r.y+r.height-72,296,43}
}
sleep_review_update :: proc(g:^Game) {
    if ui_accept() || rl.IsKeyPressed(.E) {finish_sleep(g);return}
    if !rl.IsMouseButtonPressed(.LEFT) {return}
    stay,rest:=sleep_buttons(sleep_rect())
    pointer:=rl.GetMousePosition()
    if rl.CheckCollisionPointRec(pointer,stay) {g.panel=.None}
    else if rl.CheckCollisionPointRec(pointer,rest) {finish_sleep(g)}
}
dusk_eta_label :: proc(seconds:int) -> cstring {
    if seconds<0 {return "none pending"}
    if seconds==0 {return "ready now"}
    return fmt.ctprintf("%d sec of daylight",seconds)
}
sleep_review_draw :: proc(g:^Game) {
    r:=sleep_rect()
    x,y:=i32(r.x),i32(r.y)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,164})
    rl.DrawRectangleRounded(r,0.08,12,BAG_CREAM)
    rl.DrawText("BEFORE YOU REST",x+26,y+24,31,BAG_INK)
    seasons:=[4]cstring{"Spring","Summer","Autumn","Winter"}
    subtitle:=fmt.ctprintf("Day %d now  /  Day %d after sleep  /  %s, %s tomorrow",g.day,g.day+1,seasons[season(g.day+1)],weather_name(g.day+1))
    rl.DrawText(subtitle,x+27,y+70,17,BAG_DEEP)
    report:=farm_dusk_report(g)
    due,ready:=quest_due_today(g)
    rl.DrawText(fmt.ctprintf("Plots ready: %d   /   Next crop: %s",report.plots_ready,dusk_eta_label(report.next_crop_seconds)),x+28,y+120,18,BAG_INK)
    rl.DrawText(fmt.ctprintf("Products ready: %d   /   Next animal: %s",report.animals_ready,dusk_eta_label(report.next_animal_seconds)),x+28,y+155,18,BAG_INK)
    rl.DrawText("Ripe crops and finished animal products will wait overnight.",x+28,y+197,17,BAG_DEEP)
    if due>0 {
        rl.DrawCircle(x+37,y+245,7,{196,87,75,255})
        warning:=fmt.ctprintf("%d accepted deliveries expire tonight; %d can be filled now.",due,ready)
        rl.DrawText(warning,x+54,y+237,17,BAG_INK)
        rl.DrawText("Keep playing to deliver before you sleep.",x+28,y+273,17,BAG_DEEP)
    } else {
        rl.DrawText("No accepted deliveries expire tonight.",x+28,y+237,17,BAG_DEEP)
    }
    stay,rest:=sleep_buttons(r)
    rl.DrawRectangleRounded(stay,0.29,8,BAG_SOFT)
    rl.DrawRectangleRounded(rest,0.29,8,BAG_DEEP)
    rl.DrawText("Keep playing   Esc / B",i32(stay.x)+20,i32(stay.y)+12,18,BAG_INK)
    rl.DrawText("Sleep   E / Enter / A",i32(rest.x)+20,i32(rest.y)+12,18,BAG_CREAM)
}
capture_dusk_review :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game()
    g.level=2;g.day=7;g.clock=520;g.player=BED_POS
    g.plots[0]={.Wheat,1,false}
    g.plots[1]={.Berry,0.67,true}
    g.animals[0]={.Chicken,0,1}
    g.animals[1]={.Cow,47,0.49}
    start_sleep(&g)
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=2}
    qa_render_panel(&s,"qa-dusk-review.png")
}
test_dusk_sleep :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game()
    g.clock=520;g.day=7;g.player=BED_POS;g.demo_mode=true
    g.plots[0]={.Wheat,1,false}
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=2}
    qa_press_key(&s,.E)
    test_require(s.game.panel==.Sleep_Check && s.game.day==7,"ripe crop opens bedtime review, not sleep")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.None && s.game.day==7 && s.game.plots[0].crop==.Wheat,"cancel keeps day and crop unchanged")
    qa_press_key(&s,.E)
    qa_press_key(&s,.ENTER)
    test_require(s.game.panel==.None && s.game.day==8 && s.game.clock>=0 && s.game.clock<1,"confirm advances one morning and changes season")
    test_require(s.game.plots[0].growth==1 && season(s.game.day)==1,"ripe crop persists across overnight season rollover")
    before:=s.game.day
    qa_press_key(&s,.E)
    test_require(s.game.day==before && s.game.panel==.None,"daylight bed interaction cannot skip time")
    fmt.println("QA_TEST_PASS")
}


QA_BED_MARKER :: "COZY FARM ISOLATED BED SAVE\n"
qa_verify_bed_marker :: proc() {
    raw,state:=save_read("qa-bed.marker")
    defer if raw!=nil {delete(raw)}
    test_require(state==.OK && string(raw)==QA_BED_MARKER,"bed-save requires dedicated fixture marker")
}
test_bed_save :: proc() {
    qa_verify_bed_marker()
    g:=new_game()
    test_require(load_progress_guarded(&g,SAVE_FILE,&g.save_token)==.Missing,"bed save refuses existing progress at fixture path")
    g.day=7;g.clock=DUSK;g.coins=209;g.player=BED_POS
    g.plots[0]={.Wheat,0.6,true}
    start_sleep(&g)
    test_require(g.panel==.None && g.day==8 && g.clock==0,"quiet farm sleeps directly into next season")
    test_require(g.notice=="Summer begins. Progress saved.","normal bed autosave announces the new season")
    fmt.println("QA_TEST_PASS")
}
test_bed_save_read :: proc() {
    qa_verify_bed_marker()
    g:=new_game()
    test_require(load_progress_guarded(&g,SAVE_FILE,&g.save_token)==.OK,"fresh process reopens actual bed autosave")
    test_require(g.day==8 && g.clock==0 && g.coins==209 && g.player==BED_POS,"dawn/season/position and finances persisted through sleep")
    test_require(g.plots[0].crop==.Wheat && g.plots[0].growth==0.6 && g.plots[0].fertilized,"sleep preserves not-ready crops and fertilizer")
    world_step(&g,1)
    test_require(g.plots[0].growth>0.6,"preserved crop resumes growing on the next morning")
    fmt.println("QA_TEST_PASS")
}
