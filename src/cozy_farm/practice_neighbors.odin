package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

PRACTICE_NEIGHBOR_COMPLETE_EN :: "Sample accepted. Return to Mira if you want to try delivery."
PRACTICE_NEIGHBOR_COMPLETE_VI :: "Đã nhận đơn mẫu. Có thể quay lại gặp Mira để tập giao."
PRACTICE_NEIGHBOR_DELIVERED_EN :: "You delivered the sample. Practice never saves."
PRACTICE_NEIGHBOR_DELIVERED_VI :: "Bạn đã giao đơn mẫu. Bài tập không lưu tiến trình."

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
    // Carry exactly the real sample's goods in this disposable lesson only.
    // Accepting still pays nothing; a fresh action must choose Deliver.
    sample:=g.quests.records[0][0]
    if sample.status==.Offered && sample.item>.None && int(sample.item)<len(g.inv) && sample.qty>0 && sample.qty<=INV_LIMIT {
        g.inv[sample.item]=sample.qty
    }
    return g
}

practice_neighbor_active :: proc(s:^Session)->bool {
    return practice_available(s) && s.practice.active && s.practice.scene==.Neighbors
}

practice_neighbor_panel_copy :: proc(g:^Game)->(cstring,string) {
    sample:=g.quests.records[0][0]
    switch sample.status {
    case .Offered:
        return "Step 2: Accept the sample. You can stop after accepting.",
            "Bước 2: Nhận đơn mẫu. Bạn có thể dừng sau khi nhận."
    case .Complete:
        return fmt.ctprintf("Sample delivered. You earned %d demo coins.",sample.reward),
            fmt.tprintf("Đã giao đơn mẫu. Bạn nhận %d xu trong Demo.",sample.reward)
    case .Expired:
        return "The sample expired. Restart this lesson to try again.",
            "Đơn mẫu đã quá hạn. Mở lại bài tập để thử lại."
    case .Active:
        switch quest_delivery_status(g,sample) {
        case .Ready:
            return fmt.ctprintf("Optional: Deliver %d %s for %d demo coins.",sample.qty,item_name(sample.item),sample.reward),
                fmt.tprintf("Tùy chọn: Giao %d %s để nhận %d xu Demo.",sample.qty,chest_vi_item(sample.item),sample.reward)
        case .Bag_Short:
            need:=sample.qty-g.inv[sample.item]
            return fmt.ctprintf("Optional delivery: bring %d more %s.",need,item_name(sample.item)),
                fmt.tprintf("Muốn giao đơn: mang thêm %d %s.",need,chest_vi_item(sample.item))
        case .Pouch_Full:
            gap:=sample.reward-max(0,Q_COINS_MAX-g.coins)
            return fmt.ctprintf("Optional delivery: make room for %d more coins.",max(0,gap)),
                fmt.tprintf("Muốn giao đơn: chừa chỗ cho thêm %d xu.",max(0,gap))
        case .Expired:
            return "The sample expired. Restart this lesson to try again.",
                "Đơn mẫu đã quá hạn. Mở lại bài tập để thử lại."
        case .Unavailable:
            return "This sample is unavailable. Restart the lesson.",
                "Không thể giao đơn mẫu. Hãy mở lại bài tập."
        }
    case .Empty:
        return "No practice order. Restart this lesson to try again.",
            "Không có đơn mẫu. Mở lại bài tập để thử lại."
    }
    return "Optional hand-in is unavailable.","Không thể tập giao đơn."
}

practice_neighbor_finish :: proc(s:^Session,previous:Panel) {
    g:=&s.game
    if previous!=.NPC || g.panel!=.None || !practice_neighbor_active(s) || s.practice.neighbor_complete {return}
    sample:=g.quests.records[0][0]
    if sample.status!=.Active && sample.status!=.Complete {return}
    s.practice.neighbor_complete=true
    if sample.status==.Complete {
        tell(g,PRACTICE_NEIGHBOR_DELIVERED_VI if g.vi_ui else PRACTICE_NEIGHBOR_DELIVERED_EN)
        return
    }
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
