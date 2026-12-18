package cozy_farm_runtime
import rl "vendor:raylib"
import "core:fmt"
import "core:strings"

bedtime_festival_tomorrow :: proc(day:int)->bool {
    next:=playable_day_after(day,1)
    return next>0 && next%DAYS_PER_SEASON==0
}

// The optional Courier is not an accepted NPC delivery. Only an unclaimed
// offer already stocked and able to pay deserves an extra bedtime review.
bedtime_courier :: proc(g:^Game)->Order_Offer {
    if g==nil || playable_day_after(g.day,1)<0 {return {}}
    offer:=order_offer(g)
    return offer if offer.status==.Ready else {}
}

sleep_review_needed :: proc(g:^Game) -> bool {
    report:=farm_dusk_report(g)
    due,_:=quest_due_today(g)
    return due>0 || report.plots_ready>0 || report.animals_ready>0 ||
        bedtime_festival_tomorrow(g.day) || bedtime_courier(g).status==.Ready
}
start_sleep :: proc(g:^Game) {
    if !night(g.clock) {tell(g,"Come back after dusk to sleep.");return}
    if playable_day_after(g.day,1)<0 || sleep_review_needed(g) {
        g.panel=.Sleep_Check
        return
    }
    finish_sleep(g)
}
finish_sleep :: proc(g:^Game) {
    if !night(g.clock) {return}
    old_season:=season(g.day)
    // Refuse before quest rollover or any access to the real save path.
    if !advance_day(g) {return}
    g.panel=.None
    npc_update(g,0)
    if g.demo_mode {tell(g,morning_copy(.Demo,g.vi_ui))}
    else if save_morning(g)==.Saved && old_season!=season(g.day) {
        // Notices remain visible across frames, so they cannot reference scratch text.
        vi:=[4]string{"Mùa xuân bắt đầu. Đã lưu tiến trình.","Mùa hè bắt đầu. Đã lưu tiến trình.",
            "Mùa thu bắt đầu. Đã lưu tiến trình.","Mùa đông bắt đầu. Đã lưu tiến trình."}
        en:=[4]string{"Spring begins. Progress saved.","Summer begins. Progress saved.",
            "Autumn begins. Progress saved.","Winter begins. Progress saved."}
        i:=season(g.day)
        tell(g,vi[i] if g.vi_ui else en[i])
    }
}
sleep_rect :: proc() -> rl.Rectangle {
    return {f32(rl.GetScreenWidth()-654)/2,f32(rl.GetScreenHeight()-420)/2,654,420}
}
sleep_buttons :: proc(r:rl.Rectangle) -> (rl.Rectangle,rl.Rectangle) {
    return {r.x+25,r.y+r.height-72,285,43},{r.x+332,r.y+r.height-72,296,43}
}
sleep_review_update :: proc(s:^Session,geometry_changed:bool) {
    if geometry_changed {commit_cancel_intent(s);return}
    g:=&s.game
    accept:=ui_accept() || rl.IsKeyPressed(.E)
    if accept && (rl.IsMouseButtonPressed(.LEFT) || rl.IsMouseButtonReleased(.LEFT)) {
        s.commit_ui.pointer=0
        return
    }
    stay,rest:=sleep_buttons(sleep_rect())
    final_day:=playable_day_after(g.day,1)<0
    hit:=modal_pair_hit(stay,rest,rl.GetMousePosition())
    tapped:=commit_pointer_now(s,0 if final_day && hit==2 else hit)
    if accept {s.commit_ui.pointer=0;tapped=0 if final_day else 2}
    if tapped==1 {g.panel=.None}
    else if tapped==2 {finish_sleep(g)}
}
Bedtime_Copy :: struct {
    title, next_day, crop_ready, crop_next, animal_ready, animal_next, overnight, delivery, delivery_next, courier, festival, stay, rest:string,
    delivery_due, final_day: bool,
}

bedtime_eta :: proc(item:Item,seconds:int,vi:bool)->string {
    if item==.None || seconds<0 {return "chưa có" if vi else "none pending"}
    if vi {return fmt.tprintf("%s sau %d giây ban ngày",chest_vi_item(item),seconds)}
    return fmt.tprintf("%s in %d daylight sec",item_name(item),seconds)
}

bedtime_copy :: proc(g:^Game)->(copy:Bedtime_Copy) {
    report:=farm_dusk_report(g)
    orders:=quest_due_reserve(g)
    copy.delivery_due=orders.due>0
    next:=playable_day_after(g.day,1)
    copy.final_day=next<0
    vi:=g.vi_ui
    crop_eta:=bedtime_eta(report.next_crop_item,report.next_crop_seconds,vi)
    animal_eta:=bedtime_eta(report.next_animal_item,report.next_animal_seconds,vi)
    first:="Mira" if orders.first==.Mira else "Theo" if orders.first==.Theo else ""
    if vi {
        copy.title="TRƯỚC KHI NGỦ"
        if copy.final_day {
            copy.next_day=fmt.tprintf("Ngày %d: ngày cuối cùng. Không có ngày mai.",g.day)
        } else {
            copy.next_day=fmt.tprintf("Nay: ngày %d  |  Mai: ngày %d, %s, %s",
                g.day,next,locale_farm_season(next),locale_hud_forecast(weather(next),false))
        }
        copy.crop_ready=fmt.tprintf("Cây chín: %d  |  Túi còn chỗ thu: %d",report.plots_ready,report.plots_collectible)
        copy.crop_next=fmt.tprintf("Sắp chín: %s",crop_eta)
        copy.animal_ready=fmt.tprintf("Sản phẩm sẵn: %d  |  Túi còn chỗ thu: %d",report.animals_ready,report.animals_collectible)
        copy.animal_next=fmt.tprintf("Sản phẩm kế: %s",animal_eta)
        copy.overnight="Cây chín và sản phẩm đã sẵn không mất qua đêm."
        copy.delivery=fmt.tprintf("Tối nay hết hạn: %d đơn  |  Giao được: %d",orders.due,orders.ready) if orders.due>0 else "Không có đơn nào hết hạn tối nay."
        if orders.due>0 {
            copy.delivery_next=fmt.tprintf("Gặp %s trước. Giao xong rồi hãy ngủ.",first) if first!="" else
                "Chưa đủ hàng trong túi hoặc chưa đủ chỗ đựng xu."
        }
        if bedtime_festival_tomorrow(g.day) {copy.festival="Mai có lễ hội ở đài phun nước thị trấn."}
        copy.stay="Chơi tiếp   Esc / B";copy.rest="Đi ngủ   E / Enter / A"
    } else {
        copy.title="BEFORE YOU REST"
        if copy.final_day {
            copy.next_day=fmt.tprintf("Day %d is the final day. There is no next morning.",g.day)
        } else {
            copy.next_day=fmt.tprintf("Today: day %d  |  Tomorrow: day %d, %s, %s",
                g.day,next,season_name(season(next)),weather_name(next))
        }
        copy.crop_ready=fmt.tprintf("Ripe plots: %d  |  Bag room to harvest: %d",report.plots_ready,report.plots_collectible)
        copy.crop_next=fmt.tprintf("Next crop: %s",crop_eta)
        copy.animal_ready=fmt.tprintf("Ready products: %d  |  Bag room to collect: %d",report.animals_ready,report.animals_collectible)
        copy.animal_next=fmt.tprintf("Next product: %s",animal_eta)
        copy.overnight="Ripe crops and finished products will wait overnight."
        copy.delivery=fmt.tprintf("Due tonight: %d deliveries  |  Can deliver: %d",orders.due,orders.ready) if orders.due>0 else
            "No accepted deliveries expire tonight."
        if orders.due>0 {
            copy.delivery_next=fmt.tprintf("Start with %s. Deliver before going to sleep.",first) if first!="" else
                "Bag stock or coin pouch room is not enough to deliver."
        }
        if bedtime_festival_tomorrow(g.day) {copy.festival="Tomorrow: seasonal festival at the Town fountain."}
        copy.stay="Keep playing   Esc / B";copy.rest="Sleep   E / Enter / A"
    }
    optional:=bedtime_courier(g)
    if optional.status==.Ready {
        copy.courier=fmt.tprintf("Đơn chợ tùy chọn: đủ hàng, %d xu. Sang ngày sẽ đổi đơn.",optional.reward) if vi else
            fmt.tprintf("Optional Courier ready: %dc. The request changes at dawn.",optional.reward)
    }
    if copy.final_day {
        if vi {
            copy.rest="Không thể ngủ tiếp"
            copy.crop_next="Cây chưa chín không thể lớn thêm đêm nay."
            copy.animal_next="Vật nuôi không tạo thêm sản phẩm đêm nay."
            copy.overnight="Vẫn có thể thu đồ đã sẵn và bấm F5 để lưu."
            if g.demo_mode {copy.overnight="Vẫn có thể thu đồ đã sẵn. Chơi thử không lưu."}
            else if g.save_locked {copy.overnight="Vẫn có thể thu đồ đã sẵn. Bản lưu được bảo vệ."}
            copy.delivery=fmt.tprintf("Đơn đến hạn hôm nay: %d  |  Giao được: %d",orders.due,orders.ready)
            if first!="" {copy.delivery_next=fmt.tprintf("Gặp %s để giao đơn đã nhận.",first)}
        } else {
            copy.rest="No next morning"
            copy.crop_next="Unripe crops cannot grow further tonight."
            copy.animal_next="No more animal products can finish tonight."
            copy.overnight="You can still collect ready items and save with F5."
            if g.demo_mode {copy.overnight="You can still collect ready items. Demo progress is not saved."}
            else if g.save_locked {copy.overnight="You can still collect ready items. The save is protected."}
            copy.delivery=fmt.tprintf("Due today: %d  |  Can deliver: %d",orders.due,orders.ready)
            if first!="" {copy.delivery_next=fmt.tprintf("Visit %s to finish an accepted delivery.",first)}
        }
    }
    return
}

bedtime_draw_text :: proc(vi:bool,txt:string,x,y,size:i32,ink:rl.Color) {
    if vi {vi_draw(txt,x,y,size,ink)}
    else {rl.DrawText(fmt.ctprintf("%s",txt),x,y,size,ink)}
}

sleep_review_draw :: proc(g:^Game,held:=0) {
    r:=sleep_rect()
    x,y:=i32(r.x),i32(r.y)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,164})
    palette:=save_ui_palette(g.high_contrast)
    rl.DrawRectangleRounded(r,0.08,12,palette.paper)
    copy:=bedtime_copy(g)
    vi:=g.vi_ui
    bedtime_draw_text(vi,copy.title,x+26,y+19,27,palette.ink)
    bedtime_draw_text(vi,copy.next_day,x+27,y+64,15,palette.muted)
    bedtime_draw_text(vi,copy.crop_ready,x+28,y+106,15,palette.ink)
    bedtime_draw_text(vi,copy.crop_next,x+28,y+131,14,palette.muted)
    bedtime_draw_text(vi,copy.animal_ready,x+28,y+159,15,palette.ink)
    bedtime_draw_text(vi,copy.animal_next,x+28,y+183,14,palette.muted)
    bedtime_draw_text(vi,copy.overnight,x+28,y+211,14,palette.muted)
    if copy.delivery_due {rl.DrawCircle(x+34,y+251,5,palette.ink if g.high_contrast else rl.Color{196,87,75,255})}
    bedtime_draw_text(vi,copy.delivery,x+(48 if copy.delivery_due else 28),y+240,15,palette.ink)
    bedtime_draw_text(vi,copy.delivery_next,x+28,y+267,14,palette.muted)
    if copy.courier!="" {
        field_draft_text(vi,copy.courier,copy.courier,f32(x+28),f32(y+286),r.width-56,14,palette.muted)
    }
    bedtime_draw_text(vi,copy.festival,x+28,y+311,14,palette.muted)
    stay,rest:=sleep_buttons(r)
    hovered:=modal_pair_hit(stay,rest,rl.GetMousePosition())
    commit_button(stay,vi,g.high_contrast,true,hovered==1,held==1,copy.stay,false)
    commit_button(rest,vi,g.high_contrast,false,!copy.final_day && hovered==2,!copy.final_day && held==2,copy.rest)
}

test_bedtime_copy :: proc() {
    g:=Game{day=27,level=4,clock=505,vi_ui=true,demo_mode=true}
    g.inv[.Wheat]=2
    g.quests.records[0][0]={status=.Active,item=.Wheat,qty=2,reward=40,deadline=27}
    g.quests.records[1][0]={status=.Active,item=.Wheat,qty=2,reward=40,deadline=27}
    g.plots[0]={crop=.Snow_Turnip,growth=0.7}
    g.animals[0]={kind=.Duck,feed=15}
    before:=g
    copy:=bedtime_copy(&g)
    test_require(strings.contains(copy.next_day,"ngày 28") && strings.contains(copy.next_day,"Mùa đông") &&
        strings.contains(copy.festival,"đài phun nước") && strings.contains(copy.delivery,"Giao được: 1") &&
        strings.contains(copy.delivery_next,"Mira"),
        "Vietnamese bedtime labels tomorrow's winter festival and one jointly deliverable order")
    test_require(strings.contains(copy.crop_next,chest_vi_item(.Snow_Turnip)) &&
        strings.contains(copy.animal_next,chest_vi_item(.Duck_Egg)) &&
        g.inv==before.inv && g.quests==before.quests && g.day==before.day && g.clock==before.clock,
        "bedtime translated projections name the real next crop and product without progressing the game")
    g.coins=Q_COINS_MAX
    copy=bedtime_copy(&g)
    test_require(strings.contains(copy.delivery,"Giao được: 0") && strings.contains(copy.delivery_next,"xu"),
        "bedtime never suggests delivering an order whose reward will not fit")
    labels:=[8]string{copy.next_day,copy.crop_ready,copy.crop_next,copy.animal_ready,copy.animal_next,
        copy.overnight,copy.delivery,copy.delivery_next}
    for label in labels {
        test_require(locale_farm_glyphs_fit(label,15,578),"bedtime Vietnamese lines fit and have supported accents")
    }
    test_require(bedtime_festival_tomorrow(6) && !bedtime_festival_tomorrow(7) && bedtime_festival_tomorrow(27) &&
        !bedtime_festival_tomorrow(28) && !bedtime_festival_tomorrow(0),
        "bedtime festival eve is each season's preceding day, never after closing")
    empty:=Game{day=6,clock=DUSK,demo_mode=true}
    start_sleep(&empty)
    test_require(empty.panel==.Sleep_Check && empty.day==6,
        "festival eve reminds even an empty farm without advancing the day")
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
    s.game.vi_ui=true; s.game.day=27; s.game.demo_mode=true
    s.game.inv[.Fertilizer]=INV_LIMIT-1
    s.game.inv[.Wheat]=2
    s.game.quests.records[0][0]={status=.Active,item=.Wheat,qty=2,reward=40,deadline=27}
    s.game.quests.records[1][0]={status=.Active,item=.Wheat,qty=2,reward=40,deadline=27}
    s.game.animals[2]={kind=.Duck,progress=1}
    qa_render_panel(&s,"qa-dusk-festival-vi.png")
    s.game.coins=Q_COINS_MAX
    qa_render_panel(&s,"qa-dusk-blocked-vi.png")
    s.game.day=LAST_PLAYABLE_DAY
    s.game.quests={}
    s.game.quests.records[0][0]={status=.Active,item=.Wheat,qty=2,reward=40,offer_day=LAST_PLAYABLE_DAY,deadline=LAST_PLAYABLE_DAY+1}
    qa_render_panel(&s,"qa-dusk-final-day-vi.png")
    s.game.vi_ui=false
    qa_render_panel(&s,"qa-dusk-final-day-en.png")

    g=bedtime_courier_fixture();g.panel=.Sleep_Check
    s={game=g,camera=fit_camera(g.player,g.player,1),elapsed=2.2}
    qa_render_panel(&s,"qa-dusk-optional-courier-en.png")
    s.game.vi_ui=true;s.game.high_contrast=true
    qa_render_panel(&s,"qa-dusk-optional-courier-vi.png")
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
    escape_btn,rest_btn:=sleep_buttons(sleep_rect())
    rest:=commit_center(rest_btn)
    stay:=commit_center(escape_btn)
    modal_pointer(&s,rest,true)
    test_require(s.game.panel==.Sleep_Check && s.game.day==7,"pointer down on Sleep does not advance time")
    modal_pointer(&s,{1,1},false)
    test_require(s.game.panel==.Sleep_Check && s.game.day==7,"releasing off the pressed Sleep button cancels the click")
    modal_pointer(&s,stay,true)
    modal_pointer(&s,rest,false)
    test_require(s.game.panel==.Sleep_Check && s.game.day==7,"dragging from Stay onto Sleep cannot advance")
    modal_pointer(&s,rest,true)
    step(&s,0.017,true)
    draw_frame(&s)
    modal_pointer(&s,rest,false)
    test_require(s.game.panel==.Sleep_Check && s.game.day==7,"stale pointer release after resize cannot advance")
    modal_pointer(&s,rest,true)
    _=window_pause_guard(&s,true,false,false)
    modal_pointer(&s,rest,false)
    s.window_pause={}
    test_require(s.game.panel==.Sleep_Check && s.game.day==7,"pointer release after focus loss cannot advance")
    modal_keys(&s,.F5,.E)
    test_require(s.game.panel==.Sleep_Check && s.game.day==7,"F5 cannot share its frame with a bedtime action in Demo")
    qa_click_screen(&s,stay)
    test_require(s.game.panel==.None && s.game.day==7,"matching Stay press and release closes only the review")
    qa_press_key(&s,.E)
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.None && s.game.day==7 && s.game.plots[0].crop==.Wheat,"cancel keeps day and crop unchanged")
    qa_press_key(&s,.E)
    qa_press_key(&s,.ENTER)
    test_require(s.game.panel==.None && s.game.day==8 && s.game.clock>=0 && s.game.clock<1,"confirm advances one morning and changes season")
    test_require(s.game.plots[0].growth==1 && season(s.game.day)==1,"ripe crop persists across overnight season rollover")
    before:=s.game.day
    qa_press_key(&s,.E)
    test_require(s.game.day==before && s.game.panel==.None,"daylight bed interaction cannot skip time")
    s.game.clock=DUSK
    qa_press_key(&s,.E)
    modal_pointer(&s,rest,true)
    test_require(s.game.day==before && s.game.panel==.Sleep_Check,"a second dusk still waits for pointer release")
    modal_pointer(&s,rest,false)
    test_require(s.game.day==before+1 && s.game.panel==.None,"matching Sleep press and release advances one morning")
    s.game.day=LAST_PLAYABLE_DAY;s.game.clock=DUSK+20
    qa_press_key(&s,.E)
    test_require(s.game.panel==.Sleep_Check && bedtime_copy(&s.game).final_day &&
        strings.contains(string(hud_bed_hint(&s.game)),"final day"),"The terminal bed opens an explanatory review, not an invalid tomorrow")
    preview:=s.game
    demo_hint:=bedtime_copy(&preview).overnight
    preview.demo_mode=false;preview.save_locked=true
    locked_hint:=bedtime_copy(&preview).overnight
    preview.save_locked=false
    live_hint:=bedtime_copy(&preview).overnight
    test_require(!strings.contains(demo_hint,"F5") && !strings.contains(locked_hint,"F5") &&
        strings.contains(live_hint,"F5"),"terminal bedtime offers F5 only when this mode can attempt a manual save")
    final:=s.game
    qa_press_key(&s,.ENTER)
    modal_pointer(&s,rest,true)
    test_require(s.commit_ui.pointer==0,"terminal Sleep button is not captured by pointer-down")
    modal_pointer(&s,rest,false)
    // Notice fade is a regular UI timer, not farm progress.
    s.game.notice_t=final.notice_t
    test_require(s.game==final,"Terminal keyboard and disabled button cannot roll over day, quests, or clock")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.None && s.game.day==LAST_PLAYABLE_DAY &&
        profile_entry_status(SAVE_FILE,false)==.Missing,"The last review closes without creating a synthetic save")
    test_bedtime_courier_native()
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
    test_final_day_bed_save()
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
