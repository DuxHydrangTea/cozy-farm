package cozy_farm_runtime

import "core:fmt"

FESTIVAL_OPEN :: f32(120)
FESTIVAL_CLOSE :: f32(420)

Festival_Phase :: enum { Invalid, Off_Day, Before_Open, Open, Closed }

// The last day of each season is a festival date, independent of game area.
festival_day :: proc(g: ^Game) -> bool {
    return g != nil && playable_day(g.day) && g.day % DAYS_PER_SEASON == 0
}

festival_phase :: proc(g: ^Game) -> Festival_Phase {
    if g == nil || !playable_day(g.day) || !(g.clock >= 0 && g.clock <= DAY_LENGTH) { return .Invalid }
    if !festival_day(g) { return .Off_Day }
    if g.clock < FESTIVAL_OPEN { return .Before_Open }
    if g.clock < FESTIVAL_CLOSE { return .Open }
    return .Closed
}

festival_active :: proc(g: ^Game) -> bool {
    return festival_phase(g) == .Open
}

// Before closing, today is still the next occurrence; after closing, the next
// occurrence is the last day of the following season, not tomorrow.
festival_days_until :: proc(g: ^Game) -> int {
    days:int
    switch festival_phase(g) {
    case .Invalid: return -1
    case .Before_Open, .Open: return 0
    case .Closed: days=DAYS_PER_SEASON
    case .Off_Day: days=DAYS_PER_SEASON-g.day%DAYS_PER_SEASON
    }
    return days if playable_day_after(g.day,days)>0 else -1
}

festival_next_day :: proc(g: ^Game) -> int {
    days := festival_days_until(g)
    if days < 0 {return -1}
    return playable_day_after(g.day,days)
}

test_festival_schedule :: proc() {
    g := new_game()
    g.day = 1; g.clock = FESTIVAL_OPEN
    test_require(!festival_day(&g) && !festival_active(&g) && festival_phase(&g) == .Off_Day, "ordinary first day is not a festival")
    test_require(festival_days_until(&g) == 6 && festival_next_day(&g) == 7, "first festival is six days away on day one")
    g.day = 6
    test_require(festival_days_until(&g) == 1 && festival_next_day(&g) == 7, "eve points to tomorrow")
    g.day = 7; g.clock = 0
    test_require(festival_day(&g) && !festival_active(&g) && festival_phase(&g) == .Before_Open, "dawn on the festival date waits for opening")
    test_require(festival_days_until(&g) == 0 && festival_next_day(&g) == 7, "upcoming festival is today before opening")
    g.clock = FESTIVAL_OPEN - 0.001
    test_require(!festival_active(&g) && festival_phase(&g) == .Before_Open, "festival is closed just before 120 seconds")
    g.clock = FESTIVAL_OPEN
    g.area = .Farm
    test_require(festival_active(&g) && festival_phase(&g) == .Open, "opening is inclusive on the farm")
    g.area = .Town
    test_require(festival_active(&g) && festival_days_until(&g) == 0, "matching clock is also active in town")
    g.clock = FESTIVAL_CLOSE - 0.001
    test_require(festival_active(&g) && festival_next_day(&g) == 7, "festival is still active just before closing")
    g.clock = FESTIVAL_CLOSE
    test_require(!festival_active(&g) && festival_day(&g) && festival_phase(&g) == .Closed, "closing is exclusive while date stays marked")
    test_require(festival_days_until(&g) == 7 && festival_next_day(&g) == 14, "closed festival points to exactly next season's last day")
    test_festival_rollover(&g)
    test_festival_neighbors()
    fmt.println("QA_TEST_PASS")
}

test_festival_neighbors :: proc() {
    g:=Game{day=7,area=.Town,clock=FESTIVAL_OPEN-0.001}
    test_require(npc_position(&g,0)!=festival_neighbor_point(0),"neighbors keep normal routes just before opening")
    g.clock=FESTIVAL_OPEN
    before:=g
    for i in 0..<2 {
        expected:=festival_neighbor_point(i)
        pin:=Quest_Waypoint.Mira if i==0 else .Theo
        area,waypoint:=quest_landmark(&g,pin)
        test_require(npc_position(&g,i)==expected && area==.Town && waypoint==expected &&
            npc_nearest_point(&g,expected,28)==i && walk_route_open(.Town,expected) &&
            walk_route_find(.Town,TOWN_START,expected).found,
            "festival neighbor has an unobstructed interaction mark and walkable destination")
    }
    test_require(g.quests==before.quests && g.inv==before.inv && g.day==before.day && g.clock==before.clock,
        "festival gathering moves only projected NPC positions")
    g.clock=FESTIVAL_CLOSE-0.001
    test_require(npc_position(&g,1)==festival_neighbor_point(1),"neighbors stay at the plaza for the last open tick")
    g.clock=FESTIVAL_CLOSE
    test_require(npc_position(&g,1)!=festival_neighbor_point(1),"neighbors resume routes at the exact close")
}

test_festival_rollover :: proc(g: ^Game) {
    g.clock = FESTIVAL_OPEN
    dates := [3]int{14, 21, 28}
    for day in dates {
        g.day = day
        test_require(festival_day(g) && festival_active(g) && festival_next_day(g) == day, "each season's seventh day is a festival")
    }
    g.clock = FESTIVAL_CLOSE
    test_require(g.day == 28 && season(g.day) == 3 && festival_next_day(g) == 35, "day 28 close points to day 35 across the winter wrap")
    g.day = 29; g.clock = 0
    test_require(season(g.day) == 0 && festival_days_until(g) == 6 && festival_next_day(g) == 35, "new spring stays six days from next fair")
    g.day = 0
    test_require(!festival_day(g) && !festival_active(g) && festival_phase(g) == .Invalid, "day zero is safe and never a festival")
    test_require(festival_days_until(g) == -1 && festival_next_day(g) == -1 && festival_next_day(nil) == -1, "invalid and absent games have no next occurrence")
    g.day = 35; g.clock = DAY_LENGTH + 1
    test_require(festival_day(g) && festival_phase(g) == .Invalid && !festival_active(g) && festival_days_until(g) == -1, "invalid clock cannot activate a festival")
}

