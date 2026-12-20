
package cozy_farm_runtime

import "core:fmt"
import "core:strings"
import "core:unicode/utf8"

vi_begin_seed_label :: proc(crop: Crop) -> string {
    switch crop {
    case .None: return ""
    case .Wheat: return "hạt lúa mì"
    case .Berry: return "hạt dâu"
    case .Melon: return "hạt dưa"
    case .Pumpkin: return "hạt bí ngô"
    case .Snow_Turnip: return "hạt củ cải tuyết"
    case .Sunflower: return "hạt hướng dương"
    case .Moon_Plum: return "hạt mận ánh trăng"
    }
    return ""
}

vi_begin_focus_seed :: proc(g: ^Game) -> Item {
    item := selected_item(g)
    if has(g,item,1) && can_plant_crop(seed_crop(item),g.day,g.level) &&
        vi_begin_can_finish_seed(g,seed_crop(item)) {return item}
    for crop in Crop {
        if crop==.None || !can_plant_crop(crop,g.day,g.level) do continue
        seed := crop_seed(crop)
        if has(g,seed,1) && vi_begin_can_finish_seed(g,crop) do return seed
    }
    return .None
}

vi_begin_seed_key :: proc(g: ^Game, seed: Item) -> int {
    if seed==.None do return 0
    for slot in 1..<len(TOOL_ITEMS) {
        if hotbar_at(g,slot)==seed do return slot+1
    }
    return 0
}

// Time depends on the real planting work, not a fixed days-per-crop guess.
Vi_Begin_Seed_Clock :: enum { Normal, Needs_Fertilizer, Too_Late }
vi_begin_seed_clock :: proc(g:^Game,crop:Crop)->Vi_Begin_Seed_Clock {
    if g.day!=LAST_PLAYABLE_DAY || crop==.None {return .Normal}
    plain,_:=planting_maturity(g.day,g.clock,crop_work_left(g,{crop=crop}))
    if plain==g.day {return .Normal}
    fertilized,_:=planting_maturity(g.day,g.clock,crop_work_left(g,{crop=crop,fertilized=true}))
    if fertilized==g.day && has(g,.Fertilizer,1) {return .Needs_Fertilizer}
    return .Too_Late
}

vi_begin_can_finish_seed :: proc(g:^Game,crop:Crop)->bool {
    return vi_begin_seed_clock(g,crop)!=.Too_Late
}

vi_begin_chest_seed :: proc(g:^Game)->Item {
    for item in TRADE_SEEDS {
        crop:=seed_crop(item)
        if g.stash[item]>0 && can_plant_crop(crop,g.day,g.level) && vi_begin_can_finish_seed(g,crop) {return item}
    }
    return .None
}

vi_begin_seed_equip :: proc(g:^Game,seed:Item,recovery,pad:bool)->string {
    name:=vi_begin_seed_label(seed_crop(seed))
    key:=vi_begin_seed_key(g,seed)
    if recovery {
        if selected_item(g)==seed {return "Hạt cứu hộ: bấm A ở ô trống." if pad else "Hạt cứu hộ: nhấn E ở ô trống."}
        if key>0 {
            return fmt.tprintf("Hạt cứu hộ: LB/RB tới ô %d, rồi A ở ô trống.",key) if pad else
                fmt.tprintf("Hạt cứu hộ: nhấn %d, rồi E ở ô trống.",key)
        }
        return "Hạt cứu hộ: Y mở Túi, chọn hạt lúa mì, bấm A." if pad else
            "Hạt cứu hộ: I mở Túi, chọn hạt lúa mì, nhấn Enter."
    }
    if selected_item(g)==seed {
        return fmt.tprintf("Đã chọn %s. Bấm A ở ô đất trống.",name) if pad else
            fmt.tprintf("Đã chọn %s. Nhấn E ở ô đất trống.",name)
    }
    if key>0 {
        return fmt.tprintf("Chọn ô %d bằng LB/RB: %s. Bấm A để gieo.",key,name) if pad else
            fmt.tprintf("Nhấn %d chọn %s, rồi E ở ô đất trống.",key,name)
    }
    // The Bag remembers focus; don't assume it starts on page one.
    return fmt.tprintf("Y mở túi. Chọn %s, rồi bấm A.",name) if pad else
        fmt.tprintf("Mở túi (I), chọn %s, rồi nhấn Enter.",name)
}

vi_begin_sowing_caution :: proc(g:^Game,crop:Crop)->string {
    switch vi_begin_seed_clock(g,crop) {
    case .Normal: return ""
    case .Needs_Fertilizer: return "Giờ này phải gieo và bón ngay thì cây mới kịp chín."
    case .Too_Late: return "Ngày cuối: không còn đủ nắng để hạt này kịp chín."
    }
    return ""
}

vi_begin_plant_line :: proc(g:^Game)->string {
    return vi_begin_plant_line_for(g,pad_hint_ready())
}

vi_begin_plant_line_for :: proc(g:^Game,pad:bool)->string {
    ledger:=farm_ledger(g)
    if ledger.plots_empty==0 {
        if quest_daily_survey(g).first_plot>=0 {
            return "Ruộng đã kín. Về trại thu hoạch cây chín." if g.area==.Town else
                "Ruộng đã kín. Thu hoạch cây chín trước khi gieo tiếp."
        }
        if ledger.plots_ready>0 {return "Ruộng kín, túi đầy. Chừa chỗ để thu hoạch."}
        if g.day==LAST_PLAYABLE_DAY {return "Ruộng kín. Chỉ cây chín trước tối mới thu được."}
        return "Ruộng đã kín. Đợi cây lớn rồi thu hoạch."
    }
    seed:=vi_begin_focus_seed(g)
    stored:=vi_begin_chest_seed(g) if seed==.None else Item.None
    recovery:=seed==.None && stored==.None && emergency_seed_available(g)
    if seed==.None && stored==.None && !recovery {
        if g.day==LAST_PLAYABLE_DAY && !vi_begin_can_finish_seed(g,.Wheat) {
            return "Ngày cuối: không còn đủ nắng để gieo lúa mì mới."
        }
        return "Chưa có hạt giống gieo được trong mùa này."
    }
    if g.area==.Town {return "Về trại qua cổng Tây trước khi gieo hoặc mở rương."}
    if seed==.None && stored!=.None {
        return fmt.tprintf("Rương cạnh nhà còn %d %s có thể lấy.",g.stash[stored],vi_begin_seed_label(seed_crop(stored)))
    }
    if seed==.None && recovery {
        if !vi_begin_can_finish_seed(g,.Wheat) {return vi_begin_sowing_caution(g,.Wheat)}
        return vi_begin_seed_equip(g,.Wheat_Seed,true,pad)
    }
    return vi_begin_seed_equip(g,seed,false,pad)
}

vi_begin_context_line :: proc(g:^Game)->string {
    if g.day==LAST_PLAYABLE_DAY {
        if night(g.clock) {return "Cây chưa chín sẽ không lớn thêm."}
        item:=vi_begin_focus_seed(g)
        if item==.None {item=vi_begin_chest_seed(g)}
        if item==.None && emergency_seed_available(g) {item=.Wheat_Seed}
        if item!=.None {
            if caution:=vi_begin_sowing_caution(g,seed_crop(item));caution!="" {return caution}
        }
        return "Ngày cuối: ưu tiên thu hoạch cây đã chín."
    }
    if beast_count(g,.Chicken)>0 {return "Gieo, thu hoạch rồi bán phần dư; chừa lúa mì cho gà."}
    return "Gieo, thu hoạch rồi bán phần dư để dành xu mua hạt."
}

vi_begin_day_line :: proc(g: ^Game) -> string {
    info := quest_profile_help_info(g)
    if info.mode==.Demo do return fmt.tprintf("Ngày %d · Chơi thử, không lưu tiến trình.",g.day)
    if info.mode==.Main do return fmt.tprintf("Ngày %d · Nông trại chính.",g.day)
    return fmt.tprintf("Ngày %d · Nông trại %s.",g.day,info.name)
}

vi_begin_next_line :: proc(g:^Game)->string {
    return vi_begin_next_line_for(g,pad_hint_ready())
}

vi_begin_next_line_for :: proc(g:^Game,pad:bool)->string {
    plan := quest_daily_plan(g)
    if night(g.clock) && g.day==LAST_PLAYABLE_DAY {
        if plan.orders.ready>0 {return "Ngày cuối: còn đơn giao được tối nay."}
        if plan.orders.due>0 {return "Ngày cuối: xem các đơn đến hạn tối nay."}
        return "Trời đã tối. Hôm nay là ngày cuối, không có sáng mai."
    }
    if night(g.clock) {
        if plan.orders.ready>0 do return "Có đơn giao được tối nay. Hãy giao trước khi ngủ."
        if plan.orders.due>0 do return "Có đơn đến hạn tối nay. Kiểm tra trước khi ngủ."
        return "Trời đã tối. Về giường trong nhà để sang ngày mới."
    }
    #partial switch plan.now.kind {
    case .Deliver:
        return "Có đơn giao được. Bấm X mở bản đồ tìm người nhận." if pad else
            "Có đơn giao được. Nhấn M mở bản đồ tìm người nhận."
    case .Harvest:
        return "Có cây đã chín. Về trại qua cổng Tây để thu hoạch." if g.area==.Town else
            "Có cây đã chín. Ghé ô đất để thu hoạch."
    case .Collect:
        return "Về trại qua cổng Tây để lấy sản phẩm đã sẵn sàng." if g.area==.Town else
            "Có sản phẩm đã sẵn sàng. Ghé chuồng hoặc tổ ong."
    case .Feed: return "Vật nuôi đang đói. Chọn phần thức ăn dư trong túi."
    case .Sell: return "Túi chật. Bán phần dư ở chợ để có chỗ thu hoạch."
    case .Fertilize: return "Bón phân cho cây đang lớn để chừa chỗ trong túi."
    }
    empty:=farm_ledger(g).plots_empty>0
    if empty && vi_begin_can_finish_seed(g,.Wheat) &&
        emergency_seed_available(g) {return "Hết hạt và tiền: có thể gieo một ô lúa mì cứu trợ."}
    if empty && vi_begin_focus_seed(g)==.None && vi_begin_chest_seed(g)==.None &&
        vi_begin_can_finish_seed(g,.Wheat) && seed_reason(g,.Wheat_Seed,1)=="" {
        return "Ghé quầy hạt giống ở làng. Lúa mì gieo được quanh năm."
    }
    if g.day==1 && g.level==0 && g.area==.Farm && empty {
        return "Bắt đầu ở ô đất trống gần nhà."
    }
    return "Bấm X mở bản đồ xem việc hôm nay và ghim điểm đến." if pad else
        "Mở bản đồ (M) để xem việc hôm nay và ghim điểm đến."
}

vi_begin_lines :: proc(g: ^Game) -> [4]string {
    return {
        vi_begin_day_line(g),
        vi_begin_plant_line(g),
        vi_begin_context_line(g),
        vi_begin_next_line(g),
    }
}

test_vi_begin :: proc() {
    g := new_game()
    lines := vi_begin_lines(&g)
    test_require(lines[0]=="Ngày 1 · Nông trại chính." && strings.contains(lines[1],"Nhấn 2"),
        "Vietnamese opening guide uses the real starter key")

    hotbar_assign(&g,1,.Berry_Seed)
    hotbar_assign(&g,6,.Wheat_Seed)
    lines=vi_begin_lines(&g)
    test_require(strings.contains(lines[1],"Nhấn 7") && !strings.contains(lines[1],"Nhấn 2"),
        "Vietnamese opening guide follows the reassigned binding")

    hotbar_assign(&g,6,.Wheat)
    lines=vi_begin_lines(&g)
    test_require(strings.contains(lines[1],"Mở túi (I)") && strings.contains(lines[1],"Enter"),
        "Vietnamese opening guide equips from the Bag when wheat is unbound")

    g.save_profile="vuon-doi"
    g.day=8
    g.plots[0]={crop=.Wheat,growth=1}
    stock := g.inv
    lines=vi_begin_lines(&g)
    test_require(lines[0]=="Ngày 8 · Nông trại vuon-doi." && strings.contains(lines[3],"đã chín") &&
        g.inv==stock && g.plots[0].growth==1,
        "Vietnamese guide names the active farm, day, and real ripe crop without changing progress")

    g.inv[.Wheat]=INV_LIMIT
    lines=vi_begin_lines(&g)
    test_require(strings.contains(lines[3],"Túi chật"),"Vietnamese guide explains capacity before recommending harvest")

    g.demo_mode=true
    g.clock=DUSK
    lines=vi_begin_lines(&g)
    test_require(strings.contains(lines[0],"không lưu") && strings.contains(lines[3],"Trời đã tối"),
        "Vietnamese demo and night guidance do not promise a save")

    for line in lines do test_require(utf8.rune_count(line)<=65,"Vietnamese line fits the compact guide")
}


