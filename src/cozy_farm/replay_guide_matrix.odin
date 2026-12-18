
package cozy_farm_runtime

import "core:strings"

// One matrix result per independent fixture. No rendering or file-backed helpers.
test_replay_guide_matrix :: proc() {
    matrix_guide_reservations()
    matrix_guide_route_round_trip()
    matrix_guide_focus_and_roadmap()
    matrix_guide_practice_rest()
}

matrix_guide_reservations :: proc() {
    g:=new_game()
    g.level=3;g.save_profile="orchard";g.clock=115;g.coins=172
    g.inv[.Sunflower]=1;g.inv[.Egg]=1;g.inv[.Wheat]=1
    npc_update(&g,0)
    accepted:=quest_accept(&g,0,0)
    advance_day(&g)
    g.clock=115
    recorded:=transmute([size_of(Quest_State)]byte)g.quests
    stock,money:=g.inv,g.coins

    quest_open_help(&g)
    quest_toggle_profile_help(&g)
    profile:=quest_profile_help_info(&g)
    profile_open:=g.guide.show_profile_help
    quest_toggle_profile_help(&g)
    quest_open_roadmap(&g)
    roadmap:=quest_milestone(&g)
    plan:=quest_daily_plan(&g)
    artisan:=quest_artisan_progress(&g)
    test_require(accepted && profile_open && profile.mode==.Named && profile.name=="orchard" &&
        g.guide.show_roadmap && roadmap.next_level==4 &&
        plan.orders.due==1 && plan.orders.ready==0 && plan.protected[.Wheat]==1 &&
        artisan.rows[1].status==.Held && artisan.rows[1].short_item==.Wheat &&
        transmute([size_of(Quest_State)]byte)g.quests==recorded && g.inv==stock &&
        g.coins==money && g.day==2 && g.clock==115,
        "matrix/guide/read-only views preserve the exact expiring order and artisan hold")
}

matrix_guide_route_round_trip :: proc() {
    s:=Session{game=new_game(),walk_line=true}
    g:=&s.game
    g.player=GATE_FARM-{80,0}
    g.guide.pin=.Market
    g.stash[.Egg]=4
    route_refresh(&s,0)
    farm_leg:=s.walk_path.found && s.walk_goal==GATE_FARM
    crossing:=target_at(g,g.player)
    switched:=false
    if crossing.kind==.Gate && interact(g,crossing) {
        swap_area(g)
        switched=true
    }
    route_refresh(&s,0)
    approach,exists:=route_market_approach(.Market)
    town_leg:=g.area==.Town && g.guide.pin==.Market && s.walk_path.found &&
        s.walk_goal==approach && s.walk_pin==.Market && s.walk_area==.Town

    bytes,wrote:=save_payload(g)
    defer if bytes!=nil {delete(bytes)}
    fresh:=Session{game=new_game()}
    applied:=Save_Status.Invalid
    if wrote==.OK && bytes!=nil do applied=save_apply(&fresh.game,bytes)
    test_require(farm_leg && switched && exists && town_leg && wrote==.OK && applied==.OK &&
        !strings.contains(string(bytes),"\"guide\"") && !strings.contains(string(bytes),"walk_line") &&
        fresh.game.area==.Town && fresh.game.player==TOWN_START && fresh.game.stash[.Egg]==4 &&
        fresh.game.guide.pin==.None && !fresh.walk_line && !fresh.walk_path.found,
        "matrix/guide/live gate reroutes the pin but memory save retains only farm progress")
}

matrix_guide_focus_and_roadmap :: proc() {
    s:=Session{game=new_game()}
    g:=&s.game
    g.player=(plot_pos(0)+plot_pos(1))*0.5
    g.plots[0]={crop=.Berry,growth=1}
    g.plots[3]={crop=.Wheat,growth=1}
    stock:=g.inv

    focus_select(&s,1)
    focus:=focus_choose(&s)
    roadmap:=quest_milestone(g)
    quest_pin_roadmap(g,roadmap.route)
    point,_,active:=quest_waypoint_target(g)
    focus_cancel(&s)
    test_require(focus==Target{.Plot,0} && string(focus_target_label(g,focus))=="Plot 1: Berry" &&
        roadmap.route.action==.Harvest && roadmap.route.plot==3 &&
        g.guide.pin==.Field && active && point==plot_pos(3) && !s.focus_active &&
        g.plots[0].growth==1 && g.plots[3].growth==1 && g.inv==stock,
        "matrix/guide/focus and roadmap retain their distinct plots without harvesting")
}

matrix_guide_practice_rest :: proc() {
    s:=Session{game=practice_rest_setup()}
    g:=&s.game
    target:=target_at(g,g.player)
    stock,crop:=g.inv,g.plots[0]
    demo_guard:=g.demo_mode && !pause_save_allowed(&s) && target.kind==.Bed
    reviewed,cancelled:=false,false
    if demo_guard {
        start_sleep(g)
        reviewed=g.panel==.Sleep_Check && g.day==PRACTICE_REST_DAY && g.clock==PRACTICE_REST_CLOCK
        g.panel=.None // Mirror the existing Keep playing choice without keyboard or window.
        cancelled=g.day==PRACTICE_REST_DAY && g.clock==PRACTICE_REST_CLOCK && g.plots[0]==crop
        start_sleep(g)
        // The real finish helper guards save_morning on this flag; never call it for a profile.
        if g.demo_mode && g.panel==.Sleep_Check do finish_sleep(g)
    }
    test_require(demo_guard && reviewed && cancelled && g.demo_mode && !pause_save_allowed(&s) &&
        g.panel==.None && g.day==PRACTICE_REST_DAY+1 && g.clock==0 && g.inv==stock &&
        g.plots[0]==crop && g.notice=="A new morning. Demo did not access your save.",
        "matrix/guide/demo sleep review and morning preserve crop while save stays disabled")
}

