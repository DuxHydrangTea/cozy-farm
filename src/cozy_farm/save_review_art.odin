package cozy_farm_runtime

import rl "vendor:raylib"

Review_Icon :: enum {Session, Primary, Backup, Unavailable}

save_review_art_sheet :: proc(x,y,s:f32,ink,skin:rl.Color) {
    edge:=max(1.0,s*0.05)
    art_round(x-0.20*s,y-0.27*s,0.40*s,0.54*s,0.20,ink)
    art_round(x-0.20*s+edge,y-0.27*s+edge,0.40*s-2*edge,0.54*s-2*edge,0.18,skin)
}

save_review_art_mark :: proc(x,y,s:f32,state:Review_Icon,ink,skin:rl.Color) {
    line:=max(1.05,s*0.046)
    switch state {
    case .Session:
        save_review_art_sheet(x,y,s,ink,skin)
        art_line(x-0.128*s,y+0.013*s,x-0.057*s,y+0.013*s,line,ink)
        art_line(x-0.057*s,y+0.013*s,x-0.012*s,y-0.079*s,line,ink)
        art_line(x-0.012*s,y-0.079*s,x+0.048*s,y+0.084*s,line,ink)
        art_line(x+0.048*s,y+0.084*s,x+0.126*s,y-0.023*s,line,ink)
    case .Primary:
        save_review_art_sheet(x,y,s,ink,skin)
        art_line(x-0.098*s,y+0.018*s,x-0.027*s,y+0.090*s,line,ink)
        art_line(x-0.027*s,y+0.090*s,x+0.120*s,y-0.068*s,line,ink)
    case .Backup:
        save_review_art_sheet(x+0.071*s,y-0.057*s,s,ink,skin)
        save_review_art_sheet(x-0.051*s,y+0.066*s,s,ink,skin)
        art_line(x+0.062*s,y+0.061*s,x-0.142*s,y+0.061*s,line,ink)
        art_line(x-0.143*s,y+0.061*s,x-0.078*s,y-0.003*s,line,ink)
        art_line(x-0.143*s,y+0.061*s,x-0.078*s,y+0.124*s,line,ink)
    case .Unavailable:
        // Deliberately broken corners plus an X, not a success tick.
        for side in -1..=1 {
            if side==0 {continue}
            l,r:=x+0.226*s*f32(side),x+0.099*s*f32(side)
            for side_y in -1..=1 {
                if side_y==0 {continue}
                t,b:=y+0.253*s*f32(side_y),y+0.139*s*f32(side_y)
                art_line(l,t,r,t,line,ink)
                art_line(l,t,l,b,line,ink)
            }
        }
        art_line(x-0.106*s,y-0.107*s,x+0.106*s,y+0.107*s,line,ink)
        art_line(x-0.106*s,y+0.107*s,x+0.106*s,y-0.107*s,line,ink)
    }
}

// Centered within a size-square. Text/status descriptions belong to the panel.
save_review_badge :: proc(x,y,size:f32,state:Review_Icon,contrast:=false) {
    if !(size>=12 && size<=512) {return}
    ink,skin:=art_deep,art_cream
    switch state {
    case .Session: skin={205,221,193,255}
    case .Primary: skin={224,216,169,255}
    case .Backup: skin={190,214,217,255}
    case .Unavailable: skin={229,196,188,255}
    }
    if contrast {ink,skin=SCENERY_HC_INK,SCENERY_HC_WHITE}
    half:=size/2
    edge:=max(1.1,size*0.049)
    art_round(x-half,y-half,size,size,0.38,ink)
    art_round(x-half+edge,y-half+edge,size-2*edge,size-2*edge,0.35,skin)
    save_review_art_mark(x,y,size,state,ink,skin)
}

