package cozy_farm_runtime

import "core:testing"
import rl "vendor:raylib"

// These are drawn footsteps, never targets for pathfinding or any input.
farm_structure_focus_foot :: proc(area:Area,kind:Target_Kind,original:rl.Vector2)->(rl.Vector2,bool) {
    if area==.Farm {
        #partial switch kind {
        case .Bed: return BED_POS+{0,41},true
        case .Process: return PROCESS_POS+{0,31},true
        case: break
        }
    }
    return original,false
}

test_farm_structure_focus :: proc(t:^testing.T) {
    g:=new_game()
    g.demo_mode=true
    kinds:=[2]Target_Kind{.Bed,.Process}
    for kind in kinds {
        center,reach:=target_reach({kind=kind},{},.Farm)
        foot,ok:=farm_structure_focus_foot(.Farm,kind,center)
        testing.expect(t,ok && foot.x==center.x && foot.y>center.y &&
            foot.y<center.y+reach && walk_route_open(.Farm,foot))
        other,changed:=farm_structure_focus_foot(.Town,kind,center)
        testing.expect(t,!changed && other==center)
        g.player=foot
        focus:=focus_candidates(&g)
        testing.expect(t,target_at(&g,g.player).kind==kind && focus.count>0 &&
            focus.entries[0].point==center && focus.entries[0].target.kind==kind)
        g.player={center.x,center.y+reach+1}
        testing.expect(t,target_at(&g,g.player).kind!=kind)
    }
    original:=plot_pos(0)
    foot,ok:=farm_structure_focus_foot(.Farm,.Plot,original)
    testing.expect(t,!ok && foot==original)
}
