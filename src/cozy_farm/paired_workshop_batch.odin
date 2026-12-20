package cozy_farm_runtime

import rl "vendor:raylib"

PAIRED_BATCH_MAX :: 5

Paired_Batch_Status :: enum {
    Not_Chosen, Remote, Locked, Invalid_Count, Short, No_Room, Ready, Reviewed, Stale, Done,
}

Paired_Batch_Quote :: struct {
    status:Paired_Batch_Status,
    outputs:[2]Item,
    counts,recipes:[2]int,
    needs,produces,shortages,overflow:[Item]int,
    // Witness only related bag stocks plus the actual workshop context.
    bag_before:[Item]int,
    level,day:int,
    at:rl.Vector2,
    save_profile:string,
    save_token:Progress_Stamp,
}

Paired_Batch_Review :: struct {
    quote:Paired_Batch_Quote,
    wait_release:bool,
}

paired_batch_quote :: proc(g:^Game,first,second,first_count,second_count:int)->(q:Paired_Batch_Quote) {
    if g==nil || first<0 || second<0 || first>=len(TRADE_RECIPES) ||
        second>=len(TRADE_RECIPES) || first==second {return}
    if g.panel!=.Processor || !near_compost(g) {return {status=.Remote}}
    if first_count<1 || second_count<1 || first_count>PAIRED_BATCH_MAX ||
        second_count>PAIRED_BATCH_MAX {return {status=.Invalid_Count}}
    q.counts,q.recipes={first_count,second_count},{first,second}
    for recipe_index,i in q.recipes {
        recipe:=TRADE_RECIPES[recipe_index]
        if g.level<recipe.level {return {status=.Locked}}
        output:=recipe.output
        if output<=.None || int(output)>=len(g.inv) || q.produces[output]!=0 {return {}}
        count:=q.counts[i]
        q.outputs[i],q.produces[output]=output,count
        has_inputs:=false
        for m in recipe.materials {
            if m.item==.None {
                if m.count!=0 {return {}}
                continue
            }
            if m.item<.None || int(m.item)>=len(g.inv) || m.count<1 || m.count>INV_LIMIT {return {}}
            q.needs[m.item]+=m.count*count
            has_inputs=true
        }
        if !has_inputs {return {}}
    }
    short,full:=false,false
    for item in Item {
        use,add:=q.needs[item],q.produces[item]
        if use==0 && add==0 {continue}
        have:=g.inv[item]
        // Reject malformed touched stocks without considering unrelated stacks.
        if have<0 || have>INV_LIMIT {return {}}
        q.bag_before[item]=have
        q.shortages[item]=max(0,use-have)
        q.overflow[item]=max(0,max(0,have-use)+add-INV_LIMIT)
        short=short || q.shortages[item]>0
        full=full || q.overflow[item]>0
    }
    q.status=.Short if short else .No_Room if full else .Ready
    q.level,q.day,q.at=g.level,g.day,g.player
    q.save_profile,q.save_token=g.save_profile,g.save_token
    return
}

paired_batch_begin :: proc(g:^Game,review:^Paired_Batch_Review,first,second,first_count,second_count:int)->Paired_Batch_Status {
    if review==nil {return .Not_Chosen}
    // No repeated request can exchange an open review for new terms.
    if review.quote.status==.Ready {return .Reviewed}
    q:=paired_batch_quote(g,first,second,first_count,second_count)
    if q.status!=.Ready {return q.status}
    review^={quote=q,wait_release=true}
    return .Reviewed
}

paired_batch_cancel :: proc(review:^Paired_Batch_Review) {
    if review!=nil {review^={}}
}

paired_batch_confirm :: proc(g:^Game,review:^Paired_Batch_Review,first,second,first_count,second_count:int)->Paired_Batch_Status {
    if review==nil || review.quote.status!=.Ready {return .Not_Chosen}
    q:=review.quote
    if paired_batch_quote(g,first,second,first_count,second_count)!=q {
        paired_batch_cancel(review)
        return .Stale
    }
    if review.wait_release {return .Reviewed}
    paired_batch_cancel(review)
    // The full preview has already proven both outputs and all shared inputs.
    // Publish the bag once; never touch chest, payment, progress or save state.
    next:=g.inv
    for item in Item {next[item]=next[item]-q.needs[item]+q.produces[item]}
    g.inv=next
    return .Done
}
