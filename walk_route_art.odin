package cozy_farm

import "core:math"
import "core:testing"
import rl "vendor:raylib"

walk_route_art_point_ok :: proc(p:rl.Vector2) -> bool {
    // Ordered comparisons reject NaN/Infinity without any integer conversion.
    return p.x>=0 && p.x<=WORLD_W && p.y>=0 && p.y<=WORLD_H
}

walk_route_art_measure :: proc(route:^Walk_Route) -> (f32,bool) {
    if route==nil || !route.found || route.count<=0 || route.count>len(route.points) {
        return 0,false
    }
    total:f32
    for i in 0..<route.count {
        p:=route.points[i]
        if !walk_route_art_point_ok(p) {return 0,false}
        if i>0 {
            d:=p-route.points[i-1]
            total+=math.sqrt(d.x*d.x+d.y*d.y)
        }
    }
    return total,true
}

walk_route_draw_flag :: proc(p:rl.Vector2,elapsed:f32,contrast:bool) {
    ink:=rl.Fade(art_deep,0.84)
    light:=art_cream
    if contrast {ink,light=SCENERY_HC_INK,SCENERY_HC_WHITE}
    // Gentle, bounded visual breathing; elapsed=0 is the reduced-motion pose.
    t:=elapsed if elapsed>=0 && elapsed<=1000000 else 0
    r:=7.5+0.6*math.sin(t*2.2)
    rl.DrawRing(p,r-3.4,r+1.2,0,360,28,ink)
    rl.DrawRing(p,r-1.7,r,0,360,28,light)
    art_dot(p.x,p.y,1.8,light)
    x,y:=p.x+3,p.y-9
    art_line(x,y+2,x,y-11,3.2,ink)
    art_line(x,y+2,x,y-11,1.25,light)
    rl.DrawTriangle({x,y-12},{x,y-3.7},{x+9.5,y-7.8},ink)
    rl.DrawTriangle({x+1,y-10.8},{x+1,y-5.2},{x+7.4,y-7.8},light)
}

walk_route_draw_dots :: proc(route:^Walk_Route,g:^Game,total:f32,link_start:bool) {
    // Arc length stays continuous between edges, limiting noise on tight turns.
    spacing:=max(16,total/147)
    carry:=spacing*0.48
    stroke:=rl.Fade(art_deep,0.27)
    dot:=rl.Fade(art_cream,0.79)
    backing:=rl.Fade(art_deep,0.61)
    stripe_width, radius:=f32(1.25),f32(1.8)
    if g.high_contrast {
        stroke=rl.Fade(SCENERY_HC_INK,0.77)
        dot,backing=SCENERY_HC_WHITE,SCENERY_HC_INK
        stripe_width,radius=2,2.1
    }
    finish:=route.points[route.count-1]
    first_index:=0 if link_start else 1
    for i in first_index..<route.count {
        a:=g.player
        if i>0 {a=route.points[i-1]}
        b:=route.points[i]
        delta:=b-a
        length:=math.sqrt(delta.x*delta.x+delta.y*delta.y)
        if length<0.01 {continue}
        art_line(a.x,a.y,b.x,b.y,stripe_width,stroke)
        for carry<=length {
            p:=a+delta*(carry/length)
            from_player:=p-g.player
            from_finish:=p-finish
            if from_player.x*from_player.x+from_player.y*from_player.y>81 &&
               from_finish.x*from_finish.x+from_finish.y*from_finish.y>100 {
                art_dot(p.x,p.y,radius+1.05,backing)
                art_dot(p.x,p.y,radius,dot)
            }
            carry+=spacing
        }
        carry-=length
    }
}

// Called within Mode2D only. Photo mode supplies a nil route instead of
// drawing guides into captures. This procedure never mutates route or Game.
walk_route_draw_world :: proc(route:^Walk_Route,g:^Game,elapsed:f32) {
    if g==nil {return}
    total,ok:=walk_route_art_measure(route)
    if !ok {return}
    first:=route.points[0]
    link_start:=walk_route_art_point_ok(g.player) && walk_route_segment_clear(g.area,g.player,first)
    if link_start {
        d:=first-g.player
        total+=math.sqrt(d.x*d.x+d.y*d.y)
    }
    if total>=4 {walk_route_draw_dots(route,g,total,link_start)}
    walk_route_draw_flag(route.points[route.count-1],elapsed,g.high_contrast)
}

@(test)
walk_route_art_headless_test :: proc(t:^testing.T) {
    _,nil_ok:=walk_route_art_measure(nil)
    route:=Walk_Route{found=true}
    _,empty_ok:=walk_route_art_measure(&route)
    route.count=len(route.points)+1
    _,large_ok:=walk_route_art_measure(&route)
    route.count=1
    route.points[0]={10,10}
    distance,one_ok:=walk_route_art_measure(&route)
    route.count=3
    route.points[1]={10,10}
    route.points[2]={13,14}
    length,three_ok:=walk_route_art_measure(&route)
    route.points[1]={transmute(f32)u32(0x7fc00000),10}
    _,bad_ok:=walk_route_art_measure(&route)
    testing.expect(t,!nil_ok && !empty_ok && !large_ok && one_ok && distance==0 &&
                     three_ok && length==5 && !bad_ok,"bounded and finite route, including duplicate or single point")
}

