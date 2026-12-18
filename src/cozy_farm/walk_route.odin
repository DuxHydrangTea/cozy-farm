package cozy_farm_runtime

import rl "vendor:raylib"
import "core:math"

Walk_Route :: struct {
    points: [96]rl.Vector2,
    count: int,
    found: bool,
    art: Walk_Route_Metrics,
}

WALK_ROUTE_INSET :: 36
WALK_ROUTE_STEP :: 24
WALK_ROUTE_SAMPLE :: f32(7)
WALK_ROUTE_APPROACH :: f32(42)
WALK_ROUTE_CONNECT :: f32(56)
WALK_ROUTE_COLS :: 1+(int(WORLD_W)-2*WALK_ROUTE_INSET)/WALK_ROUTE_STEP
WALK_ROUTE_ROWS :: 1+(int(WORLD_H)-2*WALK_ROUTE_INSET)/WALK_ROUTE_STEP
WALK_ROUTE_CELLS :: WALK_ROUTE_COLS*WALK_ROUTE_ROWS
WALK_ROUTE_CHAIN_LIMIT :: 192

Walk_Route_Goals :: struct { points:[48]rl.Vector2, count:int }
Walk_Route_Search :: struct {
    // 0 = unvisited, -1 = directly reachable from start, -2 = occupied,
    // positive values store the parent index plus one.
    parent: [WALK_ROUTE_CELLS]i16,
    queue: [WALK_ROUTE_CELLS]i16,
    head, tail: int,
}

walk_route_area_ok :: proc(area: Area) -> bool { return area==.Farm || area==.Town }

walk_route_world_bounds :: proc(p: rl.Vector2) -> bool {
    // These ordered comparisons also reject NaN and both infinities.
    return p.x>=0 && p.y>=0 && p.x<=WORLD_W && p.y<=WORLD_H
}

walk_route_motion_bounds :: proc(p: rl.Vector2) -> bool {
    return p.x>=WALK_ROUTE_INSET && p.y>=WALK_ROUTE_INSET &&
           p.x<=WORLD_W-WALK_ROUTE_INSET && p.y<=WORLD_H-WALK_ROUTE_INSET
}

walk_route_open :: proc(area: Area, p: rl.Vector2) -> bool {
    // This probe point is outside every in-world body. world_blocks evaluates
    // entrance, not the intervening distance, so this checks point occupancy.
    return walk_route_motion_bounds(p) && !world_blocks(area,{-1,-1},p)
}

walk_route_segment_clear :: proc(area: Area, from, to: rl.Vector2) -> bool {
    if !walk_route_area_ok(area) || !walk_route_motion_bounds(from) || !walk_route_motion_bounds(to) do return false
    distance := math.sqrt(distance_sq(from,to))
    sample_count := max(1,int(distance/WALK_ROUTE_SAMPLE)+1)
    previous := from
    for i in 1..=sample_count {
        next := to if i==sample_count else from+(to-from)*(f32(i)/f32(sample_count))
        xstep := rl.Vector2{next.x,previous.y}
        // Motion uses horizontal then vertical substeps. Check both that path
        // and the straight visual segment so diagonal shortcuts don't enter.
        if world_blocks(area,previous,next) || world_blocks(area,previous,xstep) ||
           world_blocks(area,xstep,next) {
            return false
        }
        previous = next
    }
    return true
}

walk_route_push_goal :: proc(area: Area, out: ^Walk_Route_Goals, requested, point: rl.Vector2) {
    if out.count>=len(out.points) || distance_sq(requested,point)>WALK_ROUTE_APPROACH*WALK_ROUTE_APPROACH ||
       !walk_route_open(area,point) {
        return
    }
    for i in 0..<out.count {
        if distance_sq(out.points[i],point)<0.01 do return
    }
    out.points[out.count] = point
    out.count += 1
}

walk_route_goals :: proc(area: Area, goal: rl.Vector2) -> (out: Walk_Route_Goals) {
    if walk_route_open(area,goal) {
        out.points[0],out.count = goal,1
        return
    }
    clamped := rl.Vector2{
        clamp(goal.x,WALK_ROUTE_INSET,WORLD_W-WALK_ROUTE_INSET),
        clamp(goal.y,WALK_ROUTE_INSET,WORLD_H-WALK_ROUTE_INSET),
    }
    walk_route_push_goal(area,&out,goal,clamped)
    dirs := [8]rl.Vector2{{0,1},{0,-1},{-1,0},{1,0},{0.70710677,0.70710677},
        {-0.70710677,0.70710677},{0.70710677,-0.70710677},{-0.70710677,-0.70710677}}
    radii := [5]f32{9,18,27,36,WALK_ROUTE_APPROACH}
    for radius in radii {
        for dir in dirs {
            point := goal+dir*radius
            walk_route_push_goal(area,&out,goal,point)
        }
    }
    return
}

walk_route_best_link :: proc(area: Area, goals: ^Walk_Route_Goals, from: rl.Vector2, limit: f32) -> (end: rl.Vector2, ok: bool) {
    best := limit*limit
    for i in 0..<goals.count {
        point := goals.points[i]
        cost := distance_sq(from,point)
        if cost>best || (ok && cost==best) do continue
        if !walk_route_segment_clear(area,from,point) do continue
        end, ok, best = point,true,cost
    }
    return
}

walk_route_grid_pos :: proc(index: int) -> rl.Vector2 {
    return {
        f32(WALK_ROUTE_INSET+(index%WALK_ROUTE_COLS)*WALK_ROUTE_STEP),
        f32(WALK_ROUTE_INSET+(index/WALK_ROUTE_COLS)*WALK_ROUTE_STEP),
    }
}

walk_route_enqueue :: proc(s: ^Walk_Route_Search, index: int, parent: i16) {
    s.parent[index] = parent
    s.queue[s.tail] = i16(index)
    s.tail += 1
}

walk_route_seed_grid :: proc(s: ^Walk_Route_Search, area: Area, start: rl.Vector2) {
    x0,y0,x1,y1:=walk_seed_bounds(start)
    for row in y0..=y1 {for col in x0..=x1 {
        index:=row*WALK_ROUTE_COLS+col
        p := walk_route_grid_pos(index)
        if distance_sq(start,p)>WALK_ROUTE_CONNECT*WALK_ROUTE_CONNECT do continue
        if !walk_route_open(area,p) {
            s.parent[index]=-2
        } else if walk_route_segment_clear(area,start,p) {
            walk_route_enqueue(s,index,-1)
        }
    }}
}

// Preserve the full scan’s row-major tie order and exact radius filter.
walk_seed_bounds :: proc(start:rl.Vector2)->(int,int,int,int) {
    return max(0,int(math.ceil((start.x-WALK_ROUTE_CONNECT-WALK_ROUTE_INSET)/WALK_ROUTE_STEP))),
           max(0,int(math.ceil((start.y-WALK_ROUTE_CONNECT-WALK_ROUTE_INSET)/WALK_ROUTE_STEP))),
           min(WALK_ROUTE_COLS-1,int(math.floor((start.x+WALK_ROUTE_CONNECT-WALK_ROUTE_INSET)/WALK_ROUTE_STEP))),
           min(WALK_ROUTE_ROWS-1,int(math.floor((start.y+WALK_ROUTE_CONNECT-WALK_ROUTE_INSET)/WALK_ROUTE_STEP)))
}

@(rodata) WALK_ROUTE_NEIGHBORS := [8][2]int{{1,0},{0,1},{-1,0},{0,-1},{1,1},{-1,1},{-1,-1},{1,-1}}

walk_route_expand :: proc(s: ^Walk_Route_Search, area: Area, index: int, p: rl.Vector2) {
    x,y := index%WALK_ROUTE_COLS,index/WALK_ROUTE_COLS
    for delta in WALK_ROUTE_NEIGHBORS {
        nx,ny := x+delta[0],y+delta[1]
        if nx<0 || ny<0 || nx>=WALK_ROUTE_COLS || ny>=WALK_ROUTE_ROWS do continue
        next := ny*WALK_ROUTE_COLS+nx
        if s.parent[next]!=0 do continue
        point := walk_route_grid_pos(next)
        if !walk_route_open(area,point) {
            s.parent[next]=-2
            continue
        }
        if walk_route_segment_clear(area,p,point) do walk_route_enqueue(s,next,i16(index+1))
    }
}

walk_route_finish :: proc(s: ^Walk_Route_Search, area: Area, start, end: rl.Vector2, terminal: int) -> (r: Walk_Route) {
    reverse: [WALK_ROUTE_CHAIN_LIMIT]rl.Vector2
    reverse[0] = end
    length := 1
    last := terminal
    for last>=0 {
        if length>=len(reverse) do return {}
        reverse[length] = walk_route_grid_pos(last)
        length += 1
        parent := s.parent[last]
        if parent==-1 do break
        if parent<=0 do return {}
        last = int(parent)-1
    }

    from := start
    limit := length-1
    for limit>=0 {
        next := -1
        for i in 0..=limit {
            if walk_route_segment_clear(area,from,reverse[i]) {
                next=i
                break
            }
        }
        if next<0 || r.count>=len(r.points) do return {}
        from = reverse[next]
        r.points[r.count] = from
        r.count += 1
        limit = next-1
    }
    r.found = true
    return
}

walk_route_find :: proc(area: Area,start,goal:rl.Vector2)->(r:Walk_Route) {
    r=walk_route_search(area,start,goal)
    walk_route_prepare_art(&r)
    return
}

walk_route_search :: proc(area: Area, start, goal: rl.Vector2) -> (r: Walk_Route) {
    if !walk_route_area_ok(area) || !walk_route_motion_bounds(start) || !walk_route_world_bounds(goal) do return
    exact := walk_route_open(area,goal)
    if walk_route_open(area,start) &&
       ((exact && start==goal) || (!exact && distance_sq(start,goal)<=WALK_ROUTE_APPROACH*WALK_ROUTE_APPROACH)) {
        r.found=true
        return
    }
    goals := walk_route_goals(area,goal)
    if goals.count<=0 do return
    if point,ok := walk_route_best_link(area,&goals,start,WORLD_W+WORLD_H); ok {
        r.points[0],r.count,r.found=point,1,true
        return
    }
    s: Walk_Route_Search
    walk_route_seed_grid(&s,area,start)
    // Every node enters the fixed-size queue at most once.
    for s.head<s.tail && s.head<WALK_ROUTE_CELLS {
        index := int(s.queue[s.head])
        s.head += 1
        p := walk_route_grid_pos(index)
        if point,ok := walk_route_best_link(area,&goals,p,WALK_ROUTE_CONNECT); ok {
            return walk_route_finish(&s,area,start,point,index)
        }
        walk_route_expand(&s,area,index,p)
    }
    return
}

test_walk_route_fixture :: proc(area: Area, start, goal: rl.Vector2, label: string) {
    r := walk_route_find(area,start,goal)
    okay := !walk_route_segment_clear(area,start,goal) && r.found && r.count>=2 &&
        r.count<=len(r.points)
    if okay {
        g := Game{area=area,player=start}
        for i in 0..<r.count {
            from, target := g.player,r.points[i]
            part_count := max(1,int(math.sqrt(distance_sq(from,target))/6)+1)
            for part in 1..=part_count {
                point := target if part==part_count else from+(target-from)*(f32(part)/f32(part_count))
                slide_footstep(&g,point-g.player)
            }
            if distance_sq(g.player,target)>0.01 { okay=false; break }
        }
        okay = okay && r.points[r.count-1]==goal && distance_sq(g.player,goal)<0.01
    }
    test_require(okay,label)
}

test_walk_route :: proc() {
    test_walk_route_fixture(.Farm,BED_POS+{0,-100},BED_POS+{0,38},"walk route detours actual farmhouse")
    pond := pen_pos(.Duck)
    test_walk_route_fixture(.Farm,pond+{0,-70},pond+{0,70},"walk route detours actual duck pond")
    stall := STALL_POS[0]
    test_walk_route_fixture(.Town,stall+{0,-65},stall+{0,50},"walk route detours actual stall counter")
    test_walk_route_fixture(.Town,FOUNTAIN_POS+{-95,0},FOUNTAIN_POS+{95,0},"walk route detours actual fountain")
    start, home := BED_POS+rl.Vector2{0,-18},BED_POS+rl.Vector2{0,30}
    legacy := walk_route_find(.Farm,start,home)
    test_require(legacy.found && legacy.count==1 && legacy.points[0]==home &&
        walk_route_segment_clear(.Farm,start,home) && !walk_route_segment_clear(.Farm,home,start),
        "walk route permits exit from legacy collision but forbids reentry")
    blocked := walk_route_find(.Town,FOUNTAIN_POS+{95,0},FOUNTAIN_POS)
    test_require(blocked.found && blocked.count>0 && walk_route_open(.Town,blocked.points[blocked.count-1]) &&
        distance_sq(blocked.points[blocked.count-1],FOUNTAIN_POS)<=WALK_ROUTE_APPROACH*WALK_ROUTE_APPROACH,
        "walk route approaches blocked destination at a safe point within 42px")
    already := walk_route_find(.Farm,home,home)
    test_require(already.found && already.count==0,"walk route handles an already reached point without motion")
    invalid := transmute(f32)u32(0x7fc00000)
    inf := transmute(f32)u32(0x7f800000)
    test_require(!walk_route_find(.Farm,home,{invalid,400}).found &&
        !walk_route_find(.Farm,{inf,400},home).found &&
        !walk_route_find(.Town,FOUNTAIN_POS+{95,0},{WORLD_W+1,400}).found &&
        !walk_route_find(.Farm,home,{0,0}).found &&
        !walk_route_segment_clear(Area(9),home,home),
        "walk route rejects malformed coordinates, bounds and unreachable corner approach")
}

