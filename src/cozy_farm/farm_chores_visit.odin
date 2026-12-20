package cozy_farm_runtime

import rl "vendor:raylib"

// A visit picks a proven interaction point but never moves the player or
// installs a permanent map pin. The usual temporary mark still shows the job.
Farm_Chore_Visit :: struct {
    mark:Farm_Chore_Marker,
    approach:rl.Vector2,
    route:Walk_Route,
    candidates,expanded:int,
}

@(rodata) FARM_CHORE_VISIT_PLOT_OFFSETS := [5]rl.Vector2{{},{0,14},{0,-14},{14,0},{-14,0}}
@(rodata) FARM_CHORE_VISIT_PEN_OFFSETS := [9]rl.Vector2{{},{0,48},{0,-48},{-48,0},{48,0},
    {-34,-34},{-34,34},{34,-34},{34,34}}

@(private) farm_chores_visit_mark :: proc(g:^Game,t:Target)->(m:Farm_Chore_Marker) {
    #partial switch t.kind {
    case .Plot:
        p:=farm_chores_plot(g,t.index)
        if p.state==.Ready {return {target=t,crop=p.crop}}
    case .Pen:
        if t.index>int(Beast.None) && t.index<len(BEAST_RULES) {
            b:=Beast(t.index)
            if g.level>=beast_unlock(b) && care_collection_stock(g,b).collectible>0 {return {target=t}}
        }
    }
    return
}

@(private) farm_chores_visit_point :: proc(g:^Game,t:Target,at:rl.Vector2)->bool {
    // The route must end where the normal keyboard action sees this very
    // target, not a closer adjacent plot, pen, door or workshop.
    return walk_route_open(.Farm,at) && target_at(g,at)==t
}

@(private) farm_chores_visit_goals :: proc(g:^Game,pens:bool)->(out:Walk_Route_Goals) {
    if pens {
        for b in Beast {
            if b==.None {continue}
            t:=Target{.Pen,int(b)}
            m:=farm_chores_visit_mark(g,t)
            if at,ok:=farm_chores_marker_point(g,m);ok {
                for offset in FARM_CHORE_VISIT_PEN_OFFSETS {
                    p:=at+offset
                    if farm_chores_visit_point(g,t,p) && out.count<len(out.points) {
                        out.points[out.count]=p;out.count+=1
                    }
                }
            }
        }
    } else {
        for i in 0..<plot_capacity(g.level) {
            t:=Target{.Plot,i}
            m:=farm_chores_visit_mark(g,t)
            if at,ok:=farm_chores_marker_point(g,m);ok {
                for offset in FARM_CHORE_VISIT_PLOT_OFFSETS {
                    p:=at+offset
                    if farm_chores_visit_point(g,t,p) && out.count<len(out.points) {
                        out.points[out.count]=p;out.count+=1
                        break // One exact point per plot; at most 36.
                    }
                }
            }
        }
    }
    return
}

farm_chores_visit_plan :: proc(g:^Game,pens:bool)->(v:Farm_Chore_Visit) {
    if g==nil || g.area!=.Farm || !walk_route_motion_bounds(g.player) {return}
    here:=target_at(g,g.player)
    if ((here.kind==.Pen && pens) || (here.kind==.Plot && !pens)) && walk_route_open(.Farm,g.player) {
        if m:=farm_chores_visit_mark(g,here);m.target.kind!=.None {
            v.mark,v.approach,v.route.found=m,g.player,true
            return
        }
    }
    goals:=farm_chores_visit_goals(g,pens)
    v.candidates=goals.count
    if goals.count==0 {return}
    // First try the closest verified direct endpoint. If none is directly
    // reachable, share one bounded grid search across all remaining goals.
    // The existing solver's queue/approach order decides ties.
    if point,ok:=walk_route_best_link(.Farm,&goals,g.player,WORLD_W+WORLD_H);ok {
        v.approach,v.route.points[0],v.route.count,v.route.found=point,point,1,true
    } else {
        search:Walk_Route_Search
        walk_route_seed_grid(&search,.Farm,g.player)
        for search.head<search.tail && search.head<WALK_ROUTE_CELLS {
            i:=int(search.queue[search.head])
            search.head+=1
            v.expanded+=1
            at:=walk_route_grid_pos(i)
            if point,found:=walk_route_best_link(.Farm,&goals,at,WALK_ROUTE_CONNECT);found {
                route:=walk_route_finish(&search,.Farm,g.player,point,i)
                if route.found {v.approach,v.route=point,route;break}
            }
            walk_route_expand(&search,.Farm,i,at)
        }
    }
    if v.route.found {
        v.mark=farm_chores_visit_mark(g,target_at(g,v.approach))
        walk_route_prepare_art(&v.route)
    }
    return
}

farm_chores_visit_apply :: proc(s:^Session)->bool {
    if s==nil || s.game.panel!=.Farm_Chores || s.game.area!=.Farm || s.fade>0 ||
        s.chores.transplant.active || s.window_pause.blocked || s.studio.active {return false}
    g,d:=&s.game,&s.chores
    v:=farm_chores_visit_plan(g,d.filter==.Pens)
    if !v.route.found {return false}
    if _,ok:=farm_chores_marker_point(g,v.mark);!ok {return false}
    d.marker=v.mark
    if v.mark.target.kind==.Pen {d.pen=Beast(v.mark.target.index)}
    else {d.plot,d.filter=v.mark.target.index,.Ready}
    return farm_chores_exit_to_field(s)
}
