package cozy_farm

import "core:fmt"
import "core:strings"
import rl "vendor:raylib"

Practice_Scenario :: enum {Field,Market,Rest,Care}

practice_setup :: proc(scene:Practice_Scenario)->Game {
    switch scene {
    case .Field: return practice_farm_setup()
    case .Market: return practice_town_setup()
    case .Rest: return practice_rest_setup()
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
    if !s.game.demo_mode || !s.practice_enabled {return}
    fresh:=practice_setup(scene)
    // Independent from named profiles and actual options, even if future setups gain fields.
    fresh.demo_mode=true;fresh.save_profile="";fresh.save_token={}
    fresh.vi_ui=s.game.vi_ui;fresh.high_contrast=s.game.high_contrast
    s^=Session{game=fresh,practice_enabled=true,practice_index=int(scene),reduced_motion=s.reduced_motion,overview=s.overview,diagnostics=s.diagnostics}
    if rl.IsWindowReady() {s.camera=fit_camera(fresh.player,fresh.player,1,s.overview)}
    tell(&s.game,practice_first_action(scene,s.game.vi_ui))
}

practice_rect :: proc()->rl.Rectangle {
    return {f32(rl.GetScreenWidth()-778)*0.5,f32(rl.GetScreenHeight()-438)*0.5,778,438}
}
practice_row :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {
    return {r.x+27,r.y+103+66*f32(i),724,59}
}
practice_update :: proc(s:^Session) {
    if !s.game.demo_mode || !s.practice_enabled {s.game.panel=.None;return}
    if ui_up() {s.practice_index=(clamp(s.practice_index,0,3)+3)%4}
    if ui_down() {s.practice_index=(clamp(s.practice_index,0,3)+1)%4}
    if rl.IsMouseButtonPressed(.LEFT) {
        point:=rl.GetMousePosition()
        r:=practice_rect()
        for i in 0..<4 {
            if rl.CheckCollisionPointRec(point,practice_row(r,i)) {practice_launch(s,Practice_Scenario(i));return}
        }
    }
    if ui_accept() {practice_launch(s,Practice_Scenario(clamp(s.practice_index,0,3)))}
}

PRACTICE_VI_TITLE :: "BÀI TẬP NÔNG TRẠI"
PRACTICE_VI_SUBTITLE :: "Chỉ trong Demo. Không đọc hay ghi bản lưu nông trại."
PRACTICE_VI_NAV :: "Enter/A hoặc nhấp: bắt đầu | Esc/B: đóng | P: đổi bài khi đang tập"
PRACTICE_VI_RESET :: "Đổi bài chỉ đặt lại lượt chơi thử, không đổi bản lưu thật."
@(rodata) PRACTICE_VI_NAMES := [4]string{
    "Gieo và thu hoạch", "Bán nông sản ở chợ", "Về nhà lúc trời tối", "Cho ăn và thu sản phẩm",
}
@(rodata) PRACTICE_VI_HINTS := [4]string{
    "Gieo hạt, rồi chờ ô lúa bên cạnh chín để thu hoạch.",
    "Bán nông sản mẫu trong túi ở quầy thu mua.",
    "Xem việc còn dở rồi ngủ tại nhà nông trại.",
    "Lấy trứng, rồi cho gà đói ăn lúa mì trong túi.",
}

@(rodata) PRACTICE_FIRST_EN := [4]string{
    "Press E to plant the selected seeds in the empty plot.",
    "Press E at the Market counter to see what your wheat will sell for.",
    "Press E at the farmhouse to review unfinished chores before bed.",
    "Press E at the chicken pen to collect the ready egg.",
}
@(rodata) PRACTICE_FIRST_VI := [4]string{
    "Nhấn E để gieo hạt vào ô đất trống.",
    "Nhấn E ở quầy chợ để xem giá bán lúa mì.",
    "Nhấn E ở nhà để xem việc còn dở trước khi ngủ.",
    "Nhấn E ở chuồng gà để thu trứng.",
}

practice_first_action :: proc(scene:Practice_Scenario,vi:bool)->string {
    return PRACTICE_FIRST_VI[int(scene)] if vi else PRACTICE_FIRST_EN[int(scene)]
}

// Practice always shows a demo badge at y=111. Long prompts use their own row
// above the bottom action bar, away from corner cards and the lesson target.
practice_draw_first_notice :: proc(g:^Game, sw:f32)->bool {
    if !g.demo_mode do return false
    for _,i in PRACTICE_FIRST_EN {
        msg:=practice_first_action(Practice_Scenario(i),g.vi_ui)
        if msg!=g.notice do continue
        paper:=SCENERY_HC_WHITE if g.high_contrast else art_cream
        ink:=SCENERY_HC_INK if g.high_contrast else art_ink
        y:=f32(rl.GetScreenHeight()-205)
        if g.vi_ui {
            size :: 16
            w:=f32(vi_width(msg,size));h:=f32(vi_line_height(size))
            art_round((sw-w)/2-12,y,w+24,h+8,0.47,paper)
            vi_draw(msg,i32((sw-w)/2),i32(y)+4,size,ink)
        } else {
            size :: 18
            buf:[160]u8
            copy(buf[:159],transmute([]u8)msg)
            line:=cstring(&buf[0]);w:=f32(rl.MeasureText(line,size))
            art_round((sw-w)/2-12,y,w+24,32,0.47,paper)
            art_center(line,sw/2,y+7,size,ink)
        }
        return true
    }
    return false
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
        vi_draw(PRACTICE_VI_SUBTITLE,x+27,y+56,14,sub)
    } else {
        rl.DrawText("PRACTICE FARM",x+27,y+23,28,fg)
        rl.DrawText("Separate demo lessons. These never load or save farm progress.",x+27,y+61,17,sub)
    }
    names:=[4]cstring{"Plant and harvest","Sell at Harvest Market","Come home after dusk","Feed and collect"}
    hints:=[4]cstring{"Try first seeds and a nearly ripe crop with the real tools.","Sell a sample harvest from your bag at the actual Market counter.","Review unfinished work and sleep using the farmhouse.","Collect an egg, then feed a hungry hen with Wheat from the bag."}
    for i in 0..<4 {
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
            vi_draw(PRACTICE_VI_HINTS[i],i32(line.x)+70,i32(line.y)+34,12,ink)
        } else {
            rl.DrawText(names[i],i32(line.x)+70,i32(line.y)+8,20,ink)
            rl.DrawText(hints[i],i32(line.x)+70,i32(line.y)+34,16,ink)
        }
    }
    if s.game.vi_ui {
        vi_draw(PRACTICE_VI_NAV,x+27,y+377,13,sub)
        vi_draw(PRACTICE_VI_RESET,x+27,y+405,13,fg)
    } else {
        rl.DrawText("Enter/A or click: start fresh  |  P: choose another  |  Esc/B: close",x+27,y+382,16,sub)
        rl.DrawText("Changing lessons resets the whole practice farm, never your saved farm.",x+27,y+409,16,fg)
    }
}
test_practice_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),practice_enabled=true}
    qa_press_key(&s,.P)
    test_require(s.game.panel==.Practice,"P opens the separate practice board")
    qa_press_key(&s,.ENTER)
    test_require(s.game.demo_mode && s.game.area==.Farm && s.game.panel==.None,"Field lesson starts an isolated Farm session")
    s.game.coins+=77
    qa_press_key(&s,.P)
    qa_press_key(&s,.ENTER)
    test_require(s.game.coins==practice_farm_setup().coins,"restarting practice discards only dummy coins")
    qa_press_key(&s,.P)
    qa_press_key(&s,.DOWN)
    qa_press_key(&s,.ENTER)
    test_require(s.game.demo_mode && s.game.area==.Town && s.game.save_profile=="","Market lesson loads real map without a named save")
    qa_press_key(&s,.F5)
    qa_press_key(&s,.F9)
    test_require(profile_entry_status(SAVE_FILE,false)==.Missing && profile_entry_status(SETTINGS_FILE,false)==.Missing,"practice F5/F9 make no progress/preferences files")
    qa_press_key(&s,.P)
    qa_press_key(&s,.DOWN)
    qa_press_key(&s,.ENTER)
    test_require(s.game.area==.Farm && s.game.clock>=DUSK,"Rest lesson begins after dusk")
    qa_press_key(&s,.P)
    qa_press_key(&s,.DOWN)
    qa_press_key(&s,.ENTER)
    test_require(s.game.animals[0].kind==.Chicken && s.game.animals[0].progress==1,"Care lesson begins with real ready product")
    s.practice_enabled=false;s.game.demo_mode=false
    qa_press_key(&s,.P)
    test_require(s.game.panel==.None,"normal play does not start or reset a practice session")
    fmt.println("QA_TEST_PASS")
}
capture_practice :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),practice_enabled=true}
    s.game.panel=.Practice
    qa_render_panel(&s,"qa-practice-board.png")
    practice_launch(&s,.Field)
    qa_render_panel(&s,"qa-practice-field.png")
    practice_launch(&s,.Market)
    qa_render_panel(&s,"qa-practice-market.png")
    practice_launch(&s,.Rest)
    qa_render_panel(&s,"qa-practice-rest.png")
    // Exercise the alternate HUD renderer as well as the fourth scene.
    s.game.vi_ui=true;s.game.high_contrast=true
    practice_launch(&s,.Care)
    qa_render_panel(&s,"qa-practice-care.png")
}

practice_vi_fits :: proc(text:string,size,available:i32)->bool {
    if vi_width(text,size)>available do return false
    for r in text {
        if !vi_decode(r).supported do return false
    }
    return true
}

test_locale_practice :: proc() {
    test_require(practice_vi_fits(PRACTICE_VI_TITLE,22,724) && vi_line_height(22)<=38 &&
        practice_vi_fits(PRACTICE_VI_SUBTITLE,14,724) && vi_line_height(14)<=47 &&
        strings.contains(PRACTICE_VI_SUBTITLE,"Không đọc hay ghi bản lưu"),
        "localized practice heading and Demo disclaimer fit with full glyph support")
    rows_fit:=vi_line_height(16)<=29 && vi_line_height(12)<=25
    demos:=true
    for name,i in PRACTICE_VI_NAMES {
        if !practice_vi_fits(name,16,630) || !practice_vi_fits(PRACTICE_VI_HINTS[i],12,630) do rows_fit=false
        lesson:=practice_setup(Practice_Scenario(i))
        if !lesson.demo_mode do demos=false
    }
    test_require(rows_fit && demos,"localized practice all four lesson rows fit and use Demo fixtures")
    field:=practice_farm_setup()
    test_require(field.plots[PRACTICE_FARM_RIPE].growth>0 && field.plots[PRACTICE_FARM_RIPE].growth<1 &&
        strings.contains(PRACTICE_VI_HINTS[0],"chờ ô lúa bên cạnh chín"),
        "localized practice directs waiting for the nearly ripe crop instead of promising an instant harvest")
    test_require(practice_vi_fits(PRACTICE_VI_NAV,13,724) && practice_vi_fits(PRACTICE_VI_RESET,13,724) &&
        vi_line_height(13)<=28 && strings.contains(PRACTICE_VI_NAV,"Enter/A") &&
        strings.contains(PRACTICE_VI_NAV,"Esc/B") && strings.contains(PRACTICE_VI_NAV,"P:") &&
        strings.contains(PRACTICE_VI_RESET,"lượt chơi thử"),
        "localized practice footer fits, names genuine controls, and limits reset to Demo")
}

