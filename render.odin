package cozy_farm

import "core:math"
import "core:fmt"
import rl "vendor:raylib"

// Geometry-only artwork: a small family of shapes, reused by all map features.
art_cream :: rl.Color{244, 235, 211, 255}
art_ink   :: rl.Color{59, 47, 42, 255}
art_deep  :: rl.Color{43, 58, 46, 255}
art_gold  :: rl.Color{232, 163, 61, 255}
art_clay  :: rl.Color{196, 87, 75, 255}
art_leaf  :: rl.Color{123, 160, 91, 255}
art_grass :: rl.Color{159, 180, 111, 255}
art_path  :: rl.Color{205, 173, 123, 255}
art_dark_path :: rl.Color{177, 146, 100, 255}
art_umber :: rl.Color{126, 91, 64, 255}
art_fog   :: rl.Color{51, 64, 86, 255}

art_rect :: proc(x, y, w, h: f32, fill: rl.Color) {
    rl.DrawRectangleRec({x, y, w, h}, fill)
}

art_round :: proc(x, y, w, h, roundness: f32, fill: rl.Color) {
    rl.DrawRectangleRounded({x, y, w, h}, roundness, 6, fill)
}

art_dot :: proc(x, y, radius: f32, fill: rl.Color) {
    rl.DrawCircle(i32(x), i32(y), radius, fill)
}

art_line :: proc(x1, y1, x2, y2, thickness: f32, fill: rl.Color) {
    rl.DrawLineEx({x1, y1}, {x2, y2}, thickness, fill)
}

art_shadow :: proc(x, y, radius: f32) {
    rl.DrawCircleGradient(i32(x), i32(y), radius, rl.Fade(art_deep, 0.24), rl.Fade(art_deep, 0))
}

art_text :: proc(label: cstring, x, y: f32, size: i32, fill: rl.Color) {
    rl.DrawText(label, i32(x), i32(y), size, fill)
}

art_center :: proc(label: cstring, x, y: f32, size: i32, fill: rl.Color) {
    art_text(label, x-f32(rl.MeasureText(label, size))/2, y, size, fill)
}

art_noise :: proc(value: int) -> f32 {
    u := u32(value) * 747796405 + 2891336453
    m := ((u >> ((u >> 28)+4)) ~ u) * 277803737
    return f32(((m >> 22) ~ m) & 4095) / 4095
}

art_tuft :: proc(x, y: f32, fill: rl.Color) {
    art_line(x, y+5, x-4, y, 1.3, fill)
    art_line(x, y+5, x+1, y-3, 1.3, fill)
    art_line(x, y+5, x+5, y, 1.3, fill)
}

art_lawn :: proc(w, h: i32, local_seed: int, t: f32) {
    rl.DrawRectangleGradientV(0, 0, w, h, {180, 194, 128, 255}, art_grass)
    for index in 0..<64 {
        x := art_noise(index+local_seed)*f32(w)
        y := art_noise(index+local_seed+244)*f32(h)
        radius := 28 + art_noise(index+314)*62
        tint := rl.Fade(art_leaf, 0.12)
        if index % 3 == 0 { tint = rl.Fade(art_cream, 0.15) }
        art_round(x-radius, y-radius*0.28, radius*2, radius*0.56, 1, tint)
    }
    for index in 0..<330 {
        x := 14 + art_noise(index+local_seed+376)*f32(w-28)
        y := 14 + art_noise(index+local_seed+833)*f32(h-28)
        if index%9 == 0 {
            accent := art_gold
            if index%2 == 0 { accent = art_cream }
            art_dot(x, y, 2.2, accent)
            art_dot(x+5, y+3, 1.4, accent)
        } else {
            art_tuft(x, y, rl.Fade(art_leaf, 0.68))
        }
    }
}

art_track :: proc(x, y, w, h: f32) {
    if w <= 0 || h <= 0 { return }
    art_round(x-2, y-2, w+4, h+4, 0.65, rl.Fade(art_dark_path, 0.64))
    art_round(x, y, w, h, 0.65, art_path)
    for index in 0..<int((w+h)/30) {
        u := art_noise(index+230)
        v := art_noise(index+930)
        art_line(x+10+u*max(w-20, 0), y+8+v*max(h-16, 0), x+13+u*max(w-20,0), y+9+v*max(h-16,0), 1.2, rl.Fade(art_cream, 0.5))
    }
}

art_tree :: proc(x, y, scale: f32, hue: rl.Color) {
    art_shadow(x, y+12*scale, 40*scale)
    art_round(x-5*scale, y-19*scale, 10*scale, 33*scale, 0.4, art_umber)
    art_dot(x+2*scale, y-32*scale, 24*scale, art_leaf)
    art_dot(x-17*scale, y-39*scale, 24*scale, art_leaf)
    art_dot(x+16*scale, y-45*scale, 25*scale, art_leaf)
    art_dot(x-2*scale, y-59*scale, 23*scale, hue)
    art_dot(x-16*scale, y-44*scale, 18*scale, hue)
    art_dot(x+14*scale, y-44*scale, 20*scale, hue)
    art_dot(x-8*scale, y-61*scale, 12*scale, rl.Fade(art_cream, 0.22))
    art_dot(x+16*scale, y-52*scale, 2.2*scale, rl.Fade(art_cream, 0.65))
    art_dot(x+22*scale, y-47*scale, 1.6*scale, rl.Fade(art_cream, 0.65))
}

art_fence :: proc(x1, y1, x2, y2: f32) {
    art_line(x1, y1-13, x2, y2-13, 4, art_umber)
    art_line(x1, y1-5, x2, y2-5, 4, art_umber)
    art_line(x1, y1-14, x2, y2-14, 1, art_path)
    dx, dy := x2-x1, y2-y1
    posts := max(1, int(math.sqrt(dx*dx+dy*dy)/29))
    for i in 0..=posts {
        t := f32(i)/f32(posts)
        x, y := x1+dx*t, y1+dy*t
        art_round(x-3, y-18, 6, 19, 0.33, art_umber)
        art_round(x-2, y-17, 2, 16, 0.2, art_path)
    }
}

art_label :: proc(label: cstring, x, y: f32, contrast:=false) {
    if contrast {
        w:=f32(rl.MeasureText(label,17))+19
        scenery_hc_card(x-w/2,y,w,25,0.35)
        art_center(label,x,y+4,17,SCENERY_HC_WHITE)
        return
    }
    w := f32(rl.MeasureText(label, 15))+18
    art_round(x-w/2, y, w, 23, 0.45, rl.Fade(art_deep, 0.92))
    art_center(label, x, y+4, 15, art_cream)
}

art_gate :: proc(x, y: f32, label: cstring, direction: f32, contrast:=false) {
    banner := art_clay if direction>0 else art_leaf
    art_shadow(x,y,43)
    art_round(x-52,y-8,104,37,0.55,art_dark_path)
    art_round(x-49,y-6,98,33,0.55,art_path)
    for row in 0..<3 {
        xoff := 6*f32(row%2)
        for col in 0..<6 {
            px := x-43+f32(col)*15+xoff
            art_round(px,y-3+f32(row)*9,12,6,0.26,rl.Fade(art_cream,0.36))
        }
    }
    for side in -1..=1 {
        if side==0 { continue }
        px := x+f32(side)*34
        art_round(px-6,y-44,12,48,0.21,art_umber)
        art_rect(px-3,y-42,2,40,art_path)
        art_round(px-8,y-46,16,6,0.34,art_ink)
        art_rect(px-5,y-36,10,19,banner)
        rl.DrawTriangle({px-5,y-17},{px,y-22},{px+5,y-17},art_umber)
        art_dot(px,y-28,2.6,art_cream)
    }
    art_round(x-44,y-52,88,12,0.33,art_umber)
    art_round(x-42,y-53,84,4,0.51,art_gold)
    art_label(label,x,y-80,contrast)
    art_round(x-16,y+2,32,17,0.64,art_deep)
    art_line(x-9,y+10,x+9,y+10,2,art_cream)
    art_line(x+4*direction,y+5,x+9*direction,y+10,2,art_cream)
    art_line(x+4*direction,y+15,x+9*direction,y+10,2,art_cream)
}

art_mill :: proc(x, y: f32, roof: rl.Color, label: cstring, contrast:=false) {
    art_shadow(x, y-9, 57)
    art_round(x-40, y-59, 80, 51, 0.08, {227, 207, 164, 255})
    art_rect(x-40, y-30, 80, 4, art_path)
    // Raylib triangles use a counter-clockwise winding.
    rl.DrawTriangle({x-48,y-57}, {x+48,y-57}, {x,y-92}, roof)
    art_round(x-47, y-60, 94, 7, 0.55, roof)
    art_line(x-39,y-62,x,y-86,2,rl.Fade(art_cream,0.42))
    art_round(x-9, y-38, 19, 30, 0.21, art_umber)
    art_dot(x+4, y-21, 1.5, art_gold)
    shifts := [2]f32{-25,25}
    for shift in shifts {
        art_round(x+shift-7,y-43,14,14,0.15,art_umber)
        art_rect(x+shift-5,y-41,10,10,art_gold)
        art_rect(x+shift-1,y-41,2,10,art_umber)
    }
    if label != nil { art_label(label,x,y+5,contrast) }
}

art_stall :: proc(x, y: f32, accent: rl.Color, label: cstring, contrast:=false) {
    art_shadow(x, y-14, 52)
    art_rect(x-37,y-50,5,50,art_umber)
    art_rect(x+32,y-50,5,50,art_umber)
    art_round(x-41,y-57,82,21,0.25,accent)
    for stripe in 0..<4 {
        art_rect(x-38+f32(stripe)*20,y-55,8,19,rl.Fade(art_cream,0.64))
    }
    art_round(x-37,y-20,74,17,0.16,art_umber)
    art_round(x-40,y-23,80,6,0.35,art_path)
    for j in 0..<3 { art_dot(x-24+f32(j)*9,y-25,4,art_gold) }
    art_label(label,x,y-83,contrast)
}

art_pond :: proc(x, y, t: f32) {
    art_round(x-67,y-34,134,68,0.85,art_dark_path)
    art_round(x-61,y-29,122,58,0.85,{113,155,145,255})
    art_round(x-53,y-23,106,46,0.85,{132,170,151,255})
    for i in 0..<5 {
        px := x-36+f32(i)*17
        py := y+5+math.sin(t*1.3+f32(i)*1.8)*10
        art_line(px,py,px+11,py,1.3,rl.Fade(art_cream,0.46))
    }
    art_dot(x+38,y-10,6,art_leaf)
    art_dot(x+40,y-11,2,art_cream)
}

art_plot :: proc(x, y, size, growth: f32, planted, ready, fertilizer: bool, leaf, fruit: rl.Color, crop: Crop, contrast:=false) {
    art_round(x-size/2,y-size/2+3,size,size,0.18,art_umber)
    art_round(x-size/2,y-size/2,size,size,0.22,{163,113,77,255})
    for row in -1..=1 {
        art_line(x-size*0.34,y+f32(row)*size*0.22,x+size*0.34,y+f32(row)*size*0.22,1,rl.Fade(art_ink,0.22))
    }
    if fertilizer {
        if contrast {scenery_hc_ready(x+size/2-7,y+size/2-7,false)}
        else {art_dot(x+size/2-6,y+size/2-6,2.5,art_gold)}
    }
    if !planted { return }
    if ready && contrast {scenery_hc_ready(x+size/2-8,y-size/2+8,true)}
    if ready && !contrast {
        dx, dy := x+size/2-8, y-size/2+8
        art_dot(dx,dy,4.6,art_deep)
        art_line(dx-2.4,dy,dx+2.4,dy,1.6,art_cream)
        art_line(dx,dy-2.4,dx,dy+2.4,1.6,art_cream)
    }
    for i in 0..<3 {
        px := x+f32(i-1)*size*0.23
        py := y+4+f32(i%2)*size*0.12
        stem := 3+7*clamp(growth,0,1)
        art_line(px,py,px,py-stem,1.6,art_deep)
        art_dot(px-2.6,py-stem+2,2.0+growth*2,leaf)
        art_dot(px+2.7,py-stem+1,1.8+growth*2,leaf)
        if ready { art_crop_fruit(px,py-stem-1,fruit,crop) }
    }
}

art_crop_fruit :: proc(x,y: f32, fill: rl.Color, crop: Crop) {
    #partial switch crop {
    case .Snow_Turnip:
        art_dot(x,y+1,3.8,art_cream)
        art_dot(x,y+1,2.2,{213,196,144,255})
        art_line(x,y+4,x+1,y+6,1.1,art_cream)
    case .Sunflower:
        for i in 0..<5 {
            angle := 1.256637*f32(i)
            art_dot(x+math.cos(angle)*3,y+math.sin(angle)*3,2.5,art_gold)
        }
        art_dot(x,y,2.3,art_ink)
    case .Moon_Plum:
        art_dot(x-1.8,y+0.4,3.3,fill)
        art_dot(x+1.8,y-0.1,3.3,fill)
        art_dot(x+2.5,y-1.1,1.3,art_cream)
    case:
        art_dot(x,y,3.3,fill)
        art_dot(x-1,y-1,1.2,rl.Fade(art_cream,0.88))
    }
}

art_player_avatar :: proc(g: ^Game, elapsed: f32) {
    x, y := g.player.x, g.player.y
    phase: f32
    if g.is_walking { phase = math.sin(elapsed*13) }
    bob := abs(phase)*1.5
    art_shadow(x,y+1,16)
    side: f32
    if g.avatar_dir == .West { side=-1 }
    if g.avatar_dir == .East { side=1 }
    a, b := 2*phase, -2*phase
    art_round(x-7-side*a,y-9+a,5,10,0.37,art_ink)
    art_round(x+2+side*a,y-9+b,5,10,0.37,art_ink)
    art_round(x-10,y-22-bob,20,16,0.44,art_umber)
    art_round(x-9,y-21-bob,18,14,0.44,art_clay)
    if side==0 {
        art_round(x-12,y-19-bob,4,9,0.52,art_clay)
        art_round(x+8,y-19-bob,4,9,0.52,art_clay)
    } else {
        art_round(x-4-side*3,y-17+phase*2-bob,8,7,0.54,art_clay)
    }
    head := x+side*2
    face := rl.Color{220,166,114,255}
    if g.avatar_dir == .North { face=art_umber }
    art_dot(head,y-25-bob,8,face)
    switch g.avatar_dir {
    case .South:
        art_dot(head-2.8,y-23.5-bob,1.25,art_ink)
        art_dot(head+2.8,y-23.5-bob,1.25,art_ink)
        art_rect(x-4,y-17-bob,8,2,art_cream)
    case .North:
        art_round(x-4,y-19-bob,8,8,0.36,art_cream)
        art_line(x-1,y-19-bob,x+1,y-15-bob,1.4,art_umber)
    case .West,.East:
        art_dot(head+side*3,y-23.5-bob,1.25,art_ink)
        art_dot(head+side*6,y-21.5-bob,1.6,face)
    }
    art_round(head-13+2*side,y-32-bob,26,5.5,0.69,art_umber)
    art_round(head-8,y-39-bob,16,10,0.51,art_gold)
    art_round(head-8,y-32-bob,16,2,0.33,art_umber)
}

art_animal :: proc(x, y, anim: f32, kind: int, ready: bool) {
    art_shadow(x,y+3,15)
    p := y-1.5*math.sin(anim)
    if kind == 2 || kind == 3 {
        body : rl.Color = {225, 208, 176, 255}
        if kind == 3 { body = art_cream }
        art_rect(x-9,p-5,3,7,art_umber)
        art_rect(x+6,p-5,3,7,art_umber)
        art_round(x-12,p-18,24,16,0.8,body)
        art_dot(x+10,p-12,6,art_umber)
        art_dot(x+12,p-13,1.3,art_ink)
        if kind == 2 { art_dot(x-4,p-11,4,art_umber) }
        if kind == 3 { art_dot(x-7,p-15,5,art_cream); art_dot(x+1,p-16,5,art_cream) }
    } else {
        art_dot(x-3,p-10,8,art_cream)
        art_dot(x+5,p-15,6,art_cream)
        art_line(x+9,p-14,x+13,p-13,2.4,art_gold)
        art_dot(x+6,p-16,1,art_ink)
        art_circle_color := art_clay
        if kind == 1 { art_circle_color = art_leaf }
        art_dot(x+3,p-20,2.2,art_circle_color)
    }
    if ready {
        art_dot(x,p-28,4.2,art_deep)
        art_dot(x,p-28,2.6,art_gold)
    }
}

art_air :: proc(w, h: f32, t: f32, seed: int,view:Draw_View={}) {
    for i in 0..<36 {
        x := art_noise(i+seed)*w + math.sin(t*(0.25+art_noise(i+461))*0.4+f32(i))*22
        y := art_noise(i+seed+900)*h + math.cos(t*0.31+f32(i))*11
        if !draw_view_hits(view,x-4,y-4,x+4,y+4) {continue}
        alpha := 0.26+0.21*math.sin(t*1.5+f32(i))
        art_dot(x,y,1.3+art_noise(i+853)*1.1,rl.Fade(art_cream,alpha))
    }
}

// Perimeter details stay outside interaction lanes; the hub path links both row sets.
art_edges :: proc(town: bool, season_index: int) {
    colors := [4]rl.Color{{146,167,88,255},{131,159,78,255},{183,153,77,255},{142,161,114,255}}
    leaf := colors[clamp(season_index,0,3)]
    for col in 0..<15 {
        x := 46+f32(col)*108
        a := 0.72+art_noise(col+224)*0.35
        art_tree(x,44+art_noise(col+431)*28,a,leaf)
        art_tree(x,997-art_noise(col+622)*22,0.84+a*0.2,leaf)
    }
    for row in 0..<7 {
        y := 130+f32(row)*122
        if row == 3 || row == 4 { continue }
        art_tree(40+art_noise(row+451)*31,y,0.88,leaf)
        art_tree(WORLD_W-40-art_noise(row+480)*31,y,0.9,leaf)
    }
    // Low shrubs at the edge give the scene a readable frame without occluding play.
    for i in 0..<31 {
        x := 105+art_noise(i+802)*(WORLD_W-210)
        y := 90+art_noise(i+652)*33
        if i%2 != 0 { y = WORLD_H-y }
        art_round(x-12,y-5,24,10,0.85,art_leaf)
        art_dot(x-3,y-4,3,leaf)
        if town { art_dot(x+4,y-3,2.3,art_gold) }
    }
}

art_farm_paths :: proc() {
    art_track(127, 363, 1380, 53)
    art_track(211, 296, 78, 107)
    art_track(1359, 378, 106, 231)
    art_track(267, 394, 52, 420)
    art_track(289, 744, 1090, 59)
    art_track(930, 409, 48, 346)
    art_track(1369, 478, 139, 65)
    for raw in 1..=4 {
        p := pen_pos(Beast(raw))
        art_track(p.x-16,p.y+28,32,202)
    }
}

art_locked :: proc(x, y: f32) {
    art_dot(x,y,9.5,art_deep)
    art_round(x-4,y-2,8,6,0.45,art_gold)
    art_line(x-2,y-1,x-2,y-6,1.3,art_gold)
    art_line(x-2,y-6,x+2,y-6,1.3,art_gold)
    art_line(x+2,y-6,x+2,y-1,1.3,art_gold)
}

art_pen :: proc(x, y: f32, kind: Beast, unlocked: bool, t: f32, contrast:=false) {
    label: cstring
    switch kind {
    case .Chicken: label = "HENHOUSE"
    case .Duck: label = "DUCK POND"
    case .Cow: label = "DAIRY BARN"
    case .Sheep: label = "SHEEP FOLD"
    case .None, .Bee: return
    }
    ground := rl.Color{177, 184, 113, 255}
    if !unlocked { ground = {167,177,119,255} }
    art_round(x-85,y-37,170,129,0.2,ground)
    art_fence(x-81,y+9,x-81,y+79)
    art_fence(x+81,y+9,x+81,y+79)
    art_fence(x-81,y+79,x-35,y+79)
    art_fence(x+35,y+79,x+81,y+79)
    if kind == .Duck {
        art_pond(x,y+3,t)
    } else {
        tint := art_clay
        if kind == .Cow { tint = art_umber }
        if kind == .Sheep { tint = art_leaf }
        if !unlocked { tint = {151,139,104,255} }
        art_mill(x,y,tint,nil)
    }
    scenery_pen_mark(x,y,kind)
    art_label(label,x,y+88,contrast)
    if !unlocked {
        art_locked(x+65,y+4)
    }
}

art_farm_plots :: proc(g: ^Game,view:Draw_View={}) {
    cap := plot_capacity(g.level)
    art_round(331, 418, 602, 270, 0.13, rl.Fade(art_leaf, 0.68))
    for i in 0..<len(g.plots) {
        p := plot_pos(i)
        if !art_plot_visible(p,view) {continue}
        if i >= cap {
            art_round(p.x-24,p.y-23,48,46,0.25,rl.Fade(art_grass,0.58))
            art_tuft(p.x-7,p.y+5,rl.Fade(art_leaf,0.85))
            art_tuft(p.x+11,p.y-6,rl.Fade(art_leaf,0.78))
            continue
        }
        cell := g.plots[i]
        colors := [8]rl.Color{art_cream, art_gold, art_clay, {101,142,67,255}, {214,125,52,255}, art_cream, art_gold, {129,77,90,255}}
        ready := cell.growth >= 1
        art_plot(p.x,p.y,49,cell.growth,cell.crop != .None,ready,cell.fertilized,art_leaf,colors[clamp(int(cell.crop),0,len(colors)-1)],cell.crop,g.high_contrast)
    }
    art_fence(328,423,328,687)
    art_fence(932,423,932,492)
    art_fence(932,548,932,687)
    art_fence(329,686,591,686)
    art_fence(674,686,932,686)
    art_label("CROP FIELD",624,392,g.high_contrast)
}

art_apiary :: proc(p: rl.Vector2, t: f32, unlocked: bool, contrast:=false) {
    art_shadow(p.x,p.y,25)
    art_rect(p.x-11,p.y-30,4,27,art_umber)
    art_rect(p.x+7,p.y-30,4,27,art_umber)
    art_round(p.x-19,p.y-44,38,29,0.4,art_gold)
    art_line(p.x-17,p.y-34,p.x+17,p.y-34,2,art_umber)
    art_line(p.x-17,p.y-25,p.x+17,p.y-25,2,art_umber)
    art_round(p.x-23,p.y-49,46,9,0.4,art_umber)
    art_round(p.x-5,p.y-21,10,3,0.57,art_deep)
    if !unlocked { art_locked(p.x+27,p.y-31) }
    if unlocked {
        angle := t*1.1
        // A subtle solar glint distinguishes the reachable workbench from locked scenery.
        if math.sin(angle)>0.6 { art_dot(p.x-15,p.y-43,2.5,art_cream) }
    }
    art_label("APIARY",p.x,p.y+5,contrast)
}

art_ready_pens :: proc(g: ^Game) {
    totals: [Beast]int
    for a in g.animals {
        if a.kind != .None && a.progress>=1 { totals[a.kind]+=1 }
    }
    for raw in 1..=int(Beast.Bee) {
        kind := Beast(raw)
        if totals[kind]==0 { continue }
        p := pen_pos(kind)
        x, y := p.x+57, p.y+88
        if kind==.Bee { y=p.y+5 }
        count := [2]u8{byte('0')+byte(min(9,totals[kind])),0}
        if g.high_contrast {
            scenery_hc_card(x+4,y,33,24,0.36)
            art_line(x+10,y+12,x+16,y+12,1.8,SCENERY_HC_WHITE)
            art_line(x+13,y+9,x+13,y+15,1.8,SCENERY_HC_WHITE)
            art_center(cstring(&count[0]),x+26,y+5,15,SCENERY_HC_WHITE)
        } else {
            art_round(x,y,21,22,0.75,art_gold)
            art_center(cstring(&count[0]),x+10.5,y+3,15,art_ink)
        }
    }
}

art_farm_scene :: proc(g: ^Game, t: f32, view:Draw_View={}) {
    art_farm_paths()
    art_farm_plots(g,view)
    for raw in 1..=4 {
        beast := Beast(raw)
        p := pen_pos(beast)
        art_pen(p.x,p.y,beast,g.level>=raw-1,t,g.high_contrast)
    }
    art_mill(BED_POS.x,BED_POS.y,art_clay,"FARMHOUSE",g.high_contrast)
    scenery_farmhouse(BED_POS)
    art_mill(PROCESS_POS.x,PROCESS_POS.y,art_umber,nil)
    scenery_workshop(PROCESS_POS)
    art_label("WORKSHOP",PROCESS_POS.x,PROCESS_POS.y-117,g.high_contrast)
    art_apiary(APIARY_POS,t,g.level>=beast_unlock(.Bee),g.high_contrast)
    art_gate(GATE_FARM.x,GATE_FARM.y,"TO TOWN",1,g.high_contrast)
}

art_town_avenue :: proc() {
    art_round(106,463,1394,95,0.25,{164,144,108,255})
    art_round(108,467,1390,87,0.25,{211,193,152,255})
    for row in 0..<4 {
        for col in 0..<37 {
            offset := f32(row%2)*17
            x := 119+f32(col)*36+offset
            y := 475+f32(row)*19
            if x > 1468 { continue }
            tint := rl.Fade(art_cream,0.29+0.09*art_noise(row*41+col+361))
            art_round(x,y,33,16,0.18,tint)
            art_line(x+3,y+14,x+29,y+14,0.9,rl.Fade(art_umber,0.22))
        }
    }
}

art_town_paths :: proc() {
    art_track(355, 292, 851, 56)
    art_track(500, 689, 592, 54)
    for spot in STALL_POS {
        x := spot.x-28
        if spot.y < 500 {
            art_track(x,spot.y-17,56,206)
        } else {
            art_track(x,513,56,211)
        }
    }
    art_town_avenue()
}

art_town_plaza :: proc(x, y, t: f32) {
    art_shadow(x,y,32)
    art_round(x-44,y-34,88,68,0.78,art_dark_path)
    art_round(x-38,y-29,76,56,0.82,{122,157,146,255})
    art_round(x-30,y-22,60,43,0.84,{146,174,156,255})
    art_round(x-5,y-26,10,38,0.58,art_cream)
    art_round(x-16,y-30,32,8,0.81,art_cream)
    for i in 0..<6 {
        phase := math.sin(t*3+f32(i)*2)
        art_dot(x+f32(i-3)*6,y-20+phase*7,1.8,art_cream)
    }
}

art_town_scene :: proc(g: ^Game, t: f32,view:Draw_View={}) {
    art_town_paths()
    // Put the fountain to one side of the travel lane so the player doesn't
    // begin a town visit standing in the water.
    art_round(710,371,198,89,0.25,rl.Fade(art_path,0.87))
    art_town_plaza(FOUNTAIN_POS.x,FOUNTAIN_POS.y,t)
    planters := [2]f32{742,876}
    for x in planters {
        art_round(x-17,410,34,14,0.74,art_umber)
        art_round(x-15,409,30,10,0.74,art_leaf)
        art_dot(x-8,411,2.4,art_cream)
        art_dot(x+6,412,2.4,art_gold)
    }
    labels := [5]cstring{"SEED SHOP","LIVESTOCK","TOOLS & LAND","HARVEST MARKET","RECIPE STALL"}
    accents := [5]rl.Color{art_leaf,art_gold,art_clay,art_umber,{129,145,95,255}}
    for p,i in STALL_POS {
        if !art_stall_visible(p,view) {continue}
        art_stall(p.x,p.y,accents[i],labels[i],g.high_contrast)
        scenery_shop_badge(p,i)
    }
    art_gate(GATE_TOWN.x,GATE_TOWN.y,"TO FARM",-1,g.high_contrast)
    npc_world_draw(g,t,view)
}

art_animal_visible :: proc(p:rl.Vector2,view:Draw_View)->bool {
    // Covers the rounded shadow, bobbing sprites, and both status markers.
    return draw_view_hits(view,p.x-18,p.y-36,p.x+18,p.y+20)
}
art_animal_hungry :: proc(a:Animal,clock:f32)->bool {
    return a.kind!=.None && a.progress<1 && !animal_ration_pending(a) && !night(clock)
}
art_farm_animals :: proc(g: ^Game, t: f32,legacy_animals:=false,view:Draw_View={}) {
    sheltered := animal_shelter_amount(g)>=0.94
    visible_ready: [Beast]bool
    places: [20]rl.Vector2
    places_ready:=false
    for a,i in g.animals {
        if a.kind == .None { continue }
        if sheltered && a.kind != .Duck {
            if a.progress>=1 && !visible_ready[a.kind] {
                p := pen_pos(a.kind)
                if !draw_view_hits(view,p.x+20,p.y-46,p.x+32,p.y-34) {continue}
                art_dot(p.x+26,p.y-40,5.5,art_deep)
                art_dot(p.x+26,p.y-40,3.6,art_gold)
                visible_ready[a.kind]=true
            }
            continue
        }
        p:rl.Vector2
        if legacy_animals {
            p=animal_pos(g,i,t)
        } else {
            // Keep empty/fully hidden herds on the early-out path.
            if !places_ready {places=render_animal_places(g,t);places_ready=true}
            p=places[i]
        }
        if !art_animal_visible(p,view) {continue}
        if a.kind == .Bee {
            art_dot(p.x,p.y,4,art_gold)
            art_line(p.x,p.y-3,p.x,p.y+3,1.5,art_ink)
            art_dot(p.x+2,p.y-3,2,rl.Fade(art_cream,0.8))
            if a.progress >= 1 { art_dot(p.x,p.y-11,2.3,art_gold) }
        } else {
            art_animal(p.x,p.y,t*4+f32(i),int(a.kind)-1,a.progress>=1)
            if art_animal_hungry(a,g.clock) {
                art_dot(p.x+10,p.y-23,2.3,art_clay)
            }
        }
    }
}

art_focus :: proc(g: ^Game, t: f32,focus:Target) {
    if g.panel != .None { return }
    p: rl.Vector2
    size: f32
    switch focus.kind {
    case .Plot: p=plot_pos(focus.index); size=29
    case .Bed: p=BED_POS; size=24
    case .Process: p=PROCESS_POS; size=24
    case .Pen: p=pen_pos(Beast(focus.index)); size=25
    case .Stall:
        stalls := STALL_POS
        p=stalls[focus.index]; size=30
    case .Gate:
        p=GATE_TOWN if g.area==.Town else GATE_FARM
        size=29
    case .None,.NPC: return
    }
    if g.high_contrast {scenery_hc_target(p,size,true);return}
    a := 0.6+0.22*math.sin(t*3)
    rl.DrawRing(p,size-1.6,size,0,360,28,rl.Fade(art_cream,a))
}

// Optional caller-owned scratch for one world/HUD pair. A known miss is fresh.
Render_Frame_Pointer :: struct {
    target,key_target:Target,
    foot:rl.Vector2,
    reachable,fresh,key_fresh:bool,
}

art_pointer_pick :: proc(g: ^Game, camera: rl.Camera2D) -> (Target,rl.Vector2,bool) {
    screen := rl.GetMousePosition()
    return inspect_world_pointer(g,camera,screen)
}

art_pointer_corner :: proc(x,y,dx,dy,n: f32, ink: rl.Color) {
    art_line(x,y,x+dx*n,y,4.0,art_ink)
    art_line(x,y,x,y+dy*n,4.0,art_ink)
    art_line(x,y,x+dx*n,y,2.0,ink)
    art_line(x,y,x,y+dy*n,2.0,ink)
}

art_pointer_marker :: proc(g: ^Game, camera: rl.Camera2D, target: Target, center: rl.Vector2, reachable: bool) {
    if target.kind==.None { return }
    // Keep big gate/building callouts on their threshold and clear of the signs.
    foot := center
    radius := clamp(28*camera.zoom,20,52)
    if target.kind!=.Plot {
        foot.y+=30
        if target.kind!=.Gate {foot.x+=26}
        radius=clamp(11*camera.zoom,10,21)
    }
    p := rl.GetWorldToScreen2D(foot,camera)
    if hud_intercepts(g,p) { return }
    if g.high_contrast {scenery_hc_target(p,radius,reachable);return}
    if reachable {
        corner := max(5,radius/3)
        for x in -1..=1 {
            if x==0 { continue }
            for y in -1..=1 {
                if y==0 { continue }
                dx,dy:=f32(x),f32(y)
                art_pointer_corner(p.x+dx*radius,p.y+dy*radius,-dx,-dy,corner,art_gold)
            }
        }
    } else {
        for i in 0..<4 {
            start := 12+f32(i)*90
            rl.DrawRing(p,radius-3,radius+1,start,start+58,12,art_ink)
            rl.DrawRing(p,radius-2,radius,start,start+58,12,art_clay)
        }
        x,y:=p.x+radius*0.69,p.y-radius*0.69
        art_dot(x,y,6.4,art_ink)
        art_line(x-2.8,y-2.8,x+2.8,y+2.8,1.4,art_cream)
        art_line(x-2.8,y+2.8,x+2.8,y-2.8,1.4,art_cream)
    }
}


art_glowing_lamp :: proc(p: rl.Vector2, camera: rl.Camera2D, t, strength: f32) {
    c := rl.GetWorldToScreen2D(p,camera)
    radius := (21+1.6*math.sin(t*2.6+p.x*0.2))*camera.zoom
    rl.DrawCircleGradient(i32(c.x),i32(c.y),radius,rl.Fade(art_gold,0.52*strength),rl.Fade(art_gold,0))
    art_dot(c.x,c.y,max(2,4*camera.zoom),rl.Fade(art_gold,0.93*strength))
    art_dot(c.x,c.y,max(1,2*camera.zoom),rl.Fade(art_cream,strength))
}

art_lanterns :: proc(g: ^Game, camera: rl.Camera2D, elapsed: f32) {
    strength := clamp((g.clock-435)/45,0,1)
    if strength <= 0 { return }
    if g.area==.Town {
        for p in STALL_POS {
            art_glowing_lamp({p.x-32,p.y-43},camera,elapsed,strength)
        }
        art_glowing_lamp({GATE_TOWN.x+27,GATE_TOWN.y-37},camera,elapsed,strength)
        art_glowing_lamp({735,421},camera,elapsed,strength)
        art_glowing_lamp({882,421},camera,elapsed,strength)
    } else {
        stations := [2]rl.Vector2{BED_POS,PROCESS_POS}
        for p in stations {
            art_glowing_lamp({p.x-24,p.y-37},camera,elapsed,strength)
            art_glowing_lamp({p.x+24,p.y-37},camera,elapsed,strength)
        }
        art_glowing_lamp({GATE_FARM.x-27,GATE_FARM.y-37},camera,elapsed,strength)
    }
}

art_forecast_weather :: proc(day: int, elapsed: f32, contrast:=false,preview:=Studio_Weather.Live) {
    sky := studio_weather_resolve(day,preview)
    if sky==.Clear { return }
    width, height := rl.GetScreenWidth(), rl.GetScreenHeight()
    rl.DrawRectangle(0,0,width,height,studio_weather_tint(day,preview))
    if sky==.Cloudy { return }
    w, h := f32(width), f32(height)
    for i in 0..<18 {
        x := art_noise(i+1270)
        y := art_noise(i+1420)
        speed := art_noise(i+1600)
        if sky==.Rain {
            y += elapsed*(0.28+speed*0.19)
            x += elapsed*0.063
            sx, sy := (x-math.floor(x))*w, (y-math.floor(y))*h
            if contrast {
                art_line(sx,sy,sx+4,sy+13+speed*7,3.8,SCENERY_HC_INK)
                art_line(sx,sy,sx+4,sy+13+speed*7,1.65,SCENERY_HC_WHITE)
            } else {art_line(sx,sy,sx+3.7,sy+10.5+speed*7,1.1,rl.Color{205,228,218,171})}
        } else {
            y += elapsed*(0.045+speed*0.05)
            x += math.sin(elapsed*0.55+f32(i))*0.025
            sx, sy := (x-math.floor(x))*w, (y-math.floor(y))*h
            r := 1.3+speed*1.4
            if contrast {
                art_dot(sx,sy,r+1.9,SCENERY_HC_INK)
                art_dot(sx,sy,r+0.2,SCENERY_HC_WHITE)
            } else {art_dot(sx,sy,r,rl.Fade(art_cream,0.77))}
            if i%4==0 {
                art_line(sx-r-1,sy,sx+r+1,sy,1,rl.Fade(art_cream,0.74))
                art_line(sx,sy-r-1,sx,sy+r+1,1,rl.Fade(art_cream,0.74))
            }
        }
    }
}

render_world :: proc(g: ^Game, camera: rl.Camera2D, elapsed: f32, festival_clock:=f32(-1), clean:=false, walk:^Walk_Route=nil,full_view:=false,precision:=false,sky:=Studio_Weather.Live,pointer_hint:^Render_Frame_Pointer=nil,legacy_animals:=false) {
    if pointer_hint!=nil {pointer_hint^={}}
    town := g.area == .Town
    theme := 229 if town else 501
    view:=Draw_View{} if full_view else draw_view(camera,f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()))
    rl.BeginMode2D(camera)
    art_lawn_view(i32(WORLD_W),i32(WORLD_H),theme,elapsed,view)
    art_edges_view(town,season(g.day),view)
    if town {
        art_town_scene(g,elapsed,view)
        fair_clock:=g.clock if festival_clock<0 else festival_clock
        if festival_day(g) && fair_clock>=FESTIVAL_OPEN && fair_clock<FESTIVAL_CLOSE {festival_draw_decor(g,elapsed)}
    } else {
        art_farm_scene(g,elapsed,view)
        farm_chest_draw_world(g,elapsed,clean)
        art_farm_animals(g,elapsed,legacy_animals,view)
        if !clean {art_ready_pens(g)}
    }
    hover:Target
    foot:rl.Vector2
    reachable:bool
    if !clean && !precision {
        hover,foot,reachable=art_pointer_pick(g,camera)
        if pointer_hint!=nil {pointer_hint^={target=hover,foot=foot,reachable=reachable,fresh=true}}
        if hover.kind==.None && g.panel==.None {
            key:=target_at(g,g.player)
            if pointer_hint!=nil {pointer_hint.key_target=key;pointer_hint.key_fresh=true}
            art_focus(g,elapsed,key)
        }
        walk_route_draw_world(walk,g,elapsed)
        quest_waypoint_world(g,elapsed)
    }
    art_player_avatar(g,elapsed)
    art_air(WORLD_W,WORLD_H,elapsed,theme,view)
    rl.EndMode2D()
    if g.high_contrast {
        scenery_daylight(g.clock,true)
        art_forecast_weather(g.day,elapsed,true,sky)
    } else {
        art_forecast_weather(g.day,elapsed,false,sky)
        scenery_daylight(g.clock)
    }
    art_lanterns(g,camera,elapsed)
    if !clean && !precision {art_pointer_marker(g,camera,hover,foot,reachable)}

}

art_info_card :: proc(x, y, w, h: f32, contrast:=false) {
    if contrast {scenery_hc_card(x,y,w,h,0.22);return}
    art_round(x,y+4,w,h,0.26,rl.Fade(art_ink,0.24))
    art_round(x,y,w,h,0.26,rl.Fade(art_deep,0.97))
    art_round(x+1,y+1,w-2,3,0.8,rl.Fade(art_cream,0.23))
}

art_hud_time :: proc(g: ^Game, sw: f32) {
    x := sw-231
    art_info_card(x,16,215,87,g.high_contrast)
    labels := [4]cstring{"SPRING","SUMMER","AUTUMN","WINTER"}
    current_season:=labels[clamp(season(g.day),0,3)]
    forecast:=weather_name(g.day)
    season_w:=f32(rl.MeasureText(current_season,15))
    forecast_w:=f32(rl.MeasureText(forecast,14))
    phase:=scenery_phase_name(g.clock)
    phase_w:=f32(rl.MeasureText(phase,14))
    left:=x+16+season_w+7
    right:=x+199-forecast_w-7-(4 if g.high_contrast else 0)
    if phase_w>right-left && scenery_phase(g.clock)==.Day {
        phase="Day"
        phase_w=f32(rl.MeasureText(phase,14))
    }
    art_text(current_season,x+16,29,15,art_gold)
    if phase_w<=right-left {
        phase_left:=clamp(x+105-phase_w/2,left,right-phase_w)
        art_text(phase,phase_left,30,14,art_cream)
    }
    if g.high_contrast {
        art_round(x+195-forecast_w,24,forecast_w+8,22,0.27,SCENERY_HC_WHITE)
        art_text(forecast,x+199-forecast_w,29,14,SCENERY_HC_INK)
    } else {art_text(forecast,x+199-forecast_w,29,14,art_cream)}
    date_buf: [32]u8
    fmt.bprintf(date_buf[:31],"Day %d",g.day)
    art_text(cstring(&date_buf[0]),x+16,50,23,art_cream)
    sun := g.clock
    minutes := 360+int(sun*1.75)
    if sun>=480 { minutes = 1200+int((sun-480)*2) }
    minutes = clamp(minutes,360,1439)
    clock_buf: [12]u8
    fmt.bprintf(clock_buf[:11],"%02d:%02d",minutes/60,minutes%60)
    scenery_clock_glyph(x+121,60,g.clock)
    art_text(cstring(&clock_buf[0]),x+136,51,21,art_cream)
    art_round(x+16,83,182,4,0.5,rl.Fade(art_cream,0.22))
    if g.clock > 0 { art_round(x+16,83,182*clamp(g.clock/600,0,1),4,0.5,art_gold) }
}

// Display the active in-memory profile label, never a path or file name.
// A named profile sits below any Demo/protected banner; default saves gain no chip.
hud_profile_rect :: proc(g: ^Game) -> rl.Rectangle {
    if g.panel!=.None || g.save_profile=="" || g.save_profile=="main" { return {} }
    y:=f32(112)
    if save_status_label(g)!=nil {y=148}
    return {16,y,258,29}
}

art_hud_profile :: proc(g: ^Game) {
    r:=hud_profile_rect(g)
    if r.width==0 { return }
    fill:=art_deep
    text_color:=art_cream
    marker:=art_gold
    if g.high_contrast {fill=SCENERY_HC_INK;text_color=SCENERY_HC_WHITE;marker=SCENERY_HC_WHITE}
    if g.high_contrast {scenery_hc_card(r.x,r.y,r.width,r.height,0.36)}
    else {art_round(r.x,r.y,r.width,r.height,0.39,rl.Fade(fill,0.96))}
    x,y:=r.x+14,r.y+14.5
    if g.demo_mode {
        rl.DrawRing({x,y},4.0,6.0,18,340,15,marker)
    } else {
        art_round(x-5,y-5,10,10,0.26,marker)
        art_rect(x-2,y-2,4,4,fill)
    }
    label: [100]u8
    readable: [100]u8
    if g.demo_mode {fmt.bprintf(label[:99],"DEMO  /  %s",g.save_profile)}
    else {fmt.bprintf(label[:99],"PROFILE  /  %s",g.save_profile)}
    shown:=art_fit_action_hint(readable[:],cstring(&label[0]),false,r.width-40,false)
    art_text(shown,r.x+28,r.y+6,17,text_color)
}


art_hud_farm :: proc(g: ^Game) {
    art_info_card(16,16,258,87,g.high_contrast)
    place: cstring = "COZY HOLLOW"
    subtitle: cstring = "FARM"
    if g.area==.Town { subtitle = "SHOP TOWN" }
    art_text(place,31,30,24,art_cream)
    art_text(subtitle,32,62,15,art_leaf)
    art_dot(143,71,7.5,art_gold)
    art_dot(143,71,4.2,art_umber)
    art_dot(143,71,2.5,art_gold)
    coins_buf: [30]u8
    fmt.bprintf(coins_buf[:29],"%d",g.coins)
    art_text(cstring(&coins_buf[0]),158,59,24,art_gold)
}

// Prepared goods use silhouette, not color, to distinguish pantry rows.
// The supplied foreground may be light-on-dark or dark-on-light.
art_artisan_icon :: proc(item: Item, x,y:f32, color:rl.Color) -> bool {
    weight:=3*int(color.r)+6*int(color.g)+int(color.b)
    cut:=rl.Color{255,250,230,color.a}
    if weight>=1400 {cut={22,27,23,color.a}}
    #partial switch item {
    case .Berry_Tart:
        rl.DrawRing({x-1,y},0,7.2,35,319,21,color)
        rl.DrawTriangle({x+3,y},{x+9,y+4},{x+9,y-4},color)
        art_dot(x-4,y-1,1.15,cut)
        art_dot(x-1,y+3,1.15,cut)
        return true
    case .Sunflower_Crunch:
        art_dot(x-4.6,y+1,3.65,color)
        art_dot(x+4.4,y+1,3.65,color)
        art_dot(x,y-4.4,3.65,color)
        art_dot(x,y+5.1,3.15,color)
        art_line(x-5.7,y+1.7,x-3.8,y-0.2,1.0,cut)
        art_line(x-0.7,y-3.3,x+1.0,y-5.4,1.0,cut)
        art_line(x+3.2,y+1.7,x+5.3,y-0.1,1.0,cut)
        return true
    case .Moon_Preserve:
        art_round(x-6.7,y-4.9,13.4,13.2,0.4,color)
        art_round(x-6.2,y-8.5,12.4,2.6,0.32,color)
        art_round(x-4.5,y-0.8,9,5.3,0.37,cut)
        art_dot(x,y+1.7,1.35,color)
        return true
    case: return false
    }
}


art_tool_icon :: proc(item: Item, x,y: f32, color: rl.Color) {
    if art_artisan_icon(item,x,y,color) {return}
    switch item {
    case .None:
        art_round(x-6,y-4,13,11,0.7,color)
        for i in 0..<4 { art_round(x-6+f32(i)*3,y-8,2.8,9,0.4,color) }
        art_round(x-8,y-2,11,3.2,0.4,color)
    case .Wheat_Seed,.Berry_Seed,.Melon_Seed,.Pumpkin_Seed,.Snow_Turnip_Seed,.Sunflower_Seed,.Moon_Plum_Seed:
        art_round(x-7,y-6,14,15,0.33,color)
        art_round(x-5,y-8,10,3,0.5,color)
        art_dot(x,y+1,3,art_deep)
    case .Wheat:
        art_line(x,y+8,x,y-8,1.6,color)
        for i in 0..<3 {
            a := f32(i)*4
            art_dot(x-3,y+a-7,2.1,color)
            art_dot(x+3,y+a-6,2.1,color)
        }
    case .Berry:
        art_dot(x-3,y+1,4,color)
        art_dot(x+4,y+1,4,color)
        art_dot(x+1,y+6,4,color)
        art_line(x+1,y,x+4,y-6,1.5,color)
    case .Melon, .Pumpkin:
        art_round(x-8,y-5,16,12,0.77,color)
        art_line(x,y-5,x+2,y-9,1.6,color)
        art_line(x,y-4,x,y+5,1.5,art_deep)
    case .Snow_Turnip: art_crop_fruit(x,y,color,.Snow_Turnip)
    case .Sunflower: art_crop_fruit(x,y,color,.Sunflower)
    case .Moon_Plum: art_crop_fruit(x,y,{129,77,90,255},.Moon_Plum)
    case .Fertilizer:
        art_round(x-8,y-6,16,14,0.22,color)
        art_dot(x,y+1,3,art_deep)
        art_line(x,y-3,x,y+5,1.1,color)
    case .Egg,.Milk,.Wool,.Duck_Egg,.Honey,.Bread,.Cheese,.Wool_Cake,.Berry_Tart,.Sunflower_Crunch,.Moon_Preserve:
        art_dot(x,y,6,color)
    }
}

hud_bottom_top :: proc(sh:f32) -> f32 { return sh-98 if sh<680 else sh-112 }

art_hotbar_seed_mark :: proc(item: Item) -> cstring {
    #partial switch item {
    case .Wheat_Seed: return "W"
    case .Berry_Seed: return "B"
    case .Melon_Seed: return "M"
    case .Pumpkin_Seed: return "P"
    case .Snow_Turnip_Seed: return "T"
    case .Sunflower_Seed: return "S"
    case .Moon_Plum_Seed: return "L"
    case: return nil
    }
}
art_hotbar_custom_icon :: proc(item:Item,x,y:f32,color:rl.Color) {
    mark:=art_hotbar_seed_mark(item)
    if mark==nil {art_tool_icon(item,x,y,color);return}
    opposite:=SCENERY_HC_WHITE
    if 3*int(color.r)+6*int(color.g)+int(color.b)>=1400 {opposite=SCENERY_HC_INK}
    art_round(x-8,y-7,16,15,0.30,color)
    art_round(x-6,y-9,12,3,0.32,color)
    art_center(mark,x,y-6,14,opposite)
}
art_hotbar_badge :: proc(g:^Game,x,y,w:f32,label:cstring) {
    fill:=art_gold
    ink:=art_ink
    if g.high_contrast {fill=SCENERY_HC_WHITE;ink=SCENERY_HC_INK}
    art_round(x,y,w,23,0.34,fill)
    art_center(label,x+w/2,y+5,14,ink)
}
art_hotbar_draw_slots :: proc(g:^Game,x,y,sw,sh:f32,pinned:bool) -> int {
    hover:=-1
    point:=rl.GetMousePosition()
    for i in 0..<len(TOOL_ITEMS) {
        item:=hotbar_at(g,i)
        left:=x+12+f32(i)*49
        key:='1'+byte(i)
        key_buf:=[2]u8{key,0}
        selected:=!pinned && i==g.slot
        color:=art_cream
        fill:=rl.Fade(art_cream,0.12)
        if selected {color=art_ink;fill=art_gold}
        if selected && g.high_contrast {color=SCENERY_HC_INK;fill=SCENERY_HC_WHITE}
        art_round(left,y+9,44,38,0.27,fill)
        if g.bar_custom {
            if g.panel==.None && rl.CheckCollisionPointRec(point,hud_hotbar_slot(sw,sh,i)) {hover=i}
            if selected && g.high_contrast {art_line(left+7,y+12,left+37,y+12,2,SCENERY_HC_INK)}
            art_text(cstring(&key_buf[0]),left+5,y+15,14,color)
            art_hotbar_custom_icon(item,left+29,y+23,color)
            if item!=.None {
                slot_count:[8]u8
                fmt.bprintf(slot_count[:7],"%d",g.inv[item])
                text:=cstring(&slot_count[0])
                count_width:=f32(rl.MeasureText(text,14))
                art_text(text,left+41-count_width,y+32,14,color)
            }
        } else {
            if selected && g.high_contrast {art_line(left+7,y+43,left+37,y+43,2,SCENERY_HC_INK)}
            art_text(cstring(&key_buf[0]),left+5,y+14,14,color)
            art_tool_icon(item,left+27,y+29,color)
        }
    }
    return hover
}
art_hotbar_caption :: proc(g:^Game,x,y:f32,pinned:bool,hover:int) {
    item:=selected_item(g)
    item_x:=x+15
    preview:=g.bar_custom && !pinned && hover>=0 && hover!=g.slot
    if pinned {
        // Keep the original uncustomized BAG strip identical.
        if g.bar_custom {art_hotbar_badge(g,x+13,y+53,36,"BAG")}
        else {
            art_round(x+13,y+53,36,23,0.34,art_gold)
            art_center("BAG",x+31,y+58,14,art_ink)
        }
        item_x=x+56
    } else if preview {
        id:=[3]u8{'#','1'+byte(hover),0}
        art_hotbar_badge(g,x+13,y+53,33,cstring(&id[0]))
        item=hotbar_at(g,hover)
        item_x=x+53
    }
    label:=item_name(item)
    size:=i32(18)
    item_w:=f32(rl.MeasureText(label,size))
    if g.bar_custom && item_x+item_w+46>x+246 {
        size=16
        item_w=f32(rl.MeasureText(label,size))
    }
    art_text(label,item_x,y+56,size,art_cream)
    count_buf:[20]u8
    if item!=.None && !preview {
        fmt.bprintf(count_buf[:19],"x%d",g.inv[item])
        art_text(cstring(&count_buf[0]),item_x+9+item_w,y+56,16,art_gold)
    }
    if g.bar_custom {
        art_hotbar_badge(g,x+249,y+53,66,"CUSTOM")
        if pad_hint_ready() {art_text("Y BAG   X MAP",x+324,y+57,14,art_cream)}
        else {art_text("I  BAG    M  MAP",x+324,y+57,14,art_cream)}
    } else if pad_hint_ready() && pinned {art_text("Y BAG   X MAP",x+310,y+57,14,art_cream)}
    else if pad_hint_ready() {art_text("Y BAG   X MAP   LB/RB SELECT",x+192,y+57,14,art_cream)}
    else if pinned {art_text("I  BAG    M  MAP",x+310,y+57,14,art_cream)}
    else {art_text("I  BAG    M  MAP    WHEEL  SELECT",x+192,y+57,14,art_cream)}
}
art_hud_bottom :: proc(g: ^Game, sw, sh: f32) {
    w:f32=465
    x:=(sw-w)*0.5
    y:=hud_bottom_top(sh)
    art_info_card(x,y,w,sh-y-16,g.high_contrast)
    pinned:=g.tool_pin!=.None
    hover:=art_hotbar_draw_slots(g,x,y,sw,sh,pinned)
    art_hotbar_caption(g,x,y,pinned,hover)
}


hud_action_strip :: proc(w,h: f32) -> rl.Rectangle {
    return {(w-446)/2,hud_bottom_top(h)-43,446,31}
}

art_hover_hint :: proc(g: ^Game, target: Target, reachable: bool) -> cstring {
    if !reachable {
        switch target.kind {
        case .None: return nil
        case .Plot: return "Move closer to the plot"
        case .Gate: return "Move closer to the gate"
        case .Bed: return "Move closer to the farmhouse"
        case .Process: return "Move closer to the workshop"
        case .Pen: return "Move closer to the enclosure"
        case .Stall: return "Move closer to the stall"
        case .NPC: return "Move closer to talk"
        }
    }
    switch target.kind {
    case .None: return nil
    case .Plot: return farm_plot_hint(g,target.index,selected_item(g),shift_held())
    case .Pen: return farm_pen_hint(g,Beast(target.index),selected_item(g),shift_held())
    case .Gate: return "Click  Visit Shop Town" if g.area==.Farm else "Click  Return to the farm"
    case .Bed: return "Click  Rest until morning" if night(g.clock) else "Farmhouse  /  Sleep after dusk"
    case .Process: return "Click  Use the workshop"
    case .Stall: return "Click  Open stall"
    case .NPC: return "Click  Talk"
    }
    return nil
}

art_fit_action_hint :: proc(dst: []u8, hint: cstring, use_click: bool, available: f32, use_pad:=false) -> cstring {
    text := string(hint)
    n := 0
    if use_click && len(text)>2 && text[0]=='E' && text[1]==' ' {
        n=copy(dst,string("Click "))
        text=text[1:]
    }
    if n==0 && use_pad && len(text)>2 && text[0]=='E' && text[1]==' ' {
        n=copy(dst,string("A / E "))
        text=text[2:]
    }
    n+=copy(dst[n:len(dst)-1],transmute([]u8)text)
    shown := cstring(&dst[0])
    for n>3 && f32(rl.MeasureText(shown,17))>available {
        n-=1
        dst[n-3]='.'
        dst[n-2]='.'
        dst[n-1]='.'
        dst[n]=0
    }
    return shown
}

art_hud_hint :: proc(g: ^Game, camera: rl.Camera2D, sw, sh: f32,precision:=false,pointer_hint:^Render_Frame_Pointer=nil) {
    if g.panel==.None && !precision {
        target:Target
        reachable:bool
        if pointer_hint!=nil && pointer_hint.fresh {
            target,reachable=pointer_hint.target,pointer_hint.reachable
        } else {
            target,_,reachable=art_pointer_pick(g,camera)
        }
        hint:cstring
        if target.kind!=.None {hint=art_hover_hint(g,target,reachable)}
        else if pointer_hint!=nil && pointer_hint.key_fresh {hint=interaction_hint_for(g,pointer_hint.key_target)}
        else {hint=interaction_hint(g)}
        if hint==nil || len(string(hint))==0 {
            hint="WASD / ARROWS  Move     E / CLICK  Interact"
            if g.area==.Farm && g.day==1 && g.clock<150 && has(g,.Wheat_Seed,1) {
                hint="WASD  Move     2  Wheat seed     E / CLICK  Plant"
            }
        }
        if pad_hint_ready() && string(hint)=="WASD / ARROWS  Move     E / CLICK  Interact" {hint="STICK / D-PAD  Move     A / E  Interact"}
        zone := hud_action_strip(sw,sh)
        fill := art_deep
        if target.kind!=.None && !reachable { fill=art_ink }
        if g.high_contrast {scenery_hc_card(zone.x,zone.y,zone.width,zone.height,0.37)}
        else {art_round(zone.x,zone.y,zone.width,zone.height,0.44,rl.Fade(fill,0.97))}
        scratch: [148]u8
        shown := art_fit_action_hint(scratch[:],hint,target.kind!=.None && reachable,zone.width-44,pad_hint_ready())
        art_center(shown,sw/2,zone.y+7,17,art_cream)
    }
    if g.notice_t>0 && len(g.notice)>0 {
        if !practice_draw_first_notice(g,sw) && (!g.vi_ui || !localized_notice_draw(g.notice,sw,g.area==.Farm)) {
            art_notice(g.notice,sw,g.area==.Farm)
        }
    }
}


art_notice :: proc(message: string, sw: f32, keep_ledger: bool) {
    // Compost publishes short Vietnamese status lines as well as in-panel feedback.
    // Draw only these known localized notices with the accent-aware font here.
    if compost_notice_matches(message,true) {
        size:i32=17
        width:=f32(vi_width(message,size))
        y:f32=71 if keep_ledger else 20
        if width>sw-550 {y=111}
        art_round((sw-width)/2-18,y,width+36,32,0.47,rl.Fade(art_cream,0.97))
        vi_draw(message,i32((sw-width)/2),i32(y)+6,size,art_ink)
        return
    }
    msg: [180]u8
    copy(msg[:179],transmute([]u8)message)
    text := cstring(&msg[0])
    w := f32(rl.MeasureText(text,20))
    y: f32 = 71 if keep_ledger else 20
    // At narrow sizes long notices move below the top corner cards.
    if w > sw-550 { y=111 }
    if w <= sw-70 {
        art_round(sw/2-w/2-18,y,w+36,32,0.47,rl.Fade(art_cream,0.97))
        art_center(text,sw/2,y+6,20,art_ink)
        return
    }
    // Find a word boundary before the line crosses the inner margin.
    n := min(len(message),179)
    split := n/2
    for split>0 && msg[split]!=' ' { split-=1 }
    if split==0 {split=n/2}
    msg[split]=0
    second := cstring(&msg[split+1])
    w = max(f32(rl.MeasureText(text,18)),f32(rl.MeasureText(second,18)))
    art_round(sw/2-w/2-18,y,w+36,54,0.47,rl.Fade(art_cream,0.97))
    art_center(text,sw/2,y+6,18,art_ink)
    art_center(second,sw/2,y+29,18,art_ink)
}

art_hud_ledger :: proc(g: ^Game, sw: f32) {
    if g.area!=.Farm { return }
    summary := farm_ledger(g)
    x := (sw-342)/2
    art_info_card(x,16,342,47,g.high_contrast)
    art_text("PLOTS",x+12,24,14,art_gold)
    art_text("ANIMALS",x+12,43,14,art_gold)
    crops: [64]u8
    stock: [64]u8
    fmt.bprintf(crops[:63],"%d ready  /  %d growing  /  %d empty",summary.plots_ready,summary.plots_growing,summary.plots_empty)
    fmt.bprintf(stock[:63],"%d ready  /  %d fed  /  %d hungry",summary.animals_ready,summary.animals_working,summary.animals_hungry)
    art_text(cstring(&crops[0]),x+84,24,14,art_cream)
    art_text(cstring(&stock[0]),x+84,43,14,art_cream)
}

render_hud :: proc(g: ^Game, camera: rl.Camera2D = {},precision:=false,pointer_hint:^Render_Frame_Pointer=nil) {
    sw, sh := f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight())
    if g.vi_ui {locale_hud_farm_draw(g)} else {art_hud_farm(g)}
    art_hud_profile(g)
    if g.vi_ui {locale_hud_time_draw(g,sw)} else {art_hud_time(g,sw)}
    art_hud_ledger(g,sw)
    art_hud_bottom(g,sw,sh)
    art_hud_hint(g,camera,sw,sh,precision,pointer_hint)
    if !precision {quest_waypoint_hud(g)}
}




