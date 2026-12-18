package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

// Identifies one accepted offer, not merely the same re-used board slot.
Favor_Track :: struct {set:bool,npc,slot,offer_day:int,item:Item}
favor_track_waypoint :: proc(npc:int)->Quest_Waypoint {return .Mira if npc==0 else .Theo}

favor_track_record :: proc(g:^Game)->(q:Quest_Record,ok:bool) {
    ref:=g.guide.favor
    if !ref.set || ref.npc<0 || ref.npc>=len(g.quests.records) ||
        ref.slot<0 || ref.slot>=len(g.quests.records[ref.npc]) ||
        g.guide.pin!=favor_track_waypoint(ref.npc) || g.guide.roadmap_pin.pin!=.None {return}
    q=g.quests.records[ref.npc][ref.slot]
    return q,q.status==.Active && q.offer_day==ref.offer_day && q.item==ref.item &&
        quest_playable_deadline(q)>=g.day
}

favor_track_clear :: proc(g:^Game,clear_pin:bool) {
    ref:=g.guide.favor
    if clear_pin && ref.set && g.guide.pin==favor_track_waypoint(ref.npc) &&
        g.guide.roadmap_pin.pin==.None && !town_stroll_active(g) {
        g.guide.pin=.None
    }
    g.guide.favor={}
}

favor_track_sync :: proc(g:^Game) {
    if !g.guide.favor.set {return}
    _,ok:=favor_track_record(g)
    if !ok {favor_track_clear(g,true)}
}

favor_track_can_choose :: proc(g:^Game,npc,slot:int)->bool {
    if npc<0 || npc>=len(g.quests.records) || slot<0 || slot>=len(g.quests.records[npc]) {return false}
    q:=g.quests.records[npc][slot]
    return q.status==.Active && quest_playable_deadline(q)>=g.day
}

favor_track_toggle :: proc(g:^Game,npc,slot:int) {
    if g.panel!=.NPC || g.guide.show_neighbor_story || !favor_track_can_choose(g,npc,slot) {return}
    ref:=g.guide.favor
    _,existing:=favor_track_record(g)
    if existing && ref.npc==npc && ref.slot==slot {favor_track_clear(g,true);return}
    town_stroll_cancel(g)
    q:=g.quests.records[npc][slot]
    g.guide.favor={true,npc,slot,q.offer_day,q.item}
    g.guide.pin,g.guide.roadmap_pin=favor_track_waypoint(npc),{}
}

favor_track_rect :: proc(r:rl.Rectangle,slot:int)->rl.Rectangle {
    return {r.x+r.width-275+126*f32(slot),r.y+371,119,28}
}

favor_track_draw :: proc(g:^Game,r:rl.Rectangle,npc:int) {
    ref:=g.guide.favor
    _,active:=favor_track_record(g)
    for slot in 0..<len(g.quests.records[npc]) {
        picked:=active && ref.npc==npc && ref.slot==slot
        en:=fmt.ctprintf("%d: %s",slot+1,"Untrack" if picked else "Track")
        vi:=fmt.tprintf("%d: %s",slot+1,"Bỏ theo dõi" if picked else "Theo dõi")
        map_button(g,favor_track_rect(r,slot),en,vi,favor_track_can_choose(g,npc,slot))
    }
    locale_ui_text(g.vi_ui,"P / RB: track selected order","P / RB: theo dõi đơn đã chọn",
        i32(r.x)+24,i32(r.y)+374,14,Q_MUTED)
}

favor_track_copy :: proc(g:^Game,leg:cstring,q:Quest_Record)->(cstring,string) {
    people:=QUEST_NPCS
    owner:=string(people[g.guide.favor.npc].name)
    missing:=max(0,q.qty-g.inv[q.item])
    if g.area==.Farm {
        return fmt.ctprintf("%s: %d missing | East gate",owner,missing),
            fmt.tprintf("%s: thiếu %d | Cổng đông",owner,missing)
    }
    if missing==0 {
        return fmt.ctprintf("%s: %d/%d in bag",string(leg),q.qty,q.qty),
            fmt.tprintf("%s: %d/%d trong túi",owner,q.qty,q.qty)
    }
    return fmt.ctprintf("%s: need %d %s",owner,missing,string(item_name(q.item))),
        fmt.tprintf("%s: thiếu %d %s",owner,missing,chest_vi_item(q.item))
}

test_favor_track :: proc() {
    g:=new_game();g.area=.Town;g.day=2
    npc_update(&g,0)
    _=quest_accept(&g,0,0);_=quest_accept(&g,0,1)
    npc_open(&g,0)
    r:=rl.Rectangle{100,80,760,440}
    before:=g.quests
    g.guide.quest_slot=0
    quest_conversation_input(&g,r,false,true,false,{},false,true)
    q,a:=favor_track_record(&g)
    test_require(a && g.guide.favor.slot==0 && q==before.records[0][0] && g.quests==before,
        "tracking interrupts overlapping confirm without delivering or accepting")
    button:=favor_track_rect(r,1)
    quest_conversation_input(&g,r,false,false,true,{button.x+7,button.y+7})
    q,a=favor_track_record(&g)
    test_require(a && g.guide.favor.slot==1 && q==before.records[0][1],"favor tracker distinguishes both rows from one neighbor")
    g.area=.Farm
    dest,_,route:=quest_waypoint_target(&g)
    test_require(route && dest==GATE_FARM,"favor tracker uses the same cross-area route as a normal neighbor pin")
    g.area=.Town;g.clock=27
    dest,_,route=quest_waypoint_target(&g)
    test_require(route && dest==npc_position(&g,0),"favor tracker follows the actual moving neighbor")
    g.quests.records[0][1].offer_day+=1
    favor_track_sync(&g)
    test_require(!g.guide.favor.set && g.guide.pin==.None,"a reused favor slot cannot inherit tracking")
    favor_track_toggle(&g,0,0)
    quest_pin_roadmap(&g,{pin=.Mira})
    favor_track_sync(&g)
    test_require(!g.guide.favor.set && g.guide.pin==.Mira,"another pin to the same neighbor supersedes the tracked order")
    favor_track_toggle(&g,0,1)
    town_stroll_toggle(&g)
    test_require(!g.guide.favor.set && g.guide.pin==.Town_Gate,"Town stroll takes ownership instead of competing with a favor")
    town_stroll_cancel(&g)
    favor_track_toggle(&g,0,0)
    g.inv[before.records[0][0].item]=before.records[0][0].qty
    quest_action(&g,0,0)
    test_require(g.quests.records[0][0].status==.Complete && !g.guide.favor.set,
        "successful real delivery clears tracking with no extra transaction")
}
