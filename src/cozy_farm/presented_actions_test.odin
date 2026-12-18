package cozy_farm_runtime

import "core:os"
import rl "vendor:raylib"

test_presented_policy :: proc() {
    g:=new_game();g.area=.Town;g.panel=.NPC;g.npc_selected=0;g.day=3
    g.inv[.Wheat]=5;g.inv[.Berry]=3
    g.quests.records[0][0]={status=.Active,item=.Wheat,qty=3,reward=24,offer_day=2,deadline=4}
    g.quests.records[0][1]={status=.Active,item=.Berry,qty=2,reward=27,offer_day=2,deadline=4}
    before:=g.inv;coins:=g.coins
    quest_conversation_input(&g,{},true,true,false,{})
    test_require(g.guide.quest_slot==1 && g.inv==before && g.coins==coins &&
        g.quests.records[0][0].status==.Active && g.quests.records[0][1].status==.Active,
        "presented-action/same-frame NPC slot navigation and confirm cannot deliver unseen terms")
    quest_conversation_input(&g,{},false,true,false,{})
    test_require(g.quests.records[0][0].status==.Active && g.quests.records[0][1].status==.Complete &&
        g.inv[.Wheat]==before[.Wheat] && g.inv[.Berry]==before[.Berry]-2 && g.coins==coins+27,
        "presented-action/fresh NPC confirm delivers exactly the newly reviewed slot")

    overlay:=Window_Pause_State{blocked=true,focused=true,resume_view={960,600}}
    new:=window_pause_resume_rect(window_pause_rect(1280,720))
    next:=rl.Vector2{new.x+new.width/2,new.y+new.height/2}
    prior:=window_pause_resume_rect(window_pause_rect(960,600))
    old:=rl.Vector2{prior.x+prior.width/2,prior.y+prior.height/2}
    test_require(window_pause_shown_pointer(&overlay,true,old,960,600) &&
        !window_pause_shown_pointer(&overlay,true,next,1280,720),
        "presented-action/external Resume ignores click coordinates from the first unpainted resized viewport")
    overlay.resume_view={1280,720}
    test_require(window_pause_shown_pointer(&overlay,true,next,1280,720),
        "presented-action/fresh Resume click in the newly painted viewport is accepted")

    original:=[2]i32{960,600}
    resized:=[2]i32{1280,720}
    a,b:=profile_picker_frame_admission(true,false,original,original)
    c,d:=profile_picker_frame_admission(false,true,original,original)
    e,f:=profile_picker_frame_admission(true,true,original,resized)
    x,y:=profile_picker_frame_admission(true,true,resized,resized)
    test_require(!a && !b && !c && !d && e && !f && x && y,
        "presented-action/background/first-focus picker cannot select and resized picker keeps only non-pointer inputs")

    q:=Studio_State{shot=true}
    studio_capture_intent(&q,false,false)
    waiting:=q.shot
    studio_capture_intent(&q,false,true)
    canceled:=!q.shot
    studio_capture_intent(&q,true,true)
    test_require(waiting && canceled && q.shot,
        "presented-action/passive viewport preserves pending capture, later edit cancels, explicit fresh shot wins")
}

test_presented_action_inputs :: proc() {
    test_presented_trade_amount()
    test_presented_farm_intent()
    test_presented_notice_swaps()
    test_presented_profile_choice()
}

test_presented_trade_amount :: proc() {
    s:=runtime_probe_session();s.game.panel=.Seeds;s.game.coins=900
    shop_reset()
    defer {shop_reset();pad_mock=false;pad_frame={};pad_previous={};pad_last_hint=false}
    draw_frame(&s)
    row:=trade_row_rect(trade_rect(),0)
    p:=rl.Vector2{row.x+row.width/2,row.y+row.height/2}
    m:=trade_menu(&s.game,1,.All);item:=m.rows[0].item
    batch_m:=trade_menu(&s.game,TRADE_BATCH,.All);batch:=batch_m.rows[0].count
    stock,coins:=s.game.inv[item],s.game.coins
    runtime_edge(.LEFT_SHIFT,true);runtime_pointer_event(p,true)
    step(&s,0)
    test_require(batch>1 && s.game.inv[item]==stock && s.game.coins==coins &&
        trade_view.refusal==TRADE_QUANTITY_CHANGED,
        "presented-action/new Shift plus click cannot spend the unpainted seed batch")
    runtime_pointer_event(p,false);qa_tick(&s,0)
    qa_click_screen(&s,p)
    test_require(s.game.inv[item]==stock+batch && s.game.coins==coins-batch*seed_price(item),
        "presented-action/Shift already held through a rendered quote still buys exactly the batch")
    stock,coins=s.game.inv[item],s.game.coins
    runtime_edge(.LEFT_SHIFT,false);runtime_pointer_event(p,true)
    step(&s,0)
    test_require(s.game.inv[item]==stock && s.game.coins==coins,
        "presented-action/released Shift plus click cannot spend an unpainted single quantity")
    runtime_pointer_event(p,false);qa_tick(&s,0);qa_click_screen(&s,p)
    test_require(s.game.inv[item]==stock+1 && s.game.coins==coins-seed_price(item),
        "presented-action/a fresh single purchase works after the quote has painted")

    s.game.area=.Town;s.game.panel=.Market;s.game.inv[.Wheat]=10
    shop_reset();draw_frame(&s);qa_press_key(&s,.DOWN)
    // Settle an actual Market row without using a cached count or a dummy receipt.
    m=trade_menu(&s.game,1,.All)
    idx:=trade_view.focus
    test_require(idx>=0 && idx<m.count && m.rows[idx].item==.Wheat,"presented-action/real Market row selected")
    stock=s.game.inv[.Wheat];coins=s.game.coins
    pad_mock=true;pad_enabled=true;pad_frame={connected=true}
    pad_frame.down[.RIGHT_TRIGGER_2]=true
    pad_frame.pressed[.RIGHT_FACE_DOWN]=true;pad_frame.down[.RIGHT_FACE_DOWN]=true
    step(&s,0)
    test_require(s.game.inv[.Wheat]==stock && s.game.coins==coins,
        "presented-action/same-frame pad trigger and A cannot silently expand a sale")
    pad_frame.pressed={};pad_frame.down[.RIGHT_FACE_DOWN]=false
    qa_tick(&s,0)
    pad_frame.pressed[.RIGHT_FACE_DOWN]=true;pad_frame.down[.RIGHT_FACE_DOWN]=true
    step(&s,0)
    test_require(s.game.inv[.Wheat]==stock-TRADE_BATCH && s.game.coins==coins+TRADE_BATCH*market_quote(.Wheat,s.game.day),
        "presented-action/already-reviewed RT sale still completes the exact batch")
    pad_frame.pressed={};pad_frame.down={}
    qa_tick(&s,0)
}

test_presented_farm_intent :: proc() {
    s:=runtime_probe_session()
    g:=&s.game
    g.player=plot_pos(0);g.slot=5;g.clock=120
    g.inv[.Fertilizer]=2
    g.plots[0]={crop=.Wheat,growth=0.9995}
    s.camera=fit_camera(g.player,g.player,1)
    draw_frame(&s)
    p:=rl.GetWorldToScreen2D(g.player,s.camera)
    stock:=g.inv
    runtime_pointer_event(p,true)
    step(&s,0.08)
    test_require(g.inv==stock && g.plots[0].growth==1 && !g.plots[0].fertilized &&
        g.notice==world_pointer_action_changed(g.vi_ui),
        "presented-action/click on just-matured soil cannot silently turn Fertilize into Harvest")
    runtime_pointer_event(p,false);qa_tick(&s,0);qa_click_screen(&s,p)
    test_require(g.plots[0].crop==.None && g.inv[.Wheat]==stock[.Wheat]+1 && g.inv[.Fertilizer]==stock[.Fertilizer],
        "presented-action/fresh click harvests the newly shown mature crop")

    g.player=pen_pos(.Chicken)
    g.inv[.Wheat]=5
    g.animals[0]={kind=.Chicken}
    g.animals[1]={kind=.Chicken,feed=0.009,progress=0.999}
    p={f32(rl.GetScreenWidth())*0.5,f32(rl.GetScreenHeight())*0.5}
    s.camera={target=g.player,offset=p,zoom=1}
    draw_frame(&s)
    stock=g.inv
    runtime_pointer_event(p,true)
    step(&s,0.017)
    test_require(g.inv==stock && g.animals[0].feed==0 && g.animals[1].progress==1,
        "presented-action/just-ready animal cannot turn pictured Feed into unseen Collect")
    runtime_pointer_event(p,false);step(&s,0);draw_frame(&s)
    runtime_pointer_event(p,true)
    step(&s,0)
    test_require(g.inv[.Egg]==stock[.Egg]+1 && g.inv[.Wheat]==stock[.Wheat],
        "presented-action/fresh confirmation collects the now-visible egg without feeding")
    runtime_pointer_event(p,false);qa_tick(&s,0)
}

test_presented_notice_swaps :: proc() {
    s:=runtime_probe_session()
    g:=&s.game
    g.player=plot_pos(0);g.slot=1;g.demo_mode=false
    p:=rl.Vector2{f32(rl.GetScreenWidth())/2,170}
    s.camera={target=g.player,offset=p,zoom=1}
    photo_receipt_record(g,.Saved,"screenshots/cozy-photo-day000001-farm-studio-71.png")
    g.notice_t=0.005
    draw_frame(&s)
    runtime_pointer_event(p,true)
    step(&s,0.017,false,0.017)
    test_require(g.notice_t==0 && g.plots[0].crop==.None,
        "presented-action/receipt expiring during step still occludes its actually painted pixels")
    runtime_pointer_event(p,false);step(&s,0);draw_frame(&s)
    // A screenshot callback or another synchronous event can assign a new
    // receipt after the scene has composed. It is not visible to this click.
    photo_receipt_record(g,.Saved,"screenshots/cozy-photo-day000001-farm-studio-72.png")
    runtime_pointer_event(p,true)
    step(&s,0)
    test_require(g.plots[0].crop==.Wheat,
        "presented-action/new but not yet painted receipt cannot invisibly intercept a world click")
    runtime_pointer_event(p,false);qa_tick(&s,0)
}

test_presented_profile_choice :: proc() {
    picker:=Profile_Picker{row=1}
    profile_catalog_insert(&picker.catalog,"first-farm")
    profile_catalog_insert(&picker.catalog,"second-farm")
    profile_picker_draw(&picker)
    runtime_edge(.DOWN,true);runtime_edge(.ENTER,true)
    profile_picker_step(&picker)
    test_require(picker.row==2 && !picker.accepted,
        "presented-action/Farm picker Down plus Enter cannot launch the previously unseen named choice")
    runtime_edge(.DOWN,false);runtime_edge(.ENTER,false);profile_picker_draw(&picker)
    runtime_edge(.ENTER,true);profile_picker_step(&picker)
    name,ok:=profile_picker_select(&picker)
    test_require(picker.accepted && ok && name=="second-farm",
        "presented-action/fresh Enter launches only the now-shown generated farm name")
    runtime_edge(.ENTER,false);profile_picker_draw(&picker)
}

test_presented_save_commands :: proc() {
    old,cwd_error:=os.get_working_directory(context.allocator)
    path,scope_error:=os.make_directory_temp(old,"cozy-command-frame-*",context.allocator)
    test_require(cwd_error==nil && scope_error==nil && os.set_working_directory(path)==nil,
        "presented-action/created disposable named QA workspace for command fencing")
    defer {
        snapshots,_:=os.glob("cozy-save.snapshot-*.json")
        for file in snapshots {_=os.remove(file)}
        round5_drop_archive_names(snapshots)
        _=os.remove(SAVE_FILE);_=os.remove(ROUND5_BACKUP)
        _=os.set_working_directory(old);_=os.remove(path)
        delete(old);delete(path)
    }
    save_write_fixture_enabled=true
    defer {save_write_fixture_enabled=false;shop_reset()}
    s:=runtime_probe_session();s.game.demo_mode=false
    _=reload_progress(&s.game) // Establish the same verified empty revision as launch.
    s.game.panel=.Seeds
    shop_reset();draw_frame(&s);qa_press_key(&s,.DOWN)
    stock,coins:=s.game.inv,s.game.coins
    runtime_edge(.F5,true);runtime_edge(.ENTER,true)
    step(&s,0)
    seen:=new_game()
    test_require(load_game(&seen,SAVE_FILE)==.OK && seen.inv==stock && seen.coins==coins &&
        s.game.inv==stock && s.game.coins==coins,
        "presented-action/manual Save does not co-commit an economic action behind the saved revision")
    runtime_edge(.F5,false);runtime_edge(.ENTER,false);qa_tick(&s,0)
    runtime_edge(.F6,true);runtime_edge(.ENTER,true);step(&s,0)
    snapshots,err:=os.glob("cozy-save.snapshot-*.json")
    defer round5_drop_archive_names(snapshots)
    test_require(err==nil && len(snapshots)==1 && load_game(&seen,snapshots[0])==.OK &&
        seen.inv==stock && seen.coins==coins && s.game.inv==stock && s.game.coins==coins,
        "presented-action/protected copy captures exactly the current inventory, without new trade")
    runtime_edge(.F6,false);runtime_edge(.ENTER,false);qa_tick(&s,0);qa_press_key(&s,.ENTER)
    test_require(s.game.inv[.Wheat_Seed]==stock[.Wheat_Seed]+1 && s.game.coins==coins-seed_price(.Wheat_Seed),
        "presented-action/new activation after save/export remains independent and works once")
}

test_capture_intent_lifetime :: proc() {
    s:=runtime_probe_session();s.game.player={720,485}
    s.camera=fit_camera(s.game.player,s.game.player,1)
    s.photo_requested=true
    runtime_edge(.O,true);step(&s,0)
    test_require(s.studio.active && !s.photo_requested && !s.studio.shot,
        "presented-action/entering Studio cannot carry an earlier deferred world photo into exit")
    runtime_edge(.O,false);qa_tick(&s,0)

    runtime_edge(.F2,true);step(&s,0.017,true);draw_frame(&s);runtime_edge(.F2,false)
    test_require(s.studio.shot && profile_entry_status(PLAYER_PHOTO_DIRECTORY,true)==.Missing,
        "presented-action/Studio shot stays pending during an unsettled viewport")
    runtime_edge(.T,true);step(&s,0.017);draw_frame(&s);runtime_edge(.T,false)
    test_require(!s.studio.shot && s.studio.light==1 && profile_entry_status(PLAYER_PHOTO_DIRECTORY,true)==.Missing,
        "presented-action/new lighting retires a pending Studio intent without exporting it")
    qa_tick(&s,0)

    q:=&s.studio
    q.camera.target.x=-500
    studio_bound(&q.camera,f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()))
    prior:=q.camera
    q.toggle_bookmark_valid=true
    q.toggle_bookmark=prior
    runtime_edge(.LEFT,true);step(&s,0.017);runtime_edge(.LEFT,false)
    test_require(q.camera==prior && q.toggle_bookmark_valid && q.toggle_bookmark==prior,
        "presented-action/clamped no-op Studio pan preserves the borderless composition bookmark")
    qa_tick(&s,0)
    runtime_edge(.RIGHT,true);step(&s,0.017);runtime_edge(.RIGHT,false)
    test_require(q.camera.target.x>prior.target.x && !q.toggle_bookmark_valid,
        "presented-action/a real change of composition still invalidates the old borderless bookmark")
    qa_tick(&s,0)
    runtime_edge(.F2,true);step(&s,0.017,true);draw_frame(&s);runtime_edge(.F2,false)
    runtime_edge(.ESCAPE,true);step(&s,0.017);draw_frame(&s);runtime_edge(.ESCAPE,false)
    test_require(!s.studio.active && !s.studio.shot && !s.photo_requested &&
        profile_entry_status(PLAYER_PHOTO_DIRECTORY,true)==.Missing,
        "presented-action/leaving Studio cancels the deferred intent without a later world write")
    qa_tick(&s,0)
}
