package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

market_outlook_fit_text :: proc(label:cstring, cx,y,width:f32, normal:i32, ink:rl.Color) {
    size:=normal
    for size>12 && f32(rl.MeasureText(label,size))>width { size-=1 }
    if f32(rl.MeasureText(label,size))<=width { art_center(label,cx,y,size,ink) }
    else { art_center("-",cx,y,12,ink) }
}

market_outlook_vi_fit_text :: proc(label, fallback:string, cx,y,width:f32, normal:i32, ink:rl.Color) {
    size:=normal
    for size>12 && f32(vi_width(label,size))>width {size-=1}
    text:=label
    if f32(vi_width(text,size))>width {text=fallback}
    if f32(vi_width(text,size))>width {text="-"}
    vi_draw(text,i32(cx-f32(vi_width(text,size))*0.5),i32(y),size,ink)
}
market_outlook_best_mark :: proc(cx,y:f32, ink:rl.Color,vi:=false) {
    mark:=cx-18
    art_line(mark-4,y+7,mark,y+3,1.7,ink)
    art_line(mark,y+3,mark+4,y+7,1.7,ink)
    art_line(mark+4,y+7,mark,y+11,1.7,ink)
    art_line(mark,y+11,mark-4,y+7,1.7,ink)
    if vi {market_outlook_vi_fit_text("NHẤT","NHẤT",cx+7,y-4,37,12,ink)}
    else {art_center("BEST",cx+5,y,13,ink)}
}

// Up to seven equally wide cards with one zero-based gold/unit scale.
// Every best quote gets a diamond and text; the first also gets the selected card style.
market_outlook_plot :: proc(r:rl.Rectangle, v:^Market_Outlook_View, contrast:=false,vi:=false) {
    if v==nil || v.count<=0 || v.count>len(v.days) ||
       !draw_view_finite(r.x) || !draw_view_finite(r.y) ||
       !draw_view_finite(r.width) || !draw_view_finite(r.height) ||
       r.width<400 || r.height<116 { return }

    top:=r.y+3
    bottom:=r.y+r.height-3
    baseline:=bottom-29
    bar_top:=top+60
    gap:f32=7
    card_w:=min(143,(r.width-gap*f32(v.count-1))/f32(v.count))
    cards_x:=r.x+(r.width-card_w*f32(v.count)-gap*f32(v.count-1))*0.5
    max_price:=0
    best:=-1
    for i in 0..<v.count {
        entry:=v.days[i]
        if entry.day>0 && entry.unit>max_price {
            max_price=entry.unit
            best=i
        }
    }

    for i in 0..<v.count {
        entry:=v.days[i]
        if entry.day<=0 || entry.unit<0 { continue }
        x:=cards_x+f32(i)*(card_w+gap)
        cx:=x+card_w*0.5
        chosen:=i==best
        fill:=art_deep if chosen else BAG_SOFT
        ink:=art_cream if chosen else art_ink
        accent:=art_gold if chosen else art_deep
        track:=rl.Fade(ink,0.14)
        if contrast {
            fill=SCENERY_HC_INK if chosen else SCENERY_HC_WHITE
            ink=SCENERY_HC_WHITE if chosen else SCENERY_HC_INK
            accent=ink
            track=rl.Fade(ink,0.18)
        }
        if contrast {
            art_round(x,top,card_w,bottom-top,0.14,SCENERY_HC_INK)
            art_round(x+2,top+2,card_w-4,bottom-top-4,0.14,SCENERY_HC_WHITE)
            if chosen { art_round(x+5,top+5,card_w-10,bottom-top-10,0.14,SCENERY_HC_INK) }
        } else {
            art_round(x,top,card_w,bottom-top,0.14,fill)
        }
        if vi {
            date:=fmt.tprintf("Ngày %d",entry.day)
            if i==0 {date="HÔM NAY"}
            market_outlook_vi_fit_text(date,fmt.tprintf("%d",entry.day),cx,top+7,card_w-12,14,ink)
            market_outlook_vi_fit_text(fmt.tprintf("%d vàng",entry.unit),fmt.tprintf("%d",entry.unit),cx,top+27,card_w-12,19,ink)
        } else {
            date:=fmt.ctprintf("DAY %d",entry.day)
            if i==0 {date="TODAY"}
            market_outlook_fit_text(date,cx,top+11,card_w-12,14,ink)
            market_outlook_fit_text(fmt.ctprintf("%d g",entry.unit),cx,top+31,card_w-12,22,ink)
        }

        bar_w:=min(card_w-18,34)
        art_round(cx-bar_w/2,bar_top,bar_w,baseline-bar_top,0.30,track)
        if entry.unit>0 && max_price>0 {
            bar_h:=max(2,(baseline-bar_top)*(f32(entry.unit)/f32(max_price)))
            art_round(cx-bar_w/2,baseline-bar_h,bar_w,bar_h,0.22,accent)
        }
        art_line(cx-bar_w/2-4,baseline,cx+bar_w/2+4,baseline,1.5,ink)
        if market_lot_best_quote(entry.unit,max_price) {
            market_outlook_best_mark(cx,bottom-21,ink,vi)
        } else if entry.peak {
            if vi {market_outlook_vi_fit_text("ĐÚNG MÙA","MÙA",cx,bottom-24,card_w-12,12,ink)}
            else {market_outlook_fit_text("SEASON",cx,bottom-21,card_w-10,13,ink)}
        }
    }
}
