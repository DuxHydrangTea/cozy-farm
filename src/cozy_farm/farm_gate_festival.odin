package cozy_farm_runtime

import "core:fmt"
import "core:testing"

Farm_Gate_Festival :: struct {phase:Festival_Phase,minutes:int,shown:bool}

farm_gate_festival :: proc(g:^Game,forecast_shown:bool)->Farm_Gate_Festival {
    if !forecast_shown {return {}}
    p:=festival_phase(g)
    switch p {
    case .Before_Open,.Open:
        goal:=FESTIVAL_OPEN if p==.Before_Open else FESTIVAL_CLOSE
        return {phase=p,minutes=max(1,festival_vi_minute(goal)-festival_vi_minute(g.clock)),shown=true}
    case .Closed: return {phase=p,shown=true}
    case .Invalid,.Off_Day: return {}
    }
    return {}
}

farm_gate_festival_copy :: proc(f:Farm_Gate_Festival)->(en:cstring,vi:string) {
    switch f.phase {
    case .Before_Open: return fmt.ctprintf("Fair opens in %dm",f.minutes),fmt.tprintf("Mở lễ sau %d p",f.minutes)
    case .Open: return fmt.ctprintf("Fair closes in %dm",f.minutes),fmt.tprintf("Lễ còn %d phút",f.minutes)
    case .Closed: return "Fair ended today","Lễ đã kết thúc"
    case .Invalid,.Off_Day: return "",""
    }
    return "",""
}

test_farm_gate_festival :: proc(t:^testing.T) {
    g:=new_game()
    g.player=GATE_FARM
    g.day=6
    testing.expect(t,!farm_gate_festival(&g,true).shown)
    g.day=7
    g.clock=FESTIVAL_OPEN-0.001
    early:=farm_gate_festival(&g,true)
    testing.expect(t,early.shown && early.phase==.Before_Open && early.minutes==1)
    g.clock=FESTIVAL_OPEN
    open:=farm_gate_festival(&g,true)
    testing.expect(t,open.shown && open.phase==.Open && open.minutes>0)
    g.clock=FESTIVAL_CLOSE-0.001
    last:=farm_gate_festival(&g,true)
    testing.expect(t,last.shown && last.phase==.Open && last.minutes==1)
    g.clock=FESTIVAL_CLOSE
    closed:=farm_gate_festival(&g,true)
    testing.expect(t,closed.shown && closed.phase==.Closed && closed.minutes==0)
    testing.expect(t,!farm_gate_festival(&g,false).shown)
    testing.expect(t,interact(&g,{kind=.Gate}) && target_at(&g,g.player).kind==.Gate)
    swap_area(&g)
    testing.expect(t,g.area==.Town && !farm_gate_forecast(&g,false).shown)
    g.player=GATE_TOWN
    testing.expect(t,interact(&g,{kind=.Gate}) && target_at(&g,g.player).kind==.Gate)
    swap_area(&g)
    g.day=8
    g.player=GATE_FARM
    testing.expect(t,g.area==.Farm && !farm_gate_festival(&g,true).shown && farm_gate_forecast(&g,false).shown)
    rows:=[3]Farm_Gate_Festival{early,open,closed}
    for e in rows {
        en,vi:=farm_gate_festival_copy(e)
        testing.expect(t,len(string(en))<24 && vi_supported(vi) && vi_width(vi,13)<169)
    }
}
