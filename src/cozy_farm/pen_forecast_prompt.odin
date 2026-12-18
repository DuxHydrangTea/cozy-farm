package cozy_farm_runtime

import "core:fmt"

// Match update_animals without inventing work for unfed animals. A migrated,
// fully paid residue finishes on the next positive daylight tick.
animal_pending_work :: proc(a:Animal)->f32 {
    if a.kind==.None || a.progress>=1 {return -1}
    if a.feed>0 {return a.feed}
    return 0 if animal_paid_residue(a) else -1
}

Farm_Pen_Prompt_Kind :: enum {
    Invalid, Locked, Empty, Ready, Product_Full, Fertilizer_Full, Both_Full,
    Feed, Selected_Feed_Blocked, No_Feed, Producing, Top_Up,
}
Farm_Pen_Prompt :: struct {
    kind:Farm_Pen_Prompt_Kind,
    beast:Beast,
    product,food:Item,
    busy, favorite:bool,
    eta:Farm_Work_ETA,
}

farm_pen_prompt :: proc(g:^Game,b:Beast,choice:Item,allow_topup:=true)->(v:Farm_Pen_Prompt) {
    v.eta.seconds=-1
    if g==nil || !care_beast_valid(b) {return}
    v.beast=b
    v.product=beast_product(b)
    if g.level<beast_unlock(b) {v.kind=.Locked;return}
    ready,hungry,busy:=animal_activity(g,b)
    if ready!=nil {
        product_full:=g.inv[v.product]>=INV_LIMIT
        fertilizer_full:=g.inv[.Fertilizer]>=INV_LIMIT
        v.kind=.Both_Full if product_full && fertilizer_full else .Product_Full if product_full else
            .Fertilizer_Full if fertilizer_full else .Ready
        return
    }
    v.busy=busy
    if busy {
        // Legacy residues require a positive step even exactly at dusk.
        v.eta=farm_work_eta(g,max(0.001,care_summary(g,b).next_ready_work))
    }
    if hungry!=nil {
        v.food=animal_food(g,b,choice)
        v.favorite=v.food!=.None && favorite_ration(b,choice)
        v.kind=.Feed if v.food!=.None else .Selected_Feed_Blocked if feed_crop(choice) else .No_Feed
        return
    }
    if busy && allow_topup {
        top:=farm_ration_topup_plan(g,b,choice)
        if top.valid {
            v.kind=.Top_Up
            v.food=top.item
            v.eta=Farm_Work_ETA{} if top.after<=0 else farm_work_eta(g,top.after)
            return
        }
    }
    v.kind=.Producing if busy else .Empty
    return
}

farm_pen_hud_prompt :: proc(v:Farm_Pen_Prompt)->cstring {
    switch v.kind {
    case .Invalid,.Locked: return "Enclosure locked"
    case .Empty: return "Empty: buy animals in town"
    case .Ready: return "E  Collect produce and fertilizer"
    case .Both_Full: return "Make room for produce and fertilizer"
    case .Product_Full: return "Make room for farm produce"
    case .Fertilizer_Full: return "Make fertilizer room in the bag"
    case .Feed:
        if v.favorite {return fmt.ctprintf("E Feed %s | 15%% faster",item_name(v.food))}
        return fmt.ctprintf("E Feed one animal: %s",item_name(v.food))
    case .Selected_Feed_Blocked:
        if v.busy && v.eta.seconds>=0 {
            return fmt.ctprintf("Selected feed unavailable | product %s",farm_work_eta_copy(v.eta,false))
        }
        return "Selected feed unavailable or unsuitable"
    case .Top_Up: return fmt.ctprintf("E %s",pen_topup_copy(v,false))
    case .No_Feed: return animal_alternate_hint(v.beast)
    case .Producing:
        if v.eta.seconds<0 {return "Not enough daylight left for produce"}
        return fmt.ctprintf("Produce ready %s",farm_work_eta_copy(v.eta,false))
    }
    return nil
}

farm_pen_focus_prompt :: proc(v:Farm_Pen_Prompt)->cstring {
    switch v.kind {
    case .Invalid: return "Enclosure unavailable"
    case .Locked: return fmt.ctprintf("Enclosure requires farm level %d",beast_unlock(v.beast))
    case .Empty: return "Empty enclosure; buy animals in Town"
    case .Ready: return fmt.ctprintf("Collect %s and fertilizer",item_name(v.product))
    case .Both_Full: return "Bag needs room for produce and fertilizer"
    case .Product_Full: return fmt.ctprintf("Make bag space for %s",item_name(v.product))
    case .Fertilizer_Full: return "Make bag space for fertilizer"
    case .Feed:
        if v.favorite {return fmt.ctprintf("Feed %s | 15%% less work",item_name(v.food))}
        return fmt.ctprintf("Feed one %s with %s",beast_name(v.beast),item_name(v.food))
    case .Selected_Feed_Blocked: return "Selected feed is missing or unsuitable"
    case .No_Feed: return "No suitable animal feed in bag"
    case .Top_Up: return fmt.ctprintf("%s",pen_topup_copy(v,false))
    case .Producing: return farm_pen_hud_prompt(v)
    }
    return nil
}

farm_pen_focus_vi :: proc(v:Farm_Pen_Prompt)->string {
    switch v.kind {
    case .Invalid: return ""
    case .Locked: return fmt.tprintf("Khu nuôi cần cấp nông trại %d",beast_unlock(v.beast))
    case .Empty: return "Khu nuôi trống, mua vật nuôi ở phố chợ"
    case .Ready: return fmt.tprintf("Lấy %s và phân bón",chest_vi_item(v.product))
    case .Both_Full: return "Chừa chỗ đựng sản phẩm và phân bón"
    case .Product_Full: return fmt.tprintf("Chừa chỗ đựng %s",chest_vi_item(v.product))
    case .Fertilizer_Full: return "Chừa chỗ đựng phân bón"
    case .Feed:
        if v.favorite {return fmt.tprintf("Cho ăn %s | giảm 15%% thời gian",chest_vi_item(v.food))}
        return fmt.tprintf("Cho %s ăn %s",care_beast_vi(v.beast),chest_vi_item(v.food))
    case .Selected_Feed_Blocked: return "Thức ăn đã chọn thiếu hoặc không phù hợp"
    case .Top_Up: return pen_topup_copy(v,true)
    case .No_Feed: return "Túi không có thức ăn phù hợp"
    case .Producing:
        if v.eta.seconds<0 {return "Không còn đủ nắng để có sản phẩm"}
        return fmt.tprintf("Có %s %s",chest_vi_item(v.product),farm_work_eta_copy(v.eta,true))
    }
    return ""
}

pen_batch_food_copy :: proc(plan:Pen_Batch,b:Beast,choice:Item)->string {
    count:=0
    parts:=""
    seen:[Item]bool
    for item in animal_food_choices(b,choice) {
        if item==.None || seen[item] || plan.costs[item]<=0 {continue}
        seen[item]=true
        if count<2 {
            parts=fmt.tprintf("%s%s%s %d",parts,", " if count>0 else "",item_name(item),plan.costs[item])
        }
        count+=1
    }
    if count>2 {parts=fmt.tprintf("%s +%d more",parts,count-2)}
    return parts
}

pen_batch_hint_copy :: proc(g:^Game,b:Beast,choice:Item,p:Pen_Batch)->cstring {
    if p.count<2 {return nil}
    if p.action==.Collect {
        product:=beast_product(b)
        blocked_product:=max(0,p.count-(INV_LIMIT-g.inv[product]))
        blocked_fertilizer:=max(0,p.count-(INV_LIMIT-g.inv[.Fertilizer]))
        if blocked_product>0 && blocked_fertilizer>0 {
            return fmt.ctprintf("Free %d %s + %d fertilizer",blocked_product,item_name(product),blocked_fertilizer)
        }
        if blocked_product>0 {return fmt.ctprintf("Free %d %s bag space",blocked_product,item_name(product))}
        if blocked_fertilizer>0 {return fmt.ctprintf("Free %d fertilizer bag space",blocked_fertilizer)}
        return fmt.ctprintf("Shift+E  Collect from %d animals",p.count)
    }
    supplied:=0
    for cost in p.costs {supplied+=cost}
    if supplied==0 {return fmt.ctprintf("Batch needs %d suitable crops",p.count)}
    if supplied<p.count {return fmt.ctprintf("Batch feed: %d/%d crops | Short %d",supplied,p.count,p.count-supplied)}
    if favorite_ration(b,choice) {return fmt.ctprintf("Shift+E Feed %d with %s | -15%%",p.count,item_name(choice))}
    return fmt.ctprintf("Shift+E  Feed %d: %s",p.count,pen_batch_food_copy(p,b,choice))
}
