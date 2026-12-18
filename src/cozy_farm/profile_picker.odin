package cozy_farm_runtime

import "core:fmt"
import "core:os"
import "core:strings"
import rl "vendor:raylib"

Profile_Picker :: struct {
    catalog:Profile_Catalog,
    field:Profile_Slug_Input,
    input_feedback:Profile_Input_Feedback,
    launch_notice:Launch_Window_Notice,
    row:int,
    typed,accepted,closed,vi_ui,language_changed:bool,
}

profile_picker_rect :: proc()->rl.Rectangle {
    return {f32(rl.GetScreenWidth()-778)*0.5,f32(rl.GetScreenHeight()-451)*0.5,778,451}
}
profile_picker_row :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {
    return {r.x+25,r.y+110+36*f32(i),370,32}
}
profile_picker_field :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+421,r.y+160,329,42}
}
profile_picker_play :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+421,r.y+271,329,44}
}
PICKER_VI_TITLE :: "CHỌN NÔNG TRẠI"
PICKER_VI_INTRO :: "Chọn trại trước khi chơi. Danh sách chỉ hiển thị tên."
PICKER_VI_SCOPE :: "Lượt này; lưu trong F4."
PICKER_VI_MAIN :: "Nông trại chính"
PICKER_VI_ENTER_NAME :: "Nhập tên nông trại"
PICKER_VI_PROTECTED :: "Thư mục được bảo vệ"
PICKER_VI_EXAMPLE :: "Ví dụ: quiet-garden"
PICKER_VI_FIELD_NAV :: "Tab/RB: danh sách hoặc ô tên"
PICKER_VI_PLAY :: "Enter/A: Vào trại"
PICKER_VI_INVALID :: "Chọn tên trại hợp lệ"
PICKER_VI_NAV :: "Lên/xuống, lăn chuột hoặc nhấp: chọn. Esc/B: thoát."
PICKER_VI_BACKUP :: "Mỗi trại có tên giữ tiến độ và bản sao lưu riêng."

profile_picker_language_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+587,r.y+18,166,33}
}

profile_picker_toggle_language :: proc(s:^Profile_Picker) {
    s.vi_ui=!s.vi_ui
    s.language_changed=true
}

profile_picker_launch_language :: proc(s:^Profile_Picker,requested:Launch_Language)->Launch_Language {
    if !s.language_changed {return requested}
    return .Vietnamese if s.vi_ui else .English
}

profile_picker_status_vi :: proc(c:^Profile_Catalog,typing,valid:bool)->string {
    if c!=nil {
        if c.status==.Protected {return "Thư mục được bảo vệ; không thể mở hay lưu trại có tên."}
        if c.status!=.OK && c.status!=.Missing {return "Không hiện được danh sách. Vẫn chọn được trại chính."}
    }
    if typing {
        if !valid {return "Tên dài 1-24 ký tự: a-z, 0-9 hoặc dấu '-'. 'main' là trại chính."}
        return "Tên hợp lệ. Nhấn Enter để tiếp tục; 'main' là trại chính."
    }
    if c!=nil && c.status==.Missing {return "Chưa có thư mục cho trại có tên. Nhập tên hoặc chọn trại chính."}
    if c!=nil && c.limited {return "Danh sách có thể thiếu. Nhập tên trại nếu bạn đã biết tên."}
    if c!=nil && c.count==0 {return "Chưa liệt kê trại nào có tên. Nhập tên hoặc chọn trại chính."}
    return "Chỉ hiện tên, chưa đọc tiến độ nông trại."
}

profile_picker_draw_language :: proc(s:^Profile_Picker,r:rl.Rectangle) {
    b:=profile_picker_language_rect(r)
    rl.DrawRectangleRounded(b,0.31,8,BAG_DEEP)
    if s.vi_ui {
        art_center("F4 / Y: English",b.x+b.width*0.5,b.y+8,15,BAG_CREAM)
        vi_draw(PICKER_VI_SCOPE,i32(r.x)+470,i32(r.y)+76,13,BAG_DEEP)
    } else {
        label:="F4/Y: Tiếng Việt"
        vi_draw(label,i32(b.x+(b.width-f32(vi_width(label,13)))*0.5),i32(b.y)+5,13,BAG_CREAM)
        rl.DrawText("This launch only; save via F4.",i32(r.x)+470,i32(r.y)+82,14,BAG_DEEP)
    }
}
profile_picker_select :: proc(s:^Profile_Picker)->(string,bool) {
    return profile_pick(&s.catalog,s.row,profile_slug_value(&s.field),s.typed)
}
profile_picker_step :: proc(s:^Profile_Picker,pointer_allowed:=true) {
    old_pointer_guard:=frame_pointer_guard
    frame_pointer_guard=old_pointer_guard || !pointer_allowed
    defer {frame_pointer_guard=old_pointer_guard}
    controller_begin()
    if launch_window_notice_input(&s.launch_notice,s.vi_ui) {return}
    if ui_back() {s.closed=true;return}
    r:=profile_picker_rect()
    clicked:=frame_mouse_pressed(.LEFT)
    point:=rl.GetMousePosition()
    if rl.IsKeyPressed(.F4) || pad_press(.RIGHT_FACE_UP) || (clicked && rl.CheckCollisionPointRec(point,profile_picker_language_rect(r))) {
        profile_picker_toggle_language(s)
        return
    }
    prior_row,prior_typed:=s.row,s.typed
    if rl.IsKeyPressed(.TAB) || pad_press(.RIGHT_TRIGGER_1) {
        s.typed=!s.typed
        s.input_feedback=.None
    }
    if s.typed {
        c:=rl.GetCharPressed()
        for c!=0 {
            profile_picker_append(s,i32(c))
            c=rl.GetCharPressed()
        }
        if rl.IsKeyPressed(.BACKSPACE) && profile_slug_backspace(&s.field) {
            s.input_feedback=.None
        }
    } else {
        if rl.IsKeyPressed(.HOME) {profile_picker_move(s,-PROFILE_CATALOG_LIMIT)}
        else if rl.IsKeyPressed(.END) {profile_picker_move(s,PROFILE_CATALOG_LIMIT)}
        else if rl.IsKeyPressed(.PAGE_UP) {profile_picker_move(s,-PROFILE_PICKER_ROWS)}
        else if rl.IsKeyPressed(.PAGE_DOWN) {profile_picker_move(s,PROFILE_PICKER_ROWS)}
        else if ui_up() {profile_picker_move(s,-1)}
        else if ui_down() {profile_picker_move(s,1)}
    }
    submit:=profile_picker_pointer(s,r,point,clicked,rl.GetMouseWheelMove())
    if !clicked && ui_accept() {submit=true}
    if submit && profile_picker_choice_settled(prior_row,prior_typed,s) {_,s.accepted=profile_picker_select(s)}
}
profile_picker_draw :: proc(s:^Profile_Picker) {
    r:=profile_picker_rect();x,y:=i32(r.x),i32(r.y)
    rl.BeginDrawing()
    rl.ClearBackground({43,58,46,255})
    profile_picker_welcome_backdrop(r)
    rl.DrawRectangleRounded(r,0.055,12,BAG_CREAM)
    profile_picker_welcome_paper(r)
    locale_ui_text(s.vi_ui,"CHOOSE A FARM",PICKER_VI_TITLE,x+24,y+(13 if s.vi_ui else 20),28 if !s.vi_ui else 25,BAG_INK)
    locale_ui_text(s.vi_ui,"Choose a farm before opening its progress. This list only shows names.",PICKER_VI_INTRO,x+24,y+(55 if s.vi_ui else 61),16 if s.vi_ui else 17,BAG_DEEP)
    profile_picker_draw_language(s,r)
    locale_ui_text(s.vi_ui,"Home/End: first/last  |  PgUp/PgDn: page",
        "Home/End: đầu/cuối | PgUp/PgDn: trang",x+25,y+(84 if s.vi_ui else 88),
        13 if s.vi_ui else 14,BAG_DEEP)
    start,shown_rows,_:=profile_picker_span(s)
    for i in 0..<shown_rows {
        real_index:=start+i
        row:=profile_picker_row(r,i);active:=!s.typed && s.row==real_index
        ink:=BAG_CREAM if active else BAG_INK
        fill:=BAG_DEEP if active else BAG_SOFT
        rl.DrawRectangleRounded(row,0.25,8,fill)
        label:cstring="Main farm"
        icon:=Picker_Icon.Main
        if real_index>0 {label=fmt.ctprintf("%s",profile_catalog_name(&s.catalog,real_index-1));icon=.Named}
        profile_picker_badge(row.x+19,row.y+16,24,icon,active)
        if active {profile_picker_welcome_check(row)}
        if s.vi_ui && real_index==0 {vi_draw(PICKER_VI_MAIN,i32(row.x)+44,i32(row.y)+2,15,ink)}
        else {rl.DrawText(label,i32(row.x)+44,i32(row.y)+7,16,ink)}
    }
    box:=profile_picker_field(r)
    rl.DrawRectangleRounded({r.x+411,r.y+111,350,216},0.12,11,BAG_SOFT)
    title:cstring="Enter a farm name"
    ico:=Picker_Icon.New
    if s.catalog.status==.Protected {title="Named folder protected";ico=.Protected}
    profile_picker_badge(r.x+440,r.y+138,27,ico,s.typed)
    locale_ui_text(s.vi_ui,title,PICKER_VI_PROTECTED if ico==.Protected else PICKER_VI_ENTER_NAME,
        x+464,y+(124 if s.vi_ui else 129),16 if s.vi_ui else 18,BAG_INK)
    rl.DrawRectangleRounded(box,0.24,8,BAG_DEEP if s.typed else BAG_CREAM)
    input:=profile_slug_value(&s.field)
    shown:=fmt.ctprintf("%s",input)
    if len(input)==0 {shown="e.g. quiet-garden"}
    input_ink:=BAG_CREAM if s.typed else BAG_INK
    if s.vi_ui && len(input)==0 {vi_draw(PICKER_VI_EXAMPLE,x+440,y+167,16,input_ink)}
    else {rl.DrawText(shown,x+440,y+173,17,input_ink)}
    count_label:=fmt.ctprintf("%d/%d",clamp(s.field.count,0,PROFILE_NAME_LIMIT),PROFILE_NAME_LIMIT)
    rules_en:=fmt.ctprintf("a-z, 0-9, hyphen  |  %s",count_label)
    rules_vi:=fmt.tprintf("a-z, 0-9, dấu gạch nối  |  %d/%d",clamp(s.field.count,0,PROFILE_NAME_LIMIT),PROFILE_NAME_LIMIT)
    locale_ui_text(s.vi_ui,rules_en,rules_vi,
        x+423,y+(209 if s.vi_ui else 215),14 if s.vi_ui else 16,BAG_DEEP)
    locale_ui_text(s.vi_ui,"Tab / RB: swap list and name field",PICKER_VI_FIELD_NAV,
        x+423,y+(235 if s.vi_ui else 241),14 if s.vi_ui else 16,BAG_DEEP)
    _,valid:=profile_picker_select(s)
    profile_picker_welcome_detail(r,shown_rows,profile_picker_welcome_kind(s),s.vi_ui)
    profile_picker_pager_draw(s,r)
    play:=profile_picker_play(r)
    rl.DrawRectangleRounded(play,0.25,8,BAG_DEEP if valid else BAG_CREAM)
    locale_ui_text(s.vi_ui,"Enter / A: Play this farm" if valid else "Select a valid farm name",
        PICKER_VI_PLAY if valid else PICKER_VI_INVALID,x+439,y+(278 if s.vi_ui else 284),
        16 if s.vi_ui else 18,BAG_CREAM if valid else BAG_INK)
    feedback_en,feedback_vi:=profile_picker_feedback(s)
    if s.vi_ui {
        vi_draw(feedback_vi if feedback_vi!="" else profile_picker_status_vi(&s.catalog,s.typed,valid),x+25,y+350,15,BAG_INK)
    } else {
        rl.DrawText(feedback_en if feedback_en!=nil else profile_picker_status(&s.catalog,s.typed,valid),x+25,y+354,16,BAG_INK)
    }
    locale_ui_text(s.vi_ui,"Up/Down, wheel or click: choose  |  Esc/B: exit without opening a farm",PICKER_VI_NAV,
        x+25,y+(388 if s.vi_ui else 393),15 if s.vi_ui else 16,BAG_DEEP)
    locale_ui_text(s.vi_ui,"Each named farm keeps its own progress and backup.",PICKER_VI_BACKUP,
        x+25,y+(413 if s.vi_ui else 419),15 if s.vi_ui else 16,BAG_DEEP)
    launch_window_notice_draw(s.launch_notice,s.vi_ui)
    rl.EndDrawing()
    free_all(context.temp_allocator)
}

test_locale_profile_picker :: proc() {
    measurements:=[16]struct {line:string,size,limit:i32}{
        {PICKER_VI_TITLE,25,550},
        {PICKER_VI_INTRO,16,727},
        {PICKER_VI_SCOPE,13,283},
        {"Home/End: đầu/cuối | PgUp/PgDn: trang",13,370},
        {"F4/Y: Tiếng Việt",13,150},
        {PICKER_VI_MAIN,15,310},
        {PICKER_VI_ENTER_NAME,16,283},
        {PICKER_VI_PROTECTED,16,283},
        {PICKER_VI_EXAMPLE,16,302},
        {"a-z, 0-9, dấu gạch nối  |  24/24",14,322},
        {PICKER_VI_FIELD_NAV,14,322},
        {PICKER_VI_PLAY,16,295},
        {PICKER_VI_INVALID,16,295},
        {PICKER_VI_NAV,15,728},
        {PICKER_VI_BACKUP,15,728},
        {"F4 / Y: English",15,150},
    }
    fit:=true
    for m in measurements { fit_line:=vi_supported(m.line) && vi_width(m.line,m.size)<=m.limit; if !fit_line {fmt.printfln("Picker text %s width=%d limit=%d supported=%v",m.line,vi_width(m.line,m.size),m.limit,vi_supported(m.line))}; fit=fit && fit_line }

    c:=Profile_Catalog{status=.OK}
    status_cases:=[5]Save_Status{.OK,.Missing,.Protected,.IO_Error,.Unsupported_Version}
    for status in status_cases {
        c.status=status
        for typing in 0..<2 {
            for valid in 0..<2 {
                line:=profile_picker_status_vi(&c,typing==1,valid==1)
                fit=fit && vi_supported(line) && vi_width(line,15)<=728
            }
        }
    }
    profile_catalog_insert(&c,"garden")
    c.status=.OK
    for limited in 0..<2 {
        c.limited=limited==1
        listed:=profile_picker_status_vi(&c,false,false)
        fit=fit && vi_supported(listed) && vi_width(listed,15)<=728
    }

    r:=rl.Rectangle{0,0,778,451}
    chip:=profile_picker_language_rect(r)
    row:=profile_picker_row(r,0)
    field:=profile_picker_field(r)
    test_require(fit && chip.x>=r.x+574 && chip.x+chip.width<=r.width-24 &&
        chip.y+chip.height<row.y && chip.y+chip.height<field.y && f32(vi_line_height(14))<=chip.height,
        "Vietnamese picker text fits both columns and the language chip never touches the input field or list")

    s:=Profile_Picker{catalog=c,row=1,typed=true}
    for ch in "garden-2" {_=profile_slug_append(&s.field,i32(ch))}
    old_field,old_catalog:=s.field,s.catalog
    selected,ok:=profile_picker_select(&s)
    profile_picker_toggle_language(&s)
    again,again_ok:=profile_picker_select(&s)
    enabled:=s.vi_ui
    profile_picker_toggle_language(&s)
    test_require(enabled && !s.vi_ui && ok && again_ok && selected=="garden-2" && selected==again &&
        s.row==1 && s.typed && !s.accepted && !s.closed && s.field==old_field && s.catalog==old_catalog,
        "picker language is temporary and never changes the ASCII name, catalog, or selected farm")
}
profile_picker_choice_settled :: proc(row:int,typed:bool,s:^Profile_Picker)->bool {
    return row==s.row && typed==s.typed
}

profile_picker_frame_admission :: proc(was_focused,focused:bool,painted,current:[2]i32)->(bool,bool) {
    if !was_focused || !focused {return false,false}
    return true,painted==current && current[0]>0 && current[1]>0
}

run_profile_picker :: proc(o:^Options,failed:^bool=nil)->(string,Launch_Language,bool) {
    pad_enabled=!o.no_gamepad
    if failed!=nil {failed^=false}
    notice:=init_screen(o^)
    if !rl.IsWindowReady() {
        if failed!=nil {failed^=true}
        launch_graphics_unavailable(o.language)
        return "",o.language,false
    }
    defer rl.CloseWindow()
    if !launch_wait_drawable() {
        if failed!=nil {failed^=true}
        launch_graphics_unavailable(o.language)
        return "",o.language,false
    }
    s:=Profile_Picker{catalog=profile_catalog_read(),vi_ui=launch_language_vietnamese(o.language,false),launch_notice=notice}
    launch_window_notice_log(notice,s.vi_ui)
    was_focused:=false
    painted:[2]i32
    for !rl.WindowShouldClose() && !s.closed && !s.accepted {
        v:=capture_current_viewport()
        drawable:=frame_viewport_drawable(v,rl.IsWindowMinimized())
        focused:=drawable && rl.IsWindowFocused()
        current:=[2]i32{v.w,v.h}
        admitted,absolute_pointer:=profile_picker_frame_admission(was_focused,focused,painted,current)
        if admitted {profile_picker_step(&s,absolute_pointer)}
        if drawable {profile_picker_draw(&s)}
        else {rl.PollInputEvents();rl.WaitTime(FRAME_PACER_IDLE_PERIOD)}
        was_focused=focused
        painted=current if focused else [2]i32{}
    }
    if !s.accepted || s.closed {return "",o.language,false}
    choice,ok:=profile_picker_select(&s)
    if !ok {return "",o.language,false}
    o.workarea_dismissed=s.launch_notice.dismissed
    return strings.clone(choice,context.allocator),profile_picker_launch_language(&s,o.language),true
}

profile_picker_fixture :: proc(dir:string)->Profile_Catalog {
    err:=os.make_directory(dir)
    test_require(err==nil,"picker fixture uses a new isolated names directory")
    name:=fmt.tprintf("%s/cozy-garden.json",dir)
    test_require(os.write_entire_file(name,"not a save; picker only reads file names")==nil,"picker fixture uses a name without valid game data")
    return profile_catalog_read(dir)
}

test_profile_picker_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    s:=Profile_Picker{catalog=profile_picker_fixture("qa-picker-names")}
    p,ok:=profile_picker_select(&s)
    test_require(ok && p=="main" && s.catalog.count==1,"Main is default and an existing name is listed without parsing data")
    s.row=1
    p,ok=profile_picker_select(&s)
    test_require(ok && p=="garden" && !s.accepted,"moving selection does not open the farm")
    s.typed=true
    _,ok=profile_picker_select(&s)
    test_require(!ok,"blank typed input cannot submit")
    for ch in "greenhouse" {_=profile_slug_append(&s.field,i32(ch))}
    p,ok=profile_picker_select(&s)
    test_require(ok && p=="greenhouse" && !s.accepted,"new validated name remains metadata until Play")
    before_field:=s.field
    before_catalog:=s.catalog
    untouched:=profile_picker_launch_language(&s,.Stored)==.Stored
    pad_mock=true;pad_enabled=true
    pad_frame={connected=true}
    pad_frame.pressed[.RIGHT_FACE_UP]=true
    profile_picker_step(&s)
    pad_mock=false;pad_frame={}
    locale_ok:=untouched && s.vi_ui && s.typed && s.field==before_field && s.catalog==before_catalog &&
        profile_picker_launch_language(&s,.English)==.Vietnamese && !s.accepted
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.ESCAPE),0,0,0}})
    profile_picker_step(&s)
    test_require(locale_ok && s.closed && !s.accepted,"Escape exits without opening any farm; pad Y changes only this launch's language")
    test_require(profile_entry_status(SAVE_FILE,false)==.Missing &&
       profile_entry_status(SETTINGS_FILE,false)==.Missing,"picker creates no progress or options")
    fmt.println("QA_TEST_PASS")
}

capture_profile_picker :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    s:=Profile_Picker{catalog=Profile_Catalog{count=1,status=.OK}}
    s.catalog.lengths[0]=6
    for ch,i in "garden" {s.catalog.slugs[0][i]=u8(ch)}
    for _ in 0..<8 {profile_picker_draw(&s)}
    qa_write_png("qa-picker-main.png")
    s.row=1
    for _ in 0..<8 {profile_picker_draw(&s)}
    qa_write_png("qa-picker-named.png")
    s.typed=true
    for ch in "greenhouse" {_=profile_slug_append(&s.field,i32(ch))}
    for _ in 0..<8 {profile_picker_draw(&s)}
    qa_write_png("qa-picker-typed.png")
}
