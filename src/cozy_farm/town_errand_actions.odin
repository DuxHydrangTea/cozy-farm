package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Town_Errand_Fault_Kind :: enum {None,Farm_Gate,Counter,Town_Gate,Farm_Bed}
Town_Errand_Fault :: struct {kind:Town_Errand_Fault_Kind,from,to:Town_Errand_Stop}
Town_Errand_Undo :: struct {
    valid:bool,
    order:[TOWN_ERRAND_COUNT]Town_Errand_Stop,
    count:int,
    done:[Town_Errand_Stop]bool,
    focus:Town_Errand_Stop,
}

Town_Errand_Compare_State :: enum { Waiting,None_Reachable,Alternate,Tied,Sub_Second,Better }
Town_Errand_Comparison :: struct {
    state:Town_Errand_Compare_State,
    best:Town_Errand_Best,
    remaining:int,
    seconds_saved:int,
}

town_errand_next :: proc(d:^Town_Errand)->Town_Errand_Stop {
    next,count:=town_errand_remaining(d)
    return next[0] if count>0 else .None
}

town_errand_focus_next :: proc(d:^Town_Errand)->bool {
    rem,count:=town_errand_remaining(d)
    if count<1 {return false}
    for i in 0..<count {
        if rem[i]==d.focus {d.focus=rem[(i+1)%count];return true}
    }
    d.focus=rem[0]
    return true
}

town_errand_next_map_point :: proc(r:rl.Rectangle,d:^Town_Errand)->(point:rl.Vector2,stop:Town_Errand_Stop,ok:bool) {
    next:=town_errand_next(d)
    if next==.None {return}
    views:=quest_map_views(r)
    markers:=STALL_POS
    world:=markers[int(next)-1]
    return quest_map_point(views[int(Area.Town)],world),next,true
}

town_errand_comparison :: proc(g:^Game,d:^Town_Errand,current:Town_Errand_Trip)->(out:Town_Errand_Comparison) {
    _,out.remaining=town_errand_remaining(d)
    if !d.shortest || out.remaining<1 {return}
    out.best=town_errand_best(g,d)
    best:=out.best.leg
    if best.state==.Pending {return}
    if best.state!=.Found {out.state=.None_Reachable;return}
    if current.total.state==.No_Path {out.state=.Alternate;return}
    if current.total.state!=.Found {return}
    advance:=current.total.world_units-best.world_units
    if advance<=0.001 {out.state=.Tied;return}
    seconds:=advance/(SPRINTING_SPEED if d.sprint else WALKING_SPEED)
    out.seconds_saved=int(seconds)
    out.state=.Sub_Second if seconds<1 else .Better
    return
}

town_errand_can_apply :: proc(c:Town_Errand_Comparison)->bool {
    return c.state==.Sub_Second || c.state==.Better
}

town_errand_apply_best :: proc(g:^Game,d:^Town_Errand)->bool {
    c:=town_errand_comparison(g,d,town_errand_trip(g,d,d.order))
    if !town_errand_can_apply(c) {return false}
    next:=0
    for i in 0..<d.count {
        if d.done[d.order[i]] {continue}
        d.order[i]=c.best.order[next];next+=1
    }
    d.undo={}
    return true
}

town_errand_fault_copy :: proc(g:^Game,fault:Town_Errand_Fault,vi:bool)->string {
    from,to:=town_errand_stop_label(fault.from,vi),town_errand_stop_label(fault.to,vi)
    switch fault.kind {
    case .None: return ""
    case .Farm_Gate:
        return "Không có đường từ vị trí hiện tại tới cổng Đông." if vi else "No path from your position to the East gate."
    case .Counter:
        if fault.from==.None {
            from="Cổng vào phố" if g.area==.Farm else "Vị trí hiện tại"
            if !vi {from="Town entrance" if g.area==.Farm else "Your position"}
        }
        return fmt.tprintf("Không có đường: %s > %s.",from,to) if vi else fmt.tprintf("No path: %s > %s.",from,to)
    case .Town_Gate:
        if fault.from==.None {from="Vị trí hiện tại" if vi else "Your position"}
        return fmt.tprintf("Không có đường: %s > cổng Tây.",from) if vi else fmt.tprintf("No path: %s > West gate.",from)
    case .Farm_Bed:
        return "Không có đường tới giường ở trại." if vi else "No path to the bed on the farm."
    }
    return ""
}

town_errand_compare_copy :: proc(comp:Town_Errand_Comparison,vi:bool)->string {
    switch comp.state {
    case .Waiting: return "Đang so các chặng đi được..." if vi else "Comparing walkable legs..."
    case .None_Reachable: return "Không có đường qua đủ các quầy." if vi else "No complete route for these stops."
    case .Tied: return "Thứ tự hiện tại nhanh ngang đường ngắn nhất." if vi else "Your order is already as fast as the shortest route."
    case .Alternate: return "Có thứ tự khác đi được." if vi else "An alternate order is reachable."
    case .Sub_Second: return "Thứ tự khác bớt dưới 1 giây." if vi else "Alternate order is under 1s faster."
    case .Better:
        return fmt.tprintf("Thứ tự khác bớt khoảng %d giây.",comp.seconds_saved) if vi else
            fmt.tprintf("Alternate order saves about %ds.",comp.seconds_saved)
    }
    return ""
}
