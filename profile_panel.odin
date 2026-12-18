package cozy_farm
import rl "vendor:raylib"
import "core:fmt"

profile_panel_rect :: proc()->rl.Rectangle {
    return {f32((rl.GetScreenWidth()-732)/2),f32((rl.GetScreenHeight()-451)/2),732,451}
}

profile_health_button :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+r.width-239,r.y+r.height-45,214,34}
}

profile_panel_update :: proc(s:^Session) {
    r:=profile_panel_rect()
    if frame_mouse_pressed(.LEFT) {
        p:=rl.GetMousePosition()
        if rl.CheckCollisionPointRec(p,read_panel_close_rect(r)) {s.game.panel=.None;return}
        if rl.CheckCollisionPointRec(p,profile_health_button(r)) {profile_open_save_health(s);return}
    }
    if pad_press(.RIGHT_TRIGGER_1) {profile_open_save_health(s)}
}
profile_open_save_health :: proc(s:^Session) {
    show_save_health(s)
    s.save_health_from_profile=true
}

profile_panel_safe_label :: proc(g:^Game,vi:bool)->string {
    info:=quest_profile_help_info(g)
    valid:=info.name!="named farm"
    if vi {
        switch info.mode {
        case .Main: return "Nông trại chính"
        case .Named: return fmt.tprintf("Hồ sơ: %s",info.name) if valid else "Hồ sơ đã đặt tên"
        case .Demo:
            if info.name=="main" || !valid {return "Nông trại chơi thử"}
            return fmt.tprintf("Chơi thử: %s",info.name)
        }
    } else {
        switch info.mode {
        case .Main: return "Main farm"
        case .Named: return fmt.tprintf("Profile: %s",info.name) if valid else "Named farm"
        case .Demo:
            if info.name=="main" || !valid {return "Demo farm"}
            return fmt.tprintf("Demo farm: %s",info.name)
        }
    }
    return ""
}

Profile_Panel_Preview :: struct {day,plots,pens,bag:string}

profile_panel_preview :: proc(info:Farm_Profile_Summary,vi:bool)->Profile_Panel_Preview {
    if vi {
        return {
            fmt.tprintf("Ngày %d / %s %d/%d / Cấp nông trại %d",info.day,LOCALE_FARM_SEASONS[info.season_index],
                info.season_day,DAYS_PER_SEASON,info.level),
            fmt.tprintf("Ruộng: %d đã gieo, %d chín, %d trống trong %d ô; %d ô còn khóa",
                info.plots_planted,info.plots_ripe,info.plots_open,info.plot_capacity,info.plots_future),
            fmt.tprintf("Chuồng: %d/%d con, %d đói, %d chỗ trống",
                info.animals_housed,info.animal_capacity,info.animals_hungry,info.animals_open),
            fmt.tprintf("Túi: %d loại, %d loại đã đầy",info.inventory_distinct,info.inventory_full_stacks),
        }
    }
    return {
        fmt.tprintf("Day %d / %s %d/%d / Farm level %d",info.day,season_name(info.season_index),
            info.season_day,DAYS_PER_SEASON,info.level),
        fmt.tprintf("Plots: %d planted, %d ripe, %d open of %d active; %d still locked",
            info.plots_planted,info.plots_ripe,info.plots_open,info.plot_capacity,info.plots_future),
        fmt.tprintf("Pens: %d/%d housed, %d hungry, %d actual spaces",info.animals_housed,
            info.animal_capacity,info.animals_hungry,info.animals_open),
        fmt.tprintf("Bag: %d item types, %d stacks full",info.inventory_distinct,info.inventory_full_stacks),
    }
}

profile_panel_species :: proc(kind:Beast,row:Farm_Profile_Animal,vi:bool)->(title,detail:string) {
    name:=care_beast_vi(kind) if vi else string(beast_name(kind))
    if !row.unlocked {
        fmtstr:="Locked / farm level %d"
        if vi {fmtstr="Chưa mở / cấp %d"}
        return name,fmt.tprintf(fmtstr,row.unlock_level)
    }
    title=fmt.tprintf("%s: %d/%d",name,row.housed,row.capacity)
    if vi {detail=fmt.tprintf("Đói %d / Đã ăn %d / Sẵn %d / Trống %d",row.hungry,row.producing,row.ready,row.open)}
    else {detail=fmt.tprintf("Hungry %d / Fed %d / Ready %d / Open %d",row.hungry,row.producing,row.ready,row.open)}
    return
}

profile_panel_put :: proc(vi:bool,text:string,x,y,size:i32,ink:rl.Color) {
    if vi {vi_draw(text,x,y,size,ink)}
    else {rl.DrawText(fmt.ctprintf("%s",text),x,y+4,size,ink)}
}

profile_panel_draw :: proc(s:^Session) {
    g:=&s.game
    info:=farm_profile_summary(g)
    r:=profile_panel_rect()
    x,y:=i32(r.x),i32(r.y)
    colors:=save_ui_palette(g.high_contrast)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,164})
    art_round(r.x,r.y,r.width,r.height,0.08,colors.paper)
    locale_ui_text(g.vi_ui,"FARM PROFILE","HỒ SƠ NÔNG TRẠI",x+26,y+20,27,colors.ink)
    profile_panel_put(g.vi_ui,profile_panel_safe_label(g,g.vi_ui),x+27,y+60,19,colors.muted)
    read_panel_dismiss_art(read_panel_close_rect(r),rl.GetMousePosition(),g.high_contrast)
    preview:=profile_panel_preview(info,g.vi_ui)
    profile_panel_put(g.vi_ui,preview.day,x+27,y+100,17,colors.ink)
    profile_panel_put(g.vi_ui,preview.plots,x+27,y+131,16,colors.ink)
    profile_panel_put(g.vi_ui,preview.pens,x+27,y+162,16,colors.ink)
    profile_panel_put(g.vi_ui,preview.bag,x+27,y+193,16,colors.ink)
    for i in 1..=int(Beast.Bee) {
        kind:=Beast(i)
        title,detail:=profile_panel_species(kind,info.species[kind],g.vi_ui)
        px,py:=x+27+i32((i-1)%2)*341,y+231+i32((i-1)/2)*43
        art_round(f32(px),f32(py),318,40,0.22,colors.soft)
        profile_panel_put(g.vi_ui,title,px+9,py,15,colors.ink)
        profile_panel_put(g.vi_ui,detail,px+9,py+18,13,colors.muted)
    }
    if g.demo_mode {
        locale_ui_text(g.vi_ui,"Demo never reads or creates progress files.",
            "Chơi thử không đọc hay tạo bản lưu.",x+27,y+369,15,colors.muted)
    } else {
        locale_ui_text(g.vi_ui,"Profiles keep separate progress, backups and copies.",
            "Mỗi hồ sơ có bản lưu, bản dự phòng và bản sao riêng.",x+27,y+369,15,colors.muted)
    }
    close_en,health_en:cstring="F10 / Esc: close","Save health (F12)"
    close_vi,health_vi:="F10 / Esc: đóng","Bản lưu (F12)"
    if pad_hint_ready() {close_en,health_en,close_vi,health_vi="B: close","RB: save health","B: đóng","RB: bản lưu"}
    locale_ui_text(g.vi_ui,close_en,close_vi,x+27,y+415,15,colors.ink)
    save_ui_button(profile_health_button(r),g.vi_ui,g.high_contrast,health_en,health_vi)
}

capture_profile_panel :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.save_profile="greenhouse";g.level=2;g.day=17;g.clock=228;g.player=plot_pos(0)
    g.inv[.Berry]=7;g.inv[.Melon]=5;g.inv[.Pumpkin]=3
    for i in 0..<7 {g.plots[i]={Crop(1+i%4),0.22+0.11*f32(i),i%2==0}}
    _=add_animal(&g,.Chicken);_=add_animal(&g,.Duck)
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3}
    qa_render_panel(&s,"qa-profile-world.png")
    s.game.panel=.Farm_Profile
    qa_render_panel(&s,"qa-profile-overview.png")
}
QA_NAMED_PROFILE_MARKER :: "COZY FARM ISOLATED PROFILE PAIR\n"
qa_profile_marker :: proc() {
    raw,status:=save_read("qa-profile.marker")
    defer if raw!=nil {delete(raw)}
    test_require(status==.OK && string(raw)==QA_NAMED_PROFILE_MARKER,"named profile replay requires exact isolated marker")
    default,status_default:=save_read(SAVE_FILE)
    defer if default!=nil {delete(default)}
    test_require(status_default==.Missing,"no primary main save allowed in profile replay")
}
test_profile_close :: proc(o:Options) {
    qa_profile_marker()
    test_require(o.profile_name=="alpha" || o.profile_name=="beta","replay accepts only fixture profiles alpha and beta")
    g:=new_game();g.save_profile=o.profile_name
    before,status:=save_read(profile_save_path(&g));defer if before!=nil {delete(before)}
    test_require(status==.Missing,"profile replay requires fresh name")
    qa:=o;qa.qa_frames=5;qa.demo_mode=false
    test_require(run_game(qa)==.OK,"actual game-loop exit saves only the chosen named profile")
    fmt.println("QA_TEST_PASS")
}
test_profile_pair :: proc() {
    qa_profile_marker()
    alpha,beta:=new_game(),new_game()
    alpha.save_profile="alpha";beta.save_profile="beta"
    path_a,path_b:=profile_save_path(&alpha),profile_save_path(&beta)
    test_require(path_a!=path_b && load_progress_guarded(&alpha,path_a,&alpha.save_token)==.OK,"read alpha independently after close")
    test_require(load_progress_guarded(&beta,path_b,&beta.save_token)==.OK && beta.day==1 && beta.slot==1,"read beta independently after close")
    braw,bs:=save_read(path_b);defer if braw!=nil {delete(braw)}
    test_require(bs==.OK,"beta raw fixture readable")
    alpha.coins=733
    test_require(save_current_profile(&alpha)==.OK,"alpha writes isolated revision")
    test_require(restore_backup(&alpha,path_a)==.Protected,"healthy alpha does not restore over itself")
    after,as:=save_read(path_b);defer if after!=nil {delete(after)}
    test_require(as==.OK && string(after)==string(braw),"beta bytes are untouched by alpha save")
    qa_profile_marker()
    fmt.println("QA_TEST_PASS")
}

