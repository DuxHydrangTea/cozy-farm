package cozy_farm_runtime

import rl "vendor:raylib"

// Frame the roof, name board and counter rather than the interaction point below.
TOWN_PHOTO_STALL_OFFSET :: rl.Vector2{0,-40}

photo_town_anchors :: proc(g:^Game) -> [4]Photo_Anchor {
    plaza:=Photo_Anchor{FOUNTAIN_POS,"Fountain Plaza"}
    neighbor:=Photo_Anchor{STALL_POS[0]+TOWN_PHOTO_STALL_OFFSET,"Seed Shop"}
    if g!=nil && g.area==.Town {
        if festival_active(g) {
            // Frame the two actual fair participants rather than the bulletin's interaction point.
            plaza={(npc_position(g,0)+npc_position(g,1))*0.5,"Festival guests"}
        }
        if _,valid:=favor_track_record(g);valid {
            index:=g.guide.favor.npc
            people:=QUEST_NPCS
            neighbor={npc_position(g,index),people[index].name}
        }
    }
    return {
        plaza,
        {STALL_POS[3]+TOWN_PHOTO_STALL_OFFSET,"Harvest Market"},
        neighbor,
        {STALL_POS[4]+TOWN_PHOTO_STALL_OFFSET,"Recipe Stall"},
    }
}

test_photo_town_anchors :: proc() {
    g:=new_game()
    g.area=.Town
    g.player=TOWN_START
    before:=g
    anchors:=photo_town_anchors(&g)
    test_require(anchors[0].target==FOUNTAIN_POS &&
        anchors[1].target==STALL_POS[3]+TOWN_PHOTO_STALL_OFFSET &&
        anchors[2].target==STALL_POS[0]+TOWN_PHOTO_STALL_OFFSET &&
        anchors[3].target==STALL_POS[4]+TOWN_PHOTO_STALL_OFFSET,
        "Town photo anchors are centered on four real rendered landmarks")
    within,separated,compact:=true,true,true
    for a,i in anchors {
        if a.target.x<36 || a.target.x>WORLD_W-36 || a.target.y<36 || a.target.y>WORLD_H-36 { within=false }
        name:=string(a.label)
        if len(name)<1 || len(name)>16 { compact=false }
        for j in 0..<i {
            d:=a.target-anchors[j].target
            if d.x*d.x+d.y*d.y<150*150 || name==string(anchors[j].label) { separated=false }
        }
    }
    test_require(within && separated && compact,"Town composition targets are in bounds, distinct and compactly labeled")
    test_require(g.area==before.area && g.player==before.player && g.day==before.day &&
        g.clock==before.clock && g.coins==before.coins && g.inv==before.inv && g.save_token==before.save_token,
        "Town photo anchors never change player or saved state")
    g.day=3*DAYS_PER_SEASON+1
    winter:=photo_town_anchors(&g)
    test_require(winter==anchors,"Town landmarks remain stable when season decoration changes")
}

