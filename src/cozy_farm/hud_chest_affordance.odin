package cozy_farm_runtime

import "core:strings"
import "core:testing"
import rl "vendor:raylib"

Chest_HUD_Hint :: enum {None,Near,Far}

// Presentation only: B / LB+B remains the sole opening path. Never advertise
// click or cover the live plot/bed action. The world point is {} when UI,
// viewport or controller rules already suppress cursor inspection.
hud_chest_hint :: proc(g:^Game,active:Target,world:rl.Vector2)->Chest_HUD_Hint {
    if g==nil || g.area!=.Farm || g.panel!=.None || active.kind!=.None {return .None}
    if farm_chest_near(g) {return .Near}
    p:=world-FARM_CHEST_POS
    if p.x>=-18 && p.x<=18 && p.y>=-24 && p.y<=10 {return .Far}
    return .None
}

hud_chest_copy :: proc(hint:Chest_HUD_Hint,pad:bool)->(en:cstring,vi:string) {
    switch hint {
    case .Near:
        if pad {return "LB + B: Farmhouse chest","LB + B: Rương nông trại"}
        return "B: Farmhouse chest","B: Rương nông trại"
    case .Far: return "Move closer: Farmhouse chest","Hãy lại gần rương nông trại"
    case .None: return nil,""
    }
    return nil,""
}

// root-odin-test: hud_chest_affordance_test
hud_chest_affordance_test :: proc(t:^testing.T) {
    g:=new_game()
    g.player=FARM_CHEST_POS+{FARM_CHEST_RADIUS,0}
    testing.expect(t,hud_chest_hint(&g,{},FARM_CHEST_POS)==.Near && hud_chest_hint(&g,{},{})==.Near,
        "hover, mouse-free keyboard and pad all honor the exact range")
    g.player.x+=0.25
    testing.expect(t,hud_chest_hint(&g,{},FARM_CHEST_POS)==.Far && hud_chest_hint(&g,{},{})==.None,
        "out of range shows approach only when actually hovering the chest")
    testing.expect(t,hud_chest_hint(&g,{.Bed,0},FARM_CHEST_POS)==.None &&
        hud_chest_hint(&g,{.Plot,0},FARM_CHEST_POS)==.None,
        "reach and picking for the bed or plot still take precedence")
    g.panel=.Chest
    testing.expect(t,hud_chest_hint(&g,{},FARM_CHEST_POS)==.None,"modal suppresses a world cue")
    g.panel=.None;g.area=.Town
    testing.expect(t,hud_chest_hint(&g,{},FARM_CHEST_POS)==.None,"Town never shows the farmhouse chest")
    devices:=[2]bool{false,true}
    for hint in Chest_HUD_Hint {
        for pad in devices {
            en,vi:=hud_chest_copy(hint,pad)
            if hint==.None {testing.expect(t,en==nil && vi=="");continue}
            testing.expect(t,!strings.contains(string(en),"Click") && vi_supported(vi) &&
                vi_width(vi,15)<=i32(hud_action_strip(960,600).width)-24,
                "hints fit the real HUD and never advertise a nonexistent mouse action")
        }
    }
    key,_:=hud_chest_copy(.Near,false)
    pad,_:=hud_chest_copy(.Near,true)
    far,_:=hud_chest_copy(.Far,true)
    testing.expect(t,string(key)=="B: Farmhouse chest" && string(pad)=="LB + B: Farmhouse chest" &&
        string(far)=="Move closer: Farmhouse chest","calls name the actual bindings or approach, not interaction on A")
}
