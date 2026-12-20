package cozy_farm_runtime

import "core:fmt"
import "core:strings"

vi_farm_brief :: proc(g: ^Game) -> [2]string {
    ledger := farm_ledger(g)
    line := fmt.tprintf("%d ô trống, %d ô đã chín.",ledger.plots_empty,ledger.plots_ready)
    if ledger.animals_hungry>0 {
        line = fmt.tprintf("%d ô trống, %d ô đã chín, %d vật nuôi đang đói.",
            ledger.plots_empty,ledger.plots_ready,ledger.animals_hungry)
    }
    return {line,vi_farm_priority(g,ledger)}
}

vi_farm_priority :: proc(g:^Game,ledger:Farm_Ledger)->string {
    return vi_farm_priority_for(g,ledger,pad_hint_ready())
}

vi_farm_priority_for :: proc(g:^Game,ledger:Farm_Ledger,pad:bool)->string {
    survey:=quest_daily_survey(g)
    if survey.first_plot>=0 {
        name:=vi_farm_crop(g.plots[survey.first_plot].crop)
        return fmt.tprintf("Về trại thu hoạch %s; túi còn chỗ.",name) if g.area==.Town else
            fmt.tprintf("Đến ô %d để thu hoạch %s; túi còn chỗ.",survey.first_plot+1,name)
    }
    if survey.first_beast!=.None {
        return fmt.tprintf("Về trại lấy sản phẩm ở %s.",vi_farm_pen(survey.first_beast)) if g.area==.Town else
            fmt.tprintf("Lấy sản phẩm ở %s; túi còn chỗ.",vi_farm_pen(survey.first_beast))
    }
    if ledger.plots_ready>0 || ledger.animals_ready>0 {
        if survey.blocked[.Fertilizer] {return "Túi đầy phân bón; chừa chỗ trước khi thu sản phẩm."}
        return "Có đồ đã sẵn; chừa chỗ trong túi trước khi thu."
    }
    if night(g.clock) && g.day==LAST_PLAYABLE_DAY {
        if g.demo_mode {return "Bạn vẫn có thể đi dạo. Chơi thử không lưu tiến trình."}
        if g.save_locked {return "Hết nắng ngày cuối. Hồ sơ này đang khóa lưu."}
        return "Hết nắng ngày cuối. Bạn vẫn có thể lưu thủ công."
    }
    beast, count := vi_feed_ready(g)
    if count>0 {
        pen:=vi_farm_pen(beast)
        if g.area==.Town {return fmt.tprintf("Về trại tới %s; thức ăn đủ cho %d con.",pen,count)}
        return fmt.tprintf("Tay không, bấm A ở %s; thức ăn đủ cho %d con.",pen,count) if pad else
            fmt.tprintf("Tay không, nhấn E ở %s; thức ăn đủ cho %d con.",pen,count)
    }
    if night(g.clock) do return "Về nhà ngủ để cây tiếp tục lớn vào sáng mai."
    if ledger.plots_empty<=0 {
        return "Ngày cuối: theo dõi cây có thể chín trước tối." if g.day==LAST_PLAYABLE_DAY else
            "Chờ thu hoạch để có ô trống cho vụ tiếp theo."
    }

    calendar := planting_calendar(g)
    crop := vi_farm_next_crop(&calendar)
    if crop!=.None {
        if g.area==.Town {return fmt.tprintf("Về trại gieo %s; túi còn %d hạt.",vi_farm_crop(crop),calendar.rows[crop].seed_stock)}
        if calendar.rows[crop].harvest_day<0 {
            return fmt.tprintf("Gieo và bón ngay để %s kịp chín.",vi_farm_crop(crop))
        }
        return fmt.tprintf("Gieo %s: còn %d hạt trong túi.",vi_farm_crop(crop),calendar.rows[crop].seed_stock)
    }
    if stored:=vi_begin_chest_seed(g); stored!=.None {
        return fmt.tprintf("Về trại lấy %d hạt %s ở rương.",g.stash[stored],vi_farm_crop(seed_crop(stored))) if g.area==.Town else
            ("LB+B: mở rương cạnh nhà để lấy hạt." if pad else "B: mở rương cạnh nhà để lấy hạt.")
    }
    if g.day==LAST_PLAYABLE_DAY && !vi_begin_can_finish_seed(g,.Wheat) {
        return "Ngày cuối: không đủ nắng cho vụ lúa mì mới."
    }
    if calendar.seed_recovery_available do return "Chọn hạt lúa mì trong Túi để gieo hạt cứu hộ."
    if g.coins>=seed_price(.Wheat_Seed) do return "Mua hạt lúa mì ở quầy hạt giống; gieo quanh năm."
    if !farm_cannot_buy_wheat_seed(g) do return "Bán ít nông sản ở chợ để mua hạt lúa mì."
    return "Chờ cây đang lớn; giữ lại hạt giống cho vụ sau."
}

vi_farm_next_crop :: proc(calendar: ^Planting_Calendar) -> (best: Crop) {
    best_day,best_time:=max(int),max(int)
    for row,crop in calendar.rows {
        if crop==.None || row.status!=.Plant_Now do continue
        day,seconds:=row.harvest_day,row.harvest_clock_seconds
        if day<0 {day,seconds=row.fertilized_harvest_day,row.fertilized_harvest_clock_seconds}
        if day<0 {continue}
        if day<best_day || (day==best_day && seconds<best_time) {
            best,best_day,best_time=crop,day,seconds
        }
    }
    return
}

vi_feed_ready :: proc(g: ^Game) -> (beast: Beast, count: int) {
    for candidate in Beast {
        if candidate==.None || g.level<beast_unlock(candidate) do continue
        plan:=care_feed_plan(g,candidate)
        if plan.supplied>0 do return candidate,plan.supplied
    }
    return
}

vi_farm_crop :: proc(crop: Crop) -> string {
    switch crop {
    case .None: return ""
    case .Wheat: return "lúa mì"
    case .Berry: return "dâu"
    case .Melon: return "dưa"
    case .Pumpkin: return "bí ngô"
    case .Snow_Turnip: return "củ cải tuyết"
    case .Sunflower: return "hướng dương"
    case .Moon_Plum: return "mận trăng"
    }
    return ""
}

vi_farm_pen :: proc(beast: Beast) -> string {
    switch beast {
    case .None: return "chuồng"
    case .Chicken: return "chuồng gà"
    case .Duck: return "ao vịt"
    case .Cow: return "chuồng bò"
    case .Sheep: return "chuồng cừu"
    case .Bee: return "tổ ong"
    }
    return "chuồng"
}

vi_farm_chars :: proc(text: string) -> int {
    count := 0
    for _ in text { count += 1 }
    return count
}

test_vi_farm_brief :: proc() {
    g := new_game()
    initial := g.inv
    lines := vi_farm_brief(&g)
    test_require(strings.contains(lines[0],"6 ô trống") && strings.contains(lines[0],"0 ô đã chín") &&
        strings.contains(lines[1],"Gieo lúa mì") && strings.contains(lines[1],"6 hạt") &&
        g.inv==initial, "vi farm brief reports real beginner plots and seed stock without mutation")
    g.level=1; g.inv[.Melon]=1
    g.animals[0]={kind=.Duck}; g.animals[1]={kind=.Duck}
    lines = vi_farm_brief(&g)
    test_require(strings.contains(lines[0],"2 vật nuôi đang đói") && strings.contains(lines[1],"ao vịt") &&
        strings.contains(lines[1],"đủ cho 1 con") && g.inv[.Melon]==1 &&
        vi_farm_chars(lines[0])<=65 && vi_farm_chars(lines[1])<=65,
        "vi farm brief quotes actual feedable ducks and keeps both localized lines short")
    g.plots[0]={crop=.Wheat,growth=1}
    g.clock=DUSK
    lines = vi_farm_brief(&g)
    test_require(strings.contains(lines[0],"1 ô đã chín") && strings.contains(lines[1],"thu hoạch"),
        "vi farm brief prioritizes real ripe crop over bedtime or feeding")
    g.plots[0]={}; g.animals[0]={kind=.Duck,progress=1}
    lines = vi_farm_brief(&g)
    test_require(strings.contains(lines[1],"sản phẩm"),
        "vi farm brief prioritizes collectable animal product")
    test_vi_farm_brief_blocked()
    test_vi_feed_excludes_paid_and_pickup()
}

test_vi_feed_excludes_paid_and_pickup :: proc() {
    g:=Game{day=1,level=2}
    g.inv[.Wheat]=3
    g.animals[0]={kind=.Chicken,progress=0.9999}
    g.animals[1]={kind=.Duck,progress=1}
    g.animals[2]={kind=.Duck}
    beast,count:=vi_feed_ready(&g)
    test_require(beast==.None && count==0,
        "Vietnamese brief offers no feeding for a paid bird or a pen queued to collect")
    g.animals[3]={kind=.Cow,progress=0.999}
    beast,count=vi_feed_ready(&g)
    test_require(beast==.Cow && count==1 && g.inv[.Wheat]==3,
        "Vietnamese brief chooses a truly hungry pen without spending the quote")
}

test_vi_farm_brief_blocked :: proc() {
    g := Game{day=1,level=0}
    g.inv[.Moon_Plum_Seed]=1
    lines := vi_farm_brief(&g)
    test_require(strings.contains(lines[1],"hạt cứu hộ") && !strings.contains(lines[1],"mận trăng") &&
        g.inv[.Wheat_Seed]==0, "vi farm brief offers only real rescue when rare seed is blocked")
    g.coins=6
    lines = vi_farm_brief(&g)
    test_require(strings.contains(lines[1],"Mua hạt lúa mì") && !strings.contains(lines[1],"hạt cứu hộ"),
        "vi farm brief sends solvent farm to seed counter")
    for i in 0..<plot_capacity(g.level) { g.plots[i]={crop=.Wheat,growth=0.5} }
    lines = vi_farm_brief(&g)
    test_require(strings.contains(lines[0],"0 ô trống") && strings.contains(lines[1],"Chờ thu hoạch") &&
        !strings.contains(lines[1],"Gieo") && !strings.contains(lines[1],"giây"),
        "vi farm brief avoids sow or timing claims when all plots are occupied")
    g.clock=500
    lines = vi_farm_brief(&g)
    test_require(strings.contains(lines[1],"ngủ") && !strings.contains(lines[1],"giây"),
        "vi farm brief points to dawn when work is blocked by night")
}

