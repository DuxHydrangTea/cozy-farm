package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

BAG_SEARCH_ART_TITLE_VI :: "TÌM TRONG TÚI"
BAG_SEARCH_ART_INTRO_VI :: "Tìm vật phẩm đang có trong túi."
BAG_SEARCH_ART_PLACEHOLDER_VI :: "Ví dụ: lúa mì hoặc egg"
BAG_SEARCH_ART_CHOOSE_VI :: "Hiện trong túi"
BAG_SEARCH_ART_EMPTY_VI :: "Không tìm thấy vật phẩm phù hợp."

bag_search_art_lens :: proc(x,y:f32,ink:rl.Color) {
    rl.DrawRing({x-2,y-2},4.5,6.3,0,360,22,ink)
    art_line(x+2,y+2,x+7,y+7,2.2,ink)
}

bag_search_art_query :: proc(r:rl.Rectangle,query:string,vi,contrast:bool) {
    paper,ink,trim:=BAG_SOFT,BAG_INK,BAG_DEEP
    if contrast {paper,ink,trim=SCENERY_HC_WHITE,SCENERY_HC_INK,SCENERY_HC_INK}
    art_round(r.x,r.y,r.width,r.height,0.18,trim)
    art_round(r.x+1.6,r.y+1.6,r.width-3.2,r.height-3.2,0.18,paper)
    bag_search_art_lens(r.x+21,r.y+r.height/2,ink)
    if len(query)==0 {
        locale_ui_text(vi,"For example: wheat or egg",BAG_SEARCH_ART_PLACEHOLDER_VI,
            i32(r.x)+40,i32(r.y)+(6 if vi else 10),16,ink)
    } else {
        label:=fmt.ctprintf("%s",query)
        size:i32=17
        max_width:=i32(r.width)-253
        for size>12 && rl.MeasureText(label,size)>max_width {size-=1}
        if rl.MeasureText(label,size)<=max_width {art_text(label,r.x+40,r.y+10,size,ink)}
    }
}

bag_search_art_row :: proc(r:rl.Rectangle,g:^Game,item:Item,focused:bool) {
    if int(item)<=0 || int(item)>=len(g.inv) {return}
    fill,ink:=BAG_SOFT,BAG_INK
    if focused {fill,ink=BAG_DEEP,BAG_CREAM}
    if g.high_contrast {
        fill,ink=SCENERY_HC_WHITE,SCENERY_HC_INK
        if focused {fill,ink=SCENERY_HC_INK,SCENERY_HC_WHITE}
    }
    art_round(r.x,r.y,r.width,r.height,0.27,fill)
    if focused {
        cy:=r.y+r.height/2
        art_line(r.x+12,cy-4,r.x+17,cy,2.1,ink)
        art_line(r.x+17,cy,r.x+12,cy+4,2.1,ink)
    }
    name:=chest_vi_item(item)
    local:=g.vi_ui && len(name)>0
    label:=item_name(item)
    width:=vi_width(name,15) if local else rl.MeasureText(label,17)
    count:=fmt.ctprintf("%d",g.inv[item])
    digits:=rl.MeasureText(count,16)
    left:=r.x+32
    shift:=item_icon_caption_offset(item,left,r.y+5,width,i32(r.width)-62-digits)
    if local {vi_draw(name,i32(left+shift),i32(r.y)+1,15,ink)}
    else {art_text(label,left+shift,r.y+5,17,ink)}
    art_text(count,r.x+r.width-16-f32(digits),r.y+6,16,ink)
}

bag_search_art_choose :: proc(r:rl.Rectangle,enabled,vi,contrast:bool) {
    fill,ink:=BAG_SOFT,BAG_DEEP
    if enabled {fill,ink=BAG_DEEP,BAG_CREAM}
    if contrast {
        fill,ink=SCENERY_HC_WHITE,SCENERY_HC_INK
        if enabled {fill,ink=SCENERY_HC_INK,SCENERY_HC_WHITE}
    }
    art_round(r.x,r.y,r.width,r.height,0.28,fill)
    cx:=r.x+r.width/2
    if vi {vi_draw(BAG_SEARCH_ART_CHOOSE_VI,i32(cx-f32(vi_width(BAG_SEARCH_ART_CHOOSE_VI,16))*0.5),i32(r.y)+6,16,ink)}
    else {art_center("Show in Bag",cx,r.y+11,18,ink)}
}

bag_search_draw :: proc(s:^Session) {
    g:=&s.game
    query:=bag_search_value(&s.bag_query)
    list:=bag_search_list(g,query)
    n:=clamp(list.count,0,len(list.items))
    focus:=clamp(s.bag_search_index,0,max(0,n-1))
    from:=bag_search_start(focus,n)
    r:=bag_search_rect()
    x,y:=i32(r.x),i32(r.y)
    paper,ink,subtle:=BAG_CREAM,BAG_INK,BAG_DEEP
    if g.high_contrast {paper,ink,subtle=SCENERY_HC_WHITE,SCENERY_HC_INK,SCENERY_HC_INK}
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,170})
    art_round(r.x,r.y,r.width,r.height,0.067,ink)
    art_round(r.x+2,r.y+2,r.width-4,r.height-4,0.067,paper)
    locale_ui_text(g.vi_ui,"FIND IN BAG",BAG_SEARCH_ART_TITLE_VI,x+26,y+(13 if g.vi_ui else 19),27,ink)
    locale_ui_text(g.vi_ui,"Find an item you have in your Bag.",BAG_SEARCH_ART_INTRO_VI,
        x+26,y+(51 if g.vi_ui else 56),16,subtle)
    back:=bag_search_back_rect(r)
    rl.DrawRectangleRounded(back,0.28,7,ink)
    rl.DrawText("X",i32(back.x)+12,i32(back.y)+7,18,paper)
    bag_search_art_query(bag_search_entry_rect(r),query,g.vi_ui,g.high_contrast)

    clear:=bag_search_clear_rect(r)
    rl.DrawRectangleRounded(clear,0.25,8,ink)
    locale_ui_text(g.vi_ui,"Clear","Xóa",i32(clear.x)+16,i32(clear.y)+(2 if g.vi_ui else 7),16,paper)
    used:=s.bag_query.count
    full:=used==len(s.bag_query.buf)
    limit_en:=fmt.ctprintf("%d/32%s",used," FULL" if full else "")
    limit_vi:=fmt.tprintf("%d/32%s",used," ĐẦY" if full else "")
    locale_ui_text(g.vi_ui,limit_en,limit_vi,x+568,y+(94 if g.vi_ui else 99),14,ink)
    end:=min(from+7,n)
    if n>0 {
        hits:=fmt.ctprintf("Items %d-%d of %d",from+1,end,n)
        hits_vi:=fmt.tprintf("Mục %d-%d / %d",from+1,end,n)
        locale_ui_text(g.vi_ui,hits,hits_vi,x+28,y+(123 if g.vi_ui else 129),13,subtle)
        locale_ui_text(g.vi_ui,"In Bag","Trong túi",x+680,y+(123 if g.vi_ui else 129),13,subtle)
        for i in from..<end {
            bag_search_art_row(bag_search_row(r,i-from),g,list.items[i],i==focus)
        }
    } else {
        empty:=bag_search_list(g,"").count==0
        if g.vi_ui {
            msg:="Túi đang trống." if empty else BAG_SEARCH_ART_EMPTY_VI
            nx:=x+(i32(r.width)-vi_width(msg,18))/2
            vi_draw(msg,nx,y+224,18,subtle)
        } else {
            art_center("Your bag is empty." if empty else "No matching items.",r.x+r.width/2,r.y+228,20,subtle)
        }
    }

    use_pad:=pad_hint_ready()
    keys,clear_hint:=bag_finder_actions(use_pad)
    menu_input_draw(keys,g.vi_ui,r.x+26,r.y+(379 if g.vi_ui else 386),465,14,subtle)
    menu_input_draw(clear_hint,g.vi_ui,r.x+26,r.y+(400 if g.vi_ui else 407),465,14,subtle)
    bag_search_art_choose(bag_search_choose_rect(r),n>0,g.vi_ui,g.high_contrast)
    first,second:=bag_finder_footer(g.vi_ui,use_pad)
    if g.vi_ui {
        vi_draw(first,x+26,y+429,14,subtle)
        vi_draw(second,x+26,y+450,14,ink)
    } else {
        art_text(fmt.ctprintf("%s",first),r.x+26,r.y+437,14,subtle)
        art_text(fmt.ctprintf("%s",second),r.x+26,r.y+458,14,ink)
    }
}

test_bag_search_layout :: proc() {
    r:=rl.Rectangle{90,60,780,480}
    query:=bag_search_entry_rect(r)
    first:=bag_search_row(r,0)
    last:=bag_search_row(r,6)
    choose:=bag_search_choose_rect(r)
    words,keys:=bag_search_help(true)
    test_require(query.y+query.height<first.y && last.y+last.height<choose.y &&
        choose.y+choose.height<r.y+429 && choose.x+choose.width<=r.x+r.width-26 &&
        vi_supported(words) && vi_width(words,14)<=728 && vi_supported(keys) && vi_width(keys,14)<=728 &&
        vi_supported(BAG_SEARCH_ART_CHOOSE_VI) && vi_width(BAG_SEARCH_ART_CHOOSE_VI,16)<=197,
        "Bag Finder query, seven real hit rows, choose button and help fit the 960x600 frame")
    bag:=rl.Rectangle{169,63,622,474}
    chip:=bag_search_chip(bag)
    page:=bag_page_caption_pos(bag)
    back:=bag_search_back_rect(r)
    test_require(page.y>chip.y+chip.height && page.y+16<bag_row(bag,1).y &&
        back.x+back.width<=r.x+r.width-26 && back.y+back.height<query.y,
        "Bag page caption clears Find and item rows; Finder close target clears the query")
}
