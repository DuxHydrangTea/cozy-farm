package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Town_Stroll_Stop :: enum u8 {Off, Gate, Plaza, Mira}

// A temporary tour borrows the regular pin, then restores it on completion/cancel.
// The guide is session UI and is not serialized with farm progress.
Town_Stroll :: struct {
    stop:Town_Stroll_Stop,
    old_pin:Quest_Waypoint,
    old_roadmap:Quest_Milestone_Route,
}

town_stroll_pin :: proc(stop:Town_Stroll_Stop)->Quest_Waypoint {
    switch stop {
    case .Off: return .None
    case .Gate: return .Town_Gate
    case .Plaza: return .Plaza
    case .Mira: return .Mira
    }
    return .None
}

town_stroll_active :: proc(g:^Game)->bool {
    return g.guide.stroll.stop!=.Off && g.guide.pin==town_stroll_pin(g.guide.stroll.stop)
}

town_stroll_cancel :: proc(g:^Game) {
    if town_stroll_active(g) {
        g.guide.pin,g.guide.roadmap_pin=g.guide.stroll.old_pin,g.guide.stroll.old_roadmap
    }
    g.guide.stroll={}
}

town_stroll_toggle :: proc(g:^Game) {
    if town_stroll_active(g) {
        town_stroll_cancel(g)
        return
    }
    favor_track_clear(g,true)
    g.guide.stroll={.Gate,g.guide.pin,g.guide.roadmap_pin}
    g.guide.pin,g.guide.roadmap_pin=.Town_Gate,{}
}

town_stroll_tick :: proc(g:^Game) {
    stop:=g.guide.stroll.stop
    if stop==.Off {return}
    if !town_stroll_active(g) {
        // If another feature chose a pin, keep the player's latest action.
        g.guide.stroll={}
        return
    }
    if g.panel!=.None || g.area!=.Town {return}
    _,goal:=quest_landmark(g,g.guide.pin)
    if !walk_route_motion_bounds(g.player) {return}
    d:=distance_sq(g.player,goal)
    reached:=false
    switch stop {
    case .Off: return
    case .Gate: reached=d<=FOCUS_TOWN_GATE_RADIUS*FOCUS_TOWN_GATE_RADIUS
    case .Plaza: reached=d<=FESTIVAL_BULLETIN_REACH*FESTIVAL_BULLETIN_REACH
    case .Mira: reached=d<Q_RADIUS*Q_RADIUS
    }
    if !reached {return}
    switch stop {
    case .Off: return
    case .Gate: g.guide.stroll.stop=.Plaza
    case .Plaza: g.guide.stroll.stop=.Mira
    case .Mira:
        town_stroll_cancel(g)
        tell(g,"Đã đi hết ba điểm ở thị trấn." if g.vi_ui else "Town stroll complete: three places visited.")
        return
    }
    g.guide.pin=town_stroll_pin(g.guide.stroll.stop)
}

town_stroll_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    clear:=map_clear_rect(r)
    return {clear.x-132,clear.y,126,26}
}

town_stroll_map_copy :: proc(g:^Game,leg:cstring)->(cstring,string) {
    n:=int(g.guide.stroll.stop)
    marker:Quest_Waypoint=.Farm_Gate if g.area==.Farm else g.guide.pin
    return fmt.ctprintf("Stroll %d/3: %s",n,string(leg)),fmt.tprintf("Dạo phố %d/3: %s",n,map_waypoint_vi(marker))
}

test_town_stroll :: proc() {
    g:=new_game()
    g.guide.pin=.Field
    g.guide.roadmap_pin={pin=.Field,plot=2}
    previous:=g.guide.roadmap_pin
    town_stroll_toggle(&g)
    first,_,active:=quest_waypoint_target(&g)
    town_stroll_tick(&g)
    test_require(active && first==GATE_FARM && g.guide.stroll.stop==.Gate,
        "town stroll leads through the east Farm gate without marking any Farm point")
    g.area=.Town
    g.player=FESTIVAL_PLAZA_POINT
    town_stroll_tick(&g)
    test_require(g.guide.pin==.Town_Gate,"town stroll ignores a future stop reached out of order")
    g.player=TOWN_START
    town_stroll_tick(&g)
    test_require(g.guide.pin==.Plaza && g.guide.stroll.stop==.Plaza,
        "town arrival is within the existing west-gate interaction radius")
    g.player=FESTIVAL_PLAZA_POINT
    g.panel=.Map
    town_stroll_tick(&g)
    test_require(g.guide.pin==.Plaza,"map modal never advances an exploration route")
    g.panel=.None
    town_stroll_tick(&g)
    g.clock=40
    target,_,_:=quest_waypoint_target(&g)
    test_require(g.guide.pin==.Mira && target==npc_position(&g,0),
        "last town stroll leg tracks Mira at the actual current position")
    g.player=target+{Q_RADIUS,0}
    town_stroll_tick(&g)
    test_require(g.guide.stroll.stop==.Mira,"NPC stroll leg keeps the strict talk-radius boundary")
    g.player=target
    quiet:=g
    town_stroll_tick(&g)
    test_require(g.guide.stroll.stop==.Off && g.guide.pin==.Field && g.guide.roadmap_pin==previous &&
        g.player==quiet.player && g.quests.records==quiet.quests.records && g.coins==quiet.coins && g.inv==quiet.inv,
        "nearby Mira completes the tour and restores the former pin without taking an order")
    town_stroll_toggle(&g)
    map_clear_pin(&g)
    test_require(g.guide.pin==.Field && g.guide.stroll.stop==.Off,
        "Clear while strolling cancels the tour without deleting the original pin")
    town_stroll_toggle(&g)
    g.guide.pin=.Seeds
    town_stroll_tick(&g)
    test_require(g.guide.pin==.Seeds && g.guide.stroll.stop==.Off,"an unrelated newer pin takes precedence")
    r:=rl.Rectangle{20,35,920,530}
    button,clear:=town_stroll_rect(r),map_clear_rect(r)
    test_require(button.x+button.width<clear.x && button.y==clear.y && button.x>map_route_rect(r).x,
        "town stroll button gets its own route-bar slot at 960x600")
}
