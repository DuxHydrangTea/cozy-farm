package cozy_farm_runtime

import "core:math"
import "core:testing"
import rl "vendor:raylib"

Walk_Route_Turn :: struct {at,heading:rl.Vector2,valid:bool}

walk_route_next_turn :: proc(path:^Walk_Route,player:rl.Vector2,linked:bool)->Walk_Route_Turn {
    if !linked || !walk_route_art_point_ok(player) || path==nil || !path.found ||
        path.count<2 || path.count>len(path.points) {return {}}
    prev:=player
    for i in 0..<path.count-1 {
        pivot,next:=path.points[i],path.points[i+1]
        if !walk_route_art_point_ok(pivot) || !walk_route_art_point_ok(next) {return {}}
        inbound,outbound:=pivot-prev,next-pivot
        prev=pivot
        in_sq,out_sq:=distance_sq(inbound,{}),distance_sq(outbound,{})
        if in_sq<4 || out_sq<16 {continue}
        heading:=outbound/math.sqrt(out_sq)
        from_turn:=player-pivot
        along:=from_turn.x*heading.x+from_turn.y*heading.y
        across:=abs(from_turn.x*heading.y-from_turn.y*heading.x)
        if distance_sq(player,pivot)<16*16 || (along>0 && along<27 && across<13) {continue}
        dot:=(inbound.x*heading.x+inbound.y*heading.y)/math.sqrt(in_sq)
        if dot>0.82 || dot< -0.92 {continue}
        return {at=pivot,heading=heading,valid=true}
    }
    return {}
}

walk_route_turn_draw :: proc(turn:Walk_Route_Turn,view:Draw_View,contrast:bool) {
    if !turn.valid {return}
    p:=turn.at
    if !draw_view_hits(view,p.x-15,p.y-15,p.x+15,p.y+15) {return}
    wing:=rl.Vector2{-turn.heading.y,turn.heading.x}
    tip:=p+turn.heading*9
    tail:=p-turn.heading*5
    a,b:=tail+wing*6,tail-wing*6
    ink:=art_deep
    face:=art_gold
    if contrast {ink=SCENERY_HC_INK;face=SCENERY_HC_WHITE}
    art_line(a.x,a.y,tip.x,tip.y,4.5,ink)
    art_line(b.x,b.y,tip.x,tip.y,4.5,ink)
    art_line(a.x,a.y,tip.x,tip.y,2.1,face)
    art_line(b.x,b.y,tip.x,tip.y,2.1,face)
}

// root-odin-test: walk_route_turn_headless_test
walk_route_turn_headless_test :: proc(t:^testing.T) {
    path:=Walk_Route{found=true,count=3}
    path.points[0]={200,200}
    path.points[1]={320,200}
    path.points[2]={320,300}
    player:=rl.Vector2{150,200}
    right:=walk_route_next_turn(&path,player,true)
    testing.expect(t,right=={at={320,200},heading={0,1},valid=true})
    path.points[2]={320,100}
    left:=walk_route_next_turn(&path,player,true)
    testing.expect(t,left=={at={320,200},heading={0,-1},valid=true})
    path.points[2]={400,200}
    testing.expect(t,!walk_route_next_turn(&path,player,true).valid)
    path.points[2]={320,300}
    testing.expect(t,!walk_route_next_turn(&path,player,false).valid)
    path.count=2
    path.points[0]={320,200}
    path.points[1]={320,300}
    testing.expect(t,!walk_route_next_turn(&path,{324,212},true).valid)
}

test_walk_route_turn_pixels :: proc() {
    target:=rl.LoadRenderTexture(96,96)
    test_require(target.id!=0,"turn cue QA gets an isolated render target")
    defer rl.UnloadRenderTexture(target)
    visible:=walk_route_turn_test_pixels(target,{at={48,48},heading={1,0},valid=true},{})
    clear:=walk_route_turn_test_pixels(target,{at={48,48},heading={1,0},valid=true},
        {left=200,top=200,right=240,bottom=240,valid=true})
    test_require(visible>0 && clear==0,"turn chevron is visible on screen and fully culled off screen")
}

walk_route_turn_test_pixels :: proc(target:rl.RenderTexture2D,turn:Walk_Route_Turn,view:Draw_View)->int {
    rl.BeginTextureMode(target)
    rl.ClearBackground(rl.BLACK)
    walk_route_turn_draw(turn,view,true)
    rl.EndTextureMode()
    frame:=rl.LoadImageFromTexture(target.texture)
    if frame.data==nil {return -1}
    defer rl.UnloadImage(frame)
    n:=0
    for y in i32(0)..<96 {
        for x in i32(0)..<96 {
            if rl.GetImageColor(frame,x,y).r>0 {n+=1}
        }
    }
    return n
}
