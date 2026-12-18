package cozy_farm_runtime

import "core:fmt"
import "core:os"
import "core:strings"
import rl "vendor:raylib"

E2E_NAMED :: "profiles/cozy-qa-recovery.json"
E2E_BACKUP :: E2E_NAMED+".bak"
E2E_ARCHIVE_PATTERN :: E2E_NAMED+".corrupt-*.json"
E2E_BROKEN :: "{ generated corrupt orchard revision"
E2E_COINS :: 746

e2e_settings_bytes :: proc()->[]byte {
    settings,status:=save_read(SETTINGS_FILE,SETTINGS_MAX_BYTES)
    test_require(status==.OK,"e2e/reads only an existing generated preferences fixture")
    return settings
}
e2e_walk :: proc(s:^Session,goal:rl.Vector2)->bool {
    route:=walk_route_find(s.game.area,s.game.player,goal)
    if !route.found {return false}
    for point in route.points[:route.count] {
        if !playtest_walk_keyboard(s,point) {return false}
    }
    return distance_sq(s.game.player,goal)<90*90
}
e2e_open_town_plan :: proc(s:^Session) {
    qa_press_key(s,.M)
    test_require(s.game.panel==.Map,"e2e/real Map key opens the planner's parent")
    qa_press_key(s,.T)
    test_require(s.game.panel==.Town_Errand,"e2e/real Town entry opens the retained itinerary")
}
e2e_plan_town :: proc(s:^Session) {
    e2e_open_town_plan(s)
    test_require(s.town_errand.count==0,"e2e/new session begins with an empty itinerary")
    qa_press_key(s,.ENTER)
    town_errand_test_click(s,town_errand_left(town_errand_rect(),int(Town_Errand_Stop.Market)-1))
    qa_press_key(s,.LEFT)
    qa_press_key(s,.R);qa_press_key(s,.R)
    for _ in 0..<12 {qa_tick(s,0.017)}
    d:=&s.town_errand
    test_require(s.game.panel==.Town_Errand && d.count==2 && d.order[0]==.Market && d.order[1]==.Seeds && d.back==.Bed &&
        town_errand_trip(&s.game,d,d.order).total.state==.Found,"e2e/two reordered stops and bed return form a measured route")
}
e2e_leave_planner :: proc(s:^Session) {
    qa_press_key(s,.ESCAPE)
    test_require(s.game.panel==.Map && s.town_errand.count==2 && s.town_errand.order[0]==.Market &&
        s.town_errand.order[1]==.Seeds && s.town_errand.back==.Bed,
        "e2e/escaping returns to Map while retaining the two stops and bed return")
    qa_press_key(s,.M)
    test_require(s.game.panel==.None,"e2e/Map closes without executing the itinerary")
}
e2e_mark_town_visit :: proc(s:^Session,stop:Town_Errand_Stop) {
    e2e_open_town_plan(s)
    i:=town_errand_index(&s.town_errand,stop)
    test_require(i>=0 && !s.town_errand.done[stop],"e2e/actual visit finds the unmarked retained row")
    town_errand_test_click(s,town_errand_done_button(town_errand_right(town_errand_rect(),i)))
    test_require(s.town_errand.done[stop],"e2e/actual visit is marked using the visible planner button")
    e2e_leave_planner(s)
}
test_end_to_end_town :: proc(o:Options) {
    playtest_scope()
    playtest_expect_no_global_game_files()
    init_screen(o,true); defer rl.CloseWindow()
    pad_enabled=false
    g:=new_game();g.demo_mode=true;g.day=2;g.clock=DUSK-2;g.inv[.Wheat]=8;g.guide.pin=.Market
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),reduced_motion=true}
    before,stat:=save_payload(&s.game);defer delete(before)
    e2e_plan_town(&s)
    trip:=town_errand_trip(&s.game,&s.town_errand,s.town_errand.order)
    _,dark:=town_errand_clock(&s.game,trip.stops[0],false)
    a,b:=town_errand_counter(&s.game,.Market),town_errand_counter(&s.game,.Seeds)
    during,during_status:=save_payload(&s.game);defer delete(during)
    test_require(stat==.OK && during_status==.OK && string(before)==string(during) && s.game.guide.pin==g.guide.pin &&
        dark && a.status==.Ready && b.status==.Ready && town_errand_courier(&s.game,false)=="Today's courier: ready to deliver.",
        "e2e/planner correctly foresees after-dusk visits and readiness without changing progress or pin")
    playtest_stage(&s,"errand-plan","keyboard")
    qa_write_png("qa-e2e-errand-plan.png")
    e2e_leave_planner(&s)
    test_require(e2e_walk(&s,GATE_FARM),"e2e/ordinary keys approach the outbound gate")
    qa_press_key(&s,.E);playtest_keyboard_fade(&s)
    test_require(s.game.area==.Town && e2e_walk(&s,town_errand_point(.Market)),"e2e/ordinary gate and walk reach planned Market approach")
    qa_press_key(&s,.E)
    test_require(s.game.panel==.Market && night(s.game.clock),"e2e/real Market opens at the forecast nighttime")
    qa_press_key(&s,.DOWN)
    quote:=market_quote(.Wheat,g.day)
    qa_press_key(&s,.ENTER)
    test_require(s.game.inv[.Wheat]==g.inv[.Wheat]-1 && s.game.coins==g.coins+quote,
        "e2e/explicit Market sale uses live quote and exact one-unit debit from stock")
    playtest_stage(&s,"errand-market","keyboard")
    qa_press_key(&s,.ESCAPE);qa_press_key(&s,.G)
    offer:=order_offer(&s.game)
    test_require(s.game.panel==.Orders && offer.status==.Ready && order_at_market(&s.game),"e2e/Courier is ready at the planned Market")
    qa_press_key(&s,.ENTER)
    test_require(s.order_armed && s.game.coins==g.coins+quote,"e2e/Courier first confirmation does not pay")
    qa_press_key(&s,.ENTER);qa_press_key(&s,.ENTER)
    test_require(order_offer(&s.game).status==.Claimed && s.game.order_claim_day==g.day &&
        s.game.coins==g.coins+quote+offer.reward && s.game.inv[offer.item]==g.inv[offer.item]-1-offer.amount,
        "e2e/Courier rewards one deliberate claim and never rewards same-day repeat")
    qa_press_key(&s,.ESCAPE)
    e2e_mark_town_visit(&s,.Market)
    test_require(e2e_walk(&s,town_errand_point(.Seeds)),"e2e/real keyboard route reaches the second planned counter")
    qa_press_key(&s,.E)
    test_require(s.game.panel==.Seeds,"e2e/real Seeds counter opens only after interaction")
    cost:=seed_price(.Wheat_Seed);old_coins:=s.game.coins
    qa_press_key(&s,.DOWN);qa_press_key(&s,.ENTER)
    test_require(s.game.inv[.Wheat_Seed]==g.inv[.Wheat_Seed]+1 && s.game.coins==old_coins-cost,
        "e2e/explicit Seeds purchase uses live price and changes exactly one bag unit")
    playtest_stage(&s,"errand-seeds","keyboard")
    qa_press_key(&s,.ESCAPE)
    e2e_mark_town_visit(&s,.Seeds)
    test_require(e2e_walk(&s,GATE_TOWN),"e2e/keys reach planned homeward gate")
    qa_press_key(&s,.E);playtest_keyboard_fade(&s)
    test_require(s.game.area==.Farm && playtest_walk_keyboard(&s,{FARM_START.x,GATE_FARM.y}) &&
        playtest_walk_keyboard(&s,FARM_START) && playtest_walk_keyboard(&s,BED_POS),
        "e2e/return gate and keyboard path reach real farmhouse")
    qa_press_key(&s,.E)
    if s.game.panel==.Sleep_Check {qa_press_key(&s,.ENTER)}
    test_require(s.game.day==3 && s.game.order_claim_day==2 && !night(s.game.clock) &&
        s.game.coins==old_coins-cost && s.game.inv[.Wheat_Seed]==g.inv[.Wheat_Seed]+1,
        "e2e/sleep advances exactly one morning, keeps trades and keeps only the prior Courier claim")
    e2e_open_town_plan(&s)
    test_require(s.town_errand.count==2 && s.town_errand.order[0]==.Market && s.town_errand.order[1]==.Seeds &&
        s.town_errand.done[.Market] && s.town_errand.done[.Seeds] && s.town_errand.back==.Bed,
        "e2e/both visited marks and route order survive dismissal, real gate travel, and sleep within the session")
    for i in 0..<2 {
        town_errand_test_click(&s,town_errand_done_button(town_errand_right(town_errand_rect(),i)))
    }
    for _ in 0..<20 {qa_tick(&s,0.017)}
    test_require(!s.town_errand.done[.Market] && !s.town_errand.done[.Seeds] &&
        town_errand_trip(&s.game,&s.town_errand,s.town_errand.order).total.state==.Found,
        "e2e/real Undo buttons reinclude both stops in a freshly computed dawn route")
    next:=order_offer(&s.game)
    expected,dark_next:=town_errand_clock(&s.game,town_errand_trip(&s.game,&s.town_errand,s.town_errand.order).stops[0],false)
    test_require(s.game.day==3 && next.status!=.Claimed &&
        town_errand_courier(&s.game,false)!="Today's courier already delivered." &&
        town_errand_counter(&s.game,.Market).status==.Ready && town_errand_counter(&s.game,.Seeds).status==.Ready &&
        expected>=s.game.clock && !dark_next,
        "e2e/fresh plan recomputes dawn travel, market stock, seasonal seed readiness and the next Courier")
    playtest_stage(&s,"errand-dawn","keyboard")
    qa_write_png("qa-e2e-errand-dawn.png")
    playtest_expect_no_global_game_files()
    fmt.println("QA_TEST_PASS")
}

test_end_to_end_profile :: proc(o:Options) {
    playtest_scope()
    test_require(profile_entry_status(SAVE_FILE,false)==.Missing && profile_entry_status(PROFILE_DIRECTORY,true)==.Missing,
        "e2e/recovery has no existing progress or profiles")
    prefs:=e2e_settings_bytes();defer delete(prefs)
    test_require(os.make_directory(PROFILE_DIRECTORY)==nil,"e2e/create synthetic profile directory")
    playtest_fixture_progress(SAVE_FILE,321)
    playtest_fixture_progress(E2E_BACKUP,E2E_COINS)
    test_require(os.write_entire_file(E2E_NAMED,E2E_BROKEN)==nil,"e2e/write only the generated corrupt profile")
    main,_:=save_read(SAVE_FILE);defer delete(main)
    backup,_:=save_read(E2E_BACKUP);defer delete(backup)
    init_screen(o,true);defer rl.CloseWindow()
    pad_enabled=false
    picker:=Profile_Picker{catalog=profile_catalog_read()}
    playtest_picker_key(&picker,.DOWN)
    playtest_picker_key(&picker,.ENTER)
    name,ok:=profile_picker_select(&picker)
    test_require(ok && picker.accepted && name=="qa-recovery","e2e/keyboard picker hands off a generated corrupt named profile")
    options:=o;options.profile_name=name
    s:=launch_session(options)
    test_require(s.game.save_locked && s.game.save_profile==name,"e2e/production launch sees locked named primary, never opens Main")
    s.camera=fit_camera(s.game.player,s.game.player,1,s.overview)
    qa_press_key(&s,.F8)
    test_require(s.backup_review.valid && read_same_save_health(E2E_NAMED,transmute([]byte)string(E2E_BROKEN)) &&
        read_same_save_health(E2E_BACKUP,backup),"e2e/first F8 is read-only on the exact generated profile pair")
    qa_press_key(&s,.F8)
    test_require(!s.game.save_locked && s.game.coins==E2E_COINS && s.game.save_profile==name &&
        read_same_save_health(E2E_NAMED,backup),"e2e/second F8 restores exact backup bytes to the selected name only")
    check:=save_after_exit(&s.game)
    archives:=round5_existing_archives(E2E_ARCHIVE_PATTERN);defer round5_drop_archive_names(archives)
    test_require(check==.OK && len(archives)==1 && read_same_save_health(archives[0],transmute([]byte)string(E2E_BROKEN)) &&
        read_same_save_health(SAVE_FILE,main) && read_same_save_health(SETTINGS_FILE,prefs) && read_same_save_health(E2E_BACKUP,backup),
        "e2e/close preserves generated Main, preferences, backup and one verbatim corrupt archive")
    fmt.println("QA_TEST_PASS")
}

test_end_to_end_reopen :: proc(o:Options) {
    playtest_scope()
    test_require(o.profile_name=="qa-recovery","e2e/reopen is restricted to the named fixture")
    s:=launch_session(o)
    main:=launch_session(Options{})
    archives:=round5_existing_archives(E2E_ARCHIVE_PATTERN);defer round5_drop_archive_names(archives)
    test_require(s.game.coins==E2E_COINS && !s.game.save_locked && s.game.save_token.known &&
        main.game.coins==321 && len(archives)==1 &&
        read_same_save_health(archives[0],transmute([]byte)string(E2E_BROKEN)),
        "e2e/fresh process independently reopens exact restored name and separate generated Main")
    fmt.println("QA_TEST_PASS")
}

test_end_to_end_language :: proc(o:Options) {
    playtest_scope()
    prefs:=e2e_settings_bytes();defer delete(prefs)
    saved,_,status:=load_settings(SETTINGS_FILE)
    s:=launch_session(o)
    expected:=saved.vietnamese_ui
    if o.language==.English {expected=false}
    if o.language==.Vietnamese {expected=true}
    test_require(status==.OK && s.game.vi_ui==expected && s.game.high_contrast==saved.high_contrast &&
        s.option_ui.baseline.vietnamese_ui==saved.vietnamese_ui && read_same_save_health(SETTINGS_FILE,prefs),
        "e2e/production startup applies launch language but keeps stored options baseline and bytes")
    test_require(save_after_exit(&s.game)==.OK && read_same_save_health(SETTINGS_FILE,prefs),
        "e2e/ordinary close does not persist the launch-only language")
    fmt.printfln("E2E_LANGUAGE active=%v stored=%v",s.game.vi_ui,saved.vietnamese_ui)
    fmt.println("QA_TEST_PASS")
}

test_end_to_end_studio :: proc(o:Options) {
    playtest_scope()
    playtest_expect_no_global_game_files()
    test_require(profile_entry_status(PLAYER_PHOTO_DIRECTORY,true)==.Missing,"e2e/Studio starts in a new generated photo folder")
    init_screen(o,true);defer rl.CloseWindow()
    pad_enabled=false
    g:=new_game();g.demo_mode=true;g.vi_ui=true;g.high_contrast=true;g.day=4;g.clock=250
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),reduced_motion=true}
    cam:=s.camera
    s.launch_notice=launch_window_notice(launch_window_fit(1280,720,500,280),500,280,false)
    qa_render_panel(&s,"qa-e2e-small-display-vi.png")
    qa_press_key(&s,.ESCAPE)
    test_require(s.launch_notice.dismissed && !s.launch_notice.active && s.game.panel==.None,
        "e2e/compact warning is visible and consumes dismissal without opening Pause")
    s.game.vi_ui=false
    s.launch_notice=launch_window_notice(launch_window_fit(1280,720,500,280),500,280,false)
    qa_render_panel(&s,"qa-e2e-small-display-en.png")
    button:=launch_window_notice_layout(s.launch_notice,o.w,o.h,false).button
    qa_click_screen(&s,{button.x+button.width/2,button.y+button.height/2})
    test_require(s.launch_notice.dismissed && !s.launch_notice.active && s.game.panel==.None && s.game.player==g.player,
        "e2e/visible English dismiss target consumes the real mouse click without gameplay")
    s.game.vi_ui=true
    qa_press_key(&s,.O);qa_press_key(&s,.TAB);qa_press_key(&s,.T)
    test_require(s.studio.active && s.studio.anchor==0 && s.studio.light==1,"e2e/Studio establishes a specific composition")
    old:=s.studio.camera
    old_borderless:=rl.IsWindowState({.BORDERLESS_WINDOWED_MODE})
    saved,_:=save_payload(&s.game);defer delete(saved)
    playtest_key(.F11,true);playtest_key(.F2,true)
    step(&s,0.017)
    draw_frame(&s)
    playtest_key(.F11,false);playtest_key(.F2,false)
    test_require(rl.IsWindowState({.BORDERLESS_WINDOWED_MODE})!=old_borderless && s.capture.changed &&
        s.studio.active && s.studio.shot && profile_entry_status(PLAYER_PHOTO_DIRECTORY,true)==.Missing,
        "e2e/Studio F11 toggles native borderless and defers simultaneous F2 on the changing frame")
    s.window_pause.focused=true
    test_require(!window_pause_guard(&s,true,false,false) && !s.studio.shot,
        "e2e/synthetic focus loss discards the Studio shot before any write")
    draw_frame(&s)
    test_require(!window_pause_guard(&s,true,true,true) && s.window_pause.blocked &&
        !window_pause_guard(&s,true,true,true) && !s.window_pause.blocked &&
        window_pause_guard(&s,true,true,false),
        "e2e/synthetic regain and deliberate resume consume stale activation before allowing play")
    qa_press_key(&s,.F11)
    for _ in 0..<12 {
        if rl.GetScreenWidth()==o.w && rl.GetScreenHeight()==o.h {break}
        qa_tick(&s,0.017)
    }
    test_require(rl.IsWindowState({.BORDERLESS_WINDOWED_MODE})==old_borderless &&
        rl.GetScreenWidth()==o.w && rl.GetScreenHeight()==o.h &&
        s.studio.camera==old && s.studio.anchor==0 && s.studio.light==1 && s.studio.overlay &&
        profile_entry_status(PLAYER_PHOTO_DIRECTORY,true)==.Missing,
        "e2e/actual F11 roundtrip returns 960x600 composition intact without exporting the stale shot")
    playtest_stage(&s,"studio-toggle","keyboard")
    qa_press_key(&s,.H)
    qa_render_panel(&s,"qa-e2e-studio-clean.png")
    qa_press_key(&s,.H)
    playtest_key(.F2,true)
    step(&s,0.017,true);draw_frame(&s)
    playtest_key(.F2,false)
    test_require(s.studio.shot && profile_entry_status(PLAYER_PHOTO_DIRECTORY,true)==.Missing,
        "e2e/fresh shot waits while a simulated viewport-change flag remains set")
    qa_tick(&s,0.017)
    for _ in 0..<6 {qa_tick(&s,0.017)}
    photos,err:=os.glob("screenshots/*.png");defer round5_drop_archive_names(photos)
    receipt:=s.game.photo_receipt
    basename:=string(receipt.basename[:receipt.count])
    test_require(err==nil && len(photos)==1 && receipt.outcome==.Saved &&
        strings.has_prefix(basename,"cozy-photo-day000004-farm-studio-") &&
        strings.has_suffix(basename,".png") && os.base(photos[0])==basename && !s.studio.shot,
        "e2e/fresh settled F2 exports exactly one appropriately named image and a basename-only receipt")
    playtest_stage(&s,"studio-fresh-capture","keyboard")
    locales:=[2]bool{true,false}
    for vi in locales {
        s.game.vi_ui=vi
        rows:=photo_receipt_rows(&s.game.photo_receipt,vi,648)
        test_require(rows.count==2 && rows.lines[1]==basename && vi_supported(rows.lines[0]) && !rows.truncated,
            "e2e/high contrast Studio receipt fits localized status and complete basename at 960x600")
        qa_render_panel(&s,"qa-e2e-studio-receipt-vi.png" if vi else "qa-e2e-studio-receipt-en.png")
    }
    // Check precisely the Escape edge; advancing the ordinary next farm
    // frame after release would legitimately advance game time by one tick.
    playtest_key(.ESCAPE,true)
    step(&s,0.017)
    playtest_key(.ESCAPE,false)
    actual,result:=save_payload(&s.game);defer delete(actual)
    test_require(!s.studio.active && s.camera==cam && result==.OK && string(saved)==string(actual),
        "e2e/Studio exits to the original camera and byte-identical V5 gameplay progress")
    playtest_expect_no_global_game_files()
    fmt.println("QA_TEST_PASS")
}
