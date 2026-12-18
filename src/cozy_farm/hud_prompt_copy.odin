package cozy_farm_runtime

import "core:fmt"
import "core:strings"
import "core:testing"
import rl "vendor:raylib"

Hud_Action_Device :: enum {Keyboard,Pointer,Controller}

hud_wheat_binding :: proc(g:^Game)->int {
    for i in 1..<len(TOOL_ITEMS) {
        if hotbar_at(g,i)==.Wheat_Seed {return i+1}
    }
    return 0
}

hud_seed_selection_hint :: proc(g:^Game,emergency,pad:bool)->cstring {
    if emergency {
        key:=hud_wheat_binding(g)
        if key>0 {
            return "LB/RB  Select emergency wheat seed" if pad else fmt.ctprintf("%d  Select emergency wheat seed",key)
        }
        return "Y Bag: equip emergency wheat seed" if pad else "I Bag: equip emergency wheat seed"
    }
    return "LB/RB or Y Bag: select a seed" if pad else "Number keys or I Bag: select a seed"
}

hud_idle_hint :: proc(g:^Game,pad:bool)->cstring {
    starter:=g.area==.Farm && g.day==1 && g.clock<150 && has(g,.Wheat_Seed,1)
    if !starter {
        return "STICK / D-PAD  Move     A / E  Interact" if pad else "WASD / ARROWS  Move     E / CLICK  Interact"
    }
    if selected_item(g)==.Wheat_Seed {
        return "STICK / D-PAD  Move  |  A  Plant wheat" if pad else "WASD  Move  |  E / CLICK  Plant wheat"
    }
    key:=hud_wheat_binding(g)
    if key==0 {
        return "STICK / D-PAD  Move  |  Y Bag: equip wheat" if pad else "WASD  Move  |  I Bag: equip wheat"
    }
    return "STICK / D-PAD  Move  |  LB/RB Wheat seed" if pad else fmt.ctprintf("WASD  Move  |  %d  Wheat seed",key)
}

hud_bed_hint :: proc(g:^Game)->cstring {
    if !night(g.clock) {return "Sleep is available after dusk"}
    if g.day==LAST_PLAYABLE_DAY {return "E  Review the final day"}
    if sleep_review_needed(g) {return "E  Review before sleeping"}
    return "E  Sleep until morning"
}

hud_action_binding :: proc(raw:cstring,device:Hud_Action_Device)->cstring {
    if raw==nil {return nil}
    text:=string(raw)
    if strings.has_prefix(text,"Shift+E ") && device!=.Keyboard {
        p:="RT+A" if device==.Controller else "Shift+click"
        return fmt.ctprintf("%s%s",p,text[len("Shift+E"):])
    }
    if strings.has_prefix(text,"E ") && device!=.Keyboard {
        p:="A" if device==.Controller else "Click"
        return fmt.ctprintf("%s%s",p,text[1:])
    }
    return raw
}

hud_range_hint :: proc(target:Target)->cstring {
    switch target.kind {
    case .None: return nil
    case .Plot: return "Move closer to the plot"
    case .Gate: return "Move closer to the gate"
    case .Bed: return "Move closer to the farmhouse"
    case .Process: return "Move closer to the workshop"
    case .Pen: return "Move closer to the enclosure"
    case .Stall:
        name:=focus_stall_label(target.index)
        return "Move closer to the stall" if name==nil else fmt.ctprintf("Move closer: %s",name)
    case .NPC: return "Move closer to talk"
    case .Festival_Board: return "Move closer to the festival bulletin"
    }
    return nil
}

hud_target_action :: proc(g:^Game,target:Target,reachable,bulk:bool,device:Hud_Action_Device)->cstring {
    if target.kind==.NPC {
        label,_:=hud_neighbor_prompt(g,target,reachable,device)
        if label!=nil {return label}
    }
    if !reachable {return hud_range_hint(target)}
    raw:cstring
    switch target.kind {
    case .None: return nil
    case .Plot:
        raw="E  Plant | Last sowing day" if farm_last_sow_notice(g,target,reachable,bulk) else
            farm_plot_hint(g,target.index,selected_item(g),bulk,device==.Controller)
    case .Pen: raw=farm_pen_hint(g,Beast(target.index),selected_item(g),bulk)
    case .Gate: raw="E  Visit Shop Town" if g.area==.Farm else "E  Return to the farm"
    case .Bed: raw=hud_bed_hint(g)
    case .Process: raw="E  Use the workshop"
    case .Stall:
        name:=focus_stall_label(target.index)
        raw="E  Open stall" if name==nil else fmt.ctprintf("E  Open %s",name)
    case .NPC: raw="E  Talk"
    case .Festival_Board: raw="E  Read festival bulletin"
    }
    return hud_action_binding(raw,device)
}

hud_action_in_reach :: proc(g:^Game,pad:bool)->cstring {
    return hud_target_action(g,target_at(g,g.player),true,bulk_held(),
        .Controller if pad else .Keyboard)
}

// root-odin-test: hud_starter_binding_test
hud_starter_binding_test :: proc(t:^testing.T) {
    g:=new_game()
    testing.expect(t,hud_wheat_binding(&g)==2 && strings.contains(string(hud_idle_hint(&g,false)),"2  Wheat seed"),
        "starter keyboard guidance initially matches the binding")
    _=hotbar_assign(&g,1,.Fertilizer)
    _=hotbar_assign(&g,8,.Wheat_Seed)
    old:=g
    testing.expect(t,hud_wheat_binding(&g)==9 && strings.contains(string(hud_idle_hint(&g,false)),"9  Wheat seed") &&
        strings.contains(string(hud_seed_selection_hint(&g,true,false)),"9  Select") && g==old,
        "wheat moved to 9 updates both hints without rebinding")
    _=hotbar_assign(&g,8,.Melon)
    testing.expect(t,hud_wheat_binding(&g)==0 && strings.contains(string(hud_idle_hint(&g,false)),"I Bag") &&
        strings.contains(string(hud_seed_selection_hint(&g,true,true)),"Y Bag"),
        "unbound wheat is reachable by normal Bag with correct input labels")
    g.inv[.Wheat_Seed]=0;g.coins=0
    testing.expect(t,emergency_seed_available(&g) &&
        strings.contains(string(farm_plot_hint(&g,0,.None,false,true)),"Y Bag") && g.inv[.Wheat_Seed]==0,
        "emergency copy supports unowned, unbound wheat without equipping or planting")
}

// root-odin-test: hud_live_action_state_test
hud_live_action_state_test :: proc(t:^testing.T) {
    testing.expect(t,string(hud_action_binding("Shift+E  Harvest 2 plots",.Controller))=="RT+A  Harvest 2 plots" &&
        string(hud_action_binding("Shift+E  Harvest 2 plots",.Pointer))=="Shift+click  Harvest 2 plots" &&
        string(hud_action_binding("E Talk",.Controller))=="A Talk" &&
        string(hud_action_binding("E Talk",.Pointer))=="Click Talk",
        "displayed device prefixes leave actual action wording unchanged")
    g:=new_game()
    inspecting:=Target{.Bed,0}
    before:=g
    testing.expect(t,string(hud_target_action(&g,inspecting,true,false,.Keyboard))=="Sleep is available after dusk" &&
        g==before,"daylight bed never promises immediate sleep")
    g.clock=DUSK
    testing.expect(t,string(hud_target_action(&g,inspecting,true,false,.Pointer))=="Click  Sleep until morning",
        "an uneventful night can sleep directly")
    g.plots[0]={crop=.Wheat,growth=1}
    before=g
    testing.expect(t,string(hud_target_action(&g,inspecting,true,false,.Controller))=="A  Review before sleeping" &&
        g==before,"ready crop routes to the real review without time changing")
    g.plots[0]={};g.day=DAYS_PER_SEASON-1
    testing.expect(t,string(hud_bed_hint(&g))=="E  Review before sleeping",
        "festival eve also advertises the actual bedtime review")
    g.animals[0]={kind=.Chicken,progress=1};g.inv[.Fertilizer]=INV_LIMIT
    before=g
    testing.expect(t,string(farm_pen_hint(&g,.Chicken))=="Make fertilizer room in the bag" && g==before,
        "ready egg requires paired fertilizer capacity")
    g.inv[.Fertilizer]-=1;g.inv[.Egg]=INV_LIMIT
    testing.expect(t,string(farm_pen_hint(&g,.Chicken))=="Make room for farm produce",
        "full product stack is identified separately")
    g.inv[.Egg]-=1
    testing.expect(t,strings.contains(string(farm_pen_hint(&g,.Chicken)),"Collect produce"),
        "one free slot in each required stack enables the usual pickup")
}
