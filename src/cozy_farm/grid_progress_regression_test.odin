package cozy_farm_runtime

import "core:math"
import rl "vendor:raylib"

// Replay the path with the actual walking collision code, not by assigning
// waypoints: a route that crosses a building must fail even if it was found.
test_follow_grid_regression_route :: proc(g:^Game,goal:rl.Vector2)->bool {
    route:=walk_route_find(g.area,g.player,goal)
    if !route.found || route.count<=0 || route.count>len(route.points) {return false}
    for point in route.points[:route.count] {
        start:=g.player
        steps:=max(1,int(math.sqrt(distance_sq(start,point))/6)+1)
        for i in 1..=steps {
            next:=point if i==steps else start+(point-start)*(f32(i)/f32(steps))
            slide_footstep(g,next-g.player)
            if !walk_route_open(g.area,g.player) {return false}
        }
        if distance_sq(g.player,point)>0.01 {return false}
    }
    return distance_sq(g.player,goal)<0.01
}

test_grid_progress_regression :: proc() {
    g:=new_game()
    // Derived from pre-grid plot 35's (901,640) center plus a fractional
    // player offset. The post-grid anchor is (896,640), not this position.
    legacy_player:=rl.Vector2{901.5,640.25}
    g.player=legacy_player
    g.level=4
    g.day=17
    g.clock=123.25
    g.coins=178
    g.inv[.Wheat]=11
    g.inv[.Fertilizer]=3
    g.plots[6]={crop=.Pumpkin,growth=0.625,fertilized=true}
    edge_id:=len(g.plots)-1
    g.plots[edge_id]={crop=.Wheat,growth=1}
    payload,status:=save_payload(&g)
    defer if payload!=nil {delete(payload)}
    test_require(status==.OK,"grid save regression writes only an in-memory V5 fixture")
    reloaded:=new_game()
    test_require(save_apply(&reloaded,payload)==.OK && reloaded.player==legacy_player &&
        reloaded.player!=plot_pos(edge_id) && reloaded.area==.Farm,
        "grid save regression preserves off-grid legacy player coordinates without snapping")
    test_require(reloaded.inv==g.inv && reloaded.plots==g.plots && reloaded.coins==178 &&
        reloaded.level==4 && reloaded.day==17 && reloaded.clock==123.25,
        "grid save regression keeps plot IDs, readiness, fertilizer, inventory, coins and exact day/time")
    test_require(test_follow_grid_regression_route(&reloaded,GATE_FARM) &&
        interact(&reloaded,target_at(&reloaded,reloaded.player)),
        "grid route regression walks from old saved position to usable Farm gate")
    swap_area(&reloaded)
    market,available:=route_market_approach(.Market)
    test_require(reloaded.area==.Town && available && test_follow_grid_regression_route(&reloaded,market) &&
        target_at(&reloaded,reloaded.player)=={.Stall,3},
        "grid route regression reaches the right Town counter from the gate spawn")
    _=interact(&reloaded,target_at(&reloaded,reloaded.player))
    test_require(reloaded.panel==STALL_PANELS[3],"grid route regression opens Market from its walkable counter")
    reloaded.panel=.None
    counter_body:=STALL_POS[3]+rl.Vector2{0,-15}
    slide_footstep(&reloaded,counter_body-reloaded.player)
    test_require(walk_route_open(.Town,reloaded.player) && reloaded.player.y>=STALL_POS[3].y &&
        reloaded.player!=counter_body,"grid collision regression keeps cart/counter solid at the point of sale")
    test_require(test_follow_grid_regression_route(&reloaded,GATE_TOWN) &&
        interact(&reloaded,target_at(&reloaded,reloaded.player)),
        "grid route regression can return through the Town gate without tunneling")
    swap_area(&reloaded)
    test_require(reloaded.area==.Farm && test_follow_grid_regression_route(&reloaded,plot_pos(edge_id)) &&
        target_at(&reloaded,reloaded.player)=={.Plot,edge_id} &&
        target_at(&reloaded,reloaded.player,true)=={.Plot,edge_id},
        "grid route regression reaches same final plot by walk and pointer after gate return")
    farm_plot(&reloaded,edge_id,.None)
    test_require(reloaded.inv[.Wheat]==12 && reloaded.plots[edge_id]==Plot{} &&
        reloaded.plots[6]==g.plots[6],
        "grid route regression harvests just the intended edge plot and leaves the other saved crop untouched")
}
