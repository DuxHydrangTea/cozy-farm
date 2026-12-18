package cozy_farm_runtime

FOCUS_TOWN_GATE_RADIUS :: f32(85)
FOCUS_TOWN_STALL_RADIUS :: f32(87)

focus_town_candidates :: proc(g:^Game) -> (list:Focus_List) {
    if g.area!=.Town { return }
    // Keep the normal interaction tie order: gate, stall indices, then NPC indices.
    focus_add(&list,g,{.Gate,0},GATE_TOWN,FOCUS_TOWN_GATE_RADIUS)
    for point,i in STALL_POS {
        focus_add(&list,g,{.Stall,i},point,FOCUS_TOWN_STALL_RADIUS)
    }
    for _,i in QUEST_NPCS {
        point:=npc_position(g,i)
        // The regular talk finder is strict at Q_RADIUS, unlike fixed objects.
        if distance_sq(g.player,point)<Q_RADIUS*Q_RADIUS {
            focus_add(&list,g,{.NPC,i},point,Q_RADIUS)
        }
    }
    focus_add(&list,g,{.Festival_Board,0},FESTIVAL_PLAZA_POINT,FESTIVAL_BULLETIN_REACH)
    return
}

test_focus_town_static :: proc() {
    g:=new_game()
    g.player=GATE_TOWN
    test_require(focus_town_candidates(&g).count==0,"Town focus never lists Town positions while in Farm")
    g.area=.Town
    g.player=GATE_TOWN+{85,0}
    list:=focus_town_candidates(&g)
    gate:=list.count==1 && list.entries[0].target==Target{.Gate,0} &&
        list.entries[0].point==GATE_TOWN && list.entries[0].distance_sq==85*85
    g.player.x+=0.25
    test_require(gate && focus_town_candidates(&g).count==0,"Town focus preserves the inclusive 85-pixel gate radius")
    marks_ok,boundaries_ok:=true,true
    for point,i in STALL_POS {
        g.player=point+{0,87}
        list=focus_town_candidates(&g)
        t:=Target{.Stall,i}
        if list.count!=1 || list.entries[0].target!=t || list.entries[0].point!=point ||
            list.entries[0].distance_sq!=87*87 || target_at(&g,g.player)!=t {
            marks_ok=false
        }
        g.player.y+=0.25
        after:=focus_town_candidates(&g)
        for j in 0..<after.count {
            if after.entries[j].target==t { boundaries_ok=false }
        }
    }
    test_require(marks_ok && boundaries_ok,"Town focus lists all five real stall indices through exactly the normal 87-pixel reach")
}

test_focus_town_talk :: proc() {
    g:=new_game()
    g.area=.Town
    g.clock=0
    p:=npc_position(&g,0)
    g.player=p+{0,Q_RADIUS}
    miss:=focus_town_candidates(&g)
    g.player=p+{0,Q_RADIUS-0.5}
    hit:=focus_town_candidates(&g)
    test_require(miss.count==0 && npc_nearest_point(&g,p+{0,Q_RADIUS},Q_RADIUS)==-1 &&
        hit.count==1 && hit.entries[0].target==Target{.NPC,0} && npc_nearest(&g)==0,
        "Town focus shares the exact strict normal talk reach, not pointer reach")
    g.clock=12
    g.player=npc_position(&g,1)
    before:=g
    moved:=focus_town_candidates(&g)
    test_require(moved.count==1 && moved.entries[0].target==Target{.NPC,1} &&
        moved.entries[0].point==npc_position(&g,1) && moved.entries[0].distance_sq==0,
        "Town focus uses each moving NPC's current point and correct dialogue index")
    test_require(g.player==before.player && g.clock==before.clock && g.panel==before.panel &&
        g.npc_selected==before.npc_selected && g.coins==before.coins && g.inv==before.inv &&
        g.stash==before.stash && g.order_claim_day==before.order_claim_day,
        "Town Focus preview never walks, opens dialogue, buys, sells or hands over goods")
}

test_focus_town :: proc() {
    test_focus_town_static()
    test_focus_town_talk()
}

