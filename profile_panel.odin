package cozy_farm
import rl "vendor:raylib"
import "core:fmt"

profile_panel_label :: proc(g:^Game)->cstring {
    return "Main farm" if g.save_profile=="" || g.save_profile=="main" else fmt.ctprintf("Profile: %s",g.save_profile)
}
profile_panel_draw :: proc(s:^Session) {
    g:=&s.game
    info:=farm_profile_summary(g)
    x,y:=(rl.GetScreenWidth()-732)/2,(rl.GetScreenHeight()-451)/2
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,164})
    rl.DrawRectangleRounded({f32(x),f32(y),732,451},0.08,12,BAG_CREAM)
    rl.DrawText("FARM PROFILE",x+26,y+21,29,BAG_INK)
    rl.DrawText(profile_panel_label(g),x+27,y+61,19,BAG_DEEP)
    rl.DrawText(fmt.ctprintf("Day %d - %s - Farm level %d",info.day,season_name(info.season_index),info.level),x+27,y+99,17,BAG_INK)
    rl.DrawText(fmt.ctprintf("Plots: %d planted / %d ripe / %d open",info.plots_planted,info.plots_ripe,info.plots_open),x+27,y+132,17,BAG_INK)
    rl.DrawText(fmt.ctprintf("Pens: %d housed / %d hungry / %d spaces",info.animals_housed,info.animals_hungry,info.animals_open),x+27,y+164,17,BAG_INK)
    rl.DrawText(fmt.ctprintf("Bag: %d item types / %d full stacks",info.inventory_distinct,info.inventory_full_stacks),x+27,y+194,17,BAG_INK)
    for i in 1..=int(Beast.Bee) {
        kind:=Beast(i);row:=info.species[kind]
        px:=x+27+i32((i-1)%2)*336;py:=y+239+i32((i-1)/2)*31
        if row.unlocked {rl.DrawText(fmt.ctprintf("%s: %d/%d | %d hungry",beast_name(kind),row.housed,row.capacity,row.hungry),px,py,15,BAG_INK)}
        else {rl.DrawText(fmt.ctprintf("%s: farm level %d",beast_name(kind),row.unlock_level),px,py,15,BAG_INK)}
    }
    hint:cstring="A named profile has its own progress, backup and copies."
    if g.demo_mode {hint="Demo preview never opens or creates progress files."}
    rl.DrawText(hint,x+27,y+363,16,BAG_INK)
    rl.DrawText("F10 or Esc/B: close    |    F12: read-only save health",x+27,y+413,16,BAG_INK)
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

