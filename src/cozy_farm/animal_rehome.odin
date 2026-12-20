package cozy_farm_runtime

import "core:fmt"

Rehome_Status :: enum {Invalid, Not_Near, Product_Ready, Paid_Ration, Partial_Product, Eligible, Stale, Done}
Rehome_Roster :: struct {slots:[20]int,count:int}
Rehome_Intent :: struct {
    armed:bool,
    slot:int,
    species:Beast,
    identity:u64,
    observed:Animal,
}

animal_rehome_roster :: proc(g:^Game,species:Beast)->(roster:Rehome_Roster) {
    if g==nil || !care_beast_valid(species) {return}
    for a,i in g.animals {
        if a.kind!=species {continue}
        roster.slots[roster.count]=i
        roster.count+=1
    }
    return
}

animal_rehome_near :: proc(g:^Game,species:Beast)->bool {
    if g==nil || g.area!=.Farm || !care_beast_valid(species) {return false}
    // Same interaction reach as an ordinary local pen action.
    return distance_sq(g.player,pen_pos(species))<=90*90
}

animal_rehome_status :: proc(g:^Game,species:Beast,slot:int)->Rehome_Status {
    if g==nil || !care_beast_valid(species) || g.level<beast_unlock(species) ||
        slot<0 || slot>=len(g.animals) || g.animals[slot].kind!=species {return .Invalid}
    a:=g.animals[slot]
    if a.progress>=1 {return .Product_Ready}
    if animal_ration_pending(a) {return .Paid_Ration}
    if a.feed!=0 || a.progress!=0 {return .Partial_Product}
    if !animal_rehome_near(g,species) {return .Not_Near}
    return .Eligible
}

animal_rehome_preview :: proc(g:^Game,species:Beast,slot:int)->(token:Rehome_Intent,status:Rehome_Status) {
    status=animal_rehome_status(g,species,slot)
    if status==.Eligible {
        token={true,slot,species,g.animal_roster_revision,g.animals[slot]}
    }
    return
}

// Keep the painted review and the committing action on the same validation.
animal_rehome_review_status :: proc(g:^Game,consent:Rehome_Intent)->Rehome_Status {
    if !consent.armed {return .Invalid}
    if g==nil || consent.slot<0 || consent.slot>=len(g.animals) ||
        g.animal_roster_revision!=consent.identity || g.animals[consent.slot].kind!=consent.species {return .Stale}
    status:=animal_rehome_status(g,consent.species,consent.slot)
    if status!=.Eligible {return status}
    return .Eligible if g.animals[consent.slot]==consent.observed else .Stale
}

animal_rehome_confirm :: proc(g:^Game,token:^Rehome_Intent)->Rehome_Status {
    if token==nil || !token.armed {return .Invalid}
    consent:=token^
    token^={} // Clearing before validation prevents confirming the same preview twice.
    status:=animal_rehome_review_status(g,consent)
    if status!=.Eligible {return status}
    g.animals[consent.slot]={}
    g.animal_roster_revision+=1
    return .Done
}

// Pure warning only: buying the final slot stays permitted, at the same price.
animal_last_slot_missing :: proc(g:^Game,planned:Beast)->Beast {
    if g==nil || !care_beast_valid(planned) || beast_count(g,.None)!=1 {return .None}
    // Bees unlock after the first four pens can already fill all twenty slots.
    if planned!=.Bee && beast_count(g,.Bee)==0 {return .Bee}
    for b in Beast {
        if b!=.None && b!=planned && beast_count(g,b)==0 {return b}
    }
    return .None
}

animal_last_slot_copy :: proc(missing:Beast,vi,receipt:bool)->string {
    if !care_beast_valid(missing) {return ""}
    if vi {
        name:=care_beast_vi(missing)
        return fmt.tprintf("Đã mua. Hết chỗ cho %s; có thể tìm nhà mới cho một con.",name) if receipt else
            fmt.tprintf("Chỗ cuối: sẽ không còn chỗ cho %s.",name)
    }
    return fmt.tprintf("Bought. Farm full: no room for %s. See Rehome in Animal Care.",beast_name(missing)) if receipt else
        fmt.tprintf("Last space: no room left for %s.",beast_name(missing))
}
