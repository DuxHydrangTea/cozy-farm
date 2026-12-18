package cozy_farm_runtime

import rl "vendor:raylib"

PRACTICE_NEIGHBOR_COMPLETE_EN :: "Lesson complete. You met Mira and accepted a sample order."
PRACTICE_NEIGHBOR_COMPLETE_VI :: "Xong bài tập: bạn đã gặp Mira và nhận đơn mẫu."

practice_neighbors_setup :: proc()->Game {
    g:=new_game()
    g.demo_mode=true
    g.area=.Town
    g.day=3
    g.clock=0
    g.player=npc_position(&g,0)+{0,32}
    g.inv[.Wheat]=0
    // Use a real offer and valid old records so the daily refresh does
    // not present additional available buttons during the short rehearsal.
    for npc in 0..<len(g.quests.records) {
        for slot in 0..<len(g.quests.records[npc]) {
            q:=quest_offer(&g,npc,slot)
            if npc!=0 || slot!=0 {q.status,q.offer_day,q.deadline,q.closed_day=.Expired,1,2,g.day}
            g.quests.records[npc][slot]=q
        }
    }
    return g
}

practice_neighbor_active :: proc(s:^Session)->bool {
    return practice_available(s) && s.practice.active && s.practice.scene==.Neighbors
}

practice_neighbor_panel_copy :: proc(g:^Game)->(cstring,string) {
    if g.quests.records[0][0].status==.Offered {
        return "Step 2: Accept this sample order. You do not need to deliver it.",
            "Bước 2: Nhận đơn mẫu này. Bạn không cần giao hàng."
    }
    return "Step 3: Close this panel to return to the plaza.","Bước 3: Đóng bảng để quay về quảng trường."
}

practice_neighbor_finish :: proc(s:^Session,previous:Panel) {
    g:=&s.game
    if previous!=.NPC || g.panel!=.None || !practice_neighbor_active(s) || s.practice.neighbor_complete {return}
    if g.quests.records[0][0].status!=.Active {return}
    s.practice.neighbor_complete=true
    tell(g,PRACTICE_NEIGHBOR_COMPLETE_VI if g.vi_ui else PRACTICE_NEIGHBOR_COMPLETE_EN)
}

practice_art_chat :: proc(x,y,s:f32,ink,accent:rl.Color) {
    art_round(x-0.28*s,y-0.20*s,0.56*s,0.34*s,0.28,ink)
    art_round(x-0.23*s,y-0.155*s,0.46*s,0.24*s,0.28,accent)
    rl.DrawTriangle({x-0.22*s,y+0.11*s},{x-0.20*s,y+0.24*s},{x-0.06*s,y+0.11*s},ink)
    for i in -1..=1 {art_dot(x+f32(i)*0.11*s,y-0.035*s,0.030*s,ink)}
}

test_practice_neighbors :: proc() {
    fresh:=practice_neighbors_setup()
    target:=target_at(&fresh,fresh.player)
    g:=fresh
    npc_update(&g,0)
    offers:=0
    for board in g.quests.records {
        for q in board {if q.status==.Offered {offers+=1}}
    }
    test_require(fresh.demo_mode && fresh.area==.Town && quest_validate(&fresh) &&
        target==Target{.NPC,0} && offers==1 && g.quests.records==fresh.quests.records,
        "neighbor practice begins next to Mira with exactly one real eligible offer")
    s:=Session{game=fresh,practice_enabled=true,practice={active=true,scene=.Neighbors}}
    practice_neighbor_finish(&s,.NPC)
    test_require(!s.practice.neighbor_complete,"leaving before accepting does not finish the neighbor practice")
    npc_open(&s.game,0)
    quest_action(&s.game,0,s.game.guide.quest_slot)
    test_require(s.game.quests.records[0][0].status==.Active &&
        s.game.inv==fresh.inv && s.game.coins==fresh.coins,
        "neighbor practice acceptance is the real quest action and does not give payment")
    quest_close_panel(&s.game)
    practice_neighbor_finish(&s,.NPC)
    test_require(s.practice.neighbor_complete && s.game.notice==PRACTICE_NEIGHBOR_COMPLETE_EN &&
        s.game.save_profile=="" && s.game.save_token=={},
        "leaving the conversation completes only the disposable lesson")
    practice_launch(&s,.Neighbors)
    test_require(s.game.quests.records==fresh.quests.records && !s.practice.neighbor_complete &&
        s.game.player==fresh.player,"restarting the lesson restores the single offered request")
}
