package cozy_farm_runtime

import "core:fmt"
import "core:testing"
import rl "vendor:raylib"

Control_Row :: struct {action, keys, pad, note: cstring}

controls_rows :: proc(tab:int)->[7]Control_Row {
    switch tab {
    case 0: return controls_nav_rows()
    case 1: return controls_farm_rows()
    case 2: return controls_town_rows()
    case 3: return controls_save_rows()
    }
    return {}
}

controls_rect :: proc()->rl.Rectangle {
    return {f32(rl.GetScreenWidth()-878)*0.5,f32(rl.GetScreenHeight()-488)*0.5,878,488}
}
controls_tab_rect :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {
    return {r.x+25+208*f32(i),r.y+78,200,40}
}
controls_move :: proc(s:^Session,delta:int) {
    s.control_index=(clamp(s.control_index,0,3)+delta+4)%4
}
controls_update :: proc(s:^Session) {
    if rl.IsKeyPressed(.TAB) {controls_move(s,-1 if shift_held() else 1)}
    else if ui_left() || pad_press(.LEFT_TRIGGER_1) {controls_move(s,-1)}
    else if ui_right() || pad_press(.RIGHT_TRIGGER_1) {controls_move(s,1)}
    if frame_mouse_pressed(.LEFT) {
        r:=controls_rect(); p:=rl.GetMousePosition()
        for i in 0..<4 {
            if rl.CheckCollisionPointRec(p,controls_tab_rect(r,i)) {s.control_index=i;return}
        }
    }
}
controls_fit :: proc(value:cstring,limit:i32,normal:i32)->i32 {
    size:=normal
    for size>11 && rl.MeasureText(value,size)>limit {size-=1}
    return size
}
Controls_VI_Chrome :: struct {
    title, summary, tabs_help, reopen_help: string,
    tabs, headings: [4]string,
}

controls_vi_chrome :: proc() -> Controls_VI_Chrome {
    return {
        title="PHÍM ĐIỀU KHIỂN",
        summary="Chỉ tra cứu. Bảng này không thực hiện thao tác.",
        tabs_help="Trái/phải, Tab hoặc LB/RB: đổi mục | F, Esc hoặc B: đóng",
        reopen_help="Khi đang chơi: nhấn F hoặc RB+B để mở lại bảng.",
        tabs={"Khám phá","Nông trại","Thị trấn","Lưu và tùy chọn"},
        headings={"Thao tác","Phím / chuột","Tay cầm","Ghi chú"},
    }
}

controls_device_caption :: proc(using_pad:bool)->(en:cstring,vi:string) {
    if using_pad {return "Now using: controller","Đang dùng: tay cầm"}
    return "Now using: keyboard / mouse","Đang dùng: phím / chuột"
}

controls_device_caption_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+r.width-328,r.y+20,257,30}
}

// root-odin-test: controls_active_device_copy_test
controls_active_device_copy_test :: proc(t:^testing.T) {
    r:=rl.Rectangle{41,56,878,488}
    chip:=controls_device_caption_rect(r)
    desk_en,desk_vi:=controls_device_caption(false)
    pad_en,pad_vi:=controls_device_caption(true)
    testing.expect(t,string(desk_en)!=string(pad_en) && desk_vi!=pad_vi &&
        vi_supported(desk_vi) && vi_supported(pad_vi) &&
        vi_width(desk_vi,14)<=i32(chip.width)-20 && vi_width(pad_vi,14)<=i32(chip.width)-20,
        "both available devices have a distinct text label in both languages")
    testing.expect(t,!rl.CheckCollisionRecs(chip,read_panel_close_rect(r)) &&
        !rl.CheckCollisionRecs(chip,controls_tab_rect(r,3)) && chip.x>r.x+420,
        "current input fits at 960 by 600 without overlapping title, close, or tabs")
}

controls_draw :: proc(s:^Session) {
    r:=controls_rect();x,y:=i32(r.x),i32(r.y);i0:=clamp(s.control_index,0,3)
    vi:=s.game.vi_ui
    chrome:=controls_vi_chrome()
    theme:=controls_theme(s.game.high_contrast)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),theme.overlay)
    rl.DrawRectangleRounded(r,0.05,11,theme.paper)
    if vi {
        vi_draw(chrome.title,x+25,y+8,26,theme.ink)
        vi_draw(chrome.summary,x+26,y+46,17,theme.secondary)
    } else {
        rl.DrawText("CONTROLS",x+25,y+15,26,theme.ink)
        rl.DrawText("Reference only. Rows describe actions but do not trigger them.",x+26,y+52,17,theme.secondary)
    }
    using_pad:=pad_hint_ready()
    mode:=controls_device_caption_rect(r)
    mode_en,mode_vi:=controls_device_caption(using_pad)
    rl.DrawRectangleRounded(mode,0.35,8,theme.selected)
    locale_ui_text(vi,mode_en,mode_vi,i32(mode.x)+11,i32(mode.y)+5,14,theme.selected_text)
    names:=[4]cstring{"Explore","Farm","Town","Save & options"}
    for label,i in names {
        tab:=controls_tab_rect(r,i);active:=i==i0
        rl.DrawRectangleRounded(tab,0.28,8,theme.selected if active else theme.card)
        ink:=theme.selected_text if active else theme.ink
        if active {rl.DrawRectangle(i32(tab.x)+5,i32(tab.y)+10,4,20,ink)}
        if vi {vi_draw(chrome.tabs[i],i32(tab.x)+14,i32(tab.y)+3,16,ink)}
        else {rl.DrawText(label,i32(tab.x)+14,i32(tab.y)+10,18,ink)}
    }
    headings:=[4]cstring{"Action","Keys / mouse","Controller","Scope"}
    columns:=[4]i32{34,239,420,571}
    controls_input_chip(r.x+216,r.y+147,32,19,false,!using_pad,s.game.high_contrast)
    controls_input_chip(r.x+397,r.y+147,32,19,true,using_pad,s.game.high_contrast)
    for label,i in headings {
        if vi {vi_draw(chrome.headings[i],x+columns[i],y+132,15,theme.ink)}
        else {rl.DrawText(label,x+columns[i],y+140,15,theme.ink)}
    }
    rows:=controls_rows(i0)
    local_rows:=controls_vi_rows(i0)
    for row,i in rows {
        py:=y+169+i32(i)*37
        rl.DrawRectangleRounded({r.x+25,f32(py),828,32},0.23,8,theme.card)
        if vi {vi_draw(local_rows[i].action,x+35,py+4,controls_vi_fit(local_rows[i].action,167,15),theme.ink)}
        else {rl.DrawText(row.action,x+35,py+8,controls_fit(row.action,167,16),theme.ink)}
        rl.DrawText(row.keys,x+211,py+8,controls_fit(row.keys,168,15),theme.ink)
        rl.DrawText(row.pad,x+392,py+8,controls_fit(row.pad,160,15),theme.ink)
        if vi {vi_draw(local_rows[i].note,x+571,py+5,controls_vi_fit(local_rows[i].note,270,14),theme.secondary)}
        else {rl.DrawText(row.note,x+571,py+8,controls_fit(row.note,270,14),theme.secondary)}
    }
    if vi {
        vi_draw(chrome.tabs_help,x+26,y+435,16,theme.ink)
        vi_draw(chrome.reopen_help,x+26,y+458,15,theme.secondary)
    } else {
        rl.DrawText("Left / Right, Tab or LB / RB: category  |  F or Esc/B: close",x+26,y+441,16,theme.ink)
        rl.DrawText("In the world: F / RB+B reopens this reference.",x+26,y+467,15,theme.secondary)
    }
}

test_locale_controls :: proc() {
    chrome:=controls_vi_chrome()
    test_require(vi_supported(chrome.title) && vi_width(chrome.title,26)<826 &&
        vi_supported(chrome.summary) && vi_width(chrome.summary,17)<826 &&
        vi_supported(chrome.tabs_help) && vi_width(chrome.tabs_help,16)<826 &&
        vi_supported(chrome.reopen_help) && vi_width(chrome.reopen_help,15)<826,
        "Vietnamese Controls title and help use supported geometry inside the panel")

    head_limit:=[4]i32{158,134,142,262}
    layout_ok:=true
    for tab,i in chrome.tabs {
        head:=chrome.headings[i]
        layout_ok=layout_ok && vi_supported(tab) && vi_width(tab,16)<=172 &&
            vi_supported(head) && vi_width(head,15)<=head_limit[i]
    }
    test_require(layout_ok,"Vietnamese Controls tabs and columns leave room for buttons and input icons")

    g:=new_game()
    navigation:=controls_rows(0)
    savings:=controls_rows(3)
    test_require(!g.vi_ui && chrome.summary=="Chỉ tra cứu. Bảng này không thực hiện thao tác." &&
        string(navigation[4].keys)=="Tab / Shift+Tab" && string(navigation[4].pad)=="LB + A; LB/RB cycle" &&
        string(savings[1].keys)=="F5",
        "Controls stays English by default and localized chrome preserves exact shared binding names")
}
test_controls_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.F)
    test_require(s.game.panel==.Controls && s.control_index==0,"F opens read-only controls reference")
    qa_press_key(&s,.RIGHT)
    test_require(s.control_index==1 && len(controls_rows(s.control_index))==7,"Right selects Farm controls")
    qa_press_key(&s,.TAB)
    test_require(s.control_index==2,"Tab selects Town controls")
    qa_press_key(&s,.RIGHT)
    test_require(s.control_index==3,"Save & options has a distinct category")
    qa_press_key(&s,.ENTER)
    qa_press_key(&s,.F5)
    qa_press_key(&s,.F6)
    qa_press_key(&s,.F8)
    qa_press_key(&s,.F9)
    test_require(s.game.panel==.Controls && profile_entry_status(SAVE_FILE,false)==.Missing &&
        profile_entry_status(SETTINGS_FILE,false)==.Missing,"Save-help mode blocks Enter and actual save/reload/export shortcuts")
    test_require(s.game.inv==g.inv && s.game.clock==g.clock && s.game.player==g.player,"looking up controls does not advance or change farm")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.None,"Escape closes reference directly to world")
    fmt.println("QA_TEST_PASS")
}
capture_controls :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=2.6}
    s.game.panel=.Controls
    names:=[4]cstring{"qa-controls-explore.png","qa-controls-farm.png","qa-controls-town.png","qa-controls-save.png"}
    for path,i in names {s.control_index=i;qa_render_panel(&s,path)}
}
