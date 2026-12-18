package cozy_farm_runtime

import "core:testing"
import rl "vendor:raylib"

VI_GUIDE_COMPACT_SIZE :: i32(18)
VI_GUIDE_COMPACT_WIDTH :: i32(786)
VI_GUIDE_READER_FOOTER :: "Trái/phải hoặc chuột: đổi mục. V/Esc/B: đóng."
VI_GUIDE_PAGED_FOOT_Y :: 402
VI_GUIDE_PAGED_LAST_Y :: 419
VI_GUIDE_PAGE_EXTRA :: "Lên/xuống, PgUp/PgDn hoặc cuộn trong khung: lật trang. Home/End: đầu/cuối."

vi_guide_compact_rows :: proc(content:[6]string)->Vi_Guide_Rows {
    return vi_guide_flatten(content,VI_GUIDE_COMPACT_WIDTH,VI_GUIDE_COMPACT_SIZE)
}

vi_guide_reader_pages :: proc(s:^Session)->int {
    rows:=vi_guide_large_rows(s) if s.vi_large else vi_guide_compact_rows(vi_guide_content(s))
    _,_,pages:=vi_guide_chunk_span(rows.count,s.vi_chunk)
    return pages
}

vi_guide_jump_chunk :: proc(s:^Session,last:bool) {
    if s.game.panel!=.Guide_VI {return}
    pages:=vi_guide_reader_pages(s)
    if !s.vi_large && pages<=1 {return}
    s.vi_chunk=pages-1 if last else 0
}

vi_guide_page_step :: proc(up,down:bool,wheel:f32,inside:bool)->int {
    if up || down {return int(down)-int(up)}
    if inside {return int(wheel<0)-int(wheel>0)}
    return 0
}

vi_guide_reader_ink :: proc(contrast:bool)->(rl.Color,rl.Color) {
    if contrast {return SCENERY_HC_WHITE,SCENERY_HC_INK}
    return BAG_CREAM,BAG_INK
}

vi_guide_chip :: proc(r:rl.Rectangle,active,contrast:bool)->rl.Color {
    fill,ink:=BAG_SOFT,BAG_INK
    if active {fill,ink=BAG_DEEP,BAG_CREAM}
    if contrast {
        fill,ink=SCENERY_HC_WHITE,SCENERY_HC_INK
        if active {fill,ink=SCENERY_HC_INK,SCENERY_HC_WHITE}
    }
    if contrast && !active {
        art_round(r.x,r.y,r.width,r.height,0.25,ink)
        art_round(r.x+2,r.y+2,r.width-4,r.height-4,0.25,fill)
    } else {art_round(r.x,r.y,r.width,r.height,0.25,fill)}
    if active {
        x,y:=r.x+12,r.y+r.height*0.5
        art_line(x-3,y-5,x+2,y,2,ink)
        art_line(x+2,y,x-3,y+5,2,ink)
    }
    return ink
}

vi_guide_draw_footer :: proc(r:rl.Rectangle,paged:bool,ink:rl.Color) {
    x,y:=i32(r.x),i32(r.y)
    if paged {
        vi_draw(VI_GUIDE_PAGE_EXTRA,x+26,y+VI_GUIDE_PAGED_FOOT_Y,13,ink)
        vi_draw(vi_guide_large_footer(),x+26,y+VI_GUIDE_PAGED_LAST_Y,13,ink)
    } else {vi_draw(VI_GUIDE_READER_FOOTER,x+26,y+403,16,ink)}
}

// root-odin-test: vi_guide_compact_access_test
vi_guide_compact_access_test :: proc(t:^testing.T) {
    s:=Session{game=new_game()}
    s.game.day=LAST_PLAYABLE_DAY
    s.game.save_profile="abcdefghijklmnopqrstuvwx"
    fits:=true
    for chapter in 0..<3 {
        s.vi_page=chapter
        rows:=vi_guide_compact_rows(vi_guide_content(&s))
        fits=fits && rows.count>0 && !rows.truncated
        for i in 0..<rows.count {
            fits=fits && vi_supported(rows.lines[i]) && vi_width(rows.lines[i],VI_GUIDE_COMPACT_SIZE)<=VI_GUIDE_COMPACT_WIDTH
        }
    }
    text:="Lúa mì đã chín. Thu hoạch trước khi về giường. Lúa mì đã chín. Thu hoạch trước khi về giường. Lúa mì đã chín. Thu hoạch trước khi về giường."
    overflow:=vi_guide_compact_rows({text,text,text,"","",""})
    _,_,pages:=vi_guide_chunk_span(overflow.count,0)
    testing.expect(t,fits && overflow.count>6 && pages>1 && !overflow.truncated)
    panel:=rl.Rectangle{52,77,856,446}
    page_button:=vi_guide_page_button(panel,true)
    testing.expect(t,vi_supported(VI_GUIDE_PAGE_EXTRA) && vi_width(VI_GUIDE_PAGE_EXTRA,13)<=802 &&
        vi_supported(VI_GUIDE_READER_FOOTER) && vi_width(VI_GUIDE_READER_FOOTER,16)<=802 &&
        page_button.y+page_button.height<=panel.y+VI_GUIDE_PAGED_FOOT_Y+2 &&
        VI_GUIDE_PAGED_LAST_Y+vi_line_height(13)<=i32(panel.height)-2)
    testing.expect(t,vi_guide_page_step(false,false,2,true)==-1 &&
        vi_guide_page_step(false,false,-1,false)==0 &&
        vi_guide_page_step(false,true,1,true)==1 &&
        vi_guide_page_step(true,true,1,true)==0)
}
