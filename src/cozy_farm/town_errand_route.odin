package cozy_farm_runtime

import "core:math"
import rl "vendor:raylib"

Town_Errand_Stop :: enum { None, Seeds, Animals, Tools, Market, Recipes }
Town_Errand_Return :: enum { Stay, Farm, Bed }
Town_Errand_Path_State :: enum { Pending, Found, No_Path, Not_Reached }
Town_Errand_Leg :: struct {state:Town_Errand_Path_State,world_units:f32}

TOWN_ERRAND_COUNT :: 5
TOWN_ERRAND_GATE :: 6
// One native pathfinder invocation per input tick, never in rendering.
Town_Errand_Cache :: struct {
    origin_set:bool,
    origin_area:Area,
    origin:rl.Vector2,
    farm_start,bed,bed_direct:Town_Errand_Leg,
    town:[7][7]Town_Errand_Leg,
}
Town_Errand :: struct {
    order:[TOWN_ERRAND_COUNT]Town_Errand_Stop,
    count:int,
    done:[Town_Errand_Stop]bool,
    focus:Town_Errand_Stop,
    back:Town_Errand_Return,
    sprint,shortest:bool,
    cache:Town_Errand_Cache,
    undo:Town_Errand_Undo,
}
Town_Errand_Trip :: struct {
    stops,legs:[TOWN_ERRAND_COUNT]Town_Errand_Leg,
    total,return_leg:Town_Errand_Leg,
    fault:Town_Errand_Fault,
}
Town_Errand_Best :: struct {
    leg:Town_Errand_Leg,
    order:[TOWN_ERRAND_COUNT]Town_Errand_Stop,
}

town_errand_point :: proc(stop:Town_Errand_Stop)->rl.Vector2 {
    if stop<=.None || stop>.Recipes {return {}}
    point,_:=route_market_approach(ROUTE_MARKET_PINS[int(stop)-1])
    return point
}
town_errand_index :: proc(d:^Town_Errand,stop:Town_Errand_Stop)->int {
    for i in 0..<clamp(d.count,0,len(d.order)) {if d.order[i]==stop {return i}}
    return -1
}

town_errand_toggle_stop :: proc(d:^Town_Errand,stop:Town_Errand_Stop) {
    if stop<=.None || stop>.Recipes {return}
    index:=town_errand_index(d,stop)
    if index>=0 {
        for i in index..<d.count-1 {d.order[i]=d.order[i+1]}
        d.count-=1;d.order[d.count]=.None
    } else if d.count<len(d.order) {
        d.order[d.count]=stop;d.count+=1
    }
    d.done[stop]=false
    d.undo={}
    d.focus=stop
}
town_errand_mark :: proc(d:^Town_Errand,stop:Town_Errand_Stop)->bool {
    if stop<=.None || stop>.Recipes || town_errand_index(d,stop)<0 {return false}
    d.done[stop]=!d.done[stop]
    d.undo={}
    d.focus=stop
    return true
}
town_errand_clear_stops :: proc(d:^Town_Errand) {
    if d.count==0 {return}
    d.undo={valid=true,order=d.order,count=d.count,done=d.done,focus=d.focus}
    d.order={};d.count=0;d.done={};d.focus=.Seeds
}
town_errand_restore_stops :: proc(d:^Town_Errand)->bool {
    if !d.undo.valid || d.count!=0 {return false}
    d.order,d.count,d.done,d.focus=d.undo.order,d.undo.count,d.undo.done,d.undo.focus
    d.undo={}
    return true
}
town_errand_remaining :: proc(d:^Town_Errand)->(order:[TOWN_ERRAND_COUNT]Town_Errand_Stop,count:int) {
    for stop in d.order[:d.count] {
        if stop==.None || d.done[stop] {continue}
        order[count]=stop;count+=1
    }
    return
}

town_errand_shift :: proc(d:^Town_Errand,stop:Town_Errand_Stop,step:int) {
    index:=town_errand_index(d,stop)
    next:=index+clamp(step,-1,1)
    if index<0 || next<0 || next>=d.count || index==next {return}
    d.order[index],d.order[next]=d.order[next],d.order[index]
    d.undo={}
}
town_errand_leg :: proc(area:Area,start,goal:rl.Vector2)->Town_Errand_Leg {
    p:=walk_route_find(area,start,goal)
    if !p.found {return {state=.No_Path}}
    if p.count==0 {return {state=.Found}}
    m,ok:=walk_route_art_measure(&p)
    if !ok {return {state=.No_Path}}
    // Walk_Route points are path destinations, not the start point.
    return {state=.Found,world_units=m+math.sqrt(distance_sq(start,p.points[0]))}
}
town_errand_leg_join :: proc(a,b:Town_Errand_Leg)->Town_Errand_Leg {
    if a.state==.No_Path || b.state==.No_Path {return {state=.No_Path}}
    if a.state==.Pending || b.state==.Pending {return {}}
    return {state=.Found,world_units=a.world_units+b.world_units}
}
town_errand_node :: proc(g:^Game,node:int)->rl.Vector2 {
    if node==0 {return TOWN_START if g.area==.Farm else g.player}
    if node==TOWN_ERRAND_GATE {return GATE_TOWN}
    return town_errand_point(Town_Errand_Stop(node))
}

town_errand_solve_town :: proc(g:^Game,d:^Town_Errand,from,to:int)->bool {
    leg:=&d.cache.town[from][to]
    if leg.state!=.Pending {return false}
    leg^=town_errand_leg(.Town,town_errand_node(g,from),town_errand_node(g,to))
    return true
}

// Paths between permanent landmarks do not depend on a farmer's position or
// time. Invalidate exact dynamic origins, not counter-to-counter geometry.
town_errand_sync_origin :: proc(g:^Game,d:^Town_Errand) {
    c:=&d.cache
    if c.origin_set && c.origin_area==g.area && c.origin==g.player {return}
    if !c.origin_set || c.origin_area!=g.area || g.area==.Town {c.town[0]={}}
    c.farm_start={};c.bed_direct={}
    c.origin_set=true;c.origin_area=g.area;c.origin=g.player
}

town_errand_pump :: proc(g:^Game,d:^Town_Errand)->bool {
    town_errand_sync_origin(g,d)
    rem,count:=town_errand_remaining(d)
    if count==0 && g.area==.Farm {
        if d.back==.Bed && d.cache.bed_direct.state==.Pending {
            d.cache.bed_direct=town_errand_leg(.Farm,g.player,BED_POS)
            return true
        }
        return false // Already on the farm or no destination chosen.
    }
    if count==0 && d.back==.Stay {return false}
    if g.area==.Farm && d.cache.farm_start.state==.Pending {
        d.cache.farm_start=town_errand_leg(.Farm,g.player,GATE_FARM)
        return true
    }
    // Compute only legs still needed. Done counters are not visited again,
    // even when one was originally the first, last or optimized stop.
    prev:=0
    for stop in rem[:count] {
        next:=int(stop)
        if town_errand_solve_town(g,d,prev,next) {return true}
        prev=next
    }
    if d.back!=.Stay && town_errand_solve_town(g,d,prev,TOWN_ERRAND_GATE) {return true}
    if d.back==.Bed && d.cache.bed.state==.Pending {
        d.cache.bed=town_errand_leg(.Farm,FARM_RETURN_POS,BED_POS)
        return true
    }
    if !d.shortest {return false}
    for from in rem[:count] {
        a:=int(from)
        if town_errand_solve_town(g,d,0,a) {return true}
        if d.back!=.Stay && town_errand_solve_town(g,d,a,TOWN_ERRAND_GATE) {return true}
        for to in rem[:count] {
            if from!=to && town_errand_solve_town(g,d,a,int(to)) {return true}
        }
    }
    return false
}

town_errand_trip :: proc(g:^Game,d:^Town_Errand,order:[TOWN_ERRAND_COUNT]Town_Errand_Stop)->(out:Town_Errand_Trip) {
    sum:=Town_Errand_Leg{state=.Found}
    previous:=Town_Errand_Stop.None
    for stop,i in order {
        if stop==.None || d.done[stop] {continue}
        if sum.state==.No_Path {
            out.stops[i],out.legs[i]={state=.Not_Reached},{state=.Not_Reached}
            continue
        }
        leg:=d.cache.town[int(previous)][int(stop)]
        if sum.state==.Found {
            if previous==.None && g.area==.Farm {
                base:=d.cache.farm_start
                if base.state==.No_Path {out.fault={kind=.Farm_Gate}}
                else if base.state==.Found && leg.state==.No_Path {out.fault={kind=.Counter,to=stop}}
                leg=town_errand_leg_join(base,leg) if base.state!=.Pending else Town_Errand_Leg{}
            } else if leg.state==.No_Path {out.fault={kind=.Counter,from=previous,to=stop}}
            sum=town_errand_leg_join(sum,leg)
            out.legs[i]=leg
        }
        out.stops[i]=sum
        previous=stop
    }
    if previous==.None && out.fault.kind==.None {
        if d.back==.Stay {return}
        if g.area==.Farm {
            out.total=d.cache.bed_direct if d.back==.Bed else Town_Errand_Leg{state=.Found}
            out.return_leg=out.total
            if out.total.state==.No_Path {out.fault={kind=.Farm_Bed}}
            return
        }
    }
    if d.back!=.Stay {
        if sum.state==.No_Path {out.return_leg.state=.Not_Reached}
        if sum.state==.Found {
            out.return_leg=d.cache.town[int(previous)][TOWN_ERRAND_GATE]
            if out.return_leg.state==.No_Path {out.fault={kind=.Town_Gate,from=previous}}
            else if out.return_leg.state==.Found && d.back==.Bed {
                if d.cache.bed.state==.No_Path {out.fault={kind=.Farm_Bed}}
                out.return_leg=town_errand_leg_join(out.return_leg,d.cache.bed)
            }
            sum=town_errand_leg_join(sum,out.return_leg)
        }
    }
    out.total=sum
    return
}
town_errand_best_walk :: proc(g:^Game,d:^Town_Errand,order:^[TOWN_ERRAND_COUNT]Town_Errand_Stop,count,at:int,
                            held:[Town_Errand_Stop]bool, best:^Town_Errand_Best, waiting:^bool) {
    if at>=count {
        leg:=town_errand_trip(g,d,order^).total
        if leg.state==.Pending {waiting^=true;return}
        if leg.state==.Found && (best.leg.state!=.Found || leg.world_units<best.leg.world_units-0.001) {
            best.leg=leg;best.order=order^
        }
        return
    }
    // Use counter order as an explicit stable tie breaker.
    for pick in Town_Errand_Stop {
        if pick==.None || held[pick] || d.done[pick] || town_errand_index(d,pick)<0 {continue}
        next:=held;next[pick]=true;order[at]=pick
        town_errand_best_walk(g,d,order,count,at+1,next,best,waiting)
    }
}
town_errand_best :: proc(g:^Game,d:^Town_Errand)->(out:Town_Errand_Best) {
    _,count:=town_errand_remaining(d)
    if !d.shortest || count<1 {return}
    order:[TOWN_ERRAND_COUNT]Town_Errand_Stop;pending:=false
    town_errand_best_walk(g,d,&order,count,0,{},&out,&pending)
    if pending {return {}}
    if out.leg.state==.Pending {out.leg.state=.No_Path}
    return
}

town_errand_seconds :: proc(leg:Town_Errand_Leg,sprint:bool)->int {
    if leg.state!=.Found {return -1}
    return int(math.ceil(leg.world_units/(SPRINTING_SPEED if sprint else WALKING_SPEED)))
}
town_errand_clock :: proc(g:^Game,leg:Town_Errand_Leg,sprint:bool)->(clock:f32,after_dark:bool) {
    if leg.state!=.Found {return -1,false}
    clock=min(DAY_LENGTH,g.clock+leg.world_units/(SPRINTING_SPEED if sprint else WALKING_SPEED))
    after_dark=night(clock)
    return
}
