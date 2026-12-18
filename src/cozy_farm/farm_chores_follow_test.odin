package cozy_farm_runtime

import "core:fmt"
import "core:os"
import "core:strings"
import rl "vendor:raylib"

farm_follow_fixture :: proc()->(g:Game,m:Farm_Chore_Marker) {
    g=farm_chores_fixture()
    g.level=4;g.player=FARM_START;g.demo_mode=true
    g.animals[3]={kind=.Bee,progress=1}
    g.guide.pin=.Hive
    m={target={kind=.Pen,index=int(Beast.Bee)}}
    return
}

test_farm_follow :: proc() {
    test_chore_access_model()
    g,m:=farm_follow_fixture()
    old:=g
    camera:=rl.Camera2D{target=g.player,offset={480,300},zoom=1}
    b:=farm_chores_bearing(&g,m,camera,960,600)
    test_require(b.active && b.direction.x>0.9 && b.direction.y>0 &&
        farm_chores_marker_name(m,false)=="Bee" && farm_chores_marker_name(m,true)=="Ong",
        "follow-mark uses an offscreen-only straight-line bearing with a real pen label")
    camera.target=pen_pos(.Bee)
    test_require(!farm_chores_bearing(&g,m,camera,960,600).active && g==old,
        "visible blue mark needs no extra HUD bearing and both projections are read-only")
    panel:=rl.Rectangle{20,35,920,530}
    views:=quest_map_views(panel)
    flag:=farm_chores_map_marker(&g,m,views[0])
    _,landmark:=quest_landmark(&g,.Hive)
    test_require(flag.active && flag.pixel==quest_map_point(views[0],landmark) &&
        !rl.CheckCollisionPointRec(flag.pixel,flag.flag) && flag.flag.x+flag.flag.width<views[0].x+views[0].width &&
        quest_map_pick(&g,views,flag.pixel+{0,3})==.Hive,
        "the separate flag uses the exact marked coordinates while the original guide pin stays selectable")
    g.animals[3].progress=0
    test_require(!farm_chores_map_marker(&g,m,views[0]).active && !farm_chores_bearing(&g,m,camera,960,600).active,
        "unready pen does not leave a phantom map or viewport flag")
    g=old;g.area=.Town
    test_require(!farm_chores_map_marker(&g,m,views[0]).active,"temporary farm flag never becomes a Town pin")
    clear:=farm_chores_map_clear_rect(panel)
    test_require(clear.x>=panel.x+350 && clear.y+clear.height<views[0].y &&
        !rl.CheckCollisionRecs(clear,map_clear_rect(panel)) && !rl.CheckCollisionRecs(clear,town_errand_map_rect(panel)) &&
        farm_chores_hint_rect(600).x+farm_chores_hint_rect(600).width<hud_hotbar_left(960) &&
        !rl.CheckCollisionRecs(farm_chores_hint_rect(600),guide_badge_rect(&old,600)),
        "fixed compact touch rectangles do not cover the existing Map, hotspot bar, or live pin controls")

    d:Field_Draft
    g,d=field_prep_fixture()
    p:Field_Prep
    _=field_prep_keep(&g,&d,&p)
    g.panel=.Calendar
    test_require(strings.contains(field_prep_entry_copy(&g,&p,false,false),"Tomorrow") &&
        strings.contains(field_prep_entry_copy(&g,&p,true,true),"ngày mai"),
        "kept Calendar badge calls the next playable day Tomorrow before rest")
    g.day=8
    test_require(strings.contains(field_prep_entry_copy(&g,&p,false,false),"Today"),
        "same absolute checklist becomes Today, not another rolling tomorrow")
    g.day=9
    test_require(strings.contains(field_prep_entry_copy(&g,&p,true,true),"quá ngày"),
        "missed checklist badge says Past without silently changing the date")
    g.day=LAST_PLAYABLE_DAY;p.day=LAST_PLAYABLE_DAY
    test_require(!strings.contains(field_prep_entry_copy(&g,&p,false,false),"Tomorrow"),
        "last playable day never advertises a nonexistent tomorrow")
    g,d=field_prep_fixture();d.tomorrow=false;d.plots[.Melon]=0;d.plots[.Wheat]=2
    _=field_prep_keep(&g,&d,&p)
    view:=field_prep_copy_view(&g,&p)
    test_require(view.rows[.Wheat].fetch==1 && field_prep_buy_copy(&g,view,view.rows[.Wheat],false)=="Fetch 1 from chest",
        "chest-only outstanding seed purchase is described as retrieval, not ready in bag")
    g.inv[.Wheat_Seed]=2
    view=field_prep_copy_view(&g,&p)
    test_require(view.rows[.Wheat].fetch==0 && field_prep_buy_copy(&g,view,view.rows[.Wheat],true)=="Đủ hạt trong túi",
        "actually stocked seed checklist row explicitly says ready in bag")
}

farm_follow_chore_ui :: proc() {
    g,m:=farm_follow_fixture()
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),chores={marker=m}}
    draw_frame(&s)
    hint:=s.presented_hud.chore
    at:=rl.Vector2{hint.x+hint.width/2,hint.y+hint.height/2}
    test_require(hint.width>0 && presented_chore_hit(&s,at),"the actually painted offscreen badge owns its displayed hit area")
    stock:=s.game.inv
    qa_click_screen(&s,at)
    test_require(s.game.inv==stock && s.game.guide.pin==.Hive && s.chores.marker==m,
        "clicking the direction badge cannot act on the world, change a pin, or collect")
    s.game.player=pen_pos(.Bee)
    s.camera=fit_camera(s.game.player,s.game.player,1)
    draw_frame(&s)
    test_require(s.presented_hud.chore.width==0 && !presented_chore_hit(&s,at),
        "arriving on screen removes both the bearing and its old input rectangle")
    qa_press_key(&s,.M)
    rect:=quest_panel_rect(true)
    badge:=farm_chores_map_marker(&s.game,m,quest_map_views(rect)[0])
    test_require(s.game.panel==.Map && badge.active && s.game.guide.pin==.Hive,
        "opening the real Map sees an exact temporary flag without replacing the live Hive pin")
    farm_chores_test_click(&s,badge.flag)
    test_require(s.chores.marker==m && s.game.guide.pin==.Hive,
        "clicking the separate flag does not intentionally toggle an overlapping quest landmark")
    qa_press_key(&s,.C)
    test_require(s.game.guide.pin==.None && s.chores.marker==m,"existing Map C clears only the regular live pin")
    s.game.guide.pin=.Hive
    b:=farm_chores_map_clear_rect(rect)
    field_prep_qa_stale_click(&s,b)
    test_require(s.chores.marker==m && s.game.guide.pin==.Hive,
        "stale resize pointer cannot clear the temporary mark or live quest pin")
    qa_press_key(&s,.H)
    qa_press_key(&s,.DELETE)
    test_require(s.game.guide.show_help && s.chores.marker==m,"Map Help never dispatches the hidden temporary clear")
    qa_press_key(&s,.H)
    s.game.guide.focus=.Kitchen;s.game.guide.keyboard=true;s.walk_line=true;s.walk_pin=.Hive
    old_guide:=s.game.guide
    qa_press_key(&s,.DELETE)
    test_require(s.game.guide==old_guide && s.walk_line && s.walk_pin==.Hive && !s.game.guide.show_help && s.chores.marker.target.kind==.None && s.game.guide.pin==.Hive,
        "Delete on regular Map clears only the temporary mark")
    s.chores.marker=m
    farm_chores_test_click(&s,b)
    test_require(s.chores.marker.target.kind==.None && s.game.guide.pin==.Hive,
        "pointer uses the separate temporary clear chip without modifying the live pin")
    s.chores.marker=m
    pad_enabled=true;pad_mock=true;pad_frame={connected=true}
    qa_chord_frame(&s,.RIGHT_FACE_UP)
    test_require(s.chores.marker.target.kind==.None && s.game.guide.pin==.Hive,
        "controller Y clears only the marked chore while regular RT remains Clear Pin")
    pad_mock=false

    s.game.panel=.Farm_Chores;s.chores.marker=m
    s.game.player=plot_pos(10)
    s.camera=fit_camera(s.game.player,s.game.player,1)
    pos,plots,clock:=s.game.player,s.game.plots,s.game.clock
    runtime_edge(.SPACE,true);runtime_edge(.E,true)
    step(&s,0.017)
    test_require(s.game.panel==.None && s.chores.marker==m && s.game.player==pos && s.game.clock==clock &&
        s.game.plots==plots && s.game.inv==stock,
        "direct exit consumes the whole frame even with E; no movement, time tick or collection")
    runtime_edge(.SPACE,false);runtime_edge(.E,false);qa_tick(&s,0)
    s.game.panel=.Farm_Chores
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.Ledger && s.chores.marker==m,"ordinary Escape still returns to the parent Daybook")
    s.game.panel=.Farm_Chores;s.chores.marker={}
    qa_press_key(&s,.SPACE)
    test_require(s.game.panel==.Farm_Chores,"direct exit control stays disabled without a valid marked crop or pen")
    s.chores.marker=m
    farm_chores_test_click(&s,farm_chores_direct_rect(farm_chores_rect()))
    test_require(s.game.panel==.None && s.game.inv==stock && s.chores.marker==m,
        "pointer Back to farm simply dismisses Chores and keeps its mark alongside the live pin")
    s.game.panel=.Farm_Chores
    pad_enabled=true;pad_mock=true;pad_frame={connected=true}
    qa_chord_frame(&s,.RIGHT_TRIGGER_2,.RIGHT_FACE_DOWN)
    test_require(s.game.panel==.Farm_Chores && s.game.inv==stock,
        "RT held with a face-button chord does not dismiss or act on the field")
    qa_chord_frame(&s,.RIGHT_TRIGGER_2)
    test_require(s.game.panel==.None && s.game.inv==stock && s.game.guide.pin==.Hive,
        "fresh lone RT takes the announced direct exit without editing field or guide")
    pad_mock=false
}

farm_follow_risky_chest :: proc(s:^Session) {
    g:=&s.game
    g.inv[.Wheat]=1
    g.quests.records[0][0]=chest_quest_loss_fixture(.Wheat,1,g.day)
    s.chest_filter=.Crops;s.chest_deposit=true;s.chest_exact=1
    list:=chest_items(s)
    s.chest_index=chest_index_for_item(&list,.Wheat,0)
}

farm_follow_prep_ui :: proc() {
    g,d:=field_prep_fixture(true)
    d.plots[.Melon]=0;d.fertilized[.Melon]=0
    g.panel=.Chest;g.player=FARM_CHEST_POS
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),field_draft=d,chest_filter=.Supplies,
        chest_qty=1,chest_exact=1,chest_deposit=false,chest_source_only=true}
    _=field_prep_keep(&s.game,&d,&s.field_prep)
    list:=chest_items(&s);s.chest_index=chest_index_for_item(&list,.Wheat_Seed,0)
    filter,selected,amount,prior:=s.chest_filter,s.chest_index,s.chest_exact,s.field_prep
    rect:=field_prep_entry_rect(&s.game)
    field_prep_qa_stale_click(&s,rect)
    test_require(s.game.panel==.Chest && s.field_prep==prior,"stale Chest prep pointer does not activate a new viewport")
    risk:=s
    farm_follow_risky_chest(&risk)
    qa_press_key(&risk,.ENTER)
    test_require(risk.chest_review.armed && risk.chest_review.impact.quest_loss==1 && !field_prep_entry_scope(&risk),
        "real risky Chest preview arms its exact transfer and hides Prep entry")
    before_risk:=risk.game
    runtime_edge(.T,true);runtime_edge(.ENTER,true);step(&risk,0)
    test_require(risk.game.panel==.Chest && risk.chest_review.armed && risk.game.inv==before_risk.inv &&
        risk.game.stash==before_risk.stash && !field_prep_entry_scope(&risk),
        "armed review stays armed and simultaneous Prep open-plus-confirm cannot move any stock")
    runtime_edge(.T,false);runtime_edge(.ENTER,false);qa_tick(&risk,0)
    field_prep_qa_click(&s,rect)
    test_require(s.game.panel==.Field_Prep && s.field_prep.back==.Chest && s.game.inv==g.inv && s.game.stash==g.stash,
        "normal farmhouse Chest opens the same read-only checklist without transferring")
    qa_press_key(&s,.ENTER)
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.Chest && s.chest_filter==filter && s.chest_index==selected && s.chest_exact==amount &&
        s.chest_qty==1 && !s.chest_deposit && s.chest_source_only && s.game==g,
        "returning to Chest keeps exact list focus, move direction and quantity while Game bytes stay unchanged")
    pad_enabled=true;pad_mock=true;pad_frame={connected=true}
    qa_chord_frame(&s,.LEFT_TRIGGER_2)
    test_require(s.game.panel==.Field_Prep && s.field_prep.back==.Chest,"fresh controller LT opens Prep from ordinary Chest")
    qa_chord_frame(&s,.RIGHT_FACE_RIGHT)
    pad_mock=false
    qa_press_key(&s,.ENTER)
    test_require(s.game.inv[.Wheat_Seed]==g.inv[.Wheat_Seed]+1 &&
        s.game.stash[.Wheat_Seed]==g.stash[.Wheat_Seed]-1 &&
        field_prep_copy_view(&s.game,&s.field_prep).rows[.Wheat].bag==g.inv[.Wheat_Seed]+1,
        "only a fresh real Chest transfer changes stock, which the retained checklist immediately reflects")
    s.game.panel=.None;s.game.player=BED_POS;s.game.clock=DUSK
    qa_press_key(&s,.E)
    qa_press_key(&s,.C)
    test_require(s.game.panel==.Calendar && s.game.day==8 && s.field_prep.kept && s.field_prep.day==prior.day &&
        strings.contains(field_prep_entry_copy(&s.game,&s.field_prep,false,false),"Today") &&
        profile_entry_status(SAVE_FILE,false)==.Missing,
        "real demo sleep advances Tomorrow to Today on reopening Calendar without any progress file")
}

farm_follow_replacement_ui :: proc() {
    // Always create a new, unshared directory even if this QA flag is invoked
    // from the real project. Only this synthetic primary and backup are read.
    old,cwd_err:=os.get_working_directory(context.allocator)
    path,mk_err:=os.make_directory_temp(old,"cozy-qa-follow-*",context.allocator)
    test_require(cwd_err==nil && mk_err==nil && os.set_working_directory(path)==nil,
        "replacement QA is confined to a newly created synthetic save directory")
    defer {
        _=os.remove(SAVE_FILE);_=os.remove(ROUND5_BACKUP)
        _=os.set_working_directory(old);_=os.remove(path)
        delete(old);delete(path)
    }
    g,m:=farm_follow_fixture();g.demo_mode=false
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),chores={marker=m,plot=10}}
    _,d:=field_prep_fixture();d.tomorrow=true
    _=field_prep_keep(&s.game,&d,&s.field_prep)
    saved_plan:=s.field_prep
    save_feedback_add(&s.game,.Save_Succeeded)
    const_history:=s.game.save_feedback
    qa_press_key(&s,.F9)
    test_require(s.chores.marker==m && s.field_prep==saved_plan && s.game.save_feedback.count>const_history.count,
        "failed or missing F9 preserves the mark, retained checklist and prior feedback")
    expected,code:=save_payload(&g);defer delete(expected)
    test_require(code==.OK && os.write_entire_file(SAVE_FILE,expected)==nil,
        "fixture uses a real V5 snapshot with the same ready pen, not a conveniently missing target")
    qa_press_key(&s,.F9)
    actual,stat:=save_read(SAVE_FILE);defer delete(actual)
    recent,ok:=save_feedback_recent(&s.game.save_feedback,0)
    test_require(s.chores.marker.target.kind==.None && s.chores.plot==10 && s.field_prep==saved_plan &&
        s.game.animals[3]==g.animals[3] && ok && recent.kind==.Reload_Succeeded &&
        s.game.save_feedback.rows[0]==const_history.rows[0] && stat==.OK && string(actual)==string(expected),
        "successful real F9 clears only the temporary mark even when the same pen remains valid; checklist, feedback and V5 bytes survive")
    _=os.remove(SAVE_FILE)
    test_require(os.write_entire_file(ROUND5_BACKUP,expected)==nil,"F8 fixture writes only its sibling synthetic backup")
    old_fixture:=save_write_fixture_enabled
    save_write_fixture_enabled=true
    defer {save_write_fixture_enabled=old_fixture}
    s.chores.marker=m
    qa_press_key(&s,.F8)
    test_require(s.backup_review.valid && s.chores.marker==m && s.field_prep==saved_plan,
        "first F8 only reviews the backup and retains both planning aids")
    qa_press_key(&s,.F8)
    actual_backup,bak_status:=save_read(SAVE_FILE);defer delete(actual_backup)
    recent,ok=save_feedback_recent(&s.game.save_feedback,0)
    test_require(!s.backup_review.valid && s.chores.marker.target.kind==.None && s.chores.plot==10 &&
        s.field_prep==saved_plan && s.game.animals[3]==g.animals[3] && ok && recent.kind==.Backup_Restored &&
        bak_status==.OK && string(actual_backup)==string(expected),
        "successful F8 clears the temporary mark, not checklist or confirmation history, and restores exact fixture bytes")
}

test_farm_follow_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    old_enabled,old_mock,old_frame:=pad_enabled,pad_mock,pad_frame
    defer {pad_enabled,pad_mock,pad_frame=old_enabled,old_mock,old_frame}
    farm_follow_chore_ui()
    farm_follow_prep_ui()
    farm_follow_replacement_ui()
    test_chore_access_native()
    fmt.println("QA_TEST_PASS")
}

capture_farm_follow :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g,m:=farm_follow_fixture()
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),chores={marker=m,filter=.Pens,pen=.Bee}}
    qa_render_panel(&s,"qa-follow-bearing-en.png")
    s.game.vi_ui=true;s.game.high_contrast=true
    qa_render_panel(&s,"qa-follow-bearing-vi-hc.png")
    s.game.panel=.Map
    qa_render_panel(&s,"qa-follow-map-vi-hc.png")
    s.game.vi_ui=false;s.game.high_contrast=false
    qa_render_panel(&s,"qa-follow-map-en.png")
    s.game.panel=.Farm_Chores;s.game.vi_ui=true
    qa_render_panel(&s,"qa-follow-direct-vi.png")

    d:Field_Draft
    g,d=field_prep_fixture(true)
    s.game=g;s.game.panel=.Chest;s.game.player=FARM_CHEST_POS;s.chores={}
    s.camera=fit_camera(s.game.player,s.game.player,1)
    d.plots[.Wheat]=3
    _=field_prep_keep(&s.game,&d,&s.field_prep)
    qa_render_panel(&s,"qa-follow-chest-vi.png")
    risk:=s
    farm_follow_risky_chest(&risk)
    _=chest_review_request(&risk,.Wheat,1)
    qa_render_panel(&risk,"qa-follow-chest-armed-vi.png")
    field_prep_show(&s)
    qa_render_panel(&s,"qa-follow-fetch-row-vi.png")
    s.game.panel=.Calendar
    qa_render_panel(&s,"qa-follow-tomorrow-vi.png")
    s.game.day=s.field_prep.day;s.game.vi_ui=false
    qa_render_panel(&s,"qa-follow-today-en.png")
    capture_chore_access()
}
