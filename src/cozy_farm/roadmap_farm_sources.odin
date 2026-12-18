package cozy_farm_runtime

quest_roadmap_chest_pinned :: proc(g:^Game)->bool {
    return g.guide.pin==.Bed && g.guide.roadmap_pin.pin==.Bed &&
        g.guide.roadmap_pin.action==.Fetch_Ingredient
}

quest_roadmap_chest :: proc(g:^Game,item:Item,needed:int)->Quest_Milestone_Route {
    if g==nil || !has(g,item,0) || needed<=0 {return {}}
    n:=min(needed,g.stash[item],max(0,INV_LIMIT-g.inv[item]))
    if n<=0 {return {}}
    return {action=.Fetch_Ingredient,pin=.Bed,item=item,count=n,plot=-1}
}

quest_roadmap_compost :: proc(g:^Game,needed:int,protected:[Item]int)->Quest_Milestone_Route {
    if g==nil || needed<=0 || needed>INV_LIMIT {return {}}
    preserve:=protected
    // A ready Courier belongs to today's stock reservations too. Treat the
    // units already reserved elsewhere once, not as a second copy.
    courier:=order_offer(g)
    if courier.status==.Ready {
        preserve[courier.item]+=min(courier.amount,max(0,g.inv[courier.item]-preserve[courier.item]))
    }
    for blend in Compost_Blend {
        rule:=compost_recipe(blend)
        if rule.fertilizer_per_batch<=0 {continue}
        n:=1+(needed-1)/rule.fertilizer_per_batch
        if n>5 {continue} // No route advertises more than an actual bulk activation.
        view:=g^
        for material in rule.materials {
            item:=material.item
            view.inv[item]=max(0,g.inv[item]-preserve[item])
        }
        if compost_quote(&view,blend,n).status==.OK {
            return {action=.Compost,pin=.Kitchen,item=.Fertilizer,count=n,blend=blend,plot=-1}
        }
    }
    return {}
}
