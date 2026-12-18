package cozy_farm_runtime

import rl "vendor:raylib"
import "core:fmt"

options_from_session :: proc(s:^Session)->Game_Settings {
    return {reduced_motion=s.reduced_motion,overview=s.overview,high_contrast=s.game.high_contrast,diagnostics=s.diagnostics,bar_custom=s.game.bar_custom,bar_layout=s.game.bar_layout,vietnamese_ui=s.game.vi_ui}
}
load_session_options :: proc(s:^Session,force_reduced:bool) {
    if s.game.demo_mode {return}
    value,stamp,status:=load_settings(SETTINGS_FILE)
    s.settings_token=stamp;s.settings_state=status
    options_observe_baseline(s,value,status==.OK || status==.Missing,status==.OK)
    if status!=.OK {return}
    s.reduced_motion=value.reduced_motion || force_reduced
    s.overview=value.overview;s.game.high_contrast=value.high_contrast;s.diagnostics=value.diagnostics
    s.game.vi_ui=value.vietnamese_ui
    if value.bar_custom {_=hotbar_set_layout(&s.game,value.bar_layout)}
}
options_activate :: proc(s:^Session,i:int) {
    switch i {
    case 0: s.reduced_motion=!s.reduced_motion
    case 1: s.overview=!s.overview
    case 2: s.game.high_contrast=!s.game.high_contrast
    case 3: s.diagnostics=!s.diagnostics
    case 4: s.game.vi_ui=!s.game.vi_ui
    case OPTIONS_SAVE_ROW:
        if options_save_blocked(s) {return}
        value:=options_from_session(s)
        s.settings_state=save_settings(value,SETTINGS_FILE,&s.settings_token)
        s.settings_saved=s.settings_state==.OK
        if s.settings_saved {
            options_observe_baseline(s,value,true,true)
            s.option_ui.snapshot=value
            s.option_ui.snapshot_known=true
        }
        return
    case OPTIONS_UNDO_ROW: options_undo(s);return
    case: return
    }
    s.settings_saved=false
}
preferences_rect :: proc()->rl.Rectangle {return {f32(rl.GetScreenWidth()-716)/2,f32(rl.GetScreenHeight()-510)/2,716,510}}
options_row :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {return {r.x+24,r.y+93+42*f32(i),r.width-48,37}}
options_update :: proc(s:^Session) {
    if rl.IsKeyPressed(.V) || pad_press(.RIGHT_FACE_UP) {tool_audio_toggle(&s.tool_audio);return}
    if frame_mouse_pressed(.LEFT) {
        p:=rl.GetMousePosition();r:=preferences_rect()
        if rl.CheckCollisionPointRec(p,read_panel_close_rect(r)) {options_close(s);return}
        if rl.CheckCollisionPointRec(p,tool_audio_chip_rect(r)) {tool_audio_toggle(&s.tool_audio);return}
        for i in 0..<OPTIONS_COUNT {
            if rl.CheckCollisionPointRec(p,options_row(r,i)) {s.options_index=i;options_activate(s,i);return}
        }
        return
    }
    if rl.IsKeyPressed(.HOME) {s.options_index=0;return}
    if rl.IsKeyPressed(.END) {s.options_index=OPTIONS_COUNT-1;return}
    nav:=int(ui_down())-int(ui_up())
    s.options_index=clamp(s.options_index,0,OPTIONS_COUNT-1)
    if nav!=0 {
        s.options_index=(s.options_index+nav+OPTIONS_COUNT)%OPTIONS_COUNT
        return
    }
    if ui_accept() {options_activate(s,s.options_index)}
}
options_onoff :: proc(flag:bool)->cstring {return "On" if flag else "Off"}
options_status_text :: proc(s:^Session)->cstring {
    if s.game.demo_mode {return "Demo: switches work for this visit; no options file is read or written."}

    switch s.settings_state {
    case .Busy: return "Another Cozy Farm window is writing. Retry Save options."
    case .OK,.Missing:
        if options_match_saved(s) {return "Preferences match the options saved on this computer."}
        if options_changed(s) {return "Changes apply now but are not saved for next time."}
        return "Preferences apply now. Save explicitly to keep them for next time."
    case .Invalid,.Protected,.Unsupported_Version,.IO_Error:
        en,_:=options_file_status_copy(s.settings_state)
        return en
    }
    return ""
}
options_draw :: proc(s:^Session) {
    r:=preferences_rect();x,y:=i32(r.x),i32(r.y);vi:=s.game.vi_ui
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,164})
    contrast:=s.game.high_contrast
    paper,text:=options_palette(contrast)
    art_round(r.x,r.y,r.width,r.height,0.08,paper)
    locale_ui_text(vi,"FARM PREFERENCES","TÙY CHỌN NÔNG TRẠI",x+24,y+18,27,text)
    locale_ui_text(vi,"Independent of farm progress / also keeps hotbar layout","Lưu riêng với tiến độ và giữ bố cục thanh thao tác.",x+24,y+63,16,text)
    read_panel_dismiss_art(read_panel_close_rect(r),rl.GetMousePosition(),contrast)
    tone:=tool_audio_chip_rect(r)
    tone_en,tone_vi:=tool_audio_chip_copy(&s.tool_audio)
    tone_fill,tone_ink:=options_row_palette(s.tool_audio.enabled && !s.tool_audio.failed,contrast)
    art_round(tone.x,tone.y,tone.width,tone.height,0.23,tone_fill)
    locale_ui_text(vi,tone_en,tone_vi,i32(tone.x)+12,i32(tone.y)+5,14,tone_ink)
    english:=[OPTIONS_COUNT]cstring{"Reduced movement","Broader camera","High contrast","Frame timing","Interface language / Tiếng Việt","Save options on this computer","Undo changes from this visit"}
    viet:=[OPTIONS_COUNT]string{"Giảm chuyển động","Góc nhìn rộng","Tương phản cao","Thời gian khung hình","Ngôn ngữ giao diện","Lưu tùy chọn trên máy này","Hoàn tác thay đổi lần này"}
    enabled:=[4]bool{s.reduced_motion,s.overview,s.game.high_contrast,s.diagnostics}
    for i in 0..<OPTIONS_COUNT {
        line:=options_row(r,i);selected:=i==s.options_index
        fill,ink:=options_row_palette(selected,contrast)
        xx,yy:=i32(line.x),i32(line.y)
        if contrast && !selected {
            art_round(line.x,line.y,line.width,line.height,0.25,ink)
            art_round(line.x+2,line.y+2,line.width-4,line.height-4,0.25,fill)
        } else {art_round(line.x,line.y,line.width,line.height,0.25,fill)}
        if selected {
            art_line(line.x+10,line.y+13,line.x+16,line.y+18,2,ink)
            art_line(line.x+16,line.y+18,line.x+10,line.y+23,2,ink)
        }
        if i==4 && !vi {vi_draw("Interface language / Tiếng Việt",xx+30,yy+4,17,ink)}
        else {locale_ui_text(vi,english[i],viet[i],xx+30,yy+4,17,ink)}
        if i<4 {locale_ui_text(vi,options_onoff(enabled[i]),"Bật" if enabled[i] else "Tắt",xx+570,yy+4,16,ink)}
        else if i==4 {locale_ui_text(vi,"English","Tiếng Việt",xx+529,yy+4,16,ink)}
        else if i==OPTIONS_SAVE_ROW && options_save_blocked(s) {
            locale_ui_text(vi,"[X] Demo only" if s.game.demo_mode else "[X] Protected",
                "[X] Chơi thử" if s.game.demo_mode else "[X] Bảo vệ",xx+489,yy+5,15,ink)
        } else if i==OPTIONS_UNDO_ROW && !options_can_undo(s) {
            locale_ui_text(vi,"[X] No edits","[X] Chưa đổi",xx+489,yy+5,15,ink)
        }
    }
    locale_ui_text(vi,"Tool sound applies only to this session.","Âm dụng cụ chỉ áp dụng trong phiên này.",x+24,y+390,16,text)
    locale_ui_text(vi,options_status_text(s),locale_preferences_status(s),x+24,y+421,15,text)
    locale_ui_text(vi,"Arrows / D-pad / Home-End: select   Enter / A: apply   F4 / Esc / B: back",
        "Mũi tên / Home-End: chọn   Enter / A: dùng   F4 / Esc / B: quay lại",x+24,y+462,14,text)
}
COMPOST_CONTROLS_VI :: "Chọn hàng; nhấp Ủ hoặc Enter/A. Shift/RT: tối đa 5. K/Esc/B: đóng."

near_compost :: proc(g:^Game)->bool {
    return g.area==.Farm && distance_sq(g.player,PROCESS_POS)<=85*85
}
compost_window :: proc()->rl.Rectangle {return {f32(rl.GetScreenWidth()-710)/2,f32(rl.GetScreenHeight()-400)/2,710,400}}
compost_panel_row :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {return {r.x+24,r.y+103+98*f32(i),r.width-48,85}}
compost_make_button :: proc(row:rl.Rectangle)->rl.Rectangle {return {row.x+540,row.y+52,105,24}}
compost_order_count :: proc(s:^Session,i:int)->int {
    count:=1
    if bulk_held() {count=clamp(compost_quote(&s.game,Compost_Blend(i)).max_batches,1,5)}
    return count
}
compost_panel_action :: proc(s:^Session,i:int) {
    if !near_compost(&s.game) {s.game.panel=.None;return}
    _=compost_make(&s.game,Compost_Blend(i),compost_order_count(s,i))
}
compost_panel_update :: proc(s:^Session) {
    r:=compost_window()
    clicked:=frame_mouse_pressed(.LEFT);p:=rl.GetMousePosition()
    if rl.IsKeyPressed(.R) || pad_press(.LEFT_THUMB) ||
        (clicked && rl.CheckCollisionPointRec(p,compost_prepared_chip(r))) {
        s.compost_leftovers=!s.compost_leftovers
        return
    }
    if s.compost_leftovers {compost_prepared_step(s,clicked,p,r);return}
    down,up:=ui_down(),ui_up()
    if down || up {
        s.compost_index=(clamp(s.compost_index,0,1)+int(down)-int(up)+2)%2
        return
    }
    if frame_mouse_pressed(.LEFT) {
        p:=rl.GetMousePosition();r:=compost_window()
        for i in 0..<2 {
            row:=compost_panel_row(r,i)
            if !rl.CheckCollisionPointRec(p,row) {continue}
            s.compost_index=i
            if rl.CheckCollisionPointRec(p,compost_make_button(row)) {compost_panel_action(s,i)}
            return
        }
        return
    }
    if ui_accept() {compost_panel_action(s,clamp(s.compost_index,0,1))}
}
compost_panel_render_row :: proc(s:^Session,r:rl.Rectangle,i:int) {
    blend:=Compost_Blend(i)
    count:=compost_order_count(s,i)
    rule:=compost_recipe(blend);quote:=compost_quote(&s.game,blend,count)
    chosen:=i==s.compost_index
    ink:=BAG_CREAM if chosen else BAG_INK
    rl.DrawRectangleRounded(r,0.17,7,BAG_DEEP if chosen else BAG_SOFT)
    x,y:=i32(r.x),i32(r.y)
    vi:=s.game.vi_ui
    title:="Phân ủ ruộng" if blend==.Field_Mulch else "Phân ủ vườn"
    locale_ui_text(vi,rule.title,title,x+14,y+8,19,ink)
    locale_ui_text(vi,fmt.ctprintf("%d batch%s  |  Max %d  |  +%d fertilizer",count,"" if count==1 else "es",quote.max_batches,quote.fertilizer_out),
        fmt.tprintf("%d mẻ  |  Tối đa %d  |  +%d phân bón",count,quote.max_batches,quote.fertilizer_out),x+313,y+11,14,ink)
    for ingredient,j in rule.materials {
        label,local:=item_name(ingredient.item),chest_vi_item(ingredient.item)
        py:=y+34+21*i32(j)
        need:=ingredient.count*count
        if quote.shortages[j]>0 {
            locale_ui_text(vi,fmt.ctprintf("%s: need %d, short %d",label,need,quote.shortages[j]),
                fmt.tprintf("%s: cần %d, thiếu %d",local,need,quote.shortages[j]),x+14,py,14,ink)
        } else if quote.status==.OK {
            locale_ui_text(vi,fmt.ctprintf("%s: use %d, %d left%s",label,need,quote.remaining[j]," (last stock)" if quote.depleted[j] else ""),
                fmt.tprintf("%s: dùng %d, còn %d%s",local,need,quote.remaining[j]," (dùng hết)" if quote.depleted[j] else ""),x+14,py,14,ink)
        } else {
            locale_ui_text(vi,fmt.ctprintf("%s: %d needed, available",label,need),
                fmt.tprintf("%s: có đủ %d",local,need),x+14,py,14,ink)
        }
    }
    en,vn:=compost_market_copy(quote)
    locale_ui_text(vi,fmt.ctprintf("%s",en),vn,x+313,y+32,13,ink)
    if quote.room_required>0 {
        locale_ui_text(vi,fmt.ctprintf("Free %d fertilizer space",quote.room_required),
            fmt.tprintf("Chừa %d chỗ đựng phân",quote.room_required),x+313,y+57,14,ink)
    } else if quote.status==.OK {
        locale_ui_text(vi,"Ready","Có thể ủ",x+313,y+57,14,ink)
    } else {
        locale_ui_text(vi,"Not ready","Chưa thể ủ",x+313,y+57,14,ink)
    }
    button:=compost_make_button(r)
    ready:=quote.status==.OK
    fill:=BAG_CREAM if chosen else BAG_DEEP
    label:=BAG_DEEP if chosen else BAG_CREAM
    if !ready {fill=rl.Fade(ink,0.22);label=ink}
    rl.DrawRectangleRounded(button,0.32,6,fill)
    locale_ui_text(vi,"Make","Ủ",i32(button.x)+31,i32(button.y)+(1 if vi else 5),14,label)
}
compost_panel_draw :: proc(s:^Session) {
    r:=compost_window();x,y:=i32(r.x),i32(r.y)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,164})
    rl.DrawRectangleRounded(r,0.08,12,BAG_CREAM)
    vi:=s.game.vi_ui
    locale_ui_text(vi,"WORKSHOP COMPOST","Ủ PHÂN TẠI XƯỞNG",x+24,y+23,26,BAG_INK)
    compost_prepared_draw_toggle(s,r)
    if s.compost_leftovers {compost_prepared_draw(s,r);return}
    locale_ui_text(vi,"Turn surplus harvests into fertilizer. Keep feed for your animals.",
        "Dùng nông sản dư để ủ phân. Nhớ chừa thức ăn cho vật nuôi.",x+24,y+65,16,BAG_INK)
    for i in 0..<2 {compost_panel_render_row(s,compost_panel_row(r,i),i)}
    locale_ui_text(vi,fmt.ctprintf("Fertilizer in bag: %d",s.game.inv[.Fertilizer]),
        fmt.tprintf("Phân bón trong túi: %d",s.game.inv[.Fertilizer]),x+24,y+305,16,BAG_INK)
    feedback:=compost_panel_feedback(&s.game)
    if len(feedback)>0 {locale_ui_text(vi,fmt.ctprintf("%s",feedback),feedback,x+24,y+328,14,BAG_DEEP)}
    locale_ui_text(vi,"Gross Market values for comparison, not a payout.",
        "Giá chợ chỉ để so sánh, không nhận xu.",x+24,y+350,13,BAG_DEEP)
    locale_ui_text(vi,"Pick a row; click Make or press Enter/A. Shift/RT: max 5. K or Esc/B: close.",
        COMPOST_CONTROLS_VI,x+24,y+372,14,BAG_INK)
}
capture_comfort_panels :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.level=4;g.day=24;g.clock=158;g.demo_mode=true;g.player=PROCESS_POS
    g.inv[.Wheat]=8;g.inv[.Berry]=4;g.inv[.Melon]=6;g.inv[.Pumpkin]=3;g.high_contrast=true
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3}
    s.game.panel=.Options
    qa_render_panel(&s,"qa-options.png")
    s.game.panel=.Compost
    qa_render_panel(&s,"qa-compost.png")
    s.game.vi_ui=true; s.game.inv[.Wheat]=0; s.game.inv[.Berry]=0
    s.game.inv[.Fertilizer]=INV_LIMIT
    qa_render_panel(&s,"qa-compost-vi.png")
    s.game.inv[.Fertilizer]=0; s.game.inv[.Wheat]=1; s.game.inv[.Berry]=1
    _=compost_make(&s.game,.Field_Mulch)
    qa_render_panel(&s,"qa-compost-vi-made.png")
}
capture_high_contrast :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.level=4;g.day=24;g.clock=535;g.demo_mode=true;g.player=plot_pos(0);g.high_contrast=true
    for i in 0..<24 {g.plots[i]={Crop(1+i%4),1,i%2==0}}
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3}
    qa_render_panel(&s,"qa-high-contrast.png")
}
test_comfort_panels :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.K)
    test_require(s.game.panel==.None,"remote compost does not open outside workshop")
    s.game.player=PROCESS_POS;s.game.inv[.Wheat]=5;s.game.inv[.Berry]=4
    qa_press_key(&s,.K)
    test_require(s.game.panel==.Compost,"K near workshop opens compost")
    qa_press_key(&s,.ENTER)
    test_require(s.game.inv[.Wheat]==4 && s.game.inv[.Berry]==3 && s.game.inv[.Fertilizer]==2 && s.game.coins==24,"compost consumes exact crops and no money")
    qa_press_key(&s,.F4)
    test_require(s.game.panel==.Options,"F4 opens independent preferences")
    qa_press_key(&s,.DOWN);qa_press_key(&s,.DOWN);qa_press_key(&s,.ENTER)
    test_require(s.game.high_contrast,"preferences changes high contrast immediately")
    qa_press_key(&s,.END)
    edge_safe:=s.options_index==OPTIONS_UNDO_ROW && s.game.high_contrast && !s.settings_saved
    qa_press_key(&s,.ENTER)
    undo:=!s.game.high_contrast && !options_can_undo(&s)
    qa_press_key(&s,.HOME)
    home:=s.options_index==0 && !s.reduced_motion
    qa_press_key(&s,.END);qa_press_key(&s,.UP);qa_press_key(&s,.ENTER)
    test_require(edge_safe && undo && home && !s.settings_saved && s.game.demo_mode &&
        profile_entry_status(SETTINGS_FILE,false)==.Missing,
        "explicit options save cannot write in demo; Home/End select only and Undo restores the opening snapshot")
    test_compost_input_safety()
    test_compost_prepared_ui()
    fmt.println("QA_TEST_PASS")
}


