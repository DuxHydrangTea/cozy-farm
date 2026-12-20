package cozy_farm_runtime

import rl "vendor:raylib"

Field_Prep_Pickup_Status :: enum {
    Unavailable, Remote, Blocked, Nothing, Ready, Reviewed, Stale, Done,
}

// Ready is the only quotable state. All amounts are positive prepared inputs
// from the retained checklist; remaining shopping is not part of this pickup.
Field_Prep_Pickup_Plan :: struct {
    status:Field_Prep_Pickup_Status,
    phase:Field_Prep_Phase,
    amounts:[Item]int,
    total,kinds:int,
    // Witness the exact checklist and its relevant stocks, not unrelated items.
    bag_before,chest_before:[Item]int,
    day,prep_day,level:int,
    player:rl.Vector2,
    save_token:Progress_Stamp,
    save_profile:string,
    checklist:Field_Draft_Snapshot,
    done_plain,done_amended:[Crop]int,
}

Field_Prep_Pickup_Review :: struct {
    plan:Field_Prep_Pickup_Plan,
    wait_release:bool, // Owned by the panel's input path.
}

@(private) field_prep_pickup_line :: proc(g:^Game,p:^Field_Prep_Pickup_Plan,item:Item,want:int)->bool {
    if !storage_valid_item(item) || want<0 ||
        g.inv[item]<0 || g.inv[item]>INV_LIMIT ||
        g.stash[item]<0 || g.stash[item]>STASH_ITEM_LIMIT {return false}
    p.bag_before[item],p.chest_before[item]=g.inv[item],g.stash[item]
    if want==0 {return true}
    if p.amounts[item]!=0 || storage_transfer_limit(g,item,false)<want {return false}
    p.amounts[item]=want
    p.total+=want
    p.kinds+=1
    return true
}

field_prep_pickup_plan :: proc(s:^Session)->(plan:Field_Prep_Pickup_Plan) {
    if s==nil {return}
    g,p:=&s.game,&s.field_prep
    // Calendar/Seeds entries remain read-only even at coincident coordinates.
    if g.panel!=.Field_Prep || p.back!=.Chest || !p.kept || s.chest_review.armed {return}
    if !farm_chest_near(g) {return {status=.Remote}}
    v:=field_prep_copy_view(g,p)
    if v.phase!=.Today {return {phase=v.phase}}
    if v.blocked {return {status=.Blocked,phase=v.phase}}
    plan.phase=v.phase
    for crop in Crop {
        if crop==.None || v.rows[crop].left<=0 {continue}
        if !field_prep_pickup_line(g,&plan,crop_seed(crop),v.rows[crop].fetch) {
            return {status=.Blocked,phase=v.phase}
        }
    }
    if v.fertilizer>0 && !field_prep_pickup_line(g,&plan,.Fertilizer,v.fert_fetch) {
        return {status=.Blocked,phase=v.phase}
    }
    if plan.total==0 {return {status=.Nothing,phase=v.phase}}
    plan.status=.Ready
    plan.day,plan.prep_day,plan.level=g.day,p.day,g.level
    plan.player,plan.save_token,plan.save_profile=g.player,g.save_token,g.save_profile
    plan.checklist,plan.done_plain,plan.done_amended=p.plan,p.done_plain,p.done_amended
    return
}

field_prep_pickup_begin :: proc(s:^Session)->Field_Prep_Pickup_Status {
    if s==nil {return .Unavailable}
    // A second review press must neither replace an old quote nor commit it.
    if s.field_prep.pickup.plan.status==.Ready {return .Reviewed}
    plan:=field_prep_pickup_plan(s)
    if plan.status!=.Ready {return plan.status}
    s.field_prep.pickup={plan=plan,wait_release=true}
    return .Reviewed
}

field_prep_pickup_cancel :: proc(s:^Session) {
    if s!=nil {s.field_prep.pickup={}}
}

field_prep_pickup_confirm :: proc(s:^Session)->Field_Prep_Pickup_Status {
    if s==nil || s.field_prep.pickup.plan.status!=.Ready {return .Unavailable}
    quote:=s.field_prep.pickup.plan
    now:=field_prep_pickup_plan(s)
    if now!=quote {field_prep_pickup_cancel(s);return .Stale}
    if s.field_prep.pickup.wait_release {return .Reviewed}
    field_prep_pickup_cancel(s)
    // Ordinary chest transfers recheck exact stack room and reach. Stage every
    // line on a copy; no game field changes if even one cannot transfer.
    next:=s.game
    for item in Item {
        n:=quote.amounts[item]
        if n>0 && !storage_transfer(&next,item,n,false) {return .Stale}
    }
    s.game.inv,s.game.stash=next.inv,next.stash
    return .Done
}
