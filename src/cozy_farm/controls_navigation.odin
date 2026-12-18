
package cozy_farm_runtime

import "core:strings"

controls_nav_rows :: proc() -> [7]Control_Row {
    return {
        {"Move","WASD / Arrow keys","Stick / D-pad","In play. E / A interacts."},
        {"Sprint / slow step","Shift sprint / Alt slow","Hold L3 + move","Hold Alt for smaller steps."},
        {"Map and pin","M; Arrows + Enter","X; D-pad + A","Pin in Map, not in Guide. Click also works."},
        {"Walking line","N","LB + X","In play only; follows the active map pin."},
        {"Nearby target focus","Tab / Shift+Tab","LB + A; LB/RB cycle","Click Use, E/Enter/A: selected only. Esc/B."},
        {"Field Guide","F1","Start","First steps, map routes and game help."},
        {"Practice board","P","RB + A","Only with --practice. Progress is not saved."},
    }
}

controls_nav_ascii :: proc(text: cstring, width: int) -> bool {
    s:=string(text)
    if len(s)<1 || len(s)>width do return false
    for ch in s {
        if ch<32 || ch>126 do return false
    }
    return true
}

test_controls_nav :: proc() {
    rows:=controls_nav_rows()
    for row in rows {
        test_require(controls_nav_ascii(row.action,22) && controls_nav_ascii(row.keys,23) &&
            controls_nav_ascii(row.pad,22) && controls_nav_ascii(row.note,45),
            "navigation controls fit their four ASCII columns")
    }
    test_require(string(rows[0].keys)=="WASD / Arrow keys" && string(rows[0].pad)=="Stick / D-pad" &&
        string(rows[1].keys)=="Shift sprint / Alt slow" && string(rows[1].pad)=="Hold L3 + move",
        "navigation guide names movement and hold-to-sprint controls")
    test_require(string(rows[2].keys)=="M; Arrows + Enter" && string(rows[2].pad)=="X; D-pad + A" &&
        strings.contains(string(rows[2].note),"not in Guide"),
        "navigation guide distinguishes opening Map from selecting a pin in its normal view")
    test_require(string(rows[3].keys)=="N" && string(rows[3].pad)=="LB + X" &&
        strings.contains(string(rows[3].note),"active map pin"),
        "walking line toggle is separate from Map and requires an active pin to draw")
    test_require(string(rows[4].keys)=="Tab / Shift+Tab" && string(rows[4].pad)=="LB + A; LB/RB cycle" &&
        strings.contains(string(rows[4].note),"Esc/B."),
        "nearby focus guide names entry, cycling and cancellation")
    test_require(string(rows[5].keys)=="F1" && string(rows[5].pad)=="Start" &&
        string(rows[6].keys)=="P" && string(rows[6].pad)=="RB + A" &&
        strings.contains(string(rows[6].note),"--practice") && strings.contains(string(rows[6].note),"not saved"),
        "Field Guide and the save-isolated Practice board retain separate shortcuts")
}


test_focus_precision_help :: proc() {
    rows:=controls_nav_rows()
    note:=string(rows[4].note)
    box:=focus_art_rect(960,540)
    use_button:=focus_art_button(box,2)
    use:=focus_mouse_command(box,{use_button.x+use_button.width*0.5,use_button.y+use_button.height*0.5})
    outside:=focus_mouse_command(box,{box.x-1,box.y-1})
    test_require(controls_nav_ascii(rows[4].note,45) && strings.contains(note,"Click Use") &&
        strings.contains(note,"E/Enter/A") && strings.contains(note,"selected only") &&
        strings.contains(note,"Esc/B.") && use==.Use && outside==.None,
        "focus help names clickable Use, unchanged key/controller options, and selected-only scope")

    s:=Session{game=new_game()}
    g:=&s.game
    g.player=(plot_pos(0)+plot_pos(1))*0.5
    g.slot=1
    g.plots[3]={crop=.Wheat,growth=1}
    npc_update(g,0)
    accepted:=quest_accept(g,0,0)
    milestone:=quest_milestone(g)
    quest_pin_roadmap(g,milestone.route)
    recorded:=transmute([size_of(Quest_State)]byte)g.quests
    guide:=transmute([size_of(Quest_Guide)]byte)g.guide
    before:=g.plots
    stock:=g.inv
    focus_select(&s,1)
    focus_execute(&s,.Next)
    selected:=s.focus_last==Target{.Plot,1}
    focus_execute(&s,use)
    expected:=before
    expected[1].crop=.Wheat
    stock[.Wheat_Seed]-=1
    point,_,active:=quest_waypoint_target(g)
    test_require(accepted && selected && !s.focus_active && g.plots==expected && g.inv==stock &&
        active && point==plot_pos(3) && g.guide.pin==.Field &&
        transmute([size_of(Quest_State)]byte)g.quests==recorded &&
        transmute([size_of(Quest_Guide)]byte)g.guide==guide,
        "clickable precision Use acts once on the chosen plot without changing quests or the Roadmap route")

    focus_select(&s,-1)
    stale:=s.focus_last==Target{.Plot,1}
    g.player=plot_pos(0)
    nearby:=focus_candidates(g)
    focus_execute(&s,use)
    test_require(stale && nearby.count==1 && nearby.entries[0].target==Target{.Plot,0} &&
        !s.focus_active && g.plots==expected && g.inv==stock &&
        string(g.notice)=="That target is no longer in reach." &&
        transmute([size_of(Quest_State)]byte)g.quests==recorded &&
        transmute([size_of(Quest_Guide)]byte)g.guide==guide,
        "stale precision Use neither falls back to a nearer plot nor changes quests or the active pin")
}
