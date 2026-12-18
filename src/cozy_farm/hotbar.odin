package cozy_farm_runtime

import "core:testing"

HOTBAR_HANDS_INDEX :: 0

Hotbar_Scroll :: struct {remainder:f32}

// Positive wheel selects to the left. Touchpads may send part of a notch.
hotbar_scroll_plan :: proc(scroll:^Hotbar_Scroll,slot,direct:int,wheel:f32,back,next:bool)->(selection:int,selected:bool) {
    selection=clamp(slot,0,len(TOOL_ITEMS)-1)
    if direct>=0 && direct<len(TOOL_ITEMS) {
        scroll^={}
        return direct,true
    }
    if back || next {
        scroll^={}
        if back && next {return selection,false}
        offset:=int(next)-int(back)
        return (selection+offset+len(TOOL_ITEMS))%len(TOOL_ITEMS),true
    }
    if !(wheel>=-1000 && wheel<=1000) {scroll^={};return selection,false}
    total:=scroll.remainder+wheel
    rounded:=total+(0.00001 if total>=0 else -0.00001)
    notches:=int(rounded)
    scroll.remainder=total-f32(notches)
    if abs(scroll.remainder)<0.00001 {scroll.remainder=0}
    if notches==0 {return selection,false}
    return (selection-(notches%len(TOOL_ITEMS))+len(TOOL_ITEMS))%len(TOOL_ITEMS),true
}

// root-odin-test: hotbar_scroll_notches_test
hotbar_scroll_notches_test :: proc(t:^testing.T) {
    scroll:Hotbar_Scroll
    slot,action:=hotbar_scroll_plan(&scroll,0,-1,3,false,false)
    testing.expect(t,slot==6 && action,"three wheel notches cross three tool slots, with wraparound")
    slot,action=hotbar_scroll_plan(&scroll,8,-1,-1,false,false)
    testing.expect(t,slot==0 && action,"backwards notch wraps from last to first")
    for i in 0..<9 {
        slot,action=hotbar_scroll_plan(&scroll,4,-1,0.1,false,false)
        testing.expect(t,slot==4 && !action,"fractional touchpad movement does not activate a tool early")
    }
    slot,action=hotbar_scroll_plan(&scroll,4,-1,0.1,false,false)
    testing.expect(t,slot==3 && action && scroll.remainder==0,"ten fractions add to a single notch")
    _,_=hotbar_scroll_plan(&scroll,4,-1,0.3,false,false)
    slot,action=hotbar_scroll_plan(&scroll,4,-1,-0.3,false,false)
    testing.expect(t,slot==4 && !action && scroll.remainder==0,"opposite travel cancels")
    _,_=hotbar_scroll_plan(&scroll,4,-1,0.2,false,false)
    slot,action=hotbar_scroll_plan(&scroll,4,0,3,false,true)
    testing.expect(t,slot==0 && action && scroll.remainder==0,"direct keyboard selection wins")
    slot,action=hotbar_scroll_plan(&scroll,0,-1,0,true,false)
    testing.expect(t,slot==8 && action,"left bumper retains one-slot wrap")
    slot,action=hotbar_scroll_plan(&scroll,8,-1,0,false,true)
    testing.expect(t,slot==0 && action,"right bumper retains one-slot wrap")
}

hotbar_select_slot :: proc(g:^Game,slot:int)->bool {
    if slot<0 || slot>=len(TOOL_ITEMS) {return false}
    changed:=slot!=g.slot || g.tool_pin!=.None
    g.slot=slot
    g.tool_pin=.None
    return changed
}

// root-odin-test: hotbar_selection_guard_test
hotbar_selection_guard_test :: proc(t:^testing.T) {
    g:=new_game()
    g.slot=1
    inv:=g.inv
    testing.expect(t,hotbar_select_slot(&g,2) && g.slot==2 && g.inv==inv &&
        !hotbar_select_slot(&g,2),"changing the selection alone never spends anything; reselecting is neutral")
    g.tool_pin=.Fertilizer
    testing.expect(t,hotbar_select_slot(&g,2) && g.tool_pin==.None &&
        !hotbar_select_slot(&g,-1) && g.slot==2 && g.inv==inv,
        "clearing a temporary pin counts as a selection change, but invalid slots never do")
    slot:=hud_hotbar_slot(960,600,6)
    testing.expect(t,hud_hotbar_slot_at({slot.x+3,slot.y+3},960,600)==6 &&
        hud_hotbar_slot_at({14,14},960,600)==-1,"mouse selection uses the visible HUD slot")
}

// Loadouts describe tools, not inventory. Empty or locked seeds may be equipped to plan ahead.
hotbar_eligible :: proc(item: Item) -> bool {
    return item==.Fertilizer || seed_crop(item)!=.None || feed_crop(item)
}

hotbar_validate :: proc(layout: [9]Item) -> bool {
    if layout[HOTBAR_HANDS_INDEX]!=.None do return false
    // Duplicate tools are allowed: players may choose convenient keys without losing the original.
    for i in 1..<len(layout) {
        if !hotbar_eligible(layout[i]) do return false
    }
    return true
}

hotbar_layout :: proc(g: ^Game) -> [9]Item {
    if g.bar_custom && hotbar_validate(g.bar_layout) do return g.bar_layout
    return TOOL_ITEMS
}

hotbar_at :: proc(g: ^Game, index: int) -> Item {
    if index<=HOTBAR_HANDS_INDEX || index>=len(TOOL_ITEMS) do return .None
    layout := hotbar_layout(g)
    return layout[index]
}

hotbar_set_layout :: proc(g: ^Game, layout: [9]Item) -> bool {
    if !hotbar_validate(layout) do return false
    g.bar_layout = layout
    g.bar_custom = true
    return true
}

hotbar_assign :: proc(g: ^Game, index: int, item: Item) -> bool {
    if index<=HOTBAR_HANDS_INDEX || index>=len(TOOL_ITEMS) || !hotbar_eligible(item) do return false
    layout := hotbar_layout(g)
    layout[index] = item
    return hotbar_set_layout(g,layout)
}

hotbar_reset :: proc(g: ^Game) {
    g.bar_layout = TOOL_ITEMS
    g.bar_custom = false
}

test_hotbar :: proc() {
    g := new_game()
    initial := g.inv
    test_require(!g.bar_custom && hotbar_at(&g,0)==.None && hotbar_at(&g,1)==.Wheat_Seed &&
        hotbar_at(&g,8)==.Melon && hotbar_at(&g,-2)==.None && hotbar_at(&g,9)==.None,
        "hotbar preserves starter positions and bounds")
    test_require(hotbar_eligible(.Fertilizer) && hotbar_eligible(.Snow_Turnip) &&
        hotbar_eligible(.Sunflower_Seed) && !hotbar_eligible(.Egg) && !hotbar_eligible(.Bread) &&
        !hotbar_eligible(.None) && !hotbar_eligible(Item(99999)),
        "hotbar permits actionable feed, seed and fertilizer only")
    test_require(hotbar_assign(&g,4,.Moon_Plum_Seed) && g.bar_custom &&
        hotbar_at(&g,4)==.Moon_Plum_Seed && hotbar_at(&g,1)==.Wheat_Seed && g.inv==initial,
        "hotbar equips an unowned seed without touching inventory")
    old := g.bar_layout
    test_require(!hotbar_assign(&g,0,.Pumpkin_Seed) && !hotbar_assign(&g,9,.Fertilizer) &&
        !hotbar_assign(&g,-1,.Wheat) && !hotbar_assign(&g,4,.Sunflower_Crunch) &&
        !hotbar_assign(&g,4,.None) && g.bar_layout==old && g.bar_custom,
        "hotbar rejects reserved, out-of-range and non-tools without partial writes")
    test_require(hotbar_assign(&g,1,.Fertilizer) && hotbar_at(&g,1)==.Fertilizer &&
        hotbar_at(&g,5)==.Fertilizer && hotbar_validate(g.bar_layout),
        "hotbar explicitly allows duplicate bindings")
    test_hotbar_whole_layout(&g)
    test_bag_navigation_and_duplicates()
}
test_bag_navigation_and_duplicates :: proc() {
    test_require(bag_move_grid(2,23,1,0)==2 && bag_move_grid(3,23,-1,0)==3 &&
        bag_move_grid(15,23,0,1)==15 && bag_move_grid(23,23,1,0)==23 &&
        bag_move_grid(20,23,0,1)==22,
        "satchel arrows respect column and page ends including a partial final row")
    g:=new_game()
    _=hotbar_assign(&g,8,.Wheat_Seed)
    g.slot=8
    test_require(bag_slot(&g,.Wheat_Seed)==8 && bag_all_slots(&g,.Wheat_Seed)=="2, 9",
        "satchel retains the currently selected duplicate tool and exposes both bindings")
    g.slot=7
    test_require(bag_slot(&g,.Wheat_Seed)==1,"satchel chooses the first binding when another tool is selected")
}

test_hotbar_whole_layout :: proc(g: ^Game) {
    before := g.bar_layout
    invalid := before
    invalid[0] = .Wheat
    test_require(!hotbar_validate(invalid) && !hotbar_set_layout(g,invalid) && g.bar_layout==before,
        "hotbar whole-layout install preserves reserved hands")
    invalid = before
    invalid[7] = Item(99999)
    test_require(!hotbar_validate(invalid) && !hotbar_set_layout(g,invalid) && g.bar_layout==before,
        "hotbar settings validation rejects an invalid item enum")
    g.bar_layout = invalid
    test_require(hotbar_at(g,4)==.Pumpkin_Seed && hotbar_at(g,7)==.Berry,
        "hotbar safely defaults if handed corrupted runtime layout")
    test_require(hotbar_set_layout(g,before) && hotbar_at(g,4)==.Moon_Plum_Seed,
        "hotbar can reinstall a valid custom layout")
    slot := g.slot
    hotbar_reset(g)
    test_require(!g.bar_custom && g.bar_layout==TOOL_ITEMS && hotbar_at(g,4)==.Pumpkin_Seed &&
        g.slot==slot, "hotbar reset restores the original layout without changing selected key")
}

