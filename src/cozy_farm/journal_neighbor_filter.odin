package cozy_farm_runtime

import rl "vendor:raylib"

Journal_Neighbor :: enum u8 {All,Mira,Theo}

journal_neighbor_matches :: proc(scope:Journal_Neighbor,e:Journal_Event)->bool {
    if scope==.All {return true}
    #partial switch e.kind {
    case .Quest_Accepted,.Quest_Delivered,.Quest_Expired: return e.neighbor==int(scope)-1
    }
    return false
}

journal_neighbor_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+253,r.y+21,172,31}
}

journal_neighbor_rotate :: proc(log:^Journey_Log,intended:bool)->bool {
    if log.filter!=.Quest || !intended {return false}
    log.neighbor_scope=Journal_Neighbor((int(log.neighbor_scope)+1)%len(Journal_Neighbor))
    log.offset=0
    return true
}

journal_neighbor_label :: proc(scope:Journal_Neighbor,pad:bool)->(cstring,string) {
    switch scope {
    case .All: return "L3: All neighbors" if pad else "R: All neighbors","L3: Mọi hàng xóm" if pad else "R: Mọi hàng xóm"
    case .Mira: return "L3: Mira" if pad else "R: Mira","L3: Mira" if pad else "R: Mira"
    case .Theo: return "L3: Theo" if pad else "R: Theo","L3: Theo" if pad else "R: Theo"
    }
    return "Neighbors","Hàng xóm"
}

test_journal_neighbors :: proc() {
    log:=Journey_Log{filter=.Quest,offset=4}
    log_entry(&log,{kind=.Quest_Accepted,source=.Quest,neighbor=0,day=1})
    log_entry(&log,{kind=.Quest_Delivered,source=.Quest,neighbor=1,day=2})
    log_entry(&log,{kind=.Courier_Delivered,source=.Quest,neighbor=0,day=2})
    log_entry(&log,{kind=.Quest_Expired,source=.Quest,neighbor=0,day=3})
    log_entry(&log,{kind=.Gate,source=.Travel,day=3})
    a,n:=log_visible(&log)
    test_require(n==4 && a[1].kind==.Courier_Delivered,
        "all Quest entries still show Courier and both neighbors together")
    _=journal_neighbor_rotate(&log,true)
    a,n=log_visible(&log)
    test_require(log.neighbor_scope==.Mira && log.offset==0 && n==2 &&
        a[0].kind==.Quest_Expired && a[1].kind==.Quest_Accepted,
        "Mira scope includes lifecycle entries newest first, not the Courier's default index")
    _=journal_neighbor_rotate(&log,true)
    a,n=log_visible(&log)
    test_require(log.neighbor_scope==.Theo && n==1 && a[0].kind==.Quest_Delivered,
        "Theo scope returns only the real second neighbor")
    journey_select_filter(&log,.Travel)
    a,n=log_visible(&log)
    test_require(!journal_neighbor_rotate(&log,true) && log.neighbor_scope==.Theo &&
        n==1 && a[0].kind==.Gate,"neighbor controls do not change other ledger tabs")
    journey_select_filter(&log,.Quest)
    _=journal_neighbor_rotate(&log,true)
    _,n=log_visible(&log)
    r:=rl.Rectangle{156,59,648,482}
    b:=journal_neighbor_rect(r)
    _,vi:=journal_neighbor_label(.All,true)
    test_require(n==4 && log.neighbor_scope==.All && b.x+b.width+6<journal_summary_chip(r).x &&
        vi_supported(vi) && vi_width(vi,14)<=160,
        "neighbor cycling wraps and the compact bilingual toggle keeps Summary reachable")
}
