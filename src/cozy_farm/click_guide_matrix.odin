package cozy_farm_runtime

import rl "vendor:raylib"

// The click matrix caller owns the test window. All fixtures are detached Demo
// sessions and only use real pointer/keyboard events through the production step.
test_click_guide_matrix :: proc() {
    click_guide_map_pin()
    click_guide_non_icon()
    click_guide_modal_order()
    click_guide_from_pause()
}

click_guide_center :: proc(r:rl.Rectangle)->rl.Vector2 {
    return {r.x+r.width*0.5,r.y+r.height*0.5}
}

click_guide_marker :: proc(g:^Game,r:rl.Rectangle,pin:Quest_Waypoint)->rl.Vector2 {
    area,world:=quest_landmark(g,pin)
    views:=quest_map_views(r)
    return quest_map_point(views[int(area)],world)+{0,3}
}

click_guide_map_pin :: proc() {
    g:=new_game()
    g.demo_mode=true
    quest_open_map(&g)
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    r:=quest_panel_rect(true)
    pin:=click_guide_marker(&s.game,r,.Market)
    targetable:=quest_map_pick(&s.game,quest_map_views(r),pin)==.Market

    qa_click_screen(&s,pin)
    pinned:=s.game.panel==.Map && s.game.guide.pin==.Market
    qa_click_screen(&s,pin)
    unpinned:=s.game.panel==.Map && s.game.guide.pin==.None
    qa_click_screen(&s,pin)
    pinned_again:=s.game.guide.pin==.Market
    qa_press_key(&s,.C)
    test_require(targetable && pinned && unpinned && pinned_again &&
        s.game.panel==.Map && s.game.guide.pin==.None && s.game.inv==g.inv && s.game.player==g.player,
        "click-matrix/guide/one map marker toggles its pin and C clears it without opening Calendar")
}

click_guide_non_icon :: proc() {
    g:=new_game()
    g.demo_mode=true;g.player=plot_pos(0);g.slot=1
    g.guide.pin=.Market
    quest_open_map(&g)
    r:=quest_panel_rect(true)
    blank:=rl.Vector2{r.x+r.width*0.5,r.y+284}
    s:=Session{game=g,camera={offset=blank,target=g.player,zoom=1}}
    empty:=rl.CheckCollisionPointRec(blank,r) && quest_map_pick(&s.game,quest_map_views(r),blank)==.None &&
        target_at(&s.game,rl.GetScreenToWorld2D(blank,s.camera),true)==Target{.Plot,0}

    qa_click_screen(&s,blank)
    absorbed:=s.game.panel==.Map && s.game.guide.pin==.Market && s.game.inv==g.inv && s.game.plots==g.plots
    qa_click_screen(&s,click_guide_center(quest_close_rect(r)))
    no_replay:=s.game.panel==.None && s.game.inv==g.inv && s.game.plots==g.plots
    qa_click_world(&s,g.player)
    test_require(empty && absorbed && no_replay && s.game.plots[0].crop==.Wheat &&
        s.game.inv[.Wheat_Seed]==g.inv[.Wheat_Seed]-1 && s.game.guide.pin==.Market,
        "click-matrix/guide/non-icon click is swallowed by Map; close does not replay it on the plot")
}

click_guide_modal_order :: proc() {
    g:=new_game()
    g.demo_mode=true;g.guide.pin=.Market
    quest_open_map(&g)
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    r:=quest_panel_rect(true)
    tab:=click_guide_center(quest_guide_tab_rect(r))
    bed:=click_guide_marker(&s.game,r,.Bed)

    qa_click_screen(&s,tab)
    guide_open:=s.game.guide.show_help && s.game.guide.pin==.Market
    qa_click_screen(&s,bed)
    icon_covered:=s.game.guide.show_help && s.game.guide.pin==.Market
    qa_click_screen(&s,click_guide_center(quest_profile_help_button(r)))
    profile_open:=s.game.guide.show_profile_help && !s.game.guide.show_photo_help
    qa_click_screen(&s,click_guide_center(quest_photo_help_button(r)))
    help_exclusive:=s.game.guide.show_profile_help && !s.game.guide.show_photo_help && !s.studio.active
    qa_click_screen(&s,tab)
    normal_map:=s.game.panel==.Map && !s.game.guide.show_help && !s.game.guide.show_profile_help
    qa_click_screen(&s,bed)
    test_require(guide_open && icon_covered && profile_open && help_exclusive && normal_map &&
        s.game.guide.pin==.Bed && !s.studio.active && s.game.inv==g.inv && s.game.player==g.player,
        "click-matrix/guide/help consumes covered map icons and only normal Map accepts the next pin")
}

click_guide_from_pause :: proc() {
    g:=new_game()
    g.demo_mode=true;g.panel=.Pause;g.guide.pin=.Bed
    npc_update(&g,0)
    accepted:=quest_accept(&g,0,0)
    quests:=transmute([size_of(Quest_State)]byte)g.quests
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),pause_index=int(Pause_Choice.Save)}
    guide:=pause_choice_rect(pause_rect(),int(Pause_Choice.Guide))

    qa_click_screen(&s,click_guide_center(guide))
    selected:=s.game.panel==.Map && s.game.guide.show_help && s.pause_index==int(Pause_Choice.Guide)
    qa_click_screen(&s,click_guide_center(quest_close_rect(quest_panel_rect(true))))
    test_require(accepted && selected && s.game.panel==.Pause && !s.game.guide.show_help &&
        s.pause_index==int(Pause_Choice.Guide) && s.game.clock==g.clock &&
        s.game.guide.pin==.Bed && s.game.inv==g.inv && s.game.plots==g.plots &&
        s.game.coins==g.coins && s.game.demo_mode && !pause_save_allowed(&s) &&
        !s.quit_requested && !s.photo_requested && transmute([size_of(Quest_State)]byte)s.game.quests==quests,
        "click-matrix/guide/Pause mouse choice overrides old focus and opens and closes the Guide read-only")
}
