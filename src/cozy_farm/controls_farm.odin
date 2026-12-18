package cozy_farm_runtime

import "core:strings"

controls_farm_rows :: proc() -> [7]Control_Row {
    return {
        {"Interact nearby","E / Left click","A","Stand within reach of the target."},
        {"Batch tend plots/pens","Shift+E / Shift+click","RT+A","Tend nearby plots or animals in one pen."},
        {"Open farmhouse chest","B","LB+B","Stand near the farmhouse chest."},
        {"Open compost","K","-","Stand beside the farm workshop."},
        {"Animal care","Y","RB+Y","Check animal status without feeding them."},
        {"Planting calendar","C","LT+D-pad Up","See sowing dates and harvest estimates."},
        {"Recipe pantry","J","LT+D-pad Down","Check recipe ingredients and sources."},
    }
}

controls_farm_ascii_fit :: proc(text: cstring, width: int) -> bool {
    if text==nil do return false
    s := string(text)
    if len(s)>width do return false
    for r in s {
        if r<32 || r>126 do return false
    }
    return true
}

test_controls_farm :: proc() {
    rows := controls_farm_rows()
    fit := true
    for row in rows {
        if !controls_farm_ascii_fit(row.action,22) || !controls_farm_ascii_fit(row.keys,23) ||
           !controls_farm_ascii_fit(row.pad,22) || !controls_farm_ascii_fit(row.note,45) {
            fit=false
        }
    }
    test_require(fit,"farm control labels fit their fixed columns with ASCII")
    test_require(string(rows[0].keys)=="E / Left click" && string(rows[0].pad)=="A" &&
        string(rows[1].keys)=="Shift+E / Shift+click" && string(rows[1].pad)=="RT+A" &&
        strings.contains(string(rows[1].note),"one pen"),
        "farm control labels document live local and batch input")
    test_require(string(rows[2].keys)=="B" && string(rows[2].pad)=="LB+B" &&
        strings.contains(string(rows[2].note),"farmhouse chest") &&
        string(rows[3].keys)=="K" && string(rows[3].pad)=="-" &&
        strings.contains(string(rows[3].note),"farm workshop"),
        "farm control labels keep chest and compost proximity and opener accurate")
    test_require(string(rows[4].keys)=="Y" && string(rows[4].pad)=="RB+Y" &&
        string(rows[5].keys)=="C" && string(rows[5].pad)=="LT+D-pad Up" &&
        string(rows[6].keys)=="J" && string(rows[6].pad)=="LT+D-pad Down",
        "farm control labels show the live controller shortcuts into Calendar and Pantry")
}

