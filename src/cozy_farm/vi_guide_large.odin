package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

VI_GUIDE_LARGE_SIZE :: i32(21)
VI_GUIDE_LARGE_WIDTH :: i32(690)

// Use the same physical rows for input, drawing and verification.
vi_guide_large_rows :: proc(s:^Session)->Vi_Guide_Rows {
    return vi_guide_flatten(vi_guide_content(s),VI_GUIDE_LARGE_WIDTH,VI_GUIDE_LARGE_SIZE)
}

vi_guide_large_fixture_game :: proc()->Game {
    g:=new_game()
    g.demo_mode=true;g.save_profile="garden";g.level=2;g.day=11;g.clock=290
    return g
}
vi_guide_scale_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+r.width-247,r.y+29,179,36}
}
vi_guide_page_button :: proc(r:rl.Rectangle,right:bool)->rl.Rectangle {
    return {r.x+(759 if right else 690),r.y+375,55,28}
}
vi_guide_scale_toggle :: proc(s:^Session) {
    if s.game.panel!=.Guide_VI {return}
    s.vi_large=!s.vi_large
    s.vi_chunk=0
}
vi_guide_set_tab :: proc(s:^Session,tab:int) {
    if s.game.panel!=.Guide_VI {return}
    tab1:=clamp(tab,0,2)
    if tab1!=s.vi_page {s.vi_page=tab1;s.vi_chunk=0}
}
vi_guide_move_chunk :: proc(s:^Session,delta:int) {
    if s.game.panel!=.Guide_VI {return}
    pages:=vi_guide_reader_pages(s)
    if !s.vi_large && pages<=1 {return}
    s.vi_chunk=clamp(clamp(s.vi_chunk,0,pages-1)+clamp(delta,-1,1),0,pages-1)
}
vi_guide_scale_text_size :: proc(label:string,limit:i32)->i32 {
    size:=i32(14)
    for size>11 && vi_width(label,size)>limit {size-=1}
    return size
}

vi_guide_scale_draw :: proc(s:^Session,r:rl.Rectangle) {
    b:=vi_guide_scale_rect(r)
    color:=vi_guide_chip(b,s.vi_large,s.game.high_contrast)
    label:=vi_guide_scale_label(s.vi_large)
    size:=vi_guide_scale_text_size(label,i32(b.width)-35)
    vi_draw(label,i32(b.x)+26,i32(b.y)+7,size,color)
}

test_read_panel_vi_layout :: proc() {
    r:=rl.Rectangle{52,77,856,446} // Existing Guide on a 960x600 surface.
    scale:=vi_guide_scale_rect(r)
    close:=read_panel_close_rect(r)
    on,off:=vi_guide_scale_label(true),vi_guide_scale_label(false)
    limit:=i32(scale.width)-35
    title_end:=r.x+26+f32(vi_width("HƯỚNG DẪN TIẾNG VIỆT",28))
    test_require(scale.x+scale.width+10<=close.x && title_end+10<=scale.x &&
        scale.y+scale.height<=vi_guide_tab(r,0).y &&
        vi_width(on,vi_guide_scale_text_size(on,limit))<=limit &&
        vi_width(off,vi_guide_scale_text_size(off,limit))<=limit,
        "read-panel/vi-guide large-text toggle and label clear both title and X")
}
test_vi_guide_large_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=vi_guide_large_fixture_game()
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.V)
    test_require(s.game.panel==.Guide_VI && !s.vi_large,"guide keeps original text size by default")
    qa_press_key(&s,.TAB)
    test_require(s.vi_large && s.vi_chunk==0 && s.vi_page==0,"Tab enlarges current guide, starting first page")
    rows:=vi_guide_large_rows(&s)
    _,_,pages:=vi_guide_chunk_span(rows.count,0)
    qa_press_key(&s,.PAGE_DOWN)
    test_require(pages==2 && s.vi_chunk==1 && !rows.truncated,"large guide moves to next page only when valid")
    qa_press_key(&s,.DOWN)
    bounded:=s.vi_chunk==1
    qa_press_key(&s,.HOME)
    first:=s.vi_chunk==0
    qa_press_key(&s,.END)
    last:=s.vi_chunk==1
    qa_press_key(&s,.PAGE_UP)
    back:=s.vi_chunk==0
    qa_press_key(&s,.END)
    test_require(bounded && first && last && back,"large guide stops at its last page; Home, End and Page Up stay in the chapter")
    prev:=vi_guide_page_button(vi_guide_rect(),false)
    qa_click_screen(&s,{prev.x+prev.width*0.5,prev.y+prev.height*0.5})
    test_require(s.vi_chunk==0,"large guide returns to its first page")
    qa_press_key(&s,.RIGHT)
    test_require(s.vi_page==1 && s.vi_chunk==0 && s.vi_large,"changing chapter resets page and retains text size")
    qa_press_key(&s,.TAB)
    test_require(!s.vi_large && s.vi_page==1,"shrinking preserves the chosen chapter")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.None && s.game.inv==g.inv && profile_entry_status(SAVE_FILE,false)==.Missing,"reading never writes a farm or changes inventory")
    fmt.println("QA_TEST_PASS")
}
capture_vi_guide_large :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=vi_guide_large_fixture_game()
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3,vi_large=true}
    s.game.panel=.Guide_VI
    rows:=vi_guide_large_rows(&s)
    _,_,pages:=vi_guide_chunk_span(rows.count,0)
    if rows.truncated || pages!=2 {panic("large guide capture requires two untruncated pages")}
    fmt.printf("QA_VI_GUIDE_WIDTH=%d QA_VI_GUIDE_PAGES=%d QA_VI_GUIDE_ROWS=%d\n",VI_GUIDE_LARGE_WIDTH,pages,rows.count)
    qa_render_panel(&s,"qa-vi-large-first.png")
    vi_guide_move_chunk(&s,1)
    if s.vi_chunk!=1 {panic("large guide capture did not advance")}
    qa_render_panel(&s,"qa-vi-large-next.png")
    vi_guide_set_tab(&s,2)
    qa_render_panel(&s,"qa-vi-large-save.png")
}

test_vi_guide_large_pure :: proc() {
    test_vi_wrap()
    test_vi_guide_pagination()
    test_vi_guide_large_art()
    test_vi_guide_large_copy()
    test_vi_guide_large_transient()
    g:=vi_guide_large_fixture_game()
    s:=Session{game=g,vi_large=true}
    s.game.panel=.Guide_VI
    rows:=vi_guide_large_rows(&s)
    _,_,pages:=vi_guide_chunk_span(rows.count,0)
    test_require(!rows.truncated && pages==2,"actual large-guide capture fixture has two physical pages without truncation")
    fmt.println("QA_TEST_PASS")
}