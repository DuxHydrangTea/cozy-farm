package cozy_farm_runtime

import "core:fmt"

// Recipe-level constraints. No allocation is committed: in particular, the
// first ingredient doesn't silently monopolize the last fertilizer slot.
Pantry_Capacity :: struct {
    collect_need,collect_fit,fertilizer_gap:int,
    plot_need,plot_free,plot_gap:int,
    amend_need,amend_fit:int,
    feed:Pantry_Feed_Budget,
    livestock,livestock_space,livestock_space_gap,livestock_cost,livestock_coin_gap:int,
}

pantry_capacity :: proc(g:^Game,ingredients:^[3]Pantry_Ingredient,open_plots:int)->(v:Pantry_Capacity) {
    if g==nil || ingredients==nil {return}
    v.plot_free=max(0,open_plots)
    v.livestock_space=beast_count(g,.None)
    room:=max(0,INV_LIMIT-g.inv[.Fertilizer])
    candidate:=0
    seen:[Beast]bool
    for row in ingredients^ {
        if row.remaining_after_chest<=0 {continue}
        if row.collect_needed>0 {
            v.collect_need+=row.collect_needed
            candidate+=min(row.collect_needed,row.product_space)
        }
        v.plot_need+=row.new_plots
        v.amend_need+=row.amend_needed
        if row.beast!=.None && row.animal_cost>0 && !seen[row.beast] {
            v.livestock+=1
            v.livestock_cost+=row.animal_cost
            seen[row.beast]=true
        }
    }
    v.collect_fit=min(room,candidate)
    v.fertilizer_gap=max(0,candidate-room)
    v.plot_gap=max(0,v.plot_need-v.plot_free)
    v.amend_fit=min(v.amend_need,max(0,g.inv[.Fertilizer]))
    v.livestock_space_gap=max(0,v.livestock-v.livestock_space)
    v.livestock_coin_gap=max(0,v.livestock_cost-g.coins)
    return
}

pantry_capacity_copy :: proc(v:Pantry_Capacity,vi:bool)->(room,shopping:string) {
    if v.fertilizer_gap>0 {
        room=fmt.tprintf("Thu chung: cần thêm %d chỗ phân bón.",v.fertilizer_gap) if vi else
            fmt.tprintf("Joint pickup: free %d more fertilizer space.",v.fertilizer_gap)
    }
    if v.plot_gap>0 {
        line:=fmt.tprintf("Gieo cùng lượt: cần %d ô, trống %d.",v.plot_need,v.plot_free) if vi else
            fmt.tprintf("To sow together: %d plots needed, %d empty.",v.plot_need,v.plot_free)
        room=fmt.tprintf("%s | %s",room,line) if len(room)>0 else line
    }
    if v.livestock>1 || v.livestock_space_gap>0 || v.livestock_coin_gap>0 {
        if vi {shopping=fmt.tprintf("Mua nuôi: %d xu, thiếu %d | cần thêm %d chỗ.",v.livestock_cost,v.livestock_coin_gap,v.livestock_space_gap)}
        else {shopping=fmt.tprintf("Livestock: %dc total, %dc short | %d more pen spaces.",v.livestock_cost,v.livestock_coin_gap,v.livestock_space_gap)}
    }
    return
}
