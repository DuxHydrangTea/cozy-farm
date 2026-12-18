package cozy_farm_runtime

import "core:strings"

controls_town_rows :: proc() -> [7]Control_Row {
    return {
        {"Open stall / talk","E / left-click","A","World action requires a nearby target."},
        {"Shop: confirm row","Up/Down+Enter / click","D-pad Up/Down + A","A valid row trades immediately."},
        {"Batch trade","Shift+Enter/Shift+click","RT + A","Seeds, Market, Workshop: up to 5."},
        {"Market quote / filter","Q / Left/Right / click","D-pad L/R; LB quotes","Market only. Q/LB shows quotes, not a sale."},
        {"Daily delivery","G; Enter/click twice","LB+Y; A twice","Hand in at Harvest Market in Town only."},
        {"Festival board","U","LB+RB","Read-only; works outside festival days."},
        {"Bag / Options","I / F4","Y (Bag only)","Bag: Shift+2-9 binds; save layout in F4."},
    }
}

controls_town_ascii_fit :: proc(value:cstring,maximum:int) -> bool {
    text:=string(value)
    if len(text)<1 || len(text)>maximum { return false }
    for r in text {
        if r<32 || r>126 { return false }
    }
    return true
}

test_controls_town :: proc() {
    rows:=controls_town_rows()
    fit:=true
    for row in rows {
        if !controls_town_ascii_fit(row.action,22) || !controls_town_ascii_fit(row.keys,23) ||
           !controls_town_ascii_fit(row.pad,22) || !controls_town_ascii_fit(row.note,45) { fit=false }
    }
    test_require(fit,"Town control rows fit their four ASCII columns")
    test_require(string(rows[0].keys)=="E / left-click" && string(rows[0].pad)=="A" &&
        strings.contains(string(rows[1].keys),"Enter") && strings.contains(string(rows[1].keys),"click") &&
        strings.contains(string(rows[1].pad),"+ A") && strings.contains(string(rows[1].note),"immediately"),
        "Town controls distinguish opening an in-range target from confirming a trade row")
    test_require(TRADE_BATCH==5 && strings.contains(string(rows[2].keys),"Shift+click") &&
        strings.contains(string(rows[2].note),"up to 5") && string(rows[2].pad)=="RT + A",
        "Town control batch hint matches the real Shift/RT trade cap")
    test_require(strings.contains(string(rows[3].note),"Market only") &&
        strings.contains(string(rows[3].keys),"Q") && strings.contains(string(rows[3].pad),"LB") &&
        strings.contains(string(rows[3].keys),"Left/Right"),
        "Town controls scope quote and filter controls to Market")
    test_require(string(rows[4].keys)=="G; Enter/click twice" && string(rows[4].pad)=="LB+Y; A twice" &&
        strings.contains(string(rows[4].note),"Harvest Market in Town only") &&
        string(rows[5].keys)=="U" && string(rows[5].pad)=="LB+RB" &&
        strings.contains(string(rows[5].note),"Read-only"),
        "Town controls document confirmed Market deliveries and the read-only festival board")
    test_require(string(rows[6].keys)=="I / F4" && strings.contains(string(rows[6].pad),"Bag only") &&
        strings.contains(string(rows[6].note),"Shift+2-9") && strings.contains(string(rows[6].note),"save layout"),
        "Town Bag and Options help preserves explicit preference saving")
}

