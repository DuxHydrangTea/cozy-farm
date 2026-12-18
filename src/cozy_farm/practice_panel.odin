package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Practice_Scenario :: enum {Field,Market,Rest,Care,Neighbors}

Practice_Device :: enum {Keyboard, Pad, Pointer}
Practice_UI :: struct {
    active,preview,settings_return,free_played,neighbor_complete:bool,
    device,guide_device:Practice_Device,
    guide_override:bool,
    scene:Practice_Scenario,
    pointer,offer_pointer:int,
    offer:rl.Rectangle,
}
PRACTICE_ROWS :: len(Practice_Scenario)
Practice_Action :: enum {None, Field, Market, Rest, Care, Neighbors, Close, Settings, Continue, Start, Guide_Device}

practice_available :: proc(s:^Session)->bool {
    return s.practice_enabled && s.game.demo_mode
}

practice_open :: proc(s:^Session) {
    if !practice_available(s) {return}
    s.practice.preview=false;s.practice.guide_override=false;s.practice.pointer=0;s.practice.offer_pointer=0
    s.practice.device=.Pad if pad_hint_ready() else .Keyboard
    s.game.panel=.Practice
}

practice_close :: proc(s:^Session) {
    if practice_available(s) && s.game.panel==.Practice && !s.practice.active {s.practice.free_played=true}
    s.practice.preview=false;s.practice.guide_override=false;s.practice.pointer=0;s.practice.offer_pointer=0
    s.game.panel=.None
}

practice_settings :: proc(s:^Session) {
    s.practice.preview=false;s.practice.pointer=0
    options_open(s,false)
    s.practice.settings_return=true
}

// Geometry comes from the last painted button and is invalidated by the frame guard.
practice_offer_rect :: proc(h:f32)->rl.Rectangle {return {8,h-99,174,34}}

practice_world_offer :: proc(s:^Session,changed:bool)->bool {
    p:=&s.practice
    if !practice_available(s) || s.game.panel!=.None || s.fade>0 || s.focus_active ||
        changed || p.offer.width<=0 {
        p.offer_pointer=0
        return false
    }
    hit:=rl.CheckCollisionPointRec(rl.GetMousePosition(),p.offer)
    pressed,released:=rl.IsMouseButtonPressed(.LEFT),rl.IsMouseButtonReleased(.LEFT)
    armed:=p.offer_pointer!=0
    if commit_pointer(&p.offer_pointer,1 if hit else 0,pressed,released)==1 {
        practice_open(s)
        s.practice.device=.Pointer
        return true
    }
    return (pressed && hit) || (released && armed)
}

practice_offer_draw :: proc(s:^Session) {
    s.practice.offer={}
    if !practice_available(s) || s.game.panel!=.None || s.fade>0 ||
        s.focus_active || s.window_pause.blocked {return}
    r:=practice_offer_rect(f32(rl.GetScreenHeight()))
    s.practice.offer=r
    fill,ink:=practice_colors(s.game.high_contrast,true)
    rl.DrawRectangleRounded(r,0.23,8,fill)
    locale_ui_text(s.game.vi_ui,"Practice","Bài tập",i32(r.x)+12,i32(r.y)+6,16,ink)
}

practice_setup :: proc(scene:Practice_Scenario)->Game {
    switch scene {
    case .Field: return practice_farm_setup()
    case .Market: return practice_town_setup()
    case .Rest: return practice_rest_setup()
    case .Neighbors: return practice_neighbors_setup()
    case .Care:
        g:=new_game()
        g.demo_mode=true;g.clock=210;g.player=pen_pos(.Chicken)+{0,51}
        g.inv[.Wheat]=4
        g.animals[0]={.Chicken,0,1}
        g.animals[1]={.Chicken,0,0}
        return g
    }
    return Game{demo_mode=true}
}

practice_launch :: proc(s:^Session,scene:Practice_Scenario) {
    if !practice_available(s) {return}
    fresh:=practice_setup(scene)
    // Independent from named profiles and actual options, even if future setups gain fields.
    fresh.demo_mode=true;fresh.save_profile="";fresh.save_token={}
    fresh.vi_ui=s.game.vi_ui;fresh.high_contrast=s.game.high_contrast
    device:=s.practice.device
    s^=Session{game=fresh,practice_enabled=true,practice_index=int(scene),reduced_motion=s.reduced_motion,overview=s.overview,diagnostics=s.diagnostics,local_object_art=s.local_object_art,
        practice={active=true,device=device,scene=scene}}
    if rl.IsWindowReady() {s.camera=fit_camera(fresh.player,fresh.player,1,s.overview,s.reduced_motion)}
    tell(&s.game,practice_first_action(scene,s.game.vi_ui,device))
}

practice_rect :: proc()->rl.Rectangle {
    height:=i32(438+66*(PRACTICE_ROWS-4))
    return {f32(rl.GetScreenWidth()-778)*0.5,f32(rl.GetScreenHeight()-height)*0.5,778,f32(height)}
}
practice_row :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {
    return {r.x+27,r.y+103+66*f32(i),724,59}
}
practice_button :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {
    return {r.x+27+245*f32(i),r.y+r.height-69,234,34}
}
practice_hit :: proc(r:rl.Rectangle,p:rl.Vector2,preview:bool)->Practice_Action {
    for i in 0..<PRACTICE_ROWS {
        if rl.CheckCollisionPointRec(p,practice_row(r,i)) {return Practice_Action(i+1)}
    }
    if rl.CheckCollisionPointRec(p,read_panel_close_rect(r)) {return .Close}
    if rl.CheckCollisionPointRec(p,practice_button(r,0)) {return .Continue}
    if rl.CheckCollisionPointRec(p,practice_button(r,1)) {return .Settings}
    if preview && rl.CheckCollisionPointRec(p,practice_button(r,2)) {return .Start}
    if preview && rl.CheckCollisionPointRec(p,practice_guide_rect(r)) {return .Guide_Device}
    return .None
}
practice_back :: proc(s:^Session) {
    s.practice.pointer=0
    if s.practice.preview {s.practice.preview=false}
    else {practice_close(s)}
}

practice_select :: proc(s:^Session,i:int,device:Practice_Device) {
    s.practice.device=device
    if s.practice.preview && s.practice_index==i {
        practice_launch(s,Practice_Scenario(i))
        return
    }
    s.practice_index=i
    s.practice.preview=true
    s.practice.guide_override=false
}

practice_update :: proc(s:^Session,changed:bool) {
    if !practice_available(s) {practice_close(s);return}
    if changed {s.practice.pointer=0}
    if ui_back() || rl.IsKeyPressed(.P) {
        practice_back(s);return
    }
    if rl.IsKeyPressed(.F4) || pad_press(.RIGHT_FACE_LEFT) {
        practice_settings(s);return
    }
    if s.practice.preview && (rl.IsKeyPressed(.H) || pad_press(.LEFT_THUMB)) {
        s.practice.pointer=0
        _=practice_cycle_guide(&s.practice)
        return
    }
    up,down:=ui_up(),ui_down()
    if up || down {
        s.practice.pointer=0;s.practice.preview=false
        s.practice.device=.Keyboard if rl.IsKeyPressed(.UP) || rl.IsKeyPressed(.DOWN) else .Pad
        s.practice_index=(clamp(s.practice_index,0,PRACTICE_ROWS-1)+int(down)-int(up)+PRACTICE_ROWS)%PRACTICE_ROWS
        return
    }
    pressed,released:=rl.IsMouseButtonPressed(.LEFT),rl.IsMouseButtonReleased(.LEFT)
    accept:=ui_accept()
    if pressed || released {
        if changed || accept || (pressed && released) {s.practice.pointer=0;return}
        target:=practice_hit(practice_rect(),rl.GetMousePosition(),s.practice.preview)
        action:=Practice_Action(commit_pointer(&s.practice.pointer,int(target),pressed,released))
        #partial switch action {
        case .None:
        case .Close: practice_back(s)
        case .Continue: practice_close(s)
        case .Settings: practice_settings(s)
        case .Guide_Device: _=practice_cycle_guide(&s.practice)
        case .Start:
            s.practice.device=.Pointer
            practice_launch(s,Practice_Scenario(clamp(s.practice_index,0,PRACTICE_ROWS-1)))
        case:
            s.practice_index=int(action)-1
            s.practice.device=.Pointer
            s.practice.preview=true
            s.practice.guide_override=false
        }
        return
    }
    if accept && s.practice.pointer==0 {
        keyboard:=rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER)
        device:=Practice_Device.Keyboard if keyboard else Practice_Device.Pad
        practice_select(s,clamp(s.practice_index,0,PRACTICE_ROWS-1),device)
    }
}

PRACTICE_VI_TITLE :: "BÀI TẬP NÔNG TRẠI"
PRACTICE_VI_SUBTITLE :: "Chỉ trong Demo. Không đọc hay ghi bản lưu nông trại."
PRACTICE_VI_NAV :: "Chọn bài mới: Enter hoặc nhấp | Esc: quay lại | P: mở lại"
PRACTICE_VI_NAV_PAD :: "D-pad: chọn bài mới | A: xem bài | B: quay lại | RB+A: mở lại"
PRACTICE_VI_RESET :: "Đặt lại bài đang tập, không đổi bản lưu thật."
@(rodata) PRACTICE_VI_NAMES := [PRACTICE_ROWS]string{
    "Gieo và thu hoạch", "Bán nông sản ở chợ", "Về nhà lúc trời tối", "Cho ăn và thu sản phẩm",
    "Làm quen hàng xóm",
}
@(rodata) PRACTICE_VI_HINTS := [PRACTICE_ROWS]string{
    "Gieo hạt, rồi chờ ô lúa bên cạnh chín để thu hoạch.",
    "Bán nông sản mẫu trong túi ở quầy thu mua.",
    "Xem việc còn dở rồi ngủ tại nhà nông trại.",
    "Lấy trứng, rồi cho gà đói ăn lúa mì trong túi.",
    "Gặp Mira, nhận đơn mẫu rồi quay lại quảng trường.",
}

@(rodata) PRACTICE_FIRST_EN := [PRACTICE_ROWS]string{
    "Press E to plant the selected seeds in the empty plot.",
    "Press E at the Market counter to see what your wheat will sell for.",
    "Press E at the farmhouse to review unfinished chores before bed.",
    "Press E at the chicken pen to collect the ready egg.",
    "Press E near Mira. Accept a sample order, then close the panel.",
}
@(rodata) PRACTICE_FIRST_VI := [PRACTICE_ROWS]string{
    "Nhấn E để gieo hạt vào ô đất trống.",
    "Nhấn E ở quầy chợ để xem giá bán lúa mì.",
    "Nhấn E ở nhà để xem việc còn dở trước khi ngủ.",
    "Nhấn E ở chuồng gà để thu trứng.",
    "Nhấn E gần Mira. Nhận đơn mẫu rồi đóng bảng.",
}

@(rodata) PRACTICE_PAD_EN := [PRACTICE_ROWS]string{
    "Press A to plant the selected seeds in the empty plot.",
    "Press A at the Market counter to see what your wheat will sell for.",
    "Press A at the farmhouse to review unfinished chores before bed.",
    "Press A at the chicken pen to collect the ready egg.",
    "Press A near Mira. Accept a sample order, then close the panel.",
}
@(rodata) PRACTICE_PAD_VI := [PRACTICE_ROWS]string{
    "Nhấn A để gieo hạt vào ô đất trống.",
    "Nhấn A ở quầy chợ để xem giá bán lúa mì.",
    "Nhấn A ở nhà để xem việc còn dở trước khi ngủ.",
    "Nhấn A ở chuồng gà để thu trứng.",
    "Nhấn A gần Mira. Nhận đơn mẫu rồi đóng bảng.",
}
@(rodata) PRACTICE_POINTER_EN := [PRACTICE_ROWS]string{
    "Click the empty plot to plant the selected seeds.",
    "Click the Market counter to see what your wheat will sell for.",
    "Click the farmhouse to review unfinished chores before bed.",
    "Click the chicken pen to collect the ready egg.",
    "Click Mira. Accept a sample order, then close the panel.",
}
@(rodata) PRACTICE_POINTER_VI := [PRACTICE_ROWS]string{
    "Nhấp ô đất trống để gieo hạt đã chọn.",
    "Nhấp quầy chợ để xem giá bán lúa mì.",
    "Nhấp nhà để xem việc còn dở trước khi ngủ.",
    "Nhấp chuồng gà để thu trứng.",
    "Nhấp Mira. Nhận đơn mẫu rồi đóng bảng.",
}
practice_first_action :: proc(scene:Practice_Scenario,vi:bool,device:Practice_Device=.Keyboard)->string {
    i:=int(scene)
    switch device {
    case .Keyboard: return PRACTICE_FIRST_VI[i] if vi else PRACTICE_FIRST_EN[i]
    case .Pad: return PRACTICE_PAD_VI[i] if vi else PRACTICE_PAD_EN[i]
    case .Pointer: return PRACTICE_POINTER_VI[i] if vi else PRACTICE_POINTER_EN[i]
    }
    return ""
}
practice_harvest_copy :: proc(device:Practice_Device,vi:bool)->string {
    switch device {
    case .Keyboard: return "Chờ ô bên phải chín; Tab hai lần, rồi Enter." if vi else "Wait for the right plot to ripen; press Tab twice, then Enter."
    case .Pad: return "Chờ ô bên phải chín; LB+A, D-pad phải, rồi A." if vi else "Wait for the right plot to ripen; LB+A, D-pad right, then A."
    case .Pointer: return "Khi lúa chín, nhấp ô thứ hai bên phải." if vi else "When the wheat is ripe, click the second plot on the right."
    }
    return ""
}
practice_copy_draw :: proc(vi:bool,t:string,x,y,size:i32,color:rl.Color) {
    if vi {vi_draw(t,x,y,size,color)}
    else {rl.DrawText(fmt.ctprintf("%s",t),x,y,size,color)}
}

practice_colors :: proc(contrast, selected:bool)->(surface,ink:rl.Color) {
    if contrast {
        if selected do return SCENERY_HC_INK,SCENERY_HC_WHITE
        return SCENERY_HC_WHITE,SCENERY_HC_INK
    }
    if selected do return BAG_DEEP,BAG_CREAM
    return BAG_SOFT,BAG_INK
}

practice_draw :: proc(s:^Session) {
    r:=practice_rect();x,y:=i32(r.x),i32(r.y)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,170})
    fg:=SCENERY_HC_INK if s.game.high_contrast else BAG_INK
    sub:=SCENERY_HC_INK if s.game.high_contrast else BAG_DEEP
    rl.DrawRectangleRounded(r,0.05,11,SCENERY_HC_WHITE if s.game.high_contrast else BAG_CREAM)
    if s.game.vi_ui {
        vi_draw(PRACTICE_VI_TITLE,x+27,y+18,22,fg)
        if !s.practice.preview {vi_draw(PRACTICE_VI_SUBTITLE,x+27,y+56,14,sub)}
    } else {
        rl.DrawText("PRACTICE FARM",x+27,y+23,28,fg)
        if !s.practice.preview {rl.DrawText("Separate demo lessons. These never load or save farm progress.",x+27,y+61,17,sub)}
    }
    names:=[PRACTICE_ROWS]cstring{"Plant and harvest","Sell at Harvest Market","Come home after dusk","Feed and collect","Meet a neighbor"}
    hints:=[PRACTICE_ROWS]cstring{"Try first seeds and a nearly ripe crop with the real tools.","Sell a sample harvest from your bag at the actual Market counter.","Review unfinished work and sleep using the farmhouse.","Collect an egg, then feed a hungry hen with Wheat from the bag.","Meet Mira, accept a sample order, then return to the plaza."}
    for i in 0..<PRACTICE_ROWS {
        line:=practice_row(r,i);selected:=s.practice_index==i
        surface,ink:=practice_colors(s.game.high_contrast,selected)
        rl.DrawRectangleRounded(line,0.21,10,surface)
        // A persistent arrow identifies keyboard focus without relying on color.
        if selected {
            mx,my:=line.x+line.width-25,line.y+line.height/2
            art_line(mx-4,my-6,mx+3,my,3,ink)
            art_line(mx+3,my,mx-4,my+6,3,ink)
        }
        practice_icon(line.x+33,line.y+29,42,i,s.game.high_contrast || selected)
        if s.game.vi_ui {
            vi_draw(PRACTICE_VI_NAMES[i],i32(line.x)+70,i32(line.y)+5,16,ink)
            if !(selected && s.practice.preview) {vi_draw(PRACTICE_VI_HINTS[i],i32(line.x)+70,i32(line.y)+34,12,ink)}
        } else {
            rl.DrawText(names[i],i32(line.x)+70,i32(line.y)+8,20,ink)
            if !(selected && s.practice.preview) {rl.DrawText(hints[i],i32(line.x)+70,i32(line.y)+34,16,ink)}
        }
    }
    vi:=s.game.vi_ui
    read_panel_dismiss_art(read_panel_close_rect(r),rl.GetMousePosition(),s.game.high_contrast)
    for i in 0..<(3 if s.practice.preview else 2) {
        button:=practice_button(r,i)
        pressed:=s.practice.pointer==int(Practice_Action.Continue if i==0 else Practice_Action.Settings if i==1 else Practice_Action.Start)
        primary:=i==2 && !pressed
        fill,ink:=practice_colors(s.game.high_contrast,primary || (pressed && i!=2))
        border:=ink if s.game.high_contrast && !primary else fill
        rl.DrawRectangleRounded(button,0.22,8,border)
        if border!=fill {
            inset:=rl.Rectangle{button.x+2,button.y+2,button.width-4,button.height-4}
            rl.DrawRectangleRounded(inset,0.22,8,fill)
        }
        if i==0 {
            locale_ui_text(vi,"Continue lesson" if s.practice.active else "Free play",
                "Tiếp tục bài này" if s.practice.active else "Chơi tự do",i32(button.x)+12,i32(button.y)+5,16,ink)
        } else if i==1 {
            locale_ui_text(vi,"Preferences (F4 / X)","Tùy chọn (F4 / X)",i32(button.x)+12,i32(button.y)+5,16,ink)
        } else {
            restarting:=s.practice.active && int(s.practice.scene)==s.practice_index
            locale_ui_text(vi,"Restart lesson" if restarting else "Start lesson",
                "Tập lại bài này" if restarting else "Bắt đầu bài này",i32(button.x)+12,i32(button.y)+5,16,ink)
        }
    }
    if s.practice.preview {
        device:=practice_guide_device(&s.practice)
        guide_en,guide_vi:=practice_guide_labels(device,s.practice.device==.Pad)
        map_button(&s.game,practice_guide_rect(r),guide_en,guide_vi)
        next:cstring= "Enter: confirm | Esc: back"
        next_vi:= "Enter: xác nhận | Esc: quay lại"
        if s.practice.device==.Pad {next,next_vi="A: start this lesson | B: back","A: bắt đầu bài này | B: quay lại"}
        else if s.practice.device==.Pointer {next,next_vi="Click Start to confirm. Clicking a lesson previews it.","Nhấp Bắt đầu để xác nhận. Nhấp tên bài để xem."}
        discard:cstring= "Replaces current practice progress, not a saved farm." if s.practice.active else "Starts a fresh Demo lesson; no saved farm is touched."
        discard_vi:= PRACTICE_VI_RESET if s.practice.active else "Bắt đầu bài Demo mới; không đổi bản lưu thật."
        if !s.practice.active && s.practice.free_played {
            discard="Replaces free-play progress, not a saved farm."
            discard_vi="Đặt lại lượt chơi tự do, không đổi bản lưu thật."
        }
        locale_ui_text(vi,next,next_vi,x+28,y+i32(r.height)-30,15,fg)
        // Show the selected lesson's real cues rather than implying actions in free play.
        scene:=Practice_Scenario(clamp(s.practice_index,0,PRACTICE_ROWS-1))
        line:=practice_row(r,int(scene))
        _,ink:=practice_colors(s.game.high_contrast,true)
        note:=practice_harvest_copy(device,vi) if scene==.Field else practice_first_action(scene,vi,device)
        practice_copy_draw(vi,note,i32(line.x)+70,i32(line.y)+34,13,ink)
        locale_ui_text(vi,discard,discard_vi,x+27,y+58,14,sub)
    } else {
        if s.practice.device==.Pad {
            locale_ui_text(vi,"D-pad: choose a lesson | A: preview | B: back | RB+A: reopen",
                PRACTICE_VI_NAV_PAD,x+28,y+i32(r.height)-30,15,sub)
        } else {
            locale_ui_text(vi,"Choose a lesson: Enter or click | Esc: back | P: reopen",
                PRACTICE_VI_NAV,x+28,y+i32(r.height)-30,15,sub)
        }
    }
}
