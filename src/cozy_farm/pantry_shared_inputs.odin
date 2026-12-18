package cozy_farm_runtime

import "core:fmt"

Pantry_Feed_Budget :: struct {need,fit,held_for_orders,held_for_recipe,earlier_rations:int}
PANTRY_RATION_LIMIT :: len(Game{}.animals)
Pantry_Ration :: struct {beast:Beast,row:int,food:Item,productive:bool}
Pantry_Pen_Prefix :: struct {
    cost:[PANTRY_RATION_LIMIT+1]int,
    productive:[PANTRY_RATION_LIMIT]bool,
}

pantry_hungry_reaches :: proc(g:^Game,a:Animal)->bool {
    day,_:=planting_maturity(g.day,g.clock,(1-a.progress)*beast_feed_seconds(a.kind))
    return day>0
}

// Augmenting paths permit a flexible species to leave the last shared crop
// for a less flexible one. Only current hungry animals are counted, not
// future production cycles. Item quantities remain bounded by animal slots.
pantry_ration_match :: proc(rations:^[PANTRY_RATION_LIMIT]Pantry_Ration,idx,n:int,
                           free,used:^[Item]int,seen:^[Item]bool)->bool {
    for food in animal_food_choices(rations[idx].beast,.None) {
        if food==.None || seen[food] || free[food]<=0 {continue}
        seen[food]=true
        if used[food]<free[food] {
            rations[idx].food=food;used[food]+=1
            return true
        }
        for j in 0..<n {
            if rations[j].food==food && pantry_ration_match(rations,j,n,free,used,seen) {
                rations[idx].food=food
                return true
            }
        }
    }
    return false
}

// Single feed always addresses the first hungry animal in a pen. On the
// last day an earlier hungry animal can use a ration without maturing; it
// is still a required step to get to a later animal that can finish.
pantry_terminal_feed :: proc(g:^Game,rows:^[3]Pantry_Ingredient,free:^[Item]int,
                            out:^[PANTRY_RATION_LIMIT]Pantry_Ration)->(handled:bool,fit,n:int) {
    if g.day!=LAST_PLAYABLE_DAY {return}
    pens:[3]Pantry_Pen_Prefix
    for row,i in rows^ {
        if row.feed_needed<=0 {continue}
        slots,ready:=0,0
        for animal in g.animals {
            if animal.kind!=row.beast || animal.progress>=1 || animal_ration_pending(animal) {continue}
            if pantry_hungry_reaches(g,animal) {
                pens[i].productive[slots]=true
                ready+=1
                pens[i].cost[ready]=slots+1
            }
            slots+=1
            if ready==row.feed_needed {break}
        }
        handled=handled || pens[i].cost[row.feed_needed]>row.feed_needed
    }
    if !handled {return}
    // Valid saves cap each species at five animals. Enumerate only the
    // three recipe pens' prefixes, reusing the normal shared-food matcher.
    room:=0
    for count in free^ {room+=min(count,PANTRY_RATION_LIMIT)}
    for a in 0..=rows[0].feed_needed {
        for b in 0..=rows[1].feed_needed {
            for c in 0..=rows[2].feed_needed {
                products:=a+b+c
                costs:=[3]int{pens[0].cost[a],pens[1].cost[b],pens[2].cost[c]}
                total:=costs[0]+costs[1]+costs[2]
                if products<fit || (products==fit && total>=n) || total>min(room,len(out^)) {continue}
                trial:[PANTRY_RATION_LIMIT]Pantry_Ration
                k:=0
                for count,i in costs {
                    for slot in 0..<count {
                        trial[k]={beast=rows[i].beast,row=i,productive=pens[i].productive[slot]}
                        k+=1
                    }
                }
                used:[Item]int
                matched:=0
                for j in 0..<total {
                    seen:[Item]bool
                    if !pantry_ration_match(&trial,j,total,free,&used,&seen) {break}
                    matched+=1
                }
                if matched==total {out^=trial;fit=products;n=total}
            }
        }
    }
    return
}

pantry_feed_budget :: proc(g:^Game,rows:^[3]Pantry_Ingredient)->(v:Pantry_Feed_Budget) {
    rations:[PANTRY_RATION_LIMIT]Pantry_Ration
    eligible:[Item]bool
    for &row,i in rows^ {
        n:=min(row.feed_needed,len(rations)-v.need)
        if n<=0 {continue}
        for food in animal_food_choices(row.beast,.None) {
            if food!=.None {eligible[food]=true}
        }
        for _ in 0..<n {
            rations[v.need]={beast=row.beast,row=i,productive=true}
            v.need+=1
        }
    }
    if v.need==0 {return}
    due:=quest_due_reserve(g)
    reserved:=quest_hold_due_stock(g,&due)
    // Accepted orders come first; the remaining bag ingredients needed by
    // this recipe are a separate reservation, without counting a unit twice.
    free,used:[Item]int
    for item in Item {
        if !eligible[item] {continue}
        orders:=clamp(reserved[item],0,max(0,g.inv[item]))
        recipe:=0
        for row in rows^ {if row.item==item {recipe+=row.needed}}
        recipe=clamp(recipe,0,max(0,g.inv[item]-orders))
        free[item]=max(0,g.inv[item]-orders-recipe)
        v.held_for_orders+=orders
        v.held_for_recipe+=recipe
    }
    planned:=v.need
    terminal,fit,slots:=pantry_terminal_feed(g,rows,&free,&rations)
    if terminal {
        planned=slots;v.fit=fit;v.earlier_rations=slots-fit
    } else {
        for j in 0..<v.need {
            seen:[Item]bool
            if pantry_ration_match(&rations,j,v.need,&free,&used,&seen) {v.fit+=1}
        }
    }
    for j in 0..<planned {
        if rations[j].food==.None {continue}
        row:=&rows[rations[j].row]
        if rations[j].productive {row.feed_fit+=1}
        if row.feed_example==.None {row.feed_example=rations[j].food}
    }
    for &row in rows^ {
        if row.source==.Feed && row.feed_fit==0 {row.source=.Find_Feed}
    }
    return
}

pantry_shared_inputs_copy :: proc(v:Pantry_Capacity,vi:bool)->string {
    feed,amend:string
    if v.feed.need>0 {
        feed=fmt.tprintf("Thức ăn dư: %d/%d | Giữ cho đơn %d, món %d.",
            v.feed.fit,v.feed.need,v.feed.held_for_orders,v.feed.held_for_recipe) if vi else
            fmt.tprintf("Spare feed: %d/%d | Held for orders %d, recipe %d.",
            v.feed.fit,v.feed.need,v.feed.held_for_orders,v.feed.held_for_recipe)
        if v.feed.earlier_rations>0 {
            feed=fmt.tprintf("%s Cho con trước: %d.",feed,v.feed.earlier_rations) if vi else
                fmt.tprintf("%s Earlier pen rations: %d.",feed,v.feed.earlier_rations)
        }
    }
    if v.amend_need>0 {
        amend=fmt.tprintf("Phân cho gieo muộn: %d/%d.",v.amend_fit,v.amend_need) if vi else
            fmt.tprintf("Fertilizer for late sowing: %d/%d.",v.amend_fit,v.amend_need)
    }
    if feed!="" && amend!="" {return fmt.tprintf("%s  %s",feed,amend)}
    return feed if feed!="" else amend
}
