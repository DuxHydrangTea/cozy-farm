package cozy_farm

import "core:fmt"
import "core:testing"
import rl "vendor:raylib"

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
    case .NPC:
        name:=focus_target_vi(g,t)
        if name!="" {return fmt.tprintf("Nói chuyện với %s",name)}
    }
    return ""
}

focus_stale_notice :: proc(vi:bool)->string {
    return "Mục tiêu đã ngoài tầm tương tác." if vi else "That target is no longer in reach."
}

// Raylib's default English font omits Vietnamese marks. Only a supported
// non-ASCII notice uses the geometry font; ordinary English is unchanged.
localized_notice_draw :: proc(message:string,sw:f32,keep_ledger:bool)->bool {
    localized:=false
    for rune in message {
        if rune>127 {localized=true;break}
    }
    if !localized || !vi_supported(message) {return false}
    size:=map_vi_size(message,i32(sw)-70,17)
    width:=f32(vi_width(message,size))
    if width>sw-70 {return false}
    y:=f32(71 if keep_ledger else 20)
    if width>sw-550 {y=111}
    art_round(sw*0.5-width*0.5-18,y,width+36,f32(vi_line_height(size))+7,0.47,
        rl.Fade(art_cream,0.97))
    vi_draw(message,i32(sw*0.5-width*0.5),i32(y)+3,size,art_ink)
    return true
}

@(test)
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
