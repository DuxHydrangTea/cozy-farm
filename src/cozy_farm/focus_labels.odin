
package cozy_farm_runtime

import "core:fmt"

// Match the existing visible world signs, not a changing dialogue or shop quote.
FOCUS_STALL_LABELS :: [5]cstring{"Seed Shop","Livestock","Tools & Land","Harvest Market","Recipe Stall"}

focus_plot_label :: proc(g: ^Game, i: int) -> cstring {
    if i<0 || i>=len(g.plots) || i>=plot_capacity(g.level) do return nil
    crop := g.plots[i].crop
    if crop<.None || int(crop)>=len(CROP_RULES) do return nil
    if crop==.None do return fmt.ctprintf("Plot %d: Empty",i+1)
    return fmt.ctprintf("Plot %d: %s",i+1,item_name(crop_produce(crop)))
}

focus_pen_label :: proc(i: int) -> cstring {
    if i<=int(Beast.None) || i>int(Beast.Bee) do return nil
    switch Beast(i) {
    case .Chicken: return "Henhouse"
    case .Duck: return "Duck Pond"
    case .Cow: return "Dairy Barn"
    case .Sheep: return "Sheep Fold"
    case .Bee: return "Apiary"
    case .None: return nil
    }
    return nil
}

focus_stall_label :: proc(i: int) -> cstring {
    if i<0 || i>=len(FOCUS_STALL_LABELS) do return nil
    labels:=FOCUS_STALL_LABELS
    return labels[i]
}

focus_target_label :: proc(g: ^Game, t: Target) -> cstring {
    if g==nil do return nil
    switch t.kind {
    case .Gate:
        if g.area==.Farm do return "Gate to Shop Town"
        if g.area==.Town do return "Gate to Farm"
    case .Bed: return "Farmhouse bed"
    case .Process: return "Workshop"
    case .Plot: return focus_plot_label(g,t.index)
    case .Pen: return focus_pen_label(t.index)
    case .Stall: return focus_stall_label(t.index)
    case .Festival_Board: return "Festival bulletin"
    case .NPC:
        if t.index<0 || t.index>=len(QUEST_NPCS) do return nil
        people:=QUEST_NPCS
        return people[t.index].name
    case .None: return nil
    }
    return nil
}

test_focus_labels :: proc() {
    g:=new_game()
    test_require(string(focus_target_label(&g,{kind=.Gate}))=="Gate to Shop Town",
        "focus label names the Farm gate's actual destination")
    g.area=.Town
    test_require(string(focus_target_label(&g,{kind=.Gate}))=="Gate to Farm",
        "focus label reverses the gate destination in town")
    test_require(string(focus_target_label(&g,{kind=.Bed}))=="Farmhouse bed" &&
        string(focus_target_label(&g,{kind=.Process}))=="Workshop",
        "focus labels distinguish the Farmhouse bed and workshop")
    test_require(string(focus_target_label(&g,{kind=.Plot,index=0}))=="Plot 1: Empty" &&
        focus_target_label(&g,{kind=.Plot,index=6})==nil,"focus shows one-based indices and rejects locked land")
    g.level=4
    g.plots[35]={crop=.Snow_Turnip,growth=1}
    test_require(string(focus_target_label(&g,{kind=.Plot,index=35}))=="Plot 36: Snow turnip",
        "focus shows the true crop and upper plot index")
    names:=[5]string{"Henhouse","Duck Pond","Dairy Barn","Sheep Fold","Apiary"}
    for label,i in names {
        test_require(string(focus_target_label(&g,{kind=.Pen,index=i+1}))==label,
            "focus names each actual animal enclosure")
    }
    stalls:=[5]string{"Seed Shop","Livestock","Tools & Land","Harvest Market","Recipe Stall"}
    for label,i in stalls {
        test_require(string(focus_target_label(&g,{kind=.Stall,index=i}))==label,
            "focus stall labels agree with their world signs")
    }
    test_require(string(focus_target_label(&g,{kind=.NPC,index=0}))=="Mira" &&
        string(focus_target_label(&g,{kind=.NPC,index=1}))=="Theo",
        "focus names the two actual roaming neighbors")
    test_focus_invalid_labels(&g)
}

test_focus_invalid_labels :: proc(g: ^Game) {
    cases:=[9]Target{
        {},{.Plot,-1},{.Plot,36},{.Pen,-1},{.Pen,6},{.Stall,-1},{.Stall,5},{.NPC,-1},{.NPC,2},
    }
    for t in cases do test_require(focus_target_label(g,t)==nil,"focus guards invalid and unsupported targets")
    g.plots[35].crop=Crop(99)
    test_require(focus_target_label(g,{.Plot,35})==nil && focus_target_label(nil,{kind=.Gate})==nil,
        "focus guards malformed crop data and absent game state")
}

