package cozy_farm_runtime

town_welcome_copy :: proc(vi,pad:bool)->string {
    if vi {
        return "Chào mừng đến phố! X mở bản đồ. Đi về phía đông đến quảng trường." if pad else
            "Chào mừng đến phố! M mở bản đồ. Đi về phía đông đến quảng trường."
    }
    return "Welcome to town! X opens the map. Head east for the plaza." if pad else
        "Welcome to town! M opens the map. Head east for the plaza."
}

// Session-only onboarding. Never supersede an active save result.
town_welcome_arrival :: proc(s:^Session,previous:Area,pad:bool) {
    g:=&s.game
    if s.town_welcomed || previous!=.Farm || g.area!=.Town || g.demo_mode || s.practice_enabled {return}
    s.town_welcomed=true
    if g.notice_t>0 && g.save_feedback.active {return}
    tell(g,town_welcome_copy(g.vi_ui,pad))
}

test_town_welcome :: proc() {
    s:=Session{game=new_game()}
    s.game.guide.pin=.Seeds
    npc_before:=s.game.quests
    perform_area_transition(&s)
    first:=s.game.notice==town_welcome_copy(false,pad_hint_ready())
    test_require(first && s.town_welcomed && s.game.player==TOWN_START && s.game.panel==.None &&
        s.game.guide.pin==.Seeds && s.game.quests==npc_before,
        "first Town arrival teaches the map without changing spawn, pins or quests")
    test_require(s.journey.count==1 && s.journey.rows[0].kind==.Gate &&
        s.journey.rows[0].delta==int(Area.Town),"Town welcome preserves the travel log entry")
    tell(&s.game,"keep this")
    perform_area_transition(&s);perform_area_transition(&s)
    test_require(s.journey.count==3 && s.game.notice=="keep this","later crossings never repeat the welcome")
    demo:=Session{game=new_game()}
    demo.game.demo_mode=true
    perform_area_transition(&demo)
    test_require(!demo.town_welcomed && demo.game.notice!=town_welcome_copy(false,false),
        "Demo and practice get no first-visit town popup")
    protected:=Session{game=new_game()}
    protected.game.vi_ui=true
    tell(&protected.game,"protected")
    protected.game.save_feedback.active=true
    perform_area_transition(&protected)
    test_require(protected.town_welcomed && protected.game.notice=="protected" &&
        protected.game.save_feedback.active,"recent save feedback takes priority over the one-time town hint")
    test_require(town_welcome_copy(true,false)!=town_welcome_copy(true,true) &&
        town_welcome_copy(false,false)!=town_welcome_copy(false,true) &&
        vi_supported(town_welcome_copy(true,false)) && vi_supported(town_welcome_copy(true,true)) &&
        vi_width(town_welcome_copy(true,false),17)<890 && vi_width(town_welcome_copy(true,true),17)<890,
        "Town welcome has supported Vietnamese glyphs and device-aware directions at 960 pixels")
}
