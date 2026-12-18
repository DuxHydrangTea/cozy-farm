package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

VI_GUIDE_LARGE_ART_BASE :: 145
VI_GUIDE_LARGE_ART_PITCH :: 38
VI_GUIDE_LARGE_ART_BLANK :: "Mục này chưa có nội dung."
VI_GUIDE_LARGE_ART_TRUNCATED :: "Không thể hiển thị hết nội dung."

vi_guide_large_art_button :: proc(r:rl.Rectangle,right,enabled,contrast:bool) {
    fill,ink:=BAG_SOFT,BAG_DEEP
    if enabled {fill,ink=BAG_DEEP,BAG_CREAM}
    if contrast {
        fill,ink=SCENERY_HC_WHITE,SCENERY_HC_INK
        if enabled {fill,ink=SCENERY_HC_INK,SCENERY_HC_WHITE}
    }
    if contrast && !enabled {
        art_round(r.x,r.y,r.width,r.height,0.29,ink)
        art_round(r.x+1.5,r.y+1.5,r.width-3,r.height-3,0.29,fill)
    } else {
        art_round(r.x,r.y,r.width,r.height,0.29,fill)
    }
    x,y:=r.x+r.width*0.5,r.y+r.height*0.5
    d:=f32(1) if right else -1
    art_line(x-3*d,y-4.5,x+3*d,y,2.2,ink)
    art_line(x+3*d,y,x-3*d,y+4.5,2.2,ink)
}

// Alternate body only. The parent panel owns the title, tabs, footer and input.
vi_guide_large_draw :: proc(s:^Session,r:rl.Rectangle) {
    rows:=vi_guide_large_rows(s)
    count:=clamp(rows.count,0,len(rows.lines))
    begin,end,_:=vi_guide_chunk_span(count,s.vi_chunk)
    _,ink:=vi_guide_reader_ink(s.game.high_contrast)
    x,y:=i32(r.x)+35,i32(r.y)
    if count==0 {
        vi_draw(VI_GUIDE_LARGE_ART_BLANK,x,y+VI_GUIDE_LARGE_ART_BASE,VI_GUIDE_LARGE_SIZE,ink)
    } else {
        for i in begin..<end {
            py:=y+VI_GUIDE_LARGE_ART_BASE+i32(i-begin)*VI_GUIDE_LARGE_ART_PITCH
            // Empty rows from explicit line breaks still occupy a physical slot.
            vi_draw(rows.lines[i],x,py,VI_GUIDE_LARGE_SIZE,ink)
        }
    }

    vi_guide_draw_pager(s,r,rows,ink)
}

vi_guide_draw_pager :: proc(s:^Session,r:rl.Rectangle,rows:Vi_Guide_Rows,ink:rl.Color) {
    _,_,pages:=vi_guide_chunk_span(rows.count,s.vi_chunk)
    page:=clamp(s.vi_chunk,0,pages-1)
    x:=i32(r.x)+35
    status:="Không có trang"
    if rows.count>0 {status=fmt.tprintf("Trang %d / %d",page+1,pages)}
    left:=vi_guide_page_button(r,false)
    right:=vi_guide_page_button(r,true)
    count_x:=i32(r.x)+607-vi_width(status,14)/2
    vi_draw(status,count_x,i32(left.y)+3,14,ink)
    vi_guide_large_art_button(left,false,page>0,s.game.high_contrast)
    vi_guide_large_art_button(right,true,page+1<pages,s.game.high_contrast)
    if rows.truncated {vi_draw(VI_GUIDE_LARGE_ART_TRUNCATED,x,i32(left.y)+3,14,ink)}
}

test_vi_guide_large_art :: proc() {
    r:=rl.Rectangle{52,77,856,446}
    a,b:=vi_guide_page_button(r,false),vi_guide_page_button(r,true)
    last:=r.y+f32(VI_GUIDE_LARGE_ART_BASE+(VI_GUIDE_CHUNK_ROWS-1)*VI_GUIDE_LARGE_ART_PITCH+
        vi_line_height(VI_GUIDE_LARGE_SIZE))
    test_require(35+VI_GUIDE_LARGE_WIDTH<=i32(r.width)-35 &&
        vi_line_height(VI_GUIDE_LARGE_SIZE)<=VI_GUIDE_LARGE_ART_PITCH && last<a.y &&
        a.x+a.width<b.x && b.x+b.width<r.x+r.width && b.y+b.height<r.y+419 &&
        vi_width("Trang 8 / 8",14)<=142 && vi_supported("Không có trang") &&
        vi_supported(VI_GUIDE_LARGE_ART_BLANK) && vi_supported(VI_GUIDE_LARGE_ART_TRUNCATED),
        "21px Vietnamese guide keeps six wrapped rows, page controls and footer separate at 960x600")

    s:=Session{game=new_game()}
    fits:=true
    for topic in 0..<3 {
        s.vi_page=topic
        rows:=vi_guide_large_rows(&s)
        fits=fits && rows.count>0 && !rows.truncated
        for i in 0..<min(rows.count,len(rows.lines)) {
            fits=fits && vi_supported(rows.lines[i]) && vi_width(rows.lines[i],VI_GUIDE_LARGE_SIZE)<=VI_GUIDE_LARGE_WIDTH
        }
    }
    test_require(fits,"all three real guide topics fit 21px wrapped rows without clipping")
}
