package cozy_farm_runtime

import rl "vendor:raylib"
import "core:fmt"
import "core:strings"

season_name :: proc(i:int)->cstring {
    names:=[4]cstring{"Spring","Summer","Autumn","Winter"}
    if i<0 {return "Any season"}
    return names[clamp(i,0,3)]
}
calendar_status_text :: proc(status:Planting_Status)->cstring {
    switch status {
    case .Locked: return "Level locked"
    case .Out_Of_Season: return "Out of season"
    case .No_Seed: return "Need seeds"
    case .No_Plot: return "No free plot"
    case .Recovery_Seed: return "Recovery available"
    case .Plant_Now: return "Can plant"
    case .No_Future_Season: return "No sowing window"
    }
    return ""
}
calendar_window :: proc()->rl.Rectangle {
    return {f32(rl.GetScreenWidth()-858)/2,f32(rl.GetScreenHeight()-482)/2,858,482}
}
calendar_row_bounds :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {
    return {r.x+22,r.y+119+37*f32(i),r.width-44,33}
}
calendar_update :: proc(s:^Session) {
    count:=int(Crop.Moon_Plum)
    s.calendar_index=(clamp(s.calendar_index,0,count-1)+int(ui_down())-int(ui_up())+count)%count
    if frame_mouse_pressed(.LEFT) {
        r:=calendar_window()
        cursor:=rl.GetMousePosition()
        for i in 0..<count {
            if rl.CheckCollisionPointRec(cursor,calendar_row_bounds(r,i)) {s.calendar_index=i;return}
        }
    }
}
calendar_status_vi :: proc(status:Planting_Status)->string {
    switch status {
    case .Locked: return "Chưa đủ cấp"
    case .Out_Of_Season: return "Trái mùa"
    case .No_Seed: return "Thiếu hạt"
    case .No_Plot: return "Hết ô trống"
    case .Recovery_Seed: return "Có hạt cứu trợ"
    case .Plant_Now: return "Có thể gieo"
    case .No_Future_Season: return "Hết vụ gieo"
    }
    return ""
}
calendar_season_vi :: proc(idx:int)->string {
    return "Quanh năm" if idx<0 else LOCALE_FARM_SEASONS[clamp(idx,0,3)]
}
calendar_draw_row :: proc(r:rl.Rectangle,row:Planting_Calendar_Row,selected,vi:bool) {
    ink:=BAG_CREAM if selected else BAG_INK
    fill:=BAG_DEEP if selected else BAG_SOFT
    rl.DrawRectangleRounded(r,0.20,6,fill)
    x,y:=i32(r.x),i32(r.y)
    locale_ui_text(vi,item_name(row.seed),chest_vi_item(row.seed),x+11,y+6,15,ink)
    locale_ui_text(vi,season_name(row.season_required),calendar_season_vi(row.season_required),x+229,y+6,15,ink)
    rl.DrawText(fmt.ctprintf("%d",row.seed_stock),x+353,y+8,15,ink)
    rl.DrawText(fmt.ctprintf("%d",row.chest_seed_stock),x+415,y+8,15,ink)
    rl.DrawText(fmt.ctprintf("%d",row.unlock_level),x+487,y+8,15,ink)
    locale_ui_text(vi,calendar_status_text(row.status),calendar_status_vi(row.status),x+545,y+6,15,ink)
    if row.days_until_season>0 {
        locale_ui_text(vi,fmt.ctprintf("In %dd",row.days_until_season),
            fmt.tprintf("Còn %d ngày",row.days_until_season),x+697,y+6,13,ink)
    }
}
calendar_detail :: proc(row:Planting_Calendar_Row)->cstring {
    if row.days_until_season<0 {return "No reachable sowing date for this crop."}
    if row.sow_day<0 {return "Forecast appears once a sowing date is possible."}
    if row.harvest_day<0 {
        if row.fertilized_harvest_day<0 {return "Not enough daylight left to harvest this sowing."}
        return fmt.ctprintf("Sow day %d  /  Harvest day %d +%ds only with fertilizer",
            row.sow_day,row.fertilized_harvest_day,row.fertilized_harvest_clock_seconds)
    }
    if row.fertilized_harvest_day<0 {
        return fmt.ctprintf("Sow day %d  /  Harvest day %d at %ds after dawn",row.sow_day,row.harvest_day,row.harvest_clock_seconds)
    }
    return fmt.ctprintf("Sow day %d  /  Harvest day %d +%ds  /  Fertilized day %d +%ds",row.sow_day,row.harvest_day,row.harvest_clock_seconds,row.fertilized_harvest_day,row.fertilized_harvest_clock_seconds)
}
calendar_detail_vi :: proc(row:Planting_Calendar_Row)->string {
    if row.days_until_season<0 {return "Không còn ngày gieo được loại cây này."}
    if row.sow_day<0 {return "Chưa có ngày gieo; dự báo thu hoạch sẽ hiện khi có thể gieo."}
    if row.harvest_day<0 {
        if row.fertilized_harvest_day<0 {return "Không còn đủ thời gian ban ngày để thu hoạch."}
        return fmt.tprintf("Gieo ngày %d | Thu ngày %d +%ds chỉ khi bón phân",
            row.sow_day,row.fertilized_harvest_day,row.fertilized_harvest_clock_seconds)
    }
    if row.fertilized_harvest_day<0 {
        return fmt.tprintf("Gieo ngày %d  |  Thu ngày %d, sau bình minh %d giây",row.sow_day,row.harvest_day,row.harvest_clock_seconds)
    }
    return fmt.tprintf("Gieo ngày %d  |  Thu ngày %d +%ds  |  Bón phân: ngày %d +%ds",
        row.sow_day,row.harvest_day,row.harvest_clock_seconds,row.fertilized_harvest_day,row.fertilized_harvest_clock_seconds)
}
calendar_plan_line :: proc(row:Planting_Calendar_Row,vi:bool)->string {
    last:="Year-round sowing" if row.season_required<0 else "No later sowing window" if row.season_last_plant_day<0 else fmt.tprintf("Last sowing day: %d",row.season_last_plant_day)
    prefix:=fmt.tprintf("Plantable now: %d  |  %s",row.plantable_now,last)
    if vi {
        last="Gieo quanh năm" if row.season_required<0 else "Không còn vụ gieo" if row.season_last_plant_day<0 else fmt.tprintf("Gieo muộn nhất: ngày %d",row.season_last_plant_day)
        prefix=fmt.tprintf("Gieo ngay: %d ô  |  %s",row.plantable_now,last)
    }
    if row.status==.Recovery_Seed {
        return fmt.tprintf("%s  |  Có 1 hạt cứu trợ",prefix) if vi else fmt.tprintf("%s  |  One recovery seed",prefix)
    }
    if row.fertilizer_saved_seconds>=0 {
        return fmt.tprintf("%s  |  Bón phân nhanh hơn %d giây",prefix,row.fertilizer_saved_seconds) if vi else
            fmt.tprintf("%s  |  Fertilizer saves %ds of daylight",prefix,row.fertilizer_saved_seconds)
    }
    return prefix
}
calendar_draw :: proc(s:^Session) {
    cal:=planting_calendar(&s.game)
    r:=calendar_window()
    x,y:=i32(r.x),i32(r.y)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,164})
    rl.DrawRectangleRounded(r,0.08,12,BAG_CREAM)
    if s.game.vi_ui {vi_draw(locale_farm_calendar_title(),x+24,y+18,26,BAG_INK)} else {rl.DrawText("PLANTING CALENDAR",x+24,y+20,30,BAG_INK)}
    panel_pin_draw(s,r)
    if s.game.vi_ui {vi_draw(locale_farm_season_line(&s.game),x+24,y+61,17,BAG_INK)} else {
        season_next:="No next season" if cal.days_to_next_season<0 else fmt.tprintf("Next season in %dd",cal.days_to_next_season)
        rl.DrawText(fmt.ctprintf("%s day %d  /  %s  /  %d free plots",season_name(cal.season_index),cal.season_day,season_next,cal.empty_plots),x+24,y+64,17,BAG_INK)
    }
    vi:=s.game.vi_ui
    locale_ui_text(vi,"Seed","Hạt giống",x+33,y+96,14,BAG_INK)
    locale_ui_text(vi,"Season","Mùa",x+251,y+96,14,BAG_INK)
    locale_ui_text(vi,"Bag","Túi",x+375,y+96,14,BAG_INK)
    locale_ui_text(vi,"Chest","Rương",x+437,y+96,14,BAG_INK)
    locale_ui_text(vi,"Level","Cấp",x+509,y+96,14,BAG_INK)
    locale_ui_text(vi,"Status","Trạng thái",x+567,y+96,14,BAG_INK)
    for i in 1..=int(Crop.Moon_Plum) {
        calendar_draw_row(calendar_row_bounds(r,i-1),cal.rows[Crop(i)],i-1==s.calendar_index,vi)
    }
    crop:=Crop(clamp(s.calendar_index+1,1,int(Crop.Moon_Plum)))
    pick:=cal.rows[crop]
    locale_ui_text(vi,calendar_detail(pick),calendar_detail_vi(pick),x+24,y+388,15,BAG_INK)
    plan:=calendar_plan_line(pick,vi)
    locale_ui_text(vi,fmt.ctprintf("%s",plan),plan,x+24,y+414,14,BAG_DEEP)
    cycles:=calendar_dusk_cycles_copy(calendar_dusk_cycles(&s.game,crop,cal.empty_plots),vi)
    locale_ui_text(vi,fmt.ctprintf("%s",cycles),cycles,x+24,y+431,13,BAG_DEEP)
    if pad_hint_ready() {
        locale_ui_text(vi,"D-pad up/down: crop | Bag seeds only | B: close",
            "D-pad lên/xuống: chọn cây | Chỉ gieo bằng hạt trong túi | B: đóng",x+24,y+448,14,BAG_INK)
    } else {
        locale_ui_text(vi,"Up/down or click: crop | Bag seeds only | C/Esc: close",
            "Lên/xuống hoặc bấm: chọn cây | Chỉ gieo bằng hạt trong túi | C/Esc: đóng",x+24,y+448,14,BAG_INK)
    }
}
save_health_label :: proc(status:Save_Health_Status)->cstring {
    switch status {
    case .Missing: return "No file"
    case .Valid_V1: return "Readable legacy V1"
    case .Valid_V2: return "Readable V2"
    case .Valid_V3: return "Readable V3"
    case .Valid_V4: return "Readable V4"
    case .Valid_V5: return "Readable V5"
    case .Valid_V6: return "Readable V6"
    case .Malformed: return "Unreadable / malformed"
    case .Unsupported: return "Newer or unsupported format"
    case .Unavailable: return "Could not inspect"
    }
    return "Unknown"
}
show_save_health :: proc(s:^Session,from_profile:=false) {
    s.save_health_from_profile=from_profile
    s.game.panel=.Save_Health
    s.save_review_open=false
    s.game.save_feedback.history_open=false
    s.game.save_feedback.manual_checked=false
    backup_disarm(s)
    save_feedback_observe_health(s)
}
SAVE_HEALTH_VI_TITLE :: "TÌNH TRẠNG BẢN LƯU (CHỈ XEM)"
SAVE_HEALTH_VI_DEMO :: "Chơi thử không đọc tệp lưu hay bản dự phòng."
SAVE_HEALTH_VI_UNCHECKED :: "Chưa kiểm tra tệp lưu."
SAVE_HEALTH_VI_CHANGED :: "Tệp chính đã đổi sau khi phiên này kiểm tra."
SAVE_HEALTH_VI_RECOVER :: "Đóng bảng, rồi nhấn F8 để kiểm tra bản dự phòng."
SAVE_HEALTH_VI_HEALTHY :: "Tệp chính đọc được, không cần thay."
SAVE_HEALTH_VI_PRIMARY_NEW :: "Tệp chính chưa được hỗ trợ, nên được giữ nguyên."
SAVE_HEALTH_VI_PRIMARY_UNSAFE :: "Chưa thể thay tệp chính một cách an toàn."
SAVE_HEALTH_VI_BACKUP_MISSING :: "Không tìm thấy bản dự phòng."
SAVE_HEALTH_VI_BACKUP_INVALID :: "Bản dự phòng không hợp lệ."
SAVE_HEALTH_VI_BACKUP_NEW :: "Phiên bản dự phòng chưa được hỗ trợ."
SAVE_HEALTH_VI_BACKUP_UNAVAILABLE :: "Không kiểm tra được bản dự phòng."

save_health_recovery_reason :: proc(h:Save_Health_Summary,vi:bool)->string {
    if h.can_restore && save_health_usable(h.backup) && (h.primary==.Missing || h.primary==.Malformed) {
        return SAVE_HEALTH_VI_RECOVER if vi else "Close this panel, then press F8 to review backup."
    }
    if save_health_usable(h.primary) {
        return SAVE_HEALTH_VI_HEALTHY if vi else "The primary is readable; no replacement is offered."
    }
    if h.primary==.Unsupported {
        return SAVE_HEALTH_VI_PRIMARY_NEW if vi else "The unsupported primary is left untouched."
    }
    if h.primary==.Unavailable {
        return SAVE_HEALTH_VI_PRIMARY_UNSAFE if vi else "The primary could not be safely inspected."
    }
    #partial switch h.backup {
    case .Missing: return SAVE_HEALTH_VI_BACKUP_MISSING if vi else "No backup was found."
    case .Malformed: return SAVE_HEALTH_VI_BACKUP_INVALID if vi else "The backup is invalid."
    case .Unsupported: return SAVE_HEALTH_VI_BACKUP_NEW if vi else "The backup version is unsupported."
    case .Unavailable: return SAVE_HEALTH_VI_BACKUP_UNAVAILABLE if vi else "The backup could not be inspected."
    }
    return SAVE_HEALTH_VI_PRIMARY_UNSAFE if vi else "The primary cannot be safely replaced now."
}
SAVE_HEALTH_VI_COMPARE_NOTE :: "Không ghi tệp. So sánh có thể gồm tiến độ chưa lưu."
SAVE_HEALTH_VI_KEYS :: "F12 hoặc Esc/B: đóng bảng"

Save_Health_Vi_Copy :: struct {notice, primary, backup, conflict, recovery: string}

save_health_vi_label :: proc(status: Save_Health_Status) -> string {
    switch status {
    case .Missing: return "Không có tệp"
    case .Valid_V1: return "Đọc được V1 (bản cũ)"
    case .Valid_V2: return "Đọc được V2"
    case .Valid_V3: return "Đọc được V3"
    case .Valid_V4: return "Đọc được V4"
    case .Valid_V5: return "Đọc được V5"
    case .Valid_V6: return "Đọc được V6"
    case .Malformed: return "Dữ liệu không hợp lệ"
    case .Unsupported: return "Định dạng chưa được hỗ trợ"
    case .Unavailable: return "Không kiểm tra được"
    }
    return "Không rõ"
}

// Formatting only, based on the already observed status. A recovery hint
// is not an action; F8 checks again after the player leaves this screen.
save_health_vi_copy :: proc(h: Save_Health_Summary, checked, demo: bool) -> Save_Health_Vi_Copy {
    if demo { return {notice = SAVE_HEALTH_VI_DEMO} }
    if !checked { return {notice = SAVE_HEALTH_VI_UNCHECKED} }
    lines := Save_Health_Vi_Copy{
        primary = fmt.tprintf("Tệp chính: %s", save_health_vi_label(h.primary)),
        backup = fmt.tprintf("Bản dự phòng: %s", save_health_vi_label(h.backup)),
        recovery = save_health_recovery_reason(h,true),
    }
    if h.comparable && h.conflict {lines.conflict=SAVE_HEALTH_VI_CHANGED}
    return lines
}

draw_save_health_vi :: proc(s: ^Session, x, y: i32, ink:rl.Color) {
    text := save_health_vi_copy(s.save_health, s.save_health_checked, s.game.demo_mode)
    vi_draw(SAVE_HEALTH_VI_TITLE, x+26, y+23, 28, ink)
    if text.notice != "" { vi_draw(text.notice, x+26, y+109, 19, ink) }
    else {
        vi_draw(text.primary, x+26, y+96, 20, ink)
        vi_draw(text.backup, x+26, y+133, 20, ink)
        vi_draw(text.conflict, x+26, y+184, 18, ink)
        vi_draw(text.recovery, x+26, y+219, 18, ink)
    }
    vi_draw(SAVE_HEALTH_VI_COMPARE_NOTE, x+26, y+268, 16, ink)
    _,vi:=save_health_back_copy(s)
    vi_draw(vi, x+26, y+307, 16, ink)
}

save_health_vi_fits :: proc(text: string, size: i32) -> bool {
    return vi_supported(text) && vi_width(text, size) <= 600
}

test_locale_save_health :: proc() {
    versions := [6]Save_Health_Status{.Valid_V1, .Valid_V2, .Valid_V3, .Valid_V4, .Valid_V5, .Valid_V6}
    for status, i in versions {
        version := fmt.tprintf("V%d", i+1)
        loc := save_health_vi_copy({primary = status, backup = status}, true, false)
        want := fmt.tprintf("Đọc được %s%s", version, " (bản cũ)" if i == 0 else "")
        test_require(save_health_vi_label(status) == want &&
            loc.primary == fmt.tprintf("Tệp chính: %s", want) && loc.backup == fmt.tprintf("Bản dự phòng: %s", want),
            "Vietnamese status columns show the exact source version")
    }
    test_require(save_health_vi_label(.Missing) == "Không có tệp" &&
        save_health_vi_label(.Malformed) == "Dữ liệu không hợp lệ" &&
        save_health_vi_label(.Unsupported) == "Định dạng chưa được hỗ trợ" &&
        save_health_vi_label(.Unavailable) == "Không kiểm tra được",
        "Vietnamese summary distinguishes missing, malformed, unsupported and unavailable saves")

    relative := Save_Health_Summary{primary = .Malformed, backup = .Valid_V2, comparable = true, conflict = true, can_restore = true}
    actual := save_health_vi_copy(relative, true, false)
    test_require(actual.conflict == SAVE_HEALTH_VI_CHANGED && actual.recovery == SAVE_HEALTH_VI_RECOVER &&
        strings.contains(actual.recovery, "Đóng bảng") && strings.contains(actual.recovery, "F8"),
        "detected changes are relative to the session and recovery only starts after closing summary")
    relative.comparable = false
    no_compare := save_health_vi_copy(relative, true, false)
    test_require(no_compare.conflict == "" && no_compare.recovery == actual.recovery,
        "unknown session stamp cannot make a change claim or remove independently available recovery")
    relative.primary = .Unsupported
    future := save_health_vi_copy(relative, true, false)
    relative.primary, relative.backup = .Missing, .Malformed
    invalid_backup := save_health_vi_copy(relative, true, false)
    unarchivable := save_health_vi_copy({primary = .Malformed, backup = .Valid_V3}, true, false)
    test_require(future.recovery == SAVE_HEALTH_VI_PRIMARY_NEW &&
        invalid_backup.recovery == SAVE_HEALTH_VI_BACKUP_INVALID && unarchivable.recovery == SAVE_HEALTH_VI_PRIMARY_UNSAFE,
        "Vietnamese summary offers no recovery for an unsupported or unarchivable primary or an invalid backup")

    demo := save_health_vi_copy(relative, true, true)
    unchecked := save_health_vi_copy(relative, false, false)
    test_require(demo == (Save_Health_Vi_Copy{notice = SAVE_HEALTH_VI_DEMO}) &&
        unchecked == (Save_Health_Vi_Copy{notice = SAVE_HEALTH_VI_UNCHECKED}),
        "Vietnamese demo or unchecked summary never presents cached file status or recovery")
    widths_ok := true
    for status in Save_Health_Status {
        loc := save_health_vi_copy({primary = status, backup = status, comparable = true, conflict = true}, true, false)
        if !save_health_vi_fits(loc.primary, 20) || !save_health_vi_fits(loc.backup, 20) ||
            !save_health_vi_fits(loc.conflict, 18) || !save_health_vi_fits(loc.recovery, 18) {
            widths_ok = false
        }
    }
    test_require(widths_ok && save_health_vi_fits(SAVE_HEALTH_VI_TITLE, 28) &&
        save_health_vi_fits(SAVE_HEALTH_VI_DEMO, 19) && save_health_vi_fits(SAVE_HEALTH_VI_UNCHECKED, 19) &&
        save_health_vi_fits(SAVE_HEALTH_VI_RECOVER, 18) && save_health_vi_fits(SAVE_HEALTH_VI_COMPARE_NOTE, 16) &&
        save_health_vi_fits(SAVE_HEALTH_VI_KEYS, 16) && strings.contains(SAVE_HEALTH_VI_COMPARE_NOTE, "chưa lưu"),
        "Vietnamese glyphs fit the original summary and warn that comparison can include unsaved play")
}

draw_save_health :: proc(s:^Session) {
    x,y:=(rl.GetScreenWidth()-652)/2,(rl.GetScreenHeight()-353)/2
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,164})
    colors:=save_ui_palette(s.game.high_contrast)
    rl.DrawRectangleRounded({f32(x),f32(y),652,353},0.09,12,colors.paper)
    defer save_health_toggle_draw(s)
    if s.game.vi_ui {draw_save_health_vi(s,x,y,colors.ink);return}
    rl.DrawText("SAVE HEALTH (READ ONLY)",x+26,y+23,28,colors.ink)
    if s.game.demo_mode || !s.save_health_checked {
        notice:cstring="Save files have not been checked."
        if s.game.demo_mode {notice="Demo mode does not inspect progress files."}
        rl.DrawText(notice,x+26,y+109,19,colors.ink)
    } else {
        h:=s.save_health
        rl.DrawText(fmt.ctprintf("Primary: %s",save_health_label(h.primary)),x+26,y+96,20,colors.ink)
        rl.DrawText(fmt.ctprintf("Backup: %s",save_health_label(h.backup)),x+26,y+133,20,colors.ink)
        if h.comparable && h.conflict {rl.DrawText("Primary changed since this session read it.",x+26,y+184,18,colors.ink)}
        rl.DrawText(fmt.ctprintf("%s",save_health_recovery_reason(h,false)),x+26,y+219,18,colors.ink)
    }
    rl.DrawText("Nothing is changed by this panel.",x+26,y+268,16,colors.ink)
    en,_:=save_health_back_copy(s)
    rl.DrawText(en,x+26,y+307,16,colors.ink)
}
capture_overnight_panels :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game()
    g.level=3;g.day=13;g.clock=440;g.demo_mode=true
    g.inv[.Berry_Seed]=4;g.inv[.Melon_Seed]=3
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3}
    s.game.panel=.Calendar
    s.calendar_index=int(Crop.Melon)-1
    s.game.stash[.Melon_Seed]=12; s.game.inv[.Fertilizer]=1
    qa_render_panel(&s,"qa-calendar.png")
    s.game.vi_ui=true
    qa_render_panel(&s,"qa-calendar-planning-vi.png")
    s.game.day=28; s.calendar_index=int(Crop.Berry)-1; s.game.inv[.Berry_Seed]=0; s.game.stash[.Berry_Seed]=4
    qa_render_panel(&s,"qa-calendar-spring-vi.png")
    s.game.day=LAST_PLAYABLE_DAY;s.game.clock=DUSK-70;s.calendar_index=int(Crop.Wheat)-1
    qa_render_panel(&s,"qa-calendar-final-day-vi.png")
    show_save_health(&s)
    qa_render_panel(&s,"qa-save-health.png")
    capture_farm_batch_hint()
}
capture_farm_batch_hint :: proc() {
    g:=new_game()
    g.demo_mode=true; g.level=1; g.player=plot_pos(1); g.clock=30
    g.inv[.Wheat]=INV_LIMIT-1; g.inv[.Berry]=INV_LIMIT
    g.plots[0]={crop=.Berry,growth=1}; g.plots[1]={crop=.Wheat,growth=1}
    g.plots[2]={crop=.Wheat,growth=1}; g.plots[10]={crop=.Berry,growth=1}
    g.animals[0]={kind=.Chicken,progress=0.9999}
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    rl.PlayAutomationEvent({type=QA_MOUSE_POS,params={0,0,0,0}})
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.LEFT_SHIFT),0,0,0}})
    qa_render_panel(&s,"qa-farm-batch-space.png")
    qa_press_key(&s,.E)
    test_require(s.game.plots==g.plots && s.game.inv==g.inv,"Shift+E with a full crop stack leaves the whole batch on the farm")
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.LEFT_SHIFT),0,0,0}})
}
test_overnight_panels :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game()
    g.demo_mode=true
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.C)
    test_require(s.game.panel==.Calendar,"C opens planting calendar")
    before:=s.game.clock
    qa_press_key(&s,.DOWN)
    test_require(s.calendar_index==1 && s.game.clock==before,"calendar selects rows without advancing farm time")
    g0:=s.game
    r:=calendar_row_bounds(calendar_window(),int(Crop.Melon)-1)
    qa_click_screen(&s,{r.x+52,r.y+12})
    test_require(s.calendar_index==int(Crop.Melon)-1 && s.game.inv==g0.inv && s.game.stash==g0.stash && s.game.clock==g0.clock,
        "calendar selection works by mouse without moving stock or advancing the clock")
    test_calendar_locale_layout()
    qa_press_key(&s,.F12)
    test_require(s.game.panel==.Save_Health && !s.save_health_checked,"F12 in demo shows status without inspecting files")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.None,"Escape returns from Save Health")
    fmt.println("QA_TEST_PASS")
}

test_calendar_locale_layout :: proc() {
    sample:=new_game()
    sample.level=4; sample.day=35000; sample.clock=477; sample.inv[.Fertilizer]=3
    for crop in Crop {if crop!=.None { sample.inv[crop_seed(crop)]=INV_LIMIT }}
    cal:=planting_calendar(&sample)
    for status in Planting_Status {
        test_require(locale_farm_glyphs_fit(calendar_status_vi(status),15,146),"Vietnamese calendar status fits narrow column")
    }
    for crop in Crop {
        if crop==.None {continue}
        row:=cal.rows[crop]
        test_require(locale_farm_glyphs_fit(chest_vi_item(row.seed),15,212) &&
            locale_farm_glyphs_fit(calendar_season_vi(row.season_required),15,114) &&
            locale_farm_glyphs_fit(calendar_status_vi(row.status),15,146) &&
            locale_farm_glyphs_fit(calendar_detail_vi(row),15,808) &&
            locale_farm_glyphs_fit(calendar_plan_line(row,true),15,808),
            "localized calendar columns, late-date forecast and plan fit without clipping")
    }
}
capture_overnight_lighting :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game()
    g.level=4;g.day=12;g.player=rl.Vector2{760,410};g.demo_mode=true
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1,true),elapsed=4,reduced_motion=true,overview=true}
    clocks:=[4]f32{20,240,455,555}
    names:=[4]cstring{"qa-dawn.png","qa-noon.png","qa-dusk.png","qa-midnight.png"}
    for frame,i in clocks {
        s.game.clock=frame
        qa_render_panel(&s,names[i])
    }
}






