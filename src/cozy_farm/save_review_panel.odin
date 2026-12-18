package cozy_farm_runtime

import "core:fmt"
import "core:strings"
import rl "vendor:raylib"

Save_Review_Row :: struct {label:cstring,session,primary,backup:int}

save_review_rows :: proc(current,primary,backup:Save_Review_Detail)->[8]Save_Review_Row {
    farm:=save_review_farm_rows(current,primary,backup)
    stock:=save_review_stock_rows(current,primary,backup)
    return {
        {"Day",current.day,primary.day,backup.day},
        {"Farm level",current.level,primary.level,backup.level},
        stock[0],farm[0],farm[1],stock[1],farm[2],stock[2],
    }
}
save_review_value :: proc(n:int,available,claim:bool)->cstring {
    if !available {return "--"}
    if claim && n==0 {return "Not yet"}
    return fmt.ctprintf("%d",n)
}

SAVE_REVIEW_VI_TITLE :: "SO SÁNH TIẾN ĐỘ (CHỈ XEM)"
SAVE_REVIEW_VI_INTRO :: "Phiên hiện tại có thể có thay đổi chưa lưu."
SAVE_REVIEW_VI_FOOTER :: "F12 hoặc Esc/B: đóng bảng"
SAVE_REVIEW_VI_UNAVAILABLE :: "Không rõ"
SAVE_REVIEW_VI_UNCLAIMED :: "Chưa giao"
SAVE_REVIEW_VI_CONFIRM :: "Đóng bảng. F8 kiểm tra bản dự phòng; nhấn F8 lại nếu có lời nhắc."
SAVE_REVIEW_VI_CONFLICT :: "Tệp chính đã đổi kể từ lần kiểm tra trước của phiên này."
SAVE_REVIEW_VI_DEMO :: "Chơi thử không đọc tệp lưu hay bản dự phòng."

@(rodata) SAVE_REVIEW_VI_COLUMNS := [3]string{"Phiên này", "Tệp chính", "Dự phòng"}
@(rodata) SAVE_REVIEW_VI_ROWS := [8]string{
    "Ngày", "Cấp nông trại", "Xu", "Ô đã gieo", "Vật nuôi",
    "Đồ trong túi", "Đồ trong rương", "Ngày giao đơn gần nhất",
}

// Read-only wording mirrors the existing English comparison; it never offers
// recovery for a healthy or unsupported primary and cannot confirm a restore.
save_review_vi_copy :: proc(h: Save_Health_Summary, demo: bool) -> (top, bottom: string) {
    if demo { return SAVE_REVIEW_VI_DEMO, "" }
    if h.comparable && h.conflict {
        top = SAVE_REVIEW_VI_CONFLICT
    } else {
        switch h.primary {
        case .Missing: top = "Không tìm thấy tệp lưu chính."
        case .Malformed: top = "Tệp chính không hợp lệ nên không hiện số liệu."
        case .Unsupported: top = "Phiên bản tệp chính chưa được hỗ trợ."
        case .Unavailable: top = "Không kiểm tra được tệp chính."
        case .Valid_V1, .Valid_V2, .Valid_V3, .Valid_V4, .Valid_V5, .Valid_V6: top = ""
        }
    }
    if h.can_restore && save_health_usable(h.backup) && (h.primary == .Missing || h.primary == .Malformed) {
        return top, SAVE_REVIEW_VI_CONFIRM
    }
    switch h.backup {
    case .Missing: bottom = "Không tìm thấy bản dự phòng."
    case .Malformed: bottom = "Bản dự phòng không hợp lệ; không thể dùng để khôi phục."
    case .Unsupported: bottom = "Chưa hỗ trợ phiên bản của bản dự phòng."
    case .Unavailable: bottom = "Không kiểm tra được bản dự phòng."
    case .Valid_V1, .Valid_V2, .Valid_V3, .Valid_V4, .Valid_V5, .Valid_V6:
        bottom = "Đọc được bản dự phòng, nhưng hiện chưa thể khôi phục."
    }
    return
}

save_review_vi_value :: proc(n: int, available, claim: bool) -> string {
    if !available { return SAVE_REVIEW_VI_UNAVAILABLE }
    if claim && n == 0 { return SAVE_REVIEW_VI_UNCLAIMED }
    return fmt.tprintf("%d", n)
}

save_review_draw_value :: proc(vi: bool, n: int, available, claim: bool, x, y: i32, ink:rl.Color) {
    if vi {vi_draw(save_review_vi_value(n,available,claim),x,y,17,ink)}
    else {rl.DrawText(save_review_value(n,available,claim),x,y,17,ink)}
}

save_review_value_differs :: proc(live,primary:bool,live_n,primary_n:int)->bool {
    return live && primary && live_n!=primary_n
}

save_review_vi_fits :: proc(label: string, font, width: i32) -> bool {
    return vi_supported(label) && vi_width(label, font) <= width
}

test_locale_save_review :: proc() {
    test_require(save_review_vi_fits(SAVE_REVIEW_VI_TITLE, 25, 780) &&
        save_review_vi_fits(SAVE_REVIEW_VI_INTRO, 17, 780) && save_review_vi_fits(SAVE_REVIEW_VI_FOOTER, 16, 780),
        "Vietnamese save compare heading and controls fit original rails")
    for label in SAVE_REVIEW_VI_COLUMNS {
        test_require(save_review_vi_fits(label, 18, 135) && len(label) > 0, "accented save compare column fits its original column")
    }
    for label in SAVE_REVIEW_VI_ROWS {
        test_require(save_review_vi_fits(label, 17, 260) && len(label) > 0, "accented save compare metric fits its row label area")
    }

    absent := save_review_vi_value(0, false, true)
    unclaimed := save_review_vi_value(0, true, true)
    zero := save_review_vi_value(0, true, false)
    large := save_review_vi_value(1_000_000_000, true, false)
    test_require(absent == "Không rõ" && unclaimed == "Chưa giao" && zero == "0" && large == "1000000000",
        "Vietnamese values distinguish missing, not yet, zero, and large real counts")
    values := [4]string{absent, unclaimed, zero, large}
    for label in values {
        test_require(save_review_vi_fits(label, 17, 135), "accented value or maximum coin count fits every column")
    }
    test_require(string(save_review_value(0, false, true)) == "--" &&
        string(save_review_value(0, true, true)) == "Not yet" &&
        string(save_review_value(0, true, false)) == "0", "English comparison values are unchanged")

    width_ok := true
    for primary in Save_Health_Status {
        for backup in Save_Health_Status {
            a, b := save_review_vi_copy({primary = primary, backup = backup, can_restore = true}, false)
            if !save_review_vi_fits(a, 16, 780) || !save_review_vi_fits(b, 16, 780) { width_ok = false }
        }
    }
    test_require(width_ok && save_review_vi_fits(SAVE_REVIEW_VI_CONFLICT, 16, 780) &&
        save_review_vi_fits(SAVE_REVIEW_VI_DEMO, 16, 780), "Vietnamese save review status and recovery lines fit")
    valid := Save_Health_Summary{primary = .Valid_V5, backup = .Valid_V4, comparable = true, conflict = true}
    changed, _ := save_review_vi_copy(valid, false)
    valid.comparable = false
    unknown, _ := save_review_vi_copy(valid, false)
    test_require(changed == SAVE_REVIEW_VI_CONFLICT && unknown == "", "only a comparable conflict reports an external file change")
    demo, hidden := save_review_vi_copy({primary = .Malformed, backup = .Valid_V5, can_restore = true}, true)
    test_require(demo == SAVE_REVIEW_VI_DEMO && hidden == "", "Vietnamese demo comparison hides cached disk details and restore offer")
    _, offered := save_review_vi_copy({primary = .Malformed, backup = .Valid_V4, can_restore = true}, false)
    _, ignored := save_review_vi_copy({primary = .Unsupported, backup = .Valid_V4, can_restore = true}, false)
    _, invalid := save_review_vi_copy({primary = .Malformed, backup = .Malformed, can_restore = true}, false)
    test_require(offered == SAVE_REVIEW_VI_CONFIRM && strings.count(offered, "F8") == 2 &&
        !strings.contains(ignored, "F8") && !strings.contains(invalid, "F8"),
        "Vietnamese recovery guidance requires review and a second F8, never offering invalid or unsupported recovery")
}

save_review_draw :: proc(s:^Session) {
    g:=&s.game
    live:=save_review_project(g)
    h:=s.save_health
    if g.demo_mode || !s.save_health_checked {h={}}
    colors:=save_ui_palette(g.high_contrast)
    x,y:=(rl.GetScreenWidth()-830)/2,(rl.GetScreenHeight()-488)/2
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,165})
    r:=rl.Rectangle{f32(x),f32(y),830,488}
    rl.DrawRectangleRounded(r,0.05,12,colors.paper)
    locale_ui_text(g.vi_ui,"COMPARE PROGRESS (READ ONLY)",SAVE_REVIEW_VI_TITLE,x+23,y+18,25,colors.ink)
    locale_ui_text(g.vi_ui,"The current session may contain changes you haven't saved yet.",SAVE_REVIEW_VI_INTRO,x+24,y+50,17,colors.muted)
    icon0:=Review_Icon.Session
    icon1:=Review_Icon.Primary if h.primary_detail.valid else Review_Icon.Unavailable
    icon2:=Review_Icon.Backup if h.backup_detail.valid else Review_Icon.Unavailable
    save_review_badge(r.x+279,r.y+93,28,icon0,g.high_contrast)
    save_review_badge(r.x+469,r.y+93,28,icon1,g.high_contrast)
    save_review_badge(r.x+644,r.y+93,28,icon2,g.high_contrast)
    locale_ui_text(g.vi_ui,"This session",SAVE_REVIEW_VI_COLUMNS[0],x+301,y+85,18,colors.ink)
    locale_ui_text(g.vi_ui,"Primary file",SAVE_REVIEW_VI_COLUMNS[1],x+492,y+85,18,colors.ink)
    locale_ui_text(g.vi_ui,"Backup file",SAVE_REVIEW_VI_COLUMNS[2],x+666,y+85,18,colors.ink)
    rows:=save_review_rows(live,h.primary_detail,h.backup_detail)
    difference:=false
    for row,i in rows {
        py:=y+113+i32(i)*33
        if g.high_contrast {
            art_round(r.x+24,f32(py),782,29,0.22,colors.ink)
            art_round(r.x+25,f32(py+1),780,27,0.22,colors.paper)
        } else {art_round(r.x+24,f32(py),782,29,0.22,colors.soft)}
        label_y:=py+3
        locale_ui_text(g.vi_ui,row.label,SAVE_REVIEW_VI_ROWS[i],x+36,label_y,17,colors.ink)
        save_review_draw_value(g.vi_ui,row.session,live.valid,i==7,x+305,label_y,colors.ink)
        value_ink:=colors.ink
        if save_review_value_differs(live.valid,h.primary_detail.valid,row.session,row.primary) {
            difference=true
            fill:=BAG_CREAM
            if g.high_contrast {fill,value_ink=SCENERY_HC_INK,SCENERY_HC_WHITE}
            art_round(r.x+476,f32(py+2),141,25,0.24,fill)
            rl.DrawRectangle(x+483,py+8,2,7,value_ink)
            rl.DrawRectangle(x+483,py+17,2,2,value_ink)
        }
        save_review_draw_value(g.vi_ui,row.primary,h.primary_detail.valid,i==7,x+492,label_y,value_ink)
        save_review_draw_value(g.vi_ui,row.backup,h.backup_detail.valid,i==7,x+666,label_y,colors.ink)
    }
    if g.vi_ui {
        first,second:=save_review_vi_copy(h,g.demo_mode)
        if !g.demo_mode && !s.save_health_checked {first,second=SAVE_HEALTH_VI_UNCHECKED,""}
        vi_draw(first,x+25,y+388,16,colors.muted)
        vi_draw(second,x+25,y+418,16,colors.muted)
        _,vi:=save_health_back_copy(s)
        vi_draw(vi,x+25,y+453,16,colors.ink)
    } else {
        first,second:=save_review_copy(h,g.demo_mode)
        if !g.demo_mode && !s.save_health_checked {first,second="Save files have not been checked.",""}
        rl.DrawText(first,x+25,y+388,16,colors.muted)
        rl.DrawText(second,x+25,y+418,16,colors.muted)
        en,_:=save_health_back_copy(s)
        rl.DrawText(en,x+25,y+453,16,colors.ink)
    }
    if difference {
        locale_ui_text(g.vi_ui,"! Primary differs from this session","! Tệp chính khác phiên này",
            x+330,y+453,13,colors.muted)
    }
    save_health_toggle_draw(s)
}

test_save_review_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.day=4;g.coins=71
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    s.game.panel=.Save_Health
    s.save_health_checked=true
    s.save_health=Save_Health_Summary{primary=.Valid_V5,backup=.Valid_V4,primary_detail={valid=true,day=3,coins=44},backup_detail={valid=true,day=2,coins=30}}
    snapshot:=s.save_health
    hint1:=save_health_toggle_rect(false,rl.GetScreenWidth(),rl.GetScreenHeight())
    qa_click_screen(&s,{hint1.x+hint1.width/2,hint1.y+hint1.height/2})
    forward:=s.save_review_open && s.save_health==snapshot
    hint2:=save_health_toggle_rect(true,rl.GetScreenWidth(),rl.GetScreenHeight())
    qa_click_screen(&s,{hint2.x+hint2.width/2,hint2.y+hint2.height/2})
    reverse:=!s.save_review_open && s.save_health==snapshot
    qa_press_key(&s,.TAB)
    test_require(forward && reverse && s.save_review_open && s.save_health==snapshot && s.game.panel==.Save_Health,
        "Tab toggles from health to compare; mouse toggles both ways without changing the observed snapshot")
    qa_press_key(&s,.F5)
    qa_press_key(&s,.F6)
    qa_press_key(&s,.F8)
    qa_press_key(&s,.F9)
    test_require(s.save_review_open && s.backup_until==0 &&
        profile_entry_status(SAVE_FILE,false)==.Missing,"compare mode blocks save/reload/export/recovery shortcuts")
    test_require(s.game.day==g.day && s.game.clock==g.clock && s.game.coins==g.coins,"comparison does not alter live farm")
    qa_press_key(&s,.TAB)
    test_require(!s.save_review_open && s.game.panel==.Save_Health,"Tab returns to original health summary")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.None,"Escape closes only the review")
    s.game.demo_mode=true
    qa_press_key(&s,.F10)
    observed:=s.game.panel==.Farm_Profile && s.save_health==snapshot
    close:=read_panel_close_rect(profile_panel_rect())
    qa_click_screen(&s,{close.x+close.width/2,close.y+close.height/2})
    closed:=s.game.panel==.None && s.save_health==snapshot
    old_mock,old_enabled,old_frame,old_hint,old_prior:=pad_mock,pad_enabled,pad_frame,pad_last_hint,pad_previous
    defer {pad_mock,pad_enabled,pad_frame,pad_last_hint,pad_previous=old_mock,old_enabled,old_frame,old_hint,old_prior}
    g.demo_mode=true
    before,before_status:=save_payload(&s.game);defer delete(before)
    pad_mock=true;pad_enabled=true
    qa_pad_simultaneous(&s,READ_PANEL_PAD_MOD,.LEFT_FACE_LEFT)
    opened_pad:=s.game.panel==.Farm_Profile
    qa_pad_simultaneous(&s,.RIGHT_TRIGGER_1)
    pad_link:=s.game.panel==.Save_Health && !s.save_health_checked && s.save_health_from_profile
    qa_pad_simultaneous(&s,.RIGHT_TRIGGER_1)
    test_require(opened_pad && pad_link && s.save_review_open && !s.save_health_checked,
        "Controller can reach Farm Profile, then Save Health, then Compare without inspecting a demo file")
    qa_pad_simultaneous(&s,.RIGHT_FACE_RIGHT)
    test_require(s.game.panel==.Farm_Profile && !s.save_health_from_profile && !s.save_review_open,
        "B from nested Compare returns to Profile and clears the return and compare state")
    pad_mock=false;pad_frame={}
    link:=profile_health_button(profile_panel_rect())
    qa_click_screen(&s,{link.x+link.width/2,link.y+link.height/2})
    click_link:=s.game.panel==.Save_Health && !s.save_health_checked
    qa_press_key(&s,.TAB)
    test_require(observed && closed && click_link && s.save_review_open && !s.save_health_checked &&
        !s.save_health.primary_detail.valid && !s.save_health.backup_detail.valid &&
        profile_entry_status(SAVE_FILE,false)==.Missing,
        "demo compare uses no disk details; F10 stays read-only and mouse can still open Health")
    hit,_:=read_panel_dismiss_rect(.Save_Health,true,rl.GetScreenWidth(),rl.GetScreenHeight())
    qa_click_screen(&s,{hit.x+hit.width/2,hit.y+hit.height/2})
    test_require(s.game.panel==.Farm_Profile && !s.save_health_from_profile,
        "Mouse X shares the same nested return path as pad B")
    qa_press_key(&s,.F12)
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.ESCAPE),0,0,0}})
    qa_tick(&s,0.017)
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.ESCAPE),0,0,0}})
    after,after_status:=save_payload(&s.game);defer delete(after)
    test_require(s.game.panel==.None && before_status==.OK && after_status==.OK && string(before)==string(after),
        "Direct F12 still closes to the world with byte-identical V5 progress")
    fmt.println("QA_TEST_PASS")
}
capture_save_review :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.day=12;g.level=2;g.coins=128
    g.inv[.Wheat]=5;g.stash[.Berry]=14;g.order_claim_day=11
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=2,save_health_checked=true,save_review_open=true}
    s.game.panel=.Save_Health
    s.save_health={primary=.Valid_V5,backup=.Valid_V4,comparable=true,conflict=true,
        primary_detail={valid=true,day=11,level=2,coins=95,planted=3,animals=2,bag_total=11,chest_total=13,claim_day=10},
        backup_detail={valid=true,day=10,level=2,coins=66,planted=1,animals=2,bag_total=8,chest_total=0,claim_day=9}}
    qa_render_panel(&s,"qa-review-compare.png")
    s.save_health.primary=.Malformed;s.save_health.primary_detail={};s.save_health.can_restore=true
    qa_render_panel(&s,"qa-review-missing.png")
    s.game.demo_mode=true;s.save_health={};s.save_health_checked=false
    qa_render_panel(&s,"qa-review-demo.png")
    pad_enabled,pad_mock,pad_last_hint=true,true,true
    pad_frame={connected=true}
    s.game.vi_ui=true;s.game.high_contrast=true;s.save_health_from_profile=true
    qa_render_panel(&s,"qa-review-profile-controller-vi.png")
    s.save_review_open=false
    qa_render_panel(&s,"qa-health-profile-controller-vi.png")
    s.game.panel=.Farm_Profile
    qa_render_panel(&s,"qa-profile-controller-vi.png")
}
