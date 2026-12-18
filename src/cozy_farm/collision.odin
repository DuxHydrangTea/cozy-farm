package cozy_farm_runtime
import rl "vendor:raylib"

WORLD_PLAYER_RADIUS :: f32(7)
inside_footprint :: proc(p,center:rl.Vector2,left,top,right,bottom:f32) -> bool {
    r:=WORLD_PLAYER_RADIUS
    return p.x>=center.x+left-r && p.x<=center.x+right+r &&
           p.y>=center.y+top-r && p.y<=center.y+bottom+r
}
blocks_footstep :: proc(from,to,center:rl.Vector2,left,top,right,bottom:f32) -> bool {
    // A save created before collision support may spawn inside a body.
    // Let it walk out but prevent a new motion from crossing inside.
    return inside_footprint(to,center,left,top,right,bottom) &&
          !inside_footprint(from,center,left,top,right,bottom)
}
world_blocks :: proc(area:Area,from,to:rl.Vector2) -> bool {
    if area==.Farm {
        if blocks_footstep(from,to,BED_POS,-40,-59,40,-8) {return true}
        if blocks_footstep(from,to,PROCESS_POS,-40,-59,40,-8) {return true}
        duck:=pen_pos(.Duck)
        if blocks_footstep(from,to,duck,-52,-24,52,23) {return true}
        return false
    }
    for p in STALL_POS {
        if blocks_footstep(from,to,p,-38,-25,38,-4) {return true}
    }
    return blocks_footstep(from,to,FOUNTAIN_POS,-32,-25,32,24)
}
slide_footstep :: proc(g:^Game, delta:rl.Vector2) {
    // Small pieces prevent tunneling at a full frame after a brief pause.
    length:=max(abs(delta.x),abs(delta.y))
    count:=max(1,int(length/9)+1)
    d:=delta/f32(count)
    for _ in 0..<count {
        x:=rl.Vector2{clamp(g.player.x+d.x,36,WORLD_W-36),g.player.y}
        if !world_blocks(g.area,g.player,x) {g.player=x}
        y:=rl.Vector2{g.player.x,clamp(g.player.y+d.y,36,WORLD_H-36)}
        if !world_blocks(g.area,g.player,y) {g.player=y}
    }
}
test_walk_collision :: proc() {
    g:=new_game()
    g.player=BED_POS+rl.Vector2{0,25}
    slide_footstep(&g,{0,-95})
    test_require(g.player.y>=BED_POS.y-1,"farmhouse body stops motion without tunneling")
    test_require(target_at(&g,g.player).kind==.Bed,"farmhouse interaction remains reachable")
    g.player=BED_POS+rl.Vector2{0,-18}
    slide_footstep(&g,{0,44})
    test_require(g.player.y>BED_POS.y,"older save inside furniture can walk out")
    g.area=.Town
    p:=STALL_POS[0]
    g.player=p+rl.Vector2{0,35}
    slide_footstep(&g,{0,-74})
    test_require(g.player.y>=p.y && target_at(&g,g.player).kind==.Stall,"counter stops motion without blocking shop")
}


