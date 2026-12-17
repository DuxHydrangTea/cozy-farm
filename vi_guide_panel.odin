package cozy_farm
import rl "vendor:raylib"
import "core:fmt"

vi_guide_rect :: proc()->rl.Rectangle {return {f32(rl.GetScreenWidth()-856)/2,f32(rl.GetScreenHeight()-446)/2,856,446}}
vi_guide_tab :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {return {r.x+25+f32(i)*270,r.y+82,253,40}}
vi_guide_update :: proc(s:^Session) {
    vi_guide_set_tab(s,(clamp(s.vi_page,0,2)+int(ui_right())-int(ui_left())+3)%3)
    if rl.IsKeyPressed(.TAB) || pad_press(.RIGHT_TRIGGER_1) {vi_guide_scale_toggle(s);return}
    if ui_up() || rl.GetMouseWheelMove()>0 {vi_guide_move_chunk(s,-1)}
    if ui_down() || rl.GetMouseWheelMove()<0 {vi_guide_move_chunk(s,1)}
    if !rl.IsMouseButtonPressed(.LEFT) {return}
    r:=vi_guide_rect()
    p:=rl.GetMousePosition()
    if rl.CheckCollisionPointRec(p,vi_guide_scale_rect(r)) {vi_guide_scale_toggle(s);return}
    if s.vi_large && rl.CheckCollisionPointRec(p,vi_guide_page_button(r,false)) {vi_guide_move_chunk(s,-1);return}
    if s.vi_large && rl.CheckCollisionPointRec(p,vi_guide_page_button(r,true)) {vi_guide_move_chunk(s,1);return}
    for i in 0..<3 {
        if rl.CheckCollisionPointRec(p,vi_guide_tab(r,i)) {vi_guide_set_tab(s,i);return}
    }
}
vi_guide_content :: proc(s:^Session)->[6]string {
    out:[6]string
    g:=&s.game
    switch s.vi_page {
    case 0:
        for line,i in vi_begin_lines(g) {out[i]=line}
        brief:=vi_farm_brief(g)
        out[4],out[5]=brief[0],brief[1]
    case 1:
        for line,i in vi_market_lines(g) {out[i]=line}
    case 2:
        for line,i in vi_save_lines(g) {out[i]=line}
    }
    return out
}
vi_guide_draw :: proc(s:^Session) {
    r:=vi_guide_rect();x,y:=i32(r.x),i32(r.y)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,166})
    rl.DrawRectangleRounded(r,0.08,12,BAG_CREAM)
    vi_draw("HƯỚNG DẪN TIẾNG VIỆT",x+26,y+30,28,BAG_INK)
    tabs:=[3]string{"Ngày đầu","Chợ và xưởng","Lưu và hồ sơ"}
    for title,i in tabs {
        t:=vi_guide_tab(r,i);active:=s.vi_page==i
        rl.DrawRectangleRounded(t,0.25,7,BAG_DEEP if active else BAG_SOFT)
        vi_draw(title,i32(t.x)+15,i32(t.y)+8,18,BAG_CREAM if active else BAG_INK)
    }
    vi_guide_scale_draw(s,r)
    if s.vi_large {vi_guide_large_draw(s,r);vi_draw(vi_guide_large_footer(),x+26,y+419,14,BAG_INK);return}
    lines:=vi_guide_content(s)
    for line,i in lines {
        if line=="" {continue}
        py:=y+155+38*i32(i)
        sz:=i32(18)
        if vi_width(line,sz)>785 {sz=16}
        vi_draw(line,x+35,py,sz,BAG_INK)
    }
    vi_draw("Trái / phải hoặc chuột: đổi mục. V hoặc Esc/B: đóng.",x+26,y+403,16,BAG_INK)
}
capture_vi_guide :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.level=2;g.day=11;g.clock=290;g.demo_mode=true;g.save_profile="garden"
    g.inv[.Wheat]=8;g.inv[.Egg]=3
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3}
    s.game.panel=.Guide_VI
    names:=[3]cstring{"qa-vi-ngay-dau.png","qa-vi-cho.png","qa-vi-luu.png"}
    for file,i in names {s.vi_page=i;qa_render_panel(&s,file)}
}
test_vi_guide_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.save_profile="garden"
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.V)
    test_require(s.game.panel==.Guide_VI && s.vi_page==0,"V opens optional Vietnamese guide")
    old:=s.game
    qa_press_key(&s,.RIGHT)
    test_require(s.vi_page==1 && s.game.inv==old.inv && s.game.clock==old.clock,"guide tabs read information without consuming or clock")
    qa_press_key(&s,.RIGHT)
    test_require(s.vi_page==2 && s.game.demo_mode && s.game.save_profile=="garden","save instructions do not change named Demo")
    for i in 0..<3 {
        s.vi_page=i
        for line in vi_guide_content(&s) {
            test_require(vi_supported(line) && vi_width(line,16)<=785,"accented guide line supported and fits compact panel")
        }
    }
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.None,"Escape returns to world without saving")
    fmt.println("QA_TEST_PASS")
}

