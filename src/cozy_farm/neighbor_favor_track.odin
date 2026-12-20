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
    return q,q.offer_day==ref.offer_day && q.item==ref.item && favor_track_trackable(g,q)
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

// A shortage is still a valid request; an expired or malformed one is not.
favor_track_trackable :: proc(g:^Game,q:Quest_Record)->bool {
    status:=quest_delivery_status(g,q)
    return status==.Ready || status==.Pouch_Full || status==.Bag_Short
}

favor_track_can_choose :: proc(g:^Game,npc,slot:int)->bool {
    if npc<0 || npc>=len(g.quests.records) || slot<0 || slot>=len(g.quests.records[npc]) {return false}
    q:=g.quests.records[npc][slot]
    return favor_track_trackable(g,q)
}

favor_track_toggle :: proc(g:^Game,npc,slot:int) {
    if g.panel!=.NPC || npc!=g.npc_selected || g.guide.show_neighbor_story || !favor_track_can_choose(g,npc,slot) {return}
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
        en:=fmt.ctprintf("%s #%d","Untrack" if picked else "Track",slot+1)
        vi:=fmt.tprintf("%s %d","Bỏ theo dõi" if picked else "Theo dõi",slot+1)
        map_button(g,favor_track_rect(r,slot),en,vi,favor_track_can_choose(g,npc,slot))
    }
    key:="RB" if pad_hint_ready() else "P"
    locale_ui_text(g.vi_ui,fmt.ctprintf("%s: track / untrack selection",key),fmt.tprintf("%s: theo / bỏ theo dõi",key),
        i32(r.x)+24,i32(r.y)+374,14,Q_MUTED)
}

// Read-only route guidance. Chest contents are at the farmhouse, not carried
// at the neighbor; a full pouch blocks payment even with a complete bag.
favor_track_copy :: proc(g:^Game,_:cstring,q:Quest_Record)->(cstring,string) {
    if g==nil || g.guide.favor.npc<0 || g.guide.favor.npc>=len(QUEST_NPCS) ||
        !favor_track_trackable(g,q) {return "Order unavailable","Không thể giao đơn này"}
    people:=QUEST_NPCS
    who:=string(people[g.guide.favor.npc].name)
    due:=quest_playable_deadline(q)
    due_en:=fmt.tprintf("Day %d",due)
    when_vi:=fmt.tprintf("Ngày %d",due)
    if due==g.day {due_en,when_vi="Today","Hôm nay"}
    status:=quest_delivery_status(g,q)
    if status==.Pouch_Full {
        space:=q.reward-(Q_COINS_MAX-g.coins)
        return fmt.ctprintf("%s | %s: free %d coin space",who,due_en,space),
            fmt.tprintf("%s | %s: cần chỗ cho %d vàng",who,when_vi,space)
    }
    if status==.Ready {
        if g.area==.Farm {
            return fmt.ctprintf("%s | %s: ready, via east gate",who,due_en),
                fmt.tprintf("%s | %s: đủ đồ, qua cổng đông",who,when_vi)
        }
        return fmt.ctprintf("%s | %s: ready to deliver",who,due_en),
            fmt.tprintf("%s | %s: có thể giao",who,when_vi)
    }
    missing:=q.qty-g.inv[q.item]
    name,name_vi:=string(item_name(q.item)),chest_vi_item(q.item)
    in_chest:=clamp(g.stash[q.item],0,missing)
    if in_chest==missing {
        return fmt.ctprintf("%s | %s: collect %d %s from farm chest",who,due_en,missing,name),
            fmt.tprintf("%s | %s: lấy %d %s ở rương nhà",who,when_vi,missing,name_vi)
    }
    if in_chest>0 {
        return fmt.ctprintf("%s | %s: %s x%d short (%d in chest)",who,due_en,name,missing,in_chest),
            fmt.tprintf("%s | %s: thiếu %d %s (%d ở rương)",who,when_vi,missing,name_vi,in_chest)
    }
    return fmt.ctprintf("%s | %s: need %d %s",who,due_en,missing,name),
        fmt.tprintf("%s | %s: thiếu %d %s",who,when_vi,missing,name_vi)
}

test_favor_track :: proc() {
    test_neighbor_favor_guidance()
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

test_neighbor_favor_guidance :: proc() {
    g:=new_game();g.area=.Town;g.day=8
    q:=Quest_Record{status=.Active,item=.Wheat,qty=4,reward=60,offer_day=7,deadline=8}
    g.quests.records[0][0]=q
    npc_open(&g,0);favor_track_toggle(&g,0,0)
    g.inv[q.item]=2;g.stash[q.item]=1
    before:=g
    en,vi,active:=map_route_copy(&g)
    test_require(active && string(en)=="Mira | Today: Wheat x2 short (1 in chest)" &&
        vi=="Mira | Hôm nay: thiếu 2 Lúa mì (1 ở rương)" && g==before,
        "tracked neighbor lists due-today partial chest coverage without counting it as carried")
    g.stash[q.item]=9
    en,vi,active=map_route_copy(&g)
    test_require(active && string(en)=="Mira | Today: collect 2 Wheat from farm chest" &&
        vi=="Mira | Hôm nay: lấy 2 Lúa mì ở rương nhà",
        "town map points back to the real farmhouse chest for just the missing quantity")
    g.inv[q.item]=4;g.area=.Farm
    en,vi,active=map_route_copy(&g)
    test_require(active && string(en)=="Mira | Today: ready, via east gate" &&
        vi=="Mira | Hôm nay: đủ đồ, qua cổng đông","carried farm delivery points to the east gate without zero-missing text")
    g.coins=Q_COINS_MAX-q.reward+1
    en,vi,active=map_route_copy(&g)
    test_require(active && string(en)=="Mira | Today: free 1 coin space" &&
        vi=="Mira | Hôm nay: cần chỗ cho 1 vàng","full pouch takes priority over travel and positive delivery copy")
    g.area=.Town;g.coins-=1
    en,vi,active=map_route_copy(&g)
    test_require(active && string(en)=="Mira | Today: ready to deliver" && vi=="Mira | Hôm nay: có thể giao",
        "exact payout capacity switches the tracked neighbor to ready")
    g.day-=1;g.stash[q.item]=0;g.inv[q.item]=1
    en,vi,active=map_route_copy(&g)
    test_require(active && string(en)=="Mira | Day 8: need 3 Wheat" && vi=="Mira | Ngày 8: thiếu 3 Lúa mì",
        "future deadlines show the actual day with the exact unsupported bag shortage")
    g.quests.records[1][0]=q
    before=g;favor_track_toggle(&g,1,0)
    test_require(g==before,"a stale neighbor selection cannot steal the active conversation pin")
    g.quests.records[0][0].qty=0
    favor_track_sync(&g)
    test_require(!g.guide.favor.set && g.guide.pin==.None && !favor_track_can_choose(&g,0,0),
        "malformed tracked terms remove the unavailable route without indexing an invalid item")
}
