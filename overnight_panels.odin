package cozy_farm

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
    if rl.IsMouseButtonPressed(.LEFT) {
        r:=calendar_window()
        cursor:=rl.GetMousePosition()
        for i in 0..<count {
            if rl.CheckCollisionPointRec(cursor,calendar_row_bounds(r,i)) {s.calendar_index=i;return}
        }
    }
}
calendar_draw_row :: proc(r:rl.Rectangle,row:Planting_Calendar_Row,selected:bool) {
    ink:=BAG_CREAM if selected else BAG_INK
    fill:=BAG_DEEP if selected else BAG_SOFT
    rl.DrawRectangleRounded(r,0.20,6,fill)
    x,y:=i32(r.x),i32(r.y)
    rl.DrawText(item_name(row.seed),x+11,y+8,16,ink)
    rl.DrawText(season_name(row.season_required),x+209,y+8,15,ink)
    rl.DrawText(fmt.ctprintf("%d",row.seed_stock),x+339,y+8,15,ink)
    rl.DrawText(fmt.ctprintf("Lv %d",row.unlock_level),x+409,y+8,15,ink)
    rl.DrawText(calendar_status_text(row.status),x+493,y+8,16,ink)
    if row.days_until_season>0 {
        rl.DrawText(fmt.ctprintf("Season in %dd",row.days_until_season),x+663,y+8,15,ink)
    }
}
calendar_detail :: proc(row:Planting_Calendar_Row)->cstring {
    if row.harvest_day<0 {
        return "Forecast appears once a sowing date is possible."
    }
    if row.fertilized_harvest_day<0 {
        return fmt.ctprintf("Sow day %d  /  Harvest day %d at %ds after dawn",row.sow_day,row.harvest_day,row.harvest_clock_seconds)
    }
    return fmt.ctprintf("Sow day %d  /  Harvest day %d +%ds  /  Fertilized day %d +%ds",row.sow_day,row.harvest_day,row.harvest_clock_seconds,row.fertilized_harvest_day,row.fertilized_harvest_clock_seconds)
}
calendar_draw :: proc(s:^Session) {
    cal:=planting_calendar(&s.game)
    r:=calendar_window()
    x,y:=i32(r.x),i32(r.y)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,164})
    rl.DrawRectangleRounded(r,0.08,12,BAG_CREAM)
    if s.game.vi_ui {vi_draw(locale_farm_calendar_title(),x+24,y+18,26,BAG_INK)} else {rl.DrawText("PLANTING CALENDAR",x+24,y+20,30,BAG_INK)}
    panel_pin_draw(s,r)
    if s.game.vi_ui {vi_draw(locale_farm_season_line(&s.game),x+24,y+61,17,BAG_INK)} else {rl.DrawText(fmt.ctprintf("%s day %d  /  Next season in %dd  /  %d free plots",season_name(cal.season_index),cal.season_day,cal.days_to_next_season,cal.empty_plots),x+24,y+64,17,BAG_INK)}
    rl.DrawText("Seed",x+33,y+99,15,BAG_INK)
    rl.DrawText("Season",x+231,y+99,15,BAG_INK)
    rl.DrawText("Bag",x+361,y+99,15,BAG_INK)
    rl.DrawText("Gate",x+431,y+99,15,BAG_INK)
    rl.DrawText("What to do",x+515,y+99,15,BAG_INK)
    for i in 1..=int(Crop.Moon_Plum) {
        calendar_draw_row(calendar_row_bounds(r,i-1),cal.rows[Crop(i)],i-1==s.calendar_index)
    }
    pick:=cal.rows[Crop(clamp(s.calendar_index+1,1,int(Crop.Moon_Plum)))]
    rl.DrawText(calendar_detail(pick),x+24,y+391,16,BAG_INK)
    if cal.seed_recovery_available {
        rl.DrawText("Starter recovery is available at an empty plot.",x+24,y+416,15,BAG_INK)
    } else {
        rl.DrawText("Forecast uses daylight seconds; no growth overnight.",x+24,y+416,15,BAG_INK)
    }
    rl.DrawText("Up/Down or D-pad: choose crop  /  C or Esc/B: close",x+24,y+449,15,BAG_INK)
}
save_health_label :: proc(status:Save_Health_Status)->cstring {
    switch status {
    case .Missing: return "No file"
    case .Valid_V1: return "Readable legacy V1"
    case .Valid_V2: return "Readable V2"
    case .Valid_V3: return "Readable V3"
    case .Valid_V4: return "Readable V4"
    case .Valid_V5: return "Readable V5"
    case .Malformed: return "Unreadable / malformed"
    case .Unsupported: return "Newer or unsupported format"
    case .Unavailable: return "Could not inspect"
    }
    return "Unknown"
}
show_save_health :: proc(s:^Session) {
    s.game.panel=.Save_Health
    s.save_health_checked=false
    s.save_health={}
    s.save_review_open=false
    s.backup_until=0
    if !s.game.demo_mode {
        probe:=check_profile_read(&s.game)
        if probe!=.OK && probe!=.Missing {s.save_health={primary=.Unavailable,backup=.Unavailable}}
        else {s.save_health=inspect_save_health(profile_save_path(&s.game),s.game.save_token)}
        s.save_health_checked=true
    }
}
SAVE_HEALTH_VI_TITLE :: "TÌNH TRẠNG BẢN LƯU (CHỈ XEM)"
SAVE_HEALTH_VI_DEMO :: "Chơi thử không đọc tệp lưu hay bản dự phòng."
SAVE_HEALTH_VI_UNCHECKED :: "Chưa kiểm tra tệp lưu."
SAVE_HEALTH_VI_CHANGED :: "Tệp chính đã đổi sau khi phiên này kiểm tra."
SAVE_HEALTH_VI_RECOVER :: "Đóng bảng, rồi nhấn F8 để kiểm tra bản dự phòng."
SAVE_HEALTH_VI_NO_RESTORE :: "Chưa có tùy chọn khôi phục."
SAVE_HEALTH_VI_COMPARE_NOTE :: "Không ghi tệp. So sánh có thể gồm tiến độ chưa lưu."
SAVE_HEALTH_VI_KEYS :: "Tab/RB: so sánh  |  F12 hoặc Esc/B: đóng bảng"

Save_Health_Vi_Copy :: struct {notice, primary, backup, conflict, recovery: string}

save_health_vi_label :: proc(status: Save_Health_Status) -> string {
    switch status {
    case .Missing: return "Không có tệp"
    case .Valid_V1: return "Đọc được V1 (bản cũ)"
    case .Valid_V2: return "Đọc được V2"
    case .Valid_V3: return "Đọc được V3"
    case .Valid_V4: return "Đọc được V4"
    case .Valid_V5: return "Đọc được V5"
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
        recovery = SAVE_HEALTH_VI_NO_RESTORE,
    }
    if h.comparable && h.conflict { lines.conflict = SAVE_HEALTH_VI_CHANGED }
    if h.can_restore && save_health_usable(h.backup) && (h.primary == .Missing || h.primary == .Malformed) {
        lines.recovery = SAVE_HEALTH_VI_RECOVER
    }
    return lines
}

draw_save_health_vi :: proc(s: ^Session, x, y: i32) {
    text := save_health_vi_copy(s.save_health, s.save_health_checked, s.game.demo_mode)
    vi_draw(SAVE_HEALTH_VI_TITLE, x+26, y+23, 28, BAG_INK)
    if text.notice != "" { vi_draw(text.notice, x+26, y+109, 19, BAG_INK) }
    else {
        vi_draw(text.primary, x+26, y+96, 20, BAG_INK)
        vi_draw(text.backup, x+26, y+133, 20, BAG_INK)
        vi_draw(text.conflict, x+26, y+184, 18, BAG_INK)
        vi_draw(text.recovery, x+26, y+219, 18, BAG_INK)
    }
    vi_draw(SAVE_HEALTH_VI_COMPARE_NOTE, x+26, y+268, 16, BAG_INK)
    vi_draw(SAVE_HEALTH_VI_KEYS, x+26, y+307, 16, BAG_INK)
}

save_health_vi_fits :: proc(text: string, size: i32) -> bool {
    return vi_supported(text) && vi_width(text, size) <= 600
}

test_locale_save_health :: proc() {
    versions := [5]Save_Health_Status{.Valid_V1, .Valid_V2, .Valid_V3, .Valid_V4, .Valid_V5}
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
    test_require(future.recovery == SAVE_HEALTH_VI_NO_RESTORE && invalid_backup.recovery == SAVE_HEALTH_VI_NO_RESTORE &&
        unarchivable.recovery == SAVE_HEALTH_VI_NO_RESTORE,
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
    rl.DrawRectangleRounded({f32(x),f32(y),652,353},0.09,12,BAG_CREAM)
    if s.game.vi_ui {draw_save_health_vi(s,x,y);return}
    rl.DrawText("SAVE HEALTH (READ ONLY)",x+26,y+23,28,BAG_INK)
    if !s.save_health_checked {
        rl.DrawText("Demo mode does not inspect progress files.",x+26,y+109,19,BAG_INK)
    } else {
        h:=s.save_health
        rl.DrawText(fmt.ctprintf("Primary: %s",save_health_label(h.primary)),x+26,y+96,20,BAG_INK)
        rl.DrawText(fmt.ctprintf("Backup: %s",save_health_label(h.backup)),x+26,y+133,20,BAG_INK)
        if h.conflict {rl.DrawText("Primary changed since this session read it.",x+26,y+184,18,BAG_INK)}
        if h.can_restore {rl.DrawText("Close this panel, then press F8 to review backup.",x+26,y+219,18,BAG_INK)}
        else {rl.DrawText("No restore offer is available now.",x+26,y+219,18,BAG_INK)}
    }
    rl.DrawText("Nothing is changed by this panel.",x+26,y+268,16,BAG_INK)
    rl.DrawText("Tab / RB: compare  |  F12 or Esc/B: close",x+26,y+307,16,BAG_INK)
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
    qa_render_panel(&s,"qa-calendar.png")
    show_save_health(&s)
    qa_render_panel(&s,"qa-save-health.png")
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
    qa_press_key(&s,.F12)
    test_require(s.game.panel==.Save_Health && !s.save_health_checked,"F12 in demo shows status without inspecting files")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.None,"Escape returns from Save Health")
    fmt.println("QA_TEST_PASS")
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






