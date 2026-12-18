package cozy_farm_runtime

import "core:math"
import "core:strings"
import "core:testing"
import rl "vendor:raylib"

// Cross-feature checks only; none initializes Raylib or reads/writes a save.
test_replay_view_matrix :: proc() {
    replay_view_edge_hull()
    replay_view_studio_walk()
    replay_view_localized_width()
    replay_view_accessible_help()
}

replay_view_edge_hull :: proc() {
    camera:=rl.Camera2D{offset={110,70},target={442,400},zoom=2}
    view:=draw_view(camera,944,600)
    edge_plot:=plot_pos(0)
    remote_plot:=plot_pos(8)
    center_in:=draw_view_hits(view,edge_plot.x,edge_plot.y,edge_plot.x,edge_plot.y)
    test_require(view.valid && view.left==387 && view.top==365 && view.right==859 && view.bottom==665 &&
        !center_in && art_plot_visible(edge_plot,view) && !art_plot_visible(remote_plot,view) &&
        scenery_tree_in_view(view,900,450,1) && !scenery_tree_in_view(view,920,450,1),
        "matrix/view/off-center camera hull retains visible plot and canopy fringes")
}

replay_view_studio_walk :: proc() {
    g:=new_game()
    g.area=.Town
    g.player=FOUNTAIN_POS+{0,115}
    g.guide.pin=.Market
    g.clock=303
    normal:=rl.Camera2D{target=g.player,offset={480,300},zoom=1}
    s:=Session{game=g,camera=normal,walk_line=true}
    route_refresh(&s,0)
    before:=s.walk_path
    distance,okay:=walk_route_art_measure(&s.walk_path)
    anchors:=studio_anchors(&s.game)
    s.studio=Studio_State{active=true,camera={target=anchors[0].target+{-4000,4000},zoom=99}}
    studio_bound(&s.studio.camera,960,600)
    frame:=draw_view(s.studio.camera,960,600)
    test_require(okay && distance+math.sqrt(distance_sq(g.player,before.points[0]))>0 && s.walk_path==before && s.game.player==g.player &&
        s.game.clock==g.clock && s.game.guide.pin==.Market && s.camera==normal &&
        s.studio.camera.zoom==STUDIO_ZOOM_MAX && frame.valid &&
        math.abs(frame.left)<0.02 && math.abs(frame.bottom-WORLD_H)<0.02,
        "matrix/view/studio edge clamp does not reframe or mutate the real walking route")
}

replay_view_localized_width :: proc() {
    g:=new_game()
    g.vi_ui=true
    g.high_contrast=true
    s:=Session{game=g,settings_state=.Busy}
    busy:=locale_preferences_status(&s)
    top:=locale_hud_clock_top(3,.Dusk,.Flurries,g.high_contrast)
    full:=top.season_px+top.phase_px+top.forecast_px
    // Existing Preferences shell: w=716 and text starts 24px inside.
    test_require(vi_supported(busy) && strings.contains(busy,"Cozy Farm") &&
        strings.contains(busy,"lại") && vi_width(busy,15)<=716-48 &&
        strings.contains(save_busy_notice(.Options),"Options not saved") &&
        vi_supported(top.season) && vi_supported(top.phase) && vi_supported(top.forecast) &&
        full<=183-2*LOCALE_HUD_TOP_SPACING-4 &&
        vi_width("Ngày 1000000",14)>93 && vi_width("1000000",14)<=93,
        "matrix/view/localized Busy copy and winter clock fit without a graphics context")
}

replay_view_accessible_help :: proc() {
    g:=new_game()
    g.demo_mode=true
    g.high_contrast=true
    g.vi_ui=true
    g.save_profile="orchard-evening-practice"
    before:=g.inv
    quest_open_help(&g)
    quest_toggle_profile_help(&g)
    info:=quest_profile_help_info(&g)
    badge:=quest_profile_help_badge(info)
    // Same compact window rectangles as the two production modal layouts.
    help:=rl.Rectangle{20,35,920,530}
    stack:=quest_profile_help_layout(help)
    tabs:=rl.Rectangle{41,56,878,488}
    first,last:=controls_tab_rect(tabs,0),controls_tab_rect(tabs,3)
    test_require(g.panel==.Map && g.guide.show_profile_help && g.high_contrast && g.vi_ui &&
        g.inv==before && info.mode==.Demo && info.name==g.save_profile &&
        badge!=nil && strings.contains(string(badge),"no saving") &&
        vi_width(string(badge),19)<=i32(stack.active.width)-28 &&
        stack.demo.y+stack.demo.height<help.y+help.height &&
        first.x>=tabs.x+20 && last.x+last.width<=tabs.x+tabs.width-20 &&
        controls_chip_size_ok(34,20),
        "matrix/view/compact high-contrast profile and input reference fit without changing game state")
}

// root-odin-test: replay_view_matrix_headless_test
replay_view_matrix_headless_test :: proc(t:^testing.T) {
    test_replay_view_matrix()
}

