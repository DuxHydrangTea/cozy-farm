package cozy_farm_runtime

focus_farm_candidates :: proc(g: ^Game) -> (list: Focus_List) {
    if g.area!=.Farm do return
    // Match the normal E-interaction enumeration and radii, including tie order.
    focus_add(&list,g,{.Gate,0},GATE_FARM,85)
    focus_add(&list,g,{.Bed,0},BED_POS,75)
    focus_add(&list,g,{.Process,0},PROCESS_POS,80)
    for i in 0..<plot_capacity(g.level) {
        focus_add(&list,g,{.Plot,i},plot_pos(i),42)
    }
    for raw in 1..=int(Beast.Bee) {
        focus_add(&list,g,{.Pen,raw},pen_pos(Beast(raw)),90)
    }
    return
}

test_focus_farm :: proc() {
    g := new_game()
    g.player=GATE_FARM+{85,0}
    f := focus_farm_candidates(&g)
    inclusive := f.count==1 && f.entries[0].target.kind==.Gate && f.entries[0].distance_sq==85*85
    g.player.x+=0.25
    test_require(inclusive && focus_farm_candidates(&g).count==0,
        "farm focus keeps the original inclusive gate radius")
    g.player=BED_POS+{-75,0}
    f=focus_farm_candidates(&g)
    bed_visible := f.count==1 && f.entries[0].target.kind==.Bed && f.entries[0].point==BED_POS
    g.player=PROCESS_POS+{0,80}
    f=focus_farm_candidates(&g)
    test_require(bed_visible && f.count==1 && f.entries[0].target.kind==.Process,
        "farm focus includes bed and workshop only where E can reach them")

    g.player=(plot_pos(0)+plot_pos(1))*0.5
    f=focus_farm_candidates(&g)
    test_require(f.count==2 && f.entries[0].target==target_at(&g,g.player) &&
        f.entries[0].target.kind==.Plot && f.entries[0].target.index==0 &&
        f.entries[1].target.index==1 && f.entries[0].distance_sq==f.entries[1].distance_sq,
        "farm focus returns both overlapping plots in normal E tie order")
    g.player=plot_pos(0)+{0,-40}
    f=focus_farm_candidates(&g)
    test_require(f.count==1 && f.entries[0].target.kind==.Plot && target_at(&g,g.player,true).kind==.None,
        "farm focus uses E plot reach instead of tighter pointer hit zone")
    g.player=plot_pos(6)
    locked := focus_farm_candidates(&g).count==0
    g.level=1
    f=focus_farm_candidates(&g)
    test_require(locked && f.count==1 && f.entries[0].target.index==6,
        "farm focus never includes plots until capacity unlocks them")
    g.level=0
    g.player=pen_pos(.Sheep)+{0,90}
    f=focus_farm_candidates(&g)
    test_require(f.count==1 && f.entries[0].target.kind==.Pen &&
        f.entries[0].target.index==int(Beast.Sheep) && f.entries[0].target==target_at(&g,g.player),
        "farm focus matches E's locked-pen context rather than hiding it")
    g.player=FARM_CHEST_POS
    chest_only := farm_chest_near(&g) && focus_farm_candidates(&g).count==0
    g.area=.Town; g.player=GATE_FARM
    test_require(chest_only && focus_farm_candidates(&g).count==0,
        "farm focus excludes the B-only chest and all Town coordinates")
}

