package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

TOWN_BENCH_POINT :: rl.Vector2{880,464}
TOWN_BENCH_REACH :: f32(25)
TOWN_BENCH_SKIP :: f32(15)
TOWN_BENCH_SOURCE :: rl.Rectangle{33,6,31,21}
town_bench_atlas:Character_Atlas

town_bench_assets_open :: proc() {
    _=character_atlas_open(&town_bench_atlas,"assets/Outdoor decoration/Benches.png",64,32)
}
town_bench_assets_close :: proc() {character_atlas_close(&town_bench_atlas)}

town_bench_near :: proc(g:^Game)->bool {
    return g.area==.Town && distance_sq(g.player,TOWN_BENCH_POINT)<=TOWN_BENCH_REACH*TOWN_BENCH_REACH
}

town_bench_can_open :: proc(s:^Session)->bool {
    g:=&s.game
    return g.panel==.None && s.fade<=0 && !s.studio.active && !s.focus_active &&
        !s.window_pause.blocked && town_bench_near(g) && target_at(g,g.player).kind==.None
}

town_bench_open :: proc(s:^Session,intended:bool)->bool {
    if !intended || !town_bench_can_open(s) {return false}
    s.game.panel=.Town_Bench
    s.game.is_walking=false
    s.photo_requested=false
    s.town_bench_pointer=0
    return true
}

town_bench_open_input :: proc(s:^Session,changed:bool)->bool {
    if changed || !town_bench_can_open(s) {return false}
    keyboard:=rl.IsKeyPressed(.E)
    pad:=pad_press(.RIGHT_FACE_DOWN) && !pad_hold(.LEFT_TRIGGER_1) && !pad_hold(.RIGHT_TRIGGER_1) &&
        !pad_hold(.LEFT_TRIGGER_2) && !pad_hold(.RIGHT_TRIGGER_2)
    click:=false
    if frame_mouse_pressed(.LEFT) {
        w:=rl.GetScreenToWorld2D(rl.GetMousePosition(),s.camera)
        b:=TOWN_BENCH_POINT
        click=rl.CheckCollisionPointRec(w,{b.x-34,b.y-43,68,47}) ||
            rl.CheckCollisionPointRec(rl.GetMousePosition(),town_bench_offer_rect(s.camera))
    }
    if int(keyboard)+int(pad)+int(click)!=1 {return false}
    return town_bench_open(s,true)
}

Town_Bench_Wait :: struct {seconds:f64,opens:bool}

town_bench_wait :: proc(g:^Game)->Town_Bench_Wait {
    if !town_bench_near(g) || g.day>=LAST_PLAYABLE_DAY || !(g.clock>=0 && g.clock<DUSK) {return {}}
    exact:=timing_exact(&g.timing.clock,g.clock)
    to_open:=f64(FESTIVAL_OPEN)-exact
    if festival_phase(g)==.Before_Open && to_open>0 && to_open<=f64(TOWN_BENCH_SKIP) && FESTIVAL_OPEN<=DUSK {
        return {to_open,true}
    }
    left:=clamp(f64(DUSK)-exact,0,f64(TOWN_BENCH_SKIP))
    delta:=f32(left)
    // Round toward zero at a fractional daylight cutoff, never past dusk.
    if f64(delta)>left && delta>0 {delta=transmute(f32)(transmute(u32)delta-1)}
    return {seconds=f64(delta)}
}

town_bench_duration :: proc(g:^Game)->f32 {return f32(town_bench_wait(g).seconds)}

Town_Bench_Action :: enum {None,Wait,Exit}

town_bench_apply :: proc(s:^Session,key,pad,click,bail:bool)->bool {
    g:=&s.game
    if g.panel!=.Town_Bench {return false}
    if bail || !town_bench_near(g) {
        g.panel=.None
        s.town_bench_pointer=0
        return true
    }
    if int(key)+int(pad)+int(click)!=1 || s.fade>0 || s.studio.active || s.focus_active ||
        s.window_pause.blocked {return false}
    wait:=town_bench_wait(g)
    if wait.seconds<=0 {return false}
    g.panel=.None
    s.town_bench_pointer=0
    world_step_precise(g,wait.seconds)
    favor_track_sync(g)
    s.walk_pin=.None
    if wait.opens {tell(g,"Hội đã mở ở quảng trường." if g.vi_ui else "The fair has opened in the plaza.")}
    else {tell(g,"Bạn đã nghỉ một lát ở ghế." if g.vi_ui else "You took a short break on the bench.")}
    return true
}

town_bench_rect :: proc(w,h:i32)->rl.Rectangle {
    return {f32(w-560)*0.5,f32(h-240)*0.5,560,240}
}
town_bench_action_rect :: proc(r:rl.Rectangle,wait:bool)->rl.Rectangle {
    return {r.x+(287 if wait else 38),r.y+166,235 if wait else 220,37}
}

town_bench_input :: proc(s:^Session,changed:bool) {
    if rl.IsKeyPressed(.F11) {_=capture_window_toggle(s);s.town_bench_pointer=0;return}
    if changed {s.town_bench_pointer=0;return}
    r:=town_bench_rect(rl.GetScreenWidth(),rl.GetScreenHeight())
    mouse:=rl.GetMousePosition()
    pressed,released:=rl.IsMouseButtonPressed(.LEFT),rl.IsMouseButtonReleased(.LEFT)
    intended:=Town_Bench_Action.None
    if rl.CheckCollisionPointRec(mouse,town_bench_action_rect(r,true)) {intended=.Wait}
    if rl.CheckCollisionPointRec(mouse,town_bench_action_rect(r,false)) ||
        rl.CheckCollisionPointRec(mouse,read_panel_close_rect(r)) {intended=.Exit}
    key:=rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER)
    pad:=pad_press(.RIGHT_FACE_DOWN)
    if (key || pad) && (pressed || released || s.town_bench_pointer!=0) {s.town_bench_pointer=0;return}
    picked:=Town_Bench_Action(commit_pointer(&s.town_bench_pointer,int(intended),pressed,released))
    _=town_bench_apply(s,key,pad,picked==.Wait,ui_back() || picked==.Exit)
}

town_bench_post_draw :: proc(g:^Game,view:Draw_View) {
    b:=TOWN_BENCH_POINT
    if g.area!=.Town || !draw_view_hits(view,b.x-38,b.y-72,b.x+38,b.y+8) {return}
    if !character_atlas_draw(&town_bench_atlas,TOWN_BENCH_SOURCE,b,2) {
        panel,ink:=art_umber,art_deep
        if g.high_contrast {panel,ink=SCENERY_HC_WHITE,SCENERY_HC_INK}
        art_shadow(b.x,b.y,24)
        art_round(b.x-29,b.y-37,58,20,0.14,panel)
        art_line(b.x-25,b.y-28,b.x+25,b.y-28,2,ink)
        art_round(b.x-30,b.y-19,60,10,0.17,panel)
        art_line(b.x-22,b.y-12,b.x-22,b.y,4,ink)
        art_line(b.x+22,b.y-12,b.x+22,b.y,4,ink)
    }
}

town_bench_offer_rect :: proc(camera:rl.Camera2D)->rl.Rectangle {
    p:=rl.GetWorldToScreen2D(TOWN_BENCH_POINT,camera)
    return {p.x-89,p.y-72,178,28}
}

town_bench_offer_draw :: proc(s:^Session) {
    if !town_bench_can_open(s) {return}
    g:=&s.game
    r:=town_bench_offer_rect(s.camera)
    en:cstring="A: Bench" if pad_hint_ready() else "E: Bench"
    vi:="A: Ghế nghỉ" if pad_hint_ready() else "E: Ghế nghỉ"
    map_button(g,r,en,vi)
}

town_bench_clock_copy :: proc(g:^Game)->(en:cstring,vi:string) {
    wait:=town_bench_wait(g)
    if wait.seconds<=0 {return}
    to:=f32(timing_exact(&g.timing.clock,g.clock)+wait.seconds)
    from,until:=festival_vi_minute(g.clock),festival_vi_minute(to)
    return fmt.ctprintf("Clock: %02d:%02d to %02d:%02d",from/60,from%60,until/60,until%60),
        fmt.tprintf("Giờ: %02d:%02d đến %02d:%02d",from/60,from%60,until/60,until%60)
}

town_bench_panel_draw :: proc(s:^Session) {
    g:=&s.game
    r:=town_bench_rect(rl.GetScreenWidth(),rl.GetScreenHeight())
    x,y:=i32(r.x),i32(r.y)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,160})
    paper,ink:=Q_CREAM,Q_INK
    if g.high_contrast {paper,ink=SCENERY_HC_WHITE,SCENERY_HC_INK}
    rl.DrawRectangleRounded(r,0.12,7,paper)
    locale_ui_text(g.vi_ui,"Plaza bench","Ghế nghỉ cạnh quảng trường",x+26,y+25,23,ink)
    _=town_picnic_badge(r,g.high_contrast)
    wait:=town_bench_wait(g)
    if wait.seconds>0 {
        if wait.opens {
            locale_ui_text(g.vi_ui,"Wait here until the fair opens?",
                "Chờ ở đây đến lúc mở hội?",x+26,y+68,18,ink)
        } else {
            locale_ui_text(g.vi_ui,fmt.ctprintf("Rest for %.1f simulation seconds?",wait.seconds),
                fmt.tprintf("Nghỉ %.1f giây mô phỏng?",wait.seconds),x+26,y+68,18,ink)
        }
        locale_ui_text(g.vi_ui,"Time advances, but never past dusk.",
            "Thời gian trôi nhưng không qua chạng vạng.",x+26,y+103,15,ink)
        en,vi:=town_bench_clock_copy(g)
        locale_ui_text(g.vi_ui,en,vi,x+26,y+129,15,ink)
    } else {
        locale_ui_text(g.vi_ui,"Waiting is closed at dusk and on the final day.",
            "Không chờ lúc chạng vạng hoặc ngày cuối.",x+26,y+78,16,ink)
    }
    map_button(g,town_bench_action_rect(r,false),"Leave","Rời ghế")
    map_button(g,town_bench_action_rect(r,true),"Enter / A: Wait for fair" if wait.opens else "Enter / A: Wait",
        "Enter / A: Chờ mở hội" if wait.opens else "Enter / A: Chờ",wait.seconds>0)
    read_panel_dismiss_art(read_panel_close_rect(r),rl.GetMousePosition(),g.high_contrast)
}

test_town_bench :: proc() {
    s:=Session{game=new_game()}
    g:=&s.game
    g.area=.Town;g.player=TOWN_BENCH_POINT
    g.clock=200
    g.plots[0]={.Wheat,0.1,false}
    g.animals[0]={.Chicken,60,0}
    start:=g^
    test_require(!town_bench_open(&s,false) && town_bench_open(&s,true) && g.clock==start.clock &&
        !town_bench_apply(&s,true,true,false,false) && g.clock==start.clock,
        "approach, opening and simultaneous confirms cannot advance bench time")
    test_require(town_bench_apply(&s,false,false,false,true) && g.panel==.None &&
        g.clock==start.clock && g.plots==start.plots && g.animals==start.animals,
        "bench cancel leaves time, crops and animals unchanged")
    _=town_bench_open(&s,true)
    expected:=start
    world_step(&expected,TOWN_BENCH_SKIP)
    test_require(town_bench_apply(&s,true,false,false,false) && g.clock==expected.clock && g.day==start.day &&
        g.plots==expected.plots && g.animals==expected.animals && g.inv==start.inv && g.coins==start.coins &&
        g.save_token==start.save_token && g.panel==.None,
        "one explicit wait matches real world simulation exactly, without sleep, trade or save")
    g.clock=DUSK-2
    _=town_bench_open(&s,true)
    test_require(town_bench_apply(&s,false,false,true,false) && g.clock==DUSK &&
        town_bench_duration(g)==0,"bench wait caps at dusk, even when action requested near the cutoff")
    g.clock=220;g.day=LAST_PLAYABLE_DAY
    _=town_bench_open(&s,true)
    test_require(town_bench_duration(g)==0 && !town_bench_apply(&s,false,true,false,false) && g.clock==220,
        "last playable day never advances through the bench panel")
    g.panel=.None;g.player=FESTIVAL_PLAZA_POINT
    test_require(!town_bench_can_open(&s) && target_at(g,g.player).kind==.Festival_Board,
        "ordinary nearby festival action remains available outside bench reach")
    g.player=GATE_TOWN
    test_require(!town_bench_can_open(&s) && target_at(g,g.player).kind==.Gate &&
        walk_route_open(.Town,TOWN_BENCH_POINT),"Town gate keeps its interaction and bench art adds no collision")
}
