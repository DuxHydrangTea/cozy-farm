
package cozy_farm_runtime

Window_Pause_Guide_Stamp :: struct {
    quests: [size_of(Quest_State)]byte,
    guide: [size_of(Quest_Guide)]byte,
    inventory: [Item]int,
    panel: Panel,
    day, coins, neighbor: int,
    clock: f32,
    save_locked: bool,
}

window_pause_guide_stamp :: proc(g: ^Game) -> Window_Pause_Guide_Stamp {
    return {
        transmute([size_of(Quest_State)]byte)g.quests,
        transmute([size_of(Quest_Guide)]byte)g.guide,
        g.inv,g.panel,g.day,g.coins,g.npc_selected,g.clock,g.save_locked,
    }
}

test_window_pause_guide :: proc() {
    s:=Session{game=new_game(),elapsed=14,backup_until=17}
    g:=&s.game
    npc_update(g,0)
    accepted:=quest_accept(g,0,0)
    advance_day(g)
    g.clock=118;g.coins=45;g.save_locked=true
    g.plots[3]={crop=.Wheat,growth=1}
    quest_open_roadmap(g)
    route:=quest_milestone(g).route
    quest_pin_roadmap(g,route)
    point,label,pinned:=quest_waypoint_target(g)
    before:=window_pause_guide_stamp(g)
    test_require(accepted && route.action==.Harvest && route.plot==3 &&
        pinned && point==plot_pos(3) && string(label)=="Field" &&
        g.panel==.Map && g.guide.show_roadmap,
        "focus-pause fixture uses an accepted order and a real pinned roadmap crop")

    playing:=window_pause_guard(&s,true,true,false)
    lost:=window_pause_guard(&s,true,false,true)
    blocked_at_loss:=s.window_pause.blocked && !s.window_pause.focused
    unchanged_at_loss:=window_pause_guide_stamp(g)==before
    f8_disarmed:=s.backup_until==0
    stale_regain:=window_pause_guard(&s,true,true,true)
    blocked_at_regain:=s.window_pause.blocked && s.window_pause.focused
    wait:=window_pause_guard(&s,true,true,false)
    blocked_while_waiting:=s.window_pause.blocked
    test_require(playing && !lost && blocked_at_loss && unchanged_at_loss &&
        !stale_regain && blocked_at_regain && !wait && blocked_while_waiting && f8_disarmed,
        "focus loss and stale return leave guide untouched and invalidate pending F8")

    resume_frame:=window_pause_guard(&s,true,true,true)
    remained_blocked:=s.window_pause.blocked
    next_frame:=window_pause_guard(&s,true,true,false)
    after_point,after_label,after_pinned:=quest_waypoint_target(g)
    test_require(!resume_frame && !remained_blocked && next_frame &&
        window_pause_guide_stamp(g)==before && after_pinned && after_point==point &&
        string(after_label)==string(label) && s.backup_until==0 && s.elapsed==14,
        "deliberate resume consumes input and returns to the same quest bytes, panel and pin")
}

