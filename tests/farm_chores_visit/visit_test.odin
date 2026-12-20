// Standalone, synthetic and headless: odin test tests/farm_chores_visit
package farm_chores_visit_tests

import "core:testing"
import farm "../../src/cozy_farm"
import rl "vendor:raylib"

@(private) route_replays :: proc(g:farm.Game,v:farm.Farm_Chore_Visit)->bool {
    copy:=g
    r:=v.route
    if !v.route.found || v.mark.target.kind==.None || farm.target_at(&copy,v.approach)!=v.mark.target ||
        !farm.walk_route_open(.Farm,v.approach) {return false}
    for point in r.points[:r.count] {
        if !farm.walk_route_segment_clear(.Farm,copy.player,point) {return false}
        farm.slide_footstep(&copy,point-copy.player)
        if farm.distance_sq(copy.player,point)>0.01 {return false}
    }
    return farm.distance_sq(copy.player,v.approach)<0.01 && farm.target_at(&copy,copy.player)==v.mark.target
}

@(test)
plot_detour_and_direct_preference :: proc(t:^testing.T) {
    g:=farm.new_game();g.level=4;g.player=farm.BED_POS+{0,-100}
    g.plots[0]={crop=.Wheat,growth=1}
    before:=g
    v:=farm.farm_chores_visit_plan(&g,false)
    blocked,has_marker:=farm.farm_chores_marker_point(&g,{target={.Plot,0},crop=.Wheat})
    testing.expect(t,has_marker && !farm.walk_route_segment_clear(.Farm,g.player,blocked) &&
        v.expanded>0 && v.expanded<=farm.WALK_ROUTE_CELLS && v.candidates==1 &&
        v.route.count>=2 && v.mark.target==farm.Target{.Plot,0} && route_replays(g,v) && g==before)
    testing.expect(t,farm.farm_chores_visit_plan(&g,false)==v)
    // The owner layout may move the front row or add a collision face. Pick
    // a second target only after its current actual interaction point proves
    // a clear segment from the same origin; plot 0 remains the detour option.
    other:=-1
    next_point:rl.Vector2
    for i in 1..<farm.plot_capacity(g.level) {
        g.plots[i]={crop=.Wheat,growth=1}
        target:=farm.Target{.Plot,i}
        at,found:=farm.farm_chores_marker_point(&g,{target=target,crop=.Wheat})
        if found && farm.walk_route_open(.Farm,at) && farm.target_at(&g,at)==target &&
            farm.walk_route_segment_clear(.Farm,g.player,at) {
            other,next_point=i,at
            break
        }
        g.plots[i]={}
    }
    testing.expect(t,other>=0,"the live farm layout must supply a direct alternative from the detour origin")
    if other<0 {return}
    direct:=farm.farm_chores_visit_plan(&g,false)
    testing.expect(t,direct.candidates==2 && direct.expanded==0 && direct.route.count==1 &&
        direct.mark.target==farm.Target{.Plot,other} && direct.approach==next_point && route_replays(g,direct))
    g.player=v.approach
    here:=farm.farm_chores_visit_plan(&g,false)
    testing.expect(t,here.route.found && here.route.count==0 && here.mark.target==farm.Target{.Plot,0})
}

@(test)
crop_stock_and_pen_collections :: proc(t:^testing.T) {
    g:=farm.new_game();g.level=4
    g.plots[0]={crop=.Wheat,growth=1}
    g.plots[1]={crop=.Berry,growth=0.5}
    g.animals[0]={kind=.Duck,progress=1}
    g.animals[1]={kind=.Chicken,progress=1}
    g.inv[.Wheat]=farm.INV_LIMIT
    g.inv[.Egg]=farm.INV_LIMIT
    p:=farm.farm_chores_visit_plan(&g,false)
    testing.expect(t,!p.route.found && p.candidates==0)
    p=farm.farm_chores_visit_plan(&g,true)
    testing.expect(t,p.route.found && p.candidates<=45 && p.mark.target==farm.Target{.Pen,int(farm.Beast.Duck)} &&
        p.approach!=farm.pen_pos(.Duck) && route_replays(g,p))
    g.inv[.Fertilizer]=farm.INV_LIMIT
    testing.expect(t,!farm.farm_chores_visit_plan(&g,true).route.found)
    g.inv[.Fertilizer]=0;g.level=0
    testing.expect(t,!farm.farm_chores_visit_plan(&g,true).route.found)
}

@(test)
explicit_visit_only_marks_and_dismisses :: proc(t:^testing.T) {
    g:=farm.new_game();g.demo_mode=true;g.panel=.Farm_Chores;g.guide.pin=.Market
    g.plots[0]={crop=.Wheat,growth=1}
    g.plots[1]={crop=.Berry,growth=0.4}
    s:=farm.Session{game=g,walk_line=true,walk_pin=.Market,chores={filter=.Growing,plot=1,
        marker={target={kind=.Plot,index=1},crop=.Berry}}}
    testing.expect(t,farm.farm_chores_visit_apply(&s))
    actual:=g
    actual.panel=.None
    testing.expect(t,s.game==actual && s.chores.marker==farm.Farm_Chore_Marker{target={.Plot,0},crop=.Wheat} &&
        s.chores.filter==.Ready && s.chores.plot==0 && s.walk_line && s.walk_pin==.Market)
    testing.expect(t,!farm.farm_chores_visit_apply(&s) && s.game==actual)
    s.game.panel=.Farm_Chores
    s.game.inv[.Wheat]=farm.INV_LIMIT
    before:=s
    testing.expect(t,!farm.farm_chores_visit_apply(&s) && s==before)
    s.game.inv[.Wheat]=0
    s.game.area=.Town
    before=s
    testing.expect(t,!farm.farm_chores_visit_apply(&s) && s==before)
    s.game.area=.Farm
    s.chores.transplant.active=true
    testing.expect(t,!farm.farm_chores_visit_apply(&s) && s.game.panel==.Farm_Chores)
}

@(test)
full_field_budget_and_layout :: proc(t:^testing.T) {
    g:=farm.new_game();g.level=4
    g.player=rl.Vector2{830,760}
    for _,i in g.plots {g.plots[i]={crop=.Wheat,growth=1}}
    v:=farm.farm_chores_visit_plan(&g,false)
    testing.expect(t,v.candidates==36 && v.expanded<=farm.WALK_ROUTE_CELLS && route_replays(g,v))
    sizes:=[2][2]i32{{960,600},{1280,720}}
    for size in sizes {
        box:=farm.farm_chores_bounds(size[0],size[1]);visit:=farm.farm_chores_visit_rect(box)
        exit:=farm.log_x(box); nearest:=farm.farm_chores_nearest_rect(box)
        testing.expect(t,visit.x+visit.width<exit.x && visit.y+visit.height<nearest.y &&
            farm.vi_width("Dấu tạm + về / Shift+Home",12)<i32(visit.width)-18)
    }
}
