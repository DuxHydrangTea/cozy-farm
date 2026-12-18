package cozy_farm_runtime

import rl "vendor:raylib"

// Called in the shared native matrix window, in an isolated QA directory.
test_click_view_matrix :: proc() {
    old_enabled, old_mock, old_frame := pad_enabled, pad_mock, pad_frame
    pad_enabled=false; pad_mock=true; pad_frame={}
    defer {pad_enabled=old_enabled; pad_mock=old_mock; pad_frame=old_frame}
    click_view_focus_case()
    click_view_studio_case()
    click_view_controls_case()
    click_view_care_case()
}

click_view_center :: proc(r:rl.Rectangle) -> rl.Vector2 {
    return {r.x+r.width*0.5,r.y+r.height*0.5}
}

click_view_focus_case :: proc() {
    g:=new_game()
    g.day=4; g.clock=141; g.slot=1; g.demo_mode=true
    g.player=(plot_pos(0)+plot_pos(1))*0.5
    g.plots[3]={crop=.Wheat,growth=0.33}
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    focus_select(&s,1)
    initial:=s.focus_last
    r:=focus_art_rect(f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()))
    qa_click_screen(&s,click_view_center(focus_art_button(r,1)))
    test_require(initial==Target{.Plot,0} && s.focus_active && s.focus_last==Target{.Plot,1} &&
        s.game.panel==.None && s.game.player==g.player && s.game.plots==g.plots &&
        s.game.inv==g.inv && s.game.clock==g.clock,
        "click-matrix/view/Focus Next selects only the adjacent plot without planting or advancing time")
}

click_view_studio_case :: proc() {
    g:=new_game()
    g.day=8; g.clock=228; g.slot=1; g.demo_mode=true
    g.player=plot_pos(0)
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3.5}
    studio_begin(&s)
    s.studio.light=3
    scene_cam:=s.studio.camera
    photo_before:=profile_entry_status(PLAYER_PHOTO_DIRECTORY,true)
    p:=rl.GetWorldToScreen2D(g.player,scene_cam)
    l:=photo_overlay_layout(f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()))
    outside:=p.x>0 && p.x<f32(rl.GetScreenWidth()) && p.y>l.header.y+l.header.height && p.y<l.footer.y
    qa_click_screen(&s,p)
    test_require(outside && s.studio.active && s.studio.overlay && s.studio.light==3 &&
        s.studio.camera==scene_cam && !s.studio.shot && !s.photo_requested && s.studio.feedback==0 &&
        s.elapsed==3.5 && s.game.panel==.None && s.game.player==g.player && s.game.clock==g.clock &&
        s.game.inv==g.inv && s.game.plots==g.plots && profile_entry_status(PLAYER_PHOTO_DIRECTORY,true)==photo_before,
        "click-matrix/view/Studio scene click does not capture, pan, plant or run simulation")
}

click_view_controls_case :: proc() {
    g:=new_game()
    g.day=6; g.clock=176; g.panel=.Controls
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),control_index=0}
    progress_before:=profile_entry_status(SAVE_FILE,false)
    options_before:=profile_entry_status(SETTINGS_FILE,false)
    qa_click_screen(&s,click_view_center(controls_tab_rect(controls_rect(),3)))
    test_require(s.control_index==3 && s.game.panel==.Controls && !s.settings_saved &&
        s.game.day==g.day && s.game.clock==g.clock && s.game.player==g.player &&
        s.game.inv==g.inv && s.game.coins==g.coins &&
        profile_entry_status(SAVE_FILE,false)==progress_before && profile_entry_status(SETTINGS_FILE,false)==options_before,
        "click-matrix/view/Controls Save and options tab is a read-only category")
}

click_view_care_case :: proc() {
    g:=new_game()
    g.level=2; g.clock=450; g.demo_mode=true
    g.panel=.Animal_Care
    g.player=pen_pos(.Duck)
    g.tool_pin=.Melon
    g.inv[.Melon]=4
    g.animals[0]={kind=.Duck}
    g.animals[1]={kind=.Duck,feed=25,progress=0.5}
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),care_index=0}
    qa_click_screen(&s,click_view_center(care_row(care_rect(),1)))
    selected:=care_summary(&s.game,Beast(s.care_index+1))
    test_require(s.care_index==1 && selected.kind==.Duck && selected.hungry==1 && selected.working==1 &&
        s.game.panel==.Animal_Care && s.game.tool_pin==g.tool_pin && s.game.inv==g.inv &&
        s.game.animals==g.animals && s.game.clock==g.clock && s.game.coins==g.coins,
        "click-matrix/view/Animal Care row changes species without feeding or collecting")
}
