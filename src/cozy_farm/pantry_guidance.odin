package cozy_farm_runtime

import "core:fmt"
import "core:strings"
import "core:testing"

Pantry_Collection_Room :: enum {Enough,Fertilizer,Product,Both}

pantry_collection_room :: proc(m:Pantry_Ingredient)->Pantry_Collection_Room {
    target:=m.collect_needed
    fertilizer:=m.fertilizer_space<target
    product:=m.product_space<target
    if fertilizer && product {return .Both}
    if fertilizer {return .Fertilizer}
    if product {return .Product}
    return .Enough
}

Pantry_Ingredient_Copy :: struct {need,chest,source,progress,eta_day,eta:cstring}

pantry_ingredient_copy :: proc(m:Pantry_Ingredient,vi:=false,pad:=false)->(copy:Pantry_Ingredient_Copy) {
    copy.need=fmt.ctprintf("Túi %d/%d | Thiếu %d",m.held,m.needed,m.missing) if vi else
        fmt.ctprintf("Bag %d/%d | Short %d",m.held,m.needed,m.missing)
    if m.chest_cover>0 {
        copy.chest=fmt.ctprintf("Lấy %d từ rương | Còn thiếu %d",m.chest_cover,m.remaining_after_chest) if vi else
            fmt.ctprintf("Take %d from chest | Then need %d",m.chest_cover,m.remaining_after_chest)
    }
    if m.missing>0 && m.remaining_after_chest==0 && m.chest_cover>0 {
        copy.source="Rương đủ phần còn thiếu" if vi else "Chest covers this need"
        return
    }
    copy.source=pantry_source_vi(m) if vi else pantry_source_label(m)
    if m.source==.Collect && m.collect_needed>0 {
        target:=m.collect_needed
        fit:=min(target,m.collectible)
        key:="A" if pad else "E"
        if fit<target {
            switch pantry_collection_room(m) {
            case .Fertilizer: copy.source="Chừa chỗ chứa phân" if vi else "Free fertilizer bag space"
            case .Product: copy.source="Chừa chỗ cho sản phẩm" if vi else "Free product bag space"
            case .Both: copy.source="Chừa chỗ cho cả hai" if vi else "Free product and fertilizer space"
            case .Enough:
            }
            if fit>0 {
                copy.progress=fmt.ctprintf("Thu %d/%d | %s: từng món",fit,target,key) if vi else
                    fmt.ctprintf("Collectible %d/%d | Use %s singly",fit,target,key)
            } else {
                copy.progress=fmt.ctprintf("Thu được 0/%d",target) if vi else fmt.ctprintf("Collectible 0/%d",target)
            }
        } else if target<m.ready {
            copy.progress=fmt.ctprintf("%s: chỉ cần %d/%d",key,target,m.ready) if vi else
                fmt.ctprintf("%s singly: need %d/%d",key,target,m.ready)
        } else {
            copy.progress=fmt.ctprintf("Thu được %d/%d",fit,target) if vi else fmt.ctprintf("Collectible %d/%d",fit,target)
        }
    } else if m.feed_needed>0 && (m.source==.Feed || m.source==.Find_Feed) {
        if m.feed_fit>0 {
            copy.progress=fmt.ctprintf("Ví dụ: %s (%d/%d)",chest_vi_item(m.feed_example),m.feed_fit,m.feed_needed) if vi else
                fmt.ctprintf("Example: %s (%d/%d)",item_name(m.feed_example),m.feed_fit,m.feed_needed)
        } else {copy.progress="Không còn thức ăn dư" if vi else "No spare feed for this pen"}
    } else if m.source!=.Bag && (m.crop!=.None || m.beast!=.None) {
        if m.source==.Too_Late && m.working>0 {
            copy.progress=fmt.ctprintf("%d không kịp",m.working-m.working_reachable) if vi else
                fmt.ctprintf("%d cannot finish",m.working-m.working_reachable)
        } else {
            copy.progress=fmt.ctprintf("Sẵn %d | Đang làm %d",m.ready,m.working_reachable) if vi else
                fmt.ctprintf("Ready %d | Growing/working %d",m.ready,m.working_reachable)
        }
    }
    if m.next_day>=0 {
        // Forecasts ripen during daylight; use the same display time as the
        // farm clock. Two lines keep the seven-digit last day readable.
        minutes:=360+clamp(m.next_clock_seconds,0,int(DUSK))*7/4
        copy.eta_day=fmt.ctprintf("Ngày %d",m.next_day) if vi else fmt.ctprintf("Day %d",m.next_day)
        copy.eta=fmt.ctprintf("%02d:%02d",minutes/60,minutes%60)
    }
    return
}

pantry_batch_copy :: proc(plan:Pantry_Plan)->cstring {
    return fmt.ctprintf("Total %d | Shift/RT %d",plan.max_batches,plan.workshop_batch)
}

// root-odin-test: pantry_chest_priority_copy_test
pantry_chest_priority_copy_test :: proc(t:^testing.T) {
    g:=new_game()
    g.stash[.Egg]=2
    old:=g
    p:=pantry_plan(&g,.Bread,2)
    m:=p.ingredients[1]
    full:=pantry_ingredient_copy(m)
    testing.expect(t,p.status==.Short && p.max_batches==0 && m.missing==2 &&
        m.chest_cover==2 && m.remaining_after_chest==0 &&
        string(full.chest)=="Take 2 from chest | Then need 0" &&
        string(full.source)=="Chest covers this need" &&
        full.eta==nil && full.progress==nil && g==old,
        "chest-first advice does not promise a purchase, animal collection or already-owned bag supply")
    g.stash[.Egg]=1
    old=g
    p=pantry_plan(&g,.Bread,2)
    m=p.ingredients[1]
    partial:=pantry_ingredient_copy(m)
    testing.expect(t,m.missing==2 && m.remaining_after_chest==1 &&
        string(partial.chest)=="Take 1 from chest | Then need 1" &&
        strings.contains(string(partial.source),"Livestock") && g==old,
        "partial coverage gives only the remaining farm need, without withdrawing")
}

// root-odin-test: pantry_fertilizer_capacity_test
pantry_fertilizer_capacity_test :: proc(t:^testing.T) {
    g:=new_game()
    g.animals[0]={kind=.Chicken,progress=1}
    g.animals[1]={kind=.Chicken,progress=1}
    g.inv[.Fertilizer]=INV_LIMIT
    old:=g
    m:=pantry_plan(&g,.Bread,2).ingredients[1]
    blocked:=pantry_ingredient_copy(m)
    testing.expect(t,m.ready==2 && m.collectible==0 && pantry_collection_room(m)==.Fertilizer &&
        string(blocked.source)=="Free fertilizer bag space" &&
        string(blocked.progress)=="Collectible 0/2" && g==old,
        "ready eggs do not imply collectible eggs in a full fertilizer stack")
    g.inv[.Fertilizer]-=1
    m=pantry_plan(&g,.Bread,2).ingredients[1]
    partial:=pantry_ingredient_copy(m)
    testing.expect(t,m.collectible==1 && strings.contains(string(partial.progress),"Use E singly") &&
        !pen_batch_plan(&g,.Chicken,.None).enough,"partial bag room suggests one-at-a-time collection, not an unsafe batch")
    g.inv[.Fertilizer]-=1
    m=pantry_plan(&g,.Bread,2).ingredients[1]
    testing.expect(t,m.collectible==2 && pantry_collection_room(m)==.Enough &&
        pen_batch_plan(&g,.Chicken,.None).enough,"collection preview matches actual paired yield capacity")
}

// root-odin-test: pantry_workshop_limit_copy_test
pantry_workshop_limit_copy_test :: proc(t:^testing.T) {
    g:=new_game()
    g.inv[.Wheat]=40;g.inv[.Egg]=15
    g.inv[.Bread]=INV_LIMIT-9
    before:=g
    p:=pantry_plan(&g,.Bread,8)
    testing.expect(t,p.max_batches==9 && p.workshop_batch==5 && p.status==.Ready &&
        string(pantry_batch_copy(p))=="Total 9 | Shift/RT 5" && g==before,
        "total potential and per-activation cap are distinct, read-only measures")
    g.inv[.Bread]=INV_LIMIT-2
    p=pantry_plan(&g,.Bread,8)
    testing.expect(t,p.max_batches==2 && p.workshop_batch==2 && p.status==.Output_Full,
        "batch hint honors output room")
    g.inv[.Milk]=20
    p=pantry_plan(&g,.Cheese,1)
    testing.expect(t,p.max_batches==0 && p.workshop_batch==0 && p.status==.Locked,
        "locked workshop recipe never promises a per-action batch")
}
