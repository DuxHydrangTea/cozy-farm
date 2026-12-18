
package cozy_farm_runtime

import "core:strings"

chest_guide_open_hint :: proc(controller: bool) -> cstring {
    return "LB + B by the farmhouse opens the chest." if controller else "B by the farmhouse opens the chest."
}

chest_guide_remarks :: proc(demo_mode: bool) -> [2]cstring {
    transfer: cstring = "Confirm transfers. F5 saves chest contents with your farm."
    if demo_mode do transfer="Confirm transfers. Demo storage is not saved."
    return {"Chest stock is separate. Plant, craft, feed and sell from Bag.",transfer}
}

test_chest_guide :: proc() {
    test_require(string(chest_guide_open_hint(false))=="B by the farmhouse opens the chest." &&
        string(chest_guide_open_hint(true))=="LB + B by the farmhouse opens the chest.",
        "chest guide explains the nearby keyboard and controller shortcuts")
    normal,demo:=chest_guide_remarks(false),chest_guide_remarks(true)
    cases:=[2][2]cstring{normal,demo}
    for notes in cases {
        test_require(strings.contains(string(notes[0]),"separate") &&
            strings.contains(string(notes[0]),"Plant, craft, feed and sell from Bag") &&
            strings.contains(string(notes[1]),"Confirm transfers") &&
            len(string(notes[0]))<=64 && len(string(notes[1]))<=64,
            "chest guide keeps inventory and confirmed transfer rules in two compact lines")
    }
    test_require(strings.contains(string(normal[1]),"F5 saves chest contents") &&
        strings.contains(string(demo[1]),"not saved") && !strings.contains(string(demo[1]),"F5"),
        "chest guide distinguishes explicit farm saves from temporary demo transfers")
}


