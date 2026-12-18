package cozy_farm_runtime

import "core:strings"

// Localized shop chrome only. The existing row names and quoted values stay authoritative.
locale_trade_title :: proc(panel:Panel) -> string {
    #partial switch panel {
    case .Seeds: return "Quầy hạt giống"
    case .Animals: return "Chợ vật nuôi"
    case .Tools: return "Quầy nâng cấp nông trại"
    case .Market: return "Chợ nông sản"
    case .Recipes: return "Quầy công thức"
    case .Processor: return "Xưởng chế biến"
    }
    return ""
}

locale_trade_hint :: proc(panel:Panel) -> string {
    #partial switch panel {
    case .Seeds: return "Mua 1; giữ Shift/RT: tối đa 5 nếu đủ vàng và chỗ túi. Esc/B: đóng."
    case .Animals: return "Mua 1 con nếu đủ vàng, chỗ chuồng và cấp trại. Esc/B: đóng."
    case .Tools: return "Dùng vàng và nguyên liệu trong túi để nâng cấp. Esc/B: đóng."
    case .Market: return "Bán từ túi: 1; giữ Shift/RT: tối đa 5. Trái/phải: lọc. Esc/B: đóng."
    case .Recipes: return "Xem công thức; bán 1 phần món hôm nay có trong túi. Esc/B: đóng."
    case .Processor: return "Làm 1 mẻ; giữ Shift/RT: tối đa 5 nếu túi đủ đồ và chỗ. Esc/B: đóng."
    }
    return ""
}

test_locale_trade :: proc() {
    g:=new_game()
    g.inv[.Wheat]=3
    g.stash[.Wheat]=9
    before:=g
    panels:=[6]Panel{.Seeds,.Animals,.Tools,.Market,.Recipes,.Processor}
    supported,compact,back_hint:=true,true,true
    for panel in panels {
        title,hint:=locale_trade_title(panel),locale_trade_hint(panel)
        if title=="" || hint=="" || !vi_supported(title) || !vi_supported(hint) { supported=false }
        if vi_width(title,30)>580 || vi_width(hint,16)>722 { compact=false }
        if !strings.contains(hint,"Esc/B: đóng") { back_hint=false }
    }
    test_require(supported && locale_trade_title(.Market)=="Chợ nông sản" &&
        locale_trade_title(.Processor)=="Xưởng chế biến","Vietnamese trade chrome covers all six active panels with supported accented glyphs")
    test_require(compact && back_hint,"Vietnamese trade titles and control hints fit their original header/footer slots")
    batch,nonbatch:=true,true
    for panel in panels {
        hint:=locale_trade_hint(panel)
        if panel==.Seeds || panel==.Market || panel==.Processor {
            if !strings.contains(hint,"Shift/RT") || !strings.contains(hint,"tối đa 5") ||
                !strings.contains(hint,"túi") { batch=false }
        } else if strings.contains(hint,"tối đa 5") { nonbatch=false }
    }
    test_require(batch && nonbatch && strings.contains(locale_trade_hint(.Recipes),"bán 1 phần") &&
        strings.contains(locale_trade_hint(.Market),"Trái/phải: lọc") &&
        strings.contains(locale_trade_hint(.Tools),"nguyên liệu trong túi"),
        "Vietnamese hints preserve bag-only sales, real batch limits, filter and ordinary stall behavior")
    test_require(locale_trade_title(.Chest)=="" && locale_trade_hint(.Guide_VI)=="" &&
        locale_trade_title(.None)=="" && locale_trade_hint(.None)=="",
        "unrelated panels keep their existing language paths")
    test_require(g.inv==before.inv && g.stash==before.stash && g.coins==before.coins &&
        g.day==before.day && g.clock==before.clock,"Vietnamese copy never changes the bag, prices or progression")
}

