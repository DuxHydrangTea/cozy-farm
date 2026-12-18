package cozy_farm_runtime

import "core:fmt"
import "core:testing"

focus_stall_vi :: proc(i:int)->string {
    labels:=[5]string{"Quầy hạt giống","Quầy vật nuôi","Dụng cụ và đất","Chợ nông sản","Quầy công thức"}
    return labels[i] if i>=0 && i<len(labels) else ""
}

focus_target_vi :: proc(g:^Game,t:Target)->string {
    if g==nil {return ""}
    switch t.kind {
    case .Gate: return "Cổng đến phố chợ" if g.area==.Farm else "Cổng về nông trại"
    case .Bed: return "Giường trong nhà"
    case .Process: return "Xưởng"
    case .Plot:
        if t.index<0 || t.index>=len(g.plots) {return ""}
        if t.index>=plot_capacity(g.level) {return fmt.tprintf("Ô %d: Chưa mở",t.index+1)}
        crop:=g.plots[t.index].crop
        if crop==.None {return fmt.tprintf("Ô %d: Trống",t.index+1)}
        if crop<.None || int(crop)>=len(CROP_RULES) {return ""}
        return fmt.tprintf("Ô %d: %s",t.index+1,chest_vi_item(crop_produce(crop)))
    case .Pen:
        if t.index<=int(Beast.None) || t.index>int(Beast.Bee) {return ""}
        switch Beast(t.index) {
        case .None: return ""
        case .Chicken: return "Chuồng gà"
        case .Duck: return "Ao vịt"
        case .Cow: return "Chuồng bò"
        case .Sheep: return "Chuồng cừu"
        case .Bee: return "Tổ ong"
        }
    case .Stall: return focus_stall_vi(t.index)
    case .Festival_Board: return "Bảng lễ hội"
    case .NPC:
        if t.index<0 || t.index>=len(QUEST_NPCS) {return ""}
        people:=QUEST_NPCS
        return string(people[t.index].name)
    case .None: return ""
    }
    return ""
}

focus_town_preview_vi :: proc(g:^Game,t:Target)->string {
    if g==nil || g.area!=.Town {return ""}
    #partial switch t.kind {
    case .Gate:
        if t.index==0 {return "Về nông trại"}
    case .Stall:
        name:=focus_stall_vi(t.index)
        if name!="" {return fmt.tprintf("Mở %s",name)}
    case .Festival_Board: return "Đọc bảng lễ hội"
    case .NPC:
        name:=focus_target_vi(g,t)
        if name!="" {return fmt.tprintf("Nói chuyện với %s",name)}
    }
    return ""
}

focus_farm_preview_vi :: proc(g:^Game,t:Target)->string {
    if g==nil || g.area!=.Farm {return ""}
    #partial switch t.kind {
    case .Gate: return "Đến phố chợ"
    case .Bed:
        if !night(g.clock) {return "Có thể ngủ sau khi trời tối"}
        if g.day==LAST_PLAYABLE_DAY {return "Xem lại ngày cuối"}
        if sleep_review_needed(g) {return "Xem việc còn lại trước khi ngủ"}
        return "Ngủ đến sáng mai"
    case .Process: return "Mở xưởng"
    case .Plot: return farm_plot_focus_vi(g,farm_plot_prompt(g,t.index,selected_item(g)))
    case .Pen: return farm_pen_focus_vi(farm_pen_prompt(g,Beast(t.index),selected_item(g)))
    }
    return ""
}

focus_stale_notice :: proc(vi:bool)->string {
    return "Mục tiêu đã ngoài tầm tương tác." if vi else "That target is no longer in reach."
}

// root-odin-test: focus_locale_model_test
focus_locale_model_test :: proc(t:^testing.T) {
    g:=new_game()
    testing.expect(t,focus_target_vi(&g,{.Plot,0})=="Ô 1: Trống" &&
        focus_target_vi(&g,{.Plot,6})=="Ô 7: Chưa mở" &&
        focus_target_vi(&g,{.Plot,37})=="","localized labels distinguish empty, locked and invalid")
    g.level=4
    for crop in Crop {
        if crop==.None {continue}
        g.plots[35]={crop=crop,growth=1}
        label:=focus_target_vi(&g,{.Plot,35})
        testing.expect(t,vi_supported(label) && vi_width(label,16)<=296,
            "localized crop titles preserve the exact plot identity and fit")
    }
    g.area=.Town
    old:=g
    for i in 0..<len(STALL_POS) {
        s:=focus_town_preview_vi(&g,{.Stall,i})
        testing.expect(t,s!="" && vi_supported(s) && vi_width(s,15)<=404,
            "localized previews retain every Town stall and fit the card")
    }
    testing.expect(t,focus_town_preview_vi(&g,{.Gate,0})=="Về nông trại" &&
        focus_town_preview_vi(&g,{.Gate,1})=="" &&
        focus_town_preview_vi(&g,{.NPC,0})=="Nói chuyện với Mira" &&
        focus_town_preview_vi(&g,{.NPC,1})=="Nói chuyện với Theo" &&
        focus_town_preview_vi(&g,{.NPC,2})=="" && g==old,
        "exact valid gates and NPCs are named without interaction")
    testing.expect(t,vi_supported(focus_stale_notice(true)) &&
        focus_stale_notice(false)=="That target is no longer in reach.",
        "stale notice is accent-safe and preserves the English response")
}
