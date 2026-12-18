package cozy_farm_runtime
import rl "vendor:raylib"
import "core:fmt"

vi_guide_rect :: proc()->rl.Rectangle {return {f32(rl.GetScreenWidth()-856)/2,f32(rl.GetScreenHeight()-446)/2,856,446}}
vi_guide_tab :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {return {r.x+25+f32(i)*270,r.y+82,253,40}}
vi_guide_update :: proc(s:^Session) {
    if rl.IsKeyPressed(.TAB) || pad_press(.RIGHT_TRIGGER_1) {vi_guide_scale_toggle(s);return}
    chapter:=int(ui_right())-int(ui_left())
    if chapter!=0 {vi_guide_set_tab(s,(clamp(s.vi_page,0,2)+chapter+3)%3);return}
    r,p:=vi_guide_rect(),rl.GetMousePosition()
    if frame_mouse_pressed(.LEFT) {
        if rl.CheckCollisionPointRec(p,vi_guide_scale_rect(r)) {vi_guide_scale_toggle(s);return}
        for i in 0..<3 {
            if rl.CheckCollisionPointRec(p,vi_guide_tab(r,i)) {vi_guide_set_tab(s,i);return}
        }
        if s.vi_large || vi_guide_reader_pages(s)>1 {
            if rl.CheckCollisionPointRec(p,vi_guide_page_button(r,false)) {vi_guide_move_chunk(s,-1);return}
            if rl.CheckCollisionPointRec(p,vi_guide_page_button(r,true)) {vi_guide_move_chunk(s,1);return}
        }
    }
    if rl.IsKeyPressed(.HOME) {vi_guide_jump_chunk(s,false);return}
    if rl.IsKeyPressed(.END) {vi_guide_jump_chunk(s,true);return}
    wheel:=rl.GetMouseWheelMove()
    delta:=vi_guide_page_step(ui_up() || rl.IsKeyPressed(.PAGE_UP),
        ui_down() || rl.IsKeyPressed(.PAGE_DOWN),wheel,rl.CheckCollisionPointRec(p,r))
    if delta!=0 {vi_guide_move_chunk(s,delta)}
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
    contrast:=s.game.high_contrast
    paper,ink:=vi_guide_reader_ink(contrast)
    rl.DrawRectangleRounded(r,0.08,12,paper)
    vi_draw("HƯỚNG DẪN TIẾNG VIỆT",x+26,y+30,28,ink)
    tabs:=[3]string{"Ngày đầu","Chợ và xưởng","Lưu và hồ sơ"}
    for title,i in tabs {
        t:=vi_guide_tab(r,i);active:=s.vi_page==i
        color:=vi_guide_chip(t,active,contrast)
        vi_draw(title,i32(t.x)+30,i32(t.y)+8,18,color)
    }
    vi_guide_scale_draw(s,r)
    if s.vi_large {
        vi_guide_large_draw(s,r)
        vi_guide_draw_footer(r,true,ink)
        return
    }
    rows:=vi_guide_compact_rows(vi_guide_content(s))
    begin,end,pages:=vi_guide_chunk_span(rows.count,s.vi_chunk)
    for i in begin..<end {
        py:=y+VI_GUIDE_LARGE_ART_BASE+VI_GUIDE_LARGE_ART_PITCH*i32(i-begin)
        vi_draw(rows.lines[i],x+35,py,VI_GUIDE_COMPACT_SIZE,ink)
    }
    paged:=pages>1 || rows.truncated
    if paged {vi_guide_draw_pager(s,r,rows,ink)}
    vi_guide_draw_footer(r,paged,ink)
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
    keyboard:=s.game.panel==.Guide_VI && s.vi_page==0
    qa_press_key(&s,.V)
    s.game.vi_ui=true
    qa_press_key(&s,.ESCAPE)
    choice:=pause_choice_rect(pause_rect(),int(Pause_Choice.Guide))
    qa_click_screen(&s,{choice.x+choice.width*0.5,choice.y+choice.height*0.5})
    mouse:=s.game.panel==.Guide_VI && s.vi_page==0
    qa_press_key(&s,.V)
    test_require(s.game.panel==.Pause && s.pause_index==int(Pause_Choice.Guide),
        "a Vietnamese guide brought up from Pause returns exactly there")
    pad_mock=true;pad_enabled=true
    mock_button(&s,.RIGHT_FACE_DOWN)
    controller:=s.game.panel==.Guide_VI && s.vi_page==0
    pad_mock=false;pad_frame={}
    test_require(keyboard && mouse && controller,"V opens optional Vietnamese guide; Vietnamese Pause also supports mouse and controller")
    old:=s.game
    qa_press_key(&s,.RIGHT)
    test_require(s.vi_page==1 && s.game.inv==old.inv && s.game.clock==old.clock,"guide tabs read information without consuming or clock")
    qa_press_key(&s,.RIGHT)
    test_require(s.vi_page==2 && s.game.demo_mode && s.game.save_profile=="garden","save instructions do not change named Demo")
    for i in 0..<3 {
        s.vi_page=i
        lines:=vi_guide_content(&s)
        compact:=vi_guide_compact_rows(lines)
        fits:=!compact.truncated
        for n in 0..<compact.count {
            line:=compact.lines[n]
            fits=fits && vi_supported(line) && vi_width(line,VI_GUIDE_COMPACT_SIZE)<=VI_GUIDE_COMPACT_WIDTH
        }
        for line in lines {
            test_require(fits && vi_supported(line) && vi_width(line,16)<=785,"accented guide line supported and fits compact panel")
        }
    }
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.Pause && s.game.clock==old.clock,"Escape returns to Pause with frozen time")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.None,"Second Escape returns to world without saving")
    fmt.println("QA_TEST_PASS")
}

