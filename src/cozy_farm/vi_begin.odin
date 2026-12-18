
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
    if has(g,item,1) && can_plant_crop(seed_crop(item),g.day,g.level) do return item
    for crop in Crop {
        if crop==.None || !can_plant_crop(crop,g.day,g.level) do continue
        seed := crop_seed(crop)
        if has(g,seed,1) do return seed
    }
    if emergency_seed_available(g) do return .Wheat_Seed
    return .None
}

vi_begin_seed_key :: proc(g: ^Game, seed: Item) -> int {
    if seed==.None do return 0
    for slot in 1..<len(TOOL_ITEMS) {
        if hotbar_at(g,slot)==seed do return slot+1
    }
    return 0
}

vi_begin_plant_line :: proc(g: ^Game) -> string {
    seed := vi_begin_focus_seed(g)
    ledger := farm_ledger(g)
    if ledger.plots_empty==0 {
        if ledger.plots_ready>0 do return "Ruộng đã kín. Thu hoạch cây chín trước khi gieo tiếp."
        return "Ruộng đã kín. Đợi cây lớn rồi thu hoạch."
    }
    if seed==.None do return "Chưa có hạt giống gieo được trong mùa này."
    seed_name := vi_begin_seed_label(seed_crop(seed))
    if selected_item(g)==seed {
        if pad_hint_ready() do return fmt.tprintf("Đã chọn %s. Bấm A ở ô đất trống.",seed_name)
        return fmt.tprintf("Đã chọn %s. Nhấn E ở ô đất trống.",seed_name)
    }
    key := vi_begin_seed_key(g,seed)
    if key>0 {
        if pad_hint_ready() do return fmt.tprintf("Chọn ô %d bằng LB/RB: %s. Bấm A để gieo.",key,seed_name)
        return fmt.tprintf("Nhấn %d chọn %s, rồi E ở ô đất trống.",key,seed_name)
    }
    if pad_hint_ready() {
        if int(seed)>BAG_ROWS_PER_PAGE do return fmt.tprintf("Y mở túi, RB sang trang 2. Chọn %s, bấm A.",seed_name)
        return fmt.tprintf("Y mở túi. Chọn %s, rồi bấm A.",seed_name)
    }
    if int(seed)>BAG_ROWS_PER_PAGE do return fmt.tprintf("Mở túi (I), PgDn, chọn %s, rồi Enter.",seed_name)
    return fmt.tprintf("Mở túi (I), chọn %s, rồi nhấn Enter.",seed_name)
}

vi_begin_day_line :: proc(g: ^Game) -> string {
    info := quest_profile_help_info(g)
    if info.mode==.Demo do return fmt.tprintf("Ngày %d · Chơi thử, không lưu tiến trình.",g.day)
    if info.mode==.Main do return fmt.tprintf("Ngày %d · Nông trại chính.",g.day)
    return fmt.tprintf("Ngày %d · Nông trại %s.",g.day,info.name)
}

vi_begin_next_line :: proc(g: ^Game) -> string {
    plan := quest_daily_plan(g)
    if night(g.clock) {
        if plan.orders.ready>0 do return "Có đơn giao được tối nay. Hãy giao trước khi ngủ."
        if plan.orders.due>0 do return "Có đơn đến hạn tối nay. Kiểm tra trước khi ngủ."
        return "Trời đã tối. Về giường trong nhà để sang ngày mới."
    }
    #partial switch plan.now.kind {
    case .Deliver: return "Có đơn giao được hôm nay. Nhấn M để tìm người nhận."
    case .Harvest: return "Có cây đã chín. Ghé ô đất để thu hoạch."
    case .Collect: return "Có sản phẩm đã sẵn sàng. Ghé chuồng hoặc tổ ong."
    case .Feed: return "Vật nuôi đang đói. Chọn phần thức ăn dư trong túi."
    case .Sell: return "Túi chật. Bán phần dư ở chợ để có chỗ thu hoạch."
    case .Fertilize: return "Bón phân cho cây đang lớn để chừa chỗ trong túi."
    }
    if emergency_seed_available(g) do return "Hết hạt và tiền: có thể gieo một ô lúa mì cứu trợ."
    if vi_begin_focus_seed(g)==.None && seed_reason(g,.Wheat_Seed,1)=="" {
        return "Ghé quầy hạt giống ở làng. Lúa mì gieo được quanh năm."
    }
    if g.day==1 && g.level==0 do return "Bắt đầu ở ô đất trống gần nhà."
    return "Mở bản đồ (M) để xem việc hôm nay và ghim điểm đến."
}

vi_begin_lines :: proc(g: ^Game) -> [4]string {
    return {
        vi_begin_day_line(g),
        vi_begin_plant_line(g),
        "Gieo, thu hoạch rồi bán phần dư; chừa lúa mì cho gà.",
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


