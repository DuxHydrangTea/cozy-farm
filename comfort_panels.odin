package cozy_farm

import rl "vendor:raylib"
import "core:fmt"

options_from_session :: proc(s:^Session)->Game_Settings {
    return {reduced_motion=s.reduced_motion,overview=s.overview,high_contrast=s.game.high_contrast,diagnostics=s.diagnostics,bar_custom=s.game.bar_custom,bar_layout=s.game.bar_layout,vietnamese_ui=s.game.vi_ui}
}
load_session_options :: proc(s:^Session,force_reduced:bool) {
    if s.game.demo_mode {return}
    value,stamp,status:=load_settings(SETTINGS_FILE)
    s.settings_token=stamp;s.settings_state=status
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
    case 5:
        if !s.game.demo_mode {s.settings_state=save_settings(options_from_session(s),SETTINGS_FILE,&s.settings_token);s.settings_saved=s.settings_state==.OK}
    }
    if i!=5 {s.settings_saved=false}
}
preferences_rect :: proc()->rl.Rectangle {return {f32(rl.GetScreenWidth()-716)/2,f32(rl.GetScreenHeight()-473)/2,716,473}}
options_row :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {return {r.x+24,r.y+93+45*f32(i),r.width-48,39}}
options_update :: proc(s:^Session) {
    s.options_index=(clamp(s.options_index,0,5)+int(ui_down())-int(ui_up())+6)%6
    if rl.IsMouseButtonPressed(.LEFT) {
        p:=rl.GetMousePosition();r:=preferences_rect()
        for i in 0..<6 {
            if rl.CheckCollisionPointRec(p,options_row(r,i)) {s.options_index=i;options_activate(s,i);return}
        }
        return
    }
    if ui_accept() {options_activate(s,s.options_index)}
}
options_onoff :: proc(flag:bool)->cstring {return "On" if flag else "Off"}
options_status_text :: proc(s:^Session)->cstring {
    if s.game.demo_mode {return "Demo: switches work for this visit; no options file is read or written."}

    if s.settings_saved {return "Preferences saved separately from farm progress."}
    switch s.settings_state {
    case .Busy: return "Another Cozy Farm window is writing. Retry Save options."
    case .OK,.Missing: return "Toggles apply now. Save options explicitly to keep them for next time."
    case .Invalid,.Protected,.Unsupported_Version,.IO_Error:
        return "Existing options could not be changed. Original file was preserved."
    }
    return ""
}
options_draw :: proc(s:^Session) {
    r:=preferences_rect();x,y:=i32(r.x),i32(r.y);vi:=s.game.vi_ui
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,164})
    rl.DrawRectangleRounded(r,0.08,12,BAG_CREAM)
    locale_ui_text(vi,"FARM PREFERENCES","TÙY CHỌN NÔNG TRẠI",x+24,y+18,27,BAG_INK)
    locale_ui_text(vi,"Independent of farm progress / also keeps hotbar layout","Lưu riêng với tiến độ và giữ bố cục thanh thao tác.",x+24,y+63,16,BAG_INK)
    english:=[6]cstring{"Reduced movement","Broader camera","High contrast","Frame timing","Interface language / Tiếng Việt","Save options on this computer"}
    viet:=[6]string{"Giảm chuyển động","Góc nhìn rộng","Tương phản cao","Thời gian khung hình","Ngôn ngữ giao diện","Lưu tùy chọn trên máy này"}
    enabled:=[4]bool{s.reduced_motion,s.overview,s.game.high_contrast,s.diagnostics}
    for i in 0..<6 {
        line:=options_row(r,i);selected:=i==s.options_index
        f:=BAG_DEEP if selected else BAG_SOFT
        ink:=BAG_CREAM if selected else BAG_INK
        xx,yy:=i32(line.x),i32(line.y)
        rl.DrawRectangleRounded(line,0.25,7,f)
        if i==4 && !vi {vi_draw("Interface language / Tiếng Việt",xx+15,yy+7,17,ink)}
        else {locale_ui_text(vi,english[i],viet[i],xx+15,yy+7,17,ink)}
        if i<4 {locale_ui_text(vi,options_onoff(enabled[i]),"Bật" if enabled[i] else "Tắt",xx+570,yy+7,16,ink)}
        else if i==4 {locale_ui_text(vi,"English","Tiếng Việt",xx+529,yy+7,16,ink)}
        else if s.game.demo_mode {locale_ui_text(vi,"Disabled","Chỉ xem",xx+539,yy+7,16,ink)}
    }
    locale_ui_text(vi,"Some panels and item names remain in English.","Một số bảng và tên vật phẩm vẫn dùng tiếng Anh.",x+24,y+365,16,BAG_INK)
    locale_ui_text(vi,options_status_text(s),locale_preferences_status(s),x+24,y+399,15,BAG_INK)
    locale_ui_text(vi,"Arrows / D-pad: select  /  Enter / A: apply  /  F4 or Esc/B: close","Mũi tên: chọn  /  Enter hoặc A: dùng  /  F4 hoặc Esc/B: đóng",x+24,y+435,15,BAG_INK)
}
near_compost :: proc(g:^Game)->bool {
    return g.area==.Farm && distance_sq(g.player,PROCESS_POS)<=85*85
}
compost_window :: proc()->rl.Rectangle {return {f32(rl.GetScreenWidth()-710)/2,f32(rl.GetScreenHeight()-400)/2,710,400}}
compost_panel_row :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {return {r.x+24,r.y+109+83*f32(i),r.width-48,72}}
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
    s.compost_index=(clamp(s.compost_index,0,1)+int(ui_down())-int(ui_up())+2)%2
    if rl.IsMouseButtonPressed(.LEFT) {
        p:=rl.GetMousePosition();r:=compost_window()
        for i in 0..<2 {
            if rl.CheckCollisionPointRec(p,compost_panel_row(r,i)) {s.compost_index=i;compost_panel_action(s,i);return}
        }
        return
    }
    if ui_accept() {compost_panel_action(s,s.compost_index)}
}
compost_panel_render_row :: proc(s:^Session,r:rl.Rectangle,i:int) {
    blend:=Compost_Blend(i)
    count:=compost_order_count(s,i)
    rule:=compost_recipe(blend);quote:=compost_quote(&s.game,blend,count)
    chosen:=i==s.compost_index
    ink:=BAG_CREAM if chosen else BAG_INK
    rl.DrawRectangleRounded(r,0.17,7,BAG_DEEP if chosen else BAG_SOFT)
    x,y:=i32(r.x),i32(r.y)
    a,b:=rule.materials[0],rule.materials[1]
    rl.DrawText(rule.title,x+14,y+8,20,ink)
    rl.DrawText(fmt.ctprintf("%d %s + %d %s  ->  %d Fertilizer",a.count*count,item_name(a.item),b.count*count,item_name(b.item),rule.fertilizer_per_batch*count),x+14,y+36,16,ink)
    marker:cstring="Ready"
    switch quote.status {
    case .OK:
        if quote.reserve_item!=.None {marker=fmt.ctprintf("Last %s",item_name(quote.reserve_item))}
    case .Insufficient_Stock: marker="Need crops"
    case .Destination_Full: marker="Bag full"
    case .Invalid_Blend,.Invalid_Count: marker="Unavailable"
    }
    rl.DrawText(marker,x+458,y+10,15,ink)
}
compost_panel_draw :: proc(s:^Session) {
    r:=compost_window();x,y:=i32(r.x),i32(r.y)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,164})
    rl.DrawRectangleRounded(r,0.08,12,BAG_CREAM)
    rl.DrawText("WORKSHOP COMPOST",x+24,y+23,29,BAG_INK)
    rl.DrawText("Turn surplus harvests into fertilizer. Keep feed for your animals.",x+24,y+65,17,BAG_INK)
    for i in 0..<2 {compost_panel_render_row(s,compost_panel_row(r,i),i)}
    rl.DrawText(fmt.ctprintf("Fertilizer in bag: %d",s.game.inv[.Fertilizer]),x+24,y+287,17,BAG_INK)
    rl.DrawText("Shift / RT: up to five  /  Enter/A: make  /  K or Esc/B: close",x+24,y+350,16,BAG_INK)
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
    qa_press_key(&s,.DOWN);qa_press_key(&s,.DOWN);qa_press_key(&s,.DOWN);qa_press_key(&s,.ENTER)
    test_require(!s.settings_saved && s.game.demo_mode,"explicit options save cannot write in demo")
    fmt.println("QA_TEST_PASS")
}


