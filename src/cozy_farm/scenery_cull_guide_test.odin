
package cozy_farm_runtime

import rl "vendor:raylib"

// Culling tests geometry only. Pins, map points, order readiness and interaction targets
// are still computed from Game, even when the world drawing is outside the viewport.
test_cull_quest_independence :: proc() {
    g := new_game()
    npc_update(&g,0)
    quest_accept(&g,0,0)
    advance_day(&g)
    g.inv[.Wheat]=g.quests.records[0][0].qty
    g.area=.Town;g.clock=155
    marker := npc_position(&g,0)
    g.player=marker
    g.guide.pin=.Mira
    g.guide.focus=.Market
    g.guide.keyboard=true

    before_quest:=transmute([size_of(Quest_State)]byte)g.quests
    before_guide:=transmute([size_of(Quest_Guide)]byte)g.guide
    before_stock,before_coins:=g.inv,g.coins
    cards:=quest_map_views({20,35,920,530})
    map_before:=quest_map_point(cards[1],marker)
    hit_before:=target_at(&g,g.player)

    off:=draw_view({offset={480,300},target={110,110},zoom=2.5},960,600)
    edge:=draw_view({offset={480,300},target={marker.x,marker.y-200},zoom=2},960,600)
    on:=draw_view({offset={480,300},target=marker,zoom=2},960,600)
    test_require(off.valid && on.valid && !draw_view_hits(off,marker.x-1,marker.y-1,marker.x+1,marker.y+1) &&
        draw_view_hits(on,marker.x-1,marker.y-1,marker.x+1,marker.y+1),
        "camera visibility changes without changing the selected NPC")
    test_require(edge.valid && !draw_view_hits(edge,marker.x-1,marker.y-1,marker.x+1,marker.y+1) &&
        draw_view_hits(edge,marker.x-10,marker.y-56,marker.x+10,marker.y-36),
        "an NPC's quest badge can be visible when its anchor is outside the view")

    target,label,pinned:=quest_waypoint_target(&g)
    due,ready:=quest_due_today(&g)
    test_require(pinned && target==marker && string(label)=="Mira" && due==1 && ready==1,
        "culling geometry does not affect the active pin or accepted delivery readiness")
    test_require(quest_map_point(cards[1],target)==map_before &&
        target_at(&g,g.player)==hit_before && hit_before==Target{.NPC,0},
        "full-map position and interaction target remain camera independent")
    test_require(transmute([size_of(Quest_State)]byte)g.quests==before_quest &&
        transmute([size_of(Quest_Guide)]byte)g.guide==before_guide &&
        g.inv==before_stock && g.coins==before_coins && g.day==2 && g.clock==155,
        "draw-view calculations leave quest and guide bytes and resources unchanged")

    test_cull_cross_area_pin()
}

test_cull_cross_area_pin :: proc() {
    g:=new_game()
    g.guide.pin=.Market
    farm_view:=draw_view({offset={640,360},target=FARM_START,zoom=2},1280,720)
    leg,_,active:=quest_waypoint_target(&g)
    test_require(farm_view.valid && active && leg==GATE_FARM &&
        !draw_view_hits(farm_view,leg.x-1,leg.y-1,leg.x+1,leg.y+1),
        "an offscreen Farm gate still resolves as the Market pin's travel leg")
    swap_area(&g)
    town_view:=draw_view({offset={960,540},target=TOWN_START,zoom=2},1920,1080)
    leg,_,active=quest_waypoint_target(&g)
    test_require(town_view.valid && active && leg==STALL_POS[3] && g.guide.pin==.Market,
        "after crossing, the same pin resolves to the Town Market regardless of view size")
}

