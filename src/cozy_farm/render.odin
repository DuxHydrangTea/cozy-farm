package cozy_farm_runtime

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

// Draw an inset geometry-only outline without relying on a separate Raylib primitive.
art_rect_outline :: proc(box:rl.Rectangle,weight:f32,ink:rl.Color) {
    t:=clamp(weight,0,min(box.width,box.height)*0.5)
    if t<=0 {return}
    x,y,w,h:=box.x,box.y,box.width,box.height
    art_rect(x,y,w,t,ink)
    art_rect(x,y+h-t,w,t,ink)
    art_rect(x,y+t,t,h-2*t,ink)
    art_rect(x+w-t,y+t,t,h-2*t,ink)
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

art_track :: proc(x, y, w, h: f32,view:Draw_View={},area:=Area.Farm) {
    if w <= 0 || h <= 0 || !art_track_visible(view,x,y,w,h) { return }
    art_round(x-2, y-2, w+4, h+4, 0.65, rl.Fade(art_dark_path, 0.64))
    art_round(x, y, w, h, 0.65, art_path)
    // An axis-aligned tile fragment must clear all four rounded corners.
    pad:=max(4,math.ceil(min(w,h)*0.10)+1)
    terrain_ground_path_draw(area,{x+pad,y+pad,w-2*pad,h-2*pad},view)
    for index in 0..<int((w+h)/30) {
        u := art_noise(index+230)
        v := art_noise(index+930)
        x1,y1:=x+10+u*max(w-20,0),y+8+v*max(h-16,0)
        x2,y2:=x+13+u*max(w-20,0),y+9+v*max(h-16,0)
        if draw_view_hits(view,x1-1,y1-1,x2+1,y2+1) {art_line(x1,y1,x2,y2,1.2,rl.Fade(art_cream,0.5))}
    }
}

art_tree :: proc(x,y,scale:f32,hue:rl.Color,kind:Scenery_Tree_Kind,season_index:int) {
    if scenery_tree_sprite_draw(x,y,scale,kind,season_index) {return}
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

art_gate :: proc(x, y: f32, label: cstring, direction: f32, contrast:=false, vi_farm_sign:=false,view:Draw_View={}) {
    banner := art_clay if direction>0 else art_leaf
    art_shadow(x,y,43)
    art_round(x-52,y-8,104,37,0.55,art_dark_path)
    art_round(x-49,y-6,98,33,0.55,art_path)
    if !(direction>0 && !contrast && terrain_gate_pavement_draw({x,y},view)) {
        for row in 0..<3 {
            xoff := 6*f32(row%2)
            for col in 0..<6 {
                px := x-43+f32(col)*15+xoff
                art_round(px,y-3+f32(row)*9,12,6,0.26,rl.Fade(art_cream,0.36))
            }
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
    if vi_farm_sign {farm_world_sign(.Town_Gate,x,y-80,true,contrast)}
    else {art_label(label,x,y-80,contrast)}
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

art_plot :: proc(x, y, size, growth: f32, planted, ready, fertilizer: bool, leaf, fruit: rl.Color, crop: Crop, contrast:=false, blocked:=false,terrain_plot:=-1) {
    if !farm_plot_soil_draw(terrain_plot) {
        art_round(x-size/2,y-size/2+3,size,size,0.18,art_umber)
        art_round(x-size/2,y-size/2,size,size,0.22,{163,113,77,255})
        for row in -1..=1 {
            art_line(x-size*0.34,y+f32(row)*size*0.22,x+size*0.34,y+f32(row)*size*0.22,1,rl.Fade(art_ink,0.22))
        }
    }
    if fertilizer {
        if contrast {scenery_hc_ready(x+size/2-7,y+size/2-7,false)}
        else {art_dot(x+size/2-6,y+size/2-6,2.5,art_gold)}
    }
    if !planted { return }
    if ready && blocked {farm_world_badge(.Bag_Blocked,x+size/2-8,y-size/2+8,7,contrast)}
    else if ready && contrast {scenery_hc_ready(x+size/2-8,y-size/2+8,true)}
    else if ready {
        dx, dy := x+size/2-8, y-size/2+8
        art_dot(dx,dy,4.6,art_deep)
        art_line(dx-2.4,dy,dx+2.4,dy,1.6,art_cream)
        art_line(dx,dy-2.4,dx,dy+2.4,1.6,art_cream)
    }
    if farm_crop_sprite_draw(crop,growth,ready,x,y) {return}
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
    if player_character_draw(g,elapsed) {return}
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

art_farm_paths :: proc(view:Draw_View={}) {
    main:=RAIN_FARM_MAIN_ROAD
    art_track(main.x,main.y,main.width,main.height,view)
    art_track(211,296,78,107,view)
    gate:=RAIN_FARM_GATE_ROAD
    art_track(gate.x,gate.y,gate.width,gate.height,view)
    art_track(267,394,52,420,view)
    art_track(289,744,1090,59,view)
    art_track(930,409,48,346,view)
    art_track(1369,478,139,65,view)
    for raw in 1..=4 {
        p := pen_pos(Beast(raw))
        art_track(p.x-16,p.y+28,32,202,view)
    }
}

art_locked :: proc(x, y: f32) {
    art_dot(x,y,9.5,art_deep)
    art_round(x-4,y-2,8,6,0.45,art_gold)
    art_line(x-2,y-1,x-2,y-6,1.3,art_gold)
    art_line(x-2,y-6,x+2,y-6,1.3,art_gold)
    art_line(x+2,y-6,x+2,y-1,1.3,art_gold)
}

art_pen :: proc(x, y: f32, kind: Beast, unlocked: bool, t: f32, contrast:=false,vi:=false,clean:=false,view:Draw_View={}) {
    sign:Farm_World_Sign
    switch kind {
    case .Chicken: sign=.Hens
    case .Duck: sign=.Ducks
    case .Cow: sign=.Cows
    case .Sheep: sign=.Sheep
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
        terrain_pond_deck_draw({x,y},contrast,view)
        if !terrain_pond_shore_draw({x,y+3},t,contrast,view) {art_pond(x,y+3,t)}
    } else if !farm_pen_structure_draw(kind,{x,y},contrast,view) {
        tint := art_clay
        if kind == .Cow { tint = art_umber }
        if kind == .Sheep { tint = art_leaf }
        if !unlocked { tint = {151,139,104,255} }
        art_mill(x,y,tint,nil)
    }
    scenery_pen_mark(x,y,kind)
    farm_world_sign(sign,x,y+88,vi,contrast)
    if !unlocked {
        if clean {art_locked(x+65,y+4)}
        else {farm_world_unlock_badge(x+61,y+4,kind,vi,contrast)}
    }
}

art_farm_plots :: proc(g: ^Game,view:Draw_View={},clean:=false) {
    cap := plot_capacity(g.level)
    art_round(331, 418, 602, 270, 0.13, rl.Fade(art_leaf, 0.68))
    for i in 0..<len(g.plots) {
        p := plot_pos(i)
        if !art_plot_visible(p,view) {continue}
        if i >= cap {
            art_round(p.x-24,p.y-23,48,46,0.25,rl.Fade(art_grass,0.58))
            art_tuft(p.x-7,p.y+5,rl.Fade(art_leaf,0.85))
            art_tuft(p.x+11,p.y-6,rl.Fade(art_leaf,0.78))
            if !clean {farm_world_badge(.Locked,p.x,p.y,6,g.high_contrast)}
            continue
        }
        cell := g.plots[i]
        colors := [8]rl.Color{art_cream, art_gold, art_clay, {101,142,67,255}, {214,125,52,255}, art_cream, art_gold, {129,77,90,255}}
        ready := cell.growth >= 1
        blocked:=!clean && farm_world_plot_cue(g,i)==.Bag_Blocked
        art_plot(p.x,p.y,49,cell.growth,cell.crop != .None,ready,cell.fertilized,art_leaf,colors[clamp(int(cell.crop),0,len(colors)-1)],cell.crop,g.high_contrast,blocked,terrain_plot=i)
    }
    art_fence(328,423,328,687)
    art_fence(932,423,932,492)
    art_fence(932,548,932,687)
    art_fence(329,686,591,686)
    art_fence(674,686,932,686)
    farm_world_sign(.Field,624,392,g.vi_ui,g.high_contrast)
}

art_apiary :: proc(p: rl.Vector2, t: f32, unlocked: bool, contrast:=false,vi:=false,clean:=false,view:Draw_View={}) {
    art_shadow(p.x,p.y,25)
    art_rect(p.x-11,p.y-30,4,27,art_umber)
    art_rect(p.x+7,p.y-30,4,27,art_umber)
    if !farm_structure_draw(.Hive,p,contrast,view) {
        art_round(p.x-19,p.y-44,38,29,0.4,art_gold)
        art_line(p.x-17,p.y-34,p.x+17,p.y-34,2,art_umber)
        art_line(p.x-17,p.y-25,p.x+17,p.y-25,2,art_umber)
        art_round(p.x-23,p.y-49,46,9,0.4,art_umber)
        art_round(p.x-5,p.y-21,10,3,0.57,art_deep)
    }
    if !unlocked {
        if clean {art_locked(p.x+27,p.y-31)}
        else {farm_world_unlock_badge(p.x+26,p.y-31,.Bee,vi,contrast)}
    }
    if unlocked {
        angle := t*1.1
        // A subtle solar glint distinguishes the reachable workbench from locked scenery.
        if math.sin(angle)>0.6 { art_dot(p.x-15,p.y-43,2.5,art_cream) }
    }
    farm_world_sign(.Apiary,p.x,p.y+5,vi,contrast)
}

art_ready_pens :: proc(g: ^Game) {
    pens:=farm_world_pen_readiness(g)
    for kind in Beast {
        if kind==.None || pens[kind].total==0 {continue}
        p:=pen_pos(kind)
        y:=p.y+(5 if kind==.Bee else 88)
        farm_world_pen_badge(p.x+60,y,pens[kind],g.high_contrast)
    }
}

art_farm_scene :: proc(g: ^Game, t: f32, view:Draw_View={},clean:=false) {
    art_farm_paths(view)
    art_farm_plots(g,view,clean)
    for raw in 1..=4 {
        beast := Beast(raw)
        p := pen_pos(beast)
        art_pen(p.x,p.y,beast,g.level>=beast_unlock(beast),t,g.high_contrast,g.vi_ui,clean,view)
        if !clean {_=farm_feed_trough_draw(g,beast,view)}
    }
    if !farm_structure_draw(.House,BED_POS,g.high_contrast,view) {
        art_mill(BED_POS.x,BED_POS.y,art_clay,nil)
        farm_world_sign(.Farmhouse,BED_POS.x,BED_POS.y+5,g.vi_ui,g.high_contrast)
        scenery_farmhouse(BED_POS)
    } else {
        farm_world_sign(.Farmhouse,BED_POS.x,BED_POS.y+5,g.vi_ui,g.high_contrast)
        farmhouse_chimney_draw(g,t,view,clean)
    }
    if !farm_structure_draw(.Workshop,PROCESS_POS,g.high_contrast,view) {
        art_mill(PROCESS_POS.x,PROCESS_POS.y,art_umber,nil)
        scenery_workshop(PROCESS_POS)
    }
    farm_world_sign(.Workshop,PROCESS_POS.x,PROCESS_POS.y-117,g.vi_ui,g.high_contrast)
    farm_workshop_anvil_draw(g,view,clean)
    art_apiary(APIARY_POS,t,g.level>=beast_unlock(.Bee),g.high_contrast,g.vi_ui,clean,view)
    art_gate(GATE_FARM.x,GATE_FARM.y,"TO TOWN",1,g.high_contrast,g.vi_ui,view)
}

art_town_avenue :: proc(view:Draw_View={}) {
    art_round(106,463,1394,95,0.25,{164,144,108,255})
    main:=RAIN_TOWN_MAIN_ROAD
    art_round(main.x,main.y,main.width,main.height,0.25,{211,193,152,255})
    for row in 0..<4 {
        for col in 0..<37 {
            offset := f32(row%2)*17
            x := 119+f32(col)*36+offset
            y := 475+f32(row)*19
            if x>1468 || !art_avenue_visible(view,x,y) {continue}
            tint := rl.Fade(art_cream,0.29+0.09*art_noise(row*41+col+361))
            art_round(x,y,33,16,0.18,tint)
            art_line(x+3,y+14,x+29,y+14,0.9,rl.Fade(art_umber,0.22))
        }
    }
}

art_town_paths :: proc(view:Draw_View={}) {
    art_track(355,292,851,56,view,.Town)
    art_track(500,689,592,54,view,.Town)
    for spot in STALL_POS {
        x := spot.x-28
        if spot.y < 500 {
            art_track(x,spot.y-17,56,206,view,.Town)
        } else {
            art_track(x,513,56,211,view,.Town)
        }
    }
    art_town_avenue(view)
}

art_town_plaza :: proc(x, y, t: f32,contrast:=false,view:Draw_View={}) {
    art_shadow(x,y,32)
    art_round(x-44,y-34,88,68,0.78,art_dark_path)
    if !terrain_fountain_basin_draw({x,y},contrast,view) {
        art_round(x-38,y-29,76,56,0.82,{122,157,146,255})
        art_round(x-30,y-22,60,43,0.84,{146,174,156,255})
    }
    if town_fountain_sprite({x,y},t,contrast) {return}
    art_round(x-5,y-26,10,38,0.58,art_cream)
    art_round(x-16,y-30,32,8,0.81,art_cream)
    for i in 0..<6 {
        phase := math.sin(t*3+f32(i)*2)
        art_dot(x+f32(i-3)*6,y-20+phase*7,1.8,art_cream)
    }
}

art_town_scene :: proc(g: ^Game, t: f32,view:Draw_View={}) {
    art_town_paths(view)
    // Put the fountain to one side of the travel lane so the player doesn't
    // begin a town visit standing in the water.
    art_round(710,371,198,89,0.25,rl.Fade(art_path,0.87))
    terrain_fountain_approach_draw(FOUNTAIN_POS,g.high_contrast,view)
    art_town_plaza(FOUNTAIN_POS.x,FOUNTAIN_POS.y,t,g.high_contrast,view)
    town_bench_post_draw(g,view)
    festival_bulletin_draw(g,view)
    town_planters_draw(g,view)
    for p,i in STALL_POS {
        if !art_stall_visible(p,view) {continue}
        town_stall_object(p,i,g.high_contrast)
    }
    art_gate(GATE_TOWN.x,GATE_TOWN.y,"TO FARM",-1,g.high_contrast)
    town_waypost_draw(g,view)
    npc_world_draw(g,t,view)
}

art_animal_visible :: proc(p:rl.Vector2,view:Draw_View)->bool {
    // Covers the rounded shadow, bobbing sprites, and both status markers.
    return draw_view_hits(view,p.x-18,p.y-36,p.x+18,p.y+20)
}
art_animal_hungry :: proc(a:Animal,clock:f32)->bool {
    return a.kind!=.None && a.progress<1 && !animal_ration_pending(a) && !night(clock)
}
art_farm_animals :: proc(g: ^Game, t: f32,legacy_animals:=false,view:Draw_View={},clean:=false) {
    shelter:=animal_shelter_amount(g)
    sheltered:=shelter>=0.94
    visible_ready: [Beast]bool
    places: [20]rl.Vector2
    places_ready:=false
    for a,i in g.animals {
        if a.kind == .None { continue }
        if sheltered && a.kind != .Duck {
            if a.progress>=1 && !visible_ready[a.kind] {
                p := pen_pos(a.kind)
                if !draw_view_hits(view,p.x+20,p.y-46,p.x+32,p.y-34) {continue}
                if clean {
                    art_dot(p.x+26,p.y-40,5.5,art_deep)
                    art_dot(p.x+26,p.y-40,3.6,art_gold)
                } else {farm_world_badge(.Ready,p.x+26,p.y-40,5.5,g.high_contrast)}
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
        cue:=farm_world_animal_cue(a,g.clock)
        if a.kind == .Bee {
            if !art_farm_bee_sprite(p,t,i,!night(g.clock),g.high_contrast) {
                art_dot(p.x,p.y,4,art_gold)
                art_line(p.x,p.y-3,p.x,p.y+3,1.5,art_ink)
                art_dot(p.x+2,p.y-3,2,rl.Fade(art_cream,0.8))
            }
            if clean {
                if a.progress>=1 {art_dot(p.x,p.y-11,2.3,art_gold)}
            } else {farm_world_badge(cue,p.x,p.y-11,5.5,g.high_contrast)}
        } else {
            drawn:=false
            if a.kind==.Chicken {
                drawn=art_farm_chicken_sprite(p,t,i,!night(g.clock),clean && a.progress>=1)
            } else {
                drawn=art_farm_livestock_sprite(a.kind,p,t,i,!night(g.clock),shelter,clean && a.progress>=1)
            }
            if !drawn {
                art_animal(p.x,p.y,t*4+f32(i),int(a.kind)-1,clean && a.progress>=1)
            }
            if clean {
                if art_animal_hungry(a,g.clock) {art_dot(p.x+10,p.y-23,2.3,art_clay)}
            } else {
                if cue==.Ready {farm_world_badge(cue,p.x,p.y-28,5.5,g.high_contrast)}
                else if cue==.Hungry {farm_world_badge(cue,p.x+10,p.y-23,5.5,g.high_contrast)}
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
    case .Festival_Board: p=FESTIVAL_PLAZA_POINT;size=22
    case .None,.NPC: return
    }
    foot,door:=farm_structure_focus_foot(g.area,focus.kind,p)
    if door {
        radius:=f32(12)
        if g.high_contrast {scenery_hc_target(foot,radius,true);return}
        sides:=[2]f32{-1,1}
        for dx in sides {
            for dy in sides {
                art_pointer_corner(foot.x+dx*radius,foot.y+dy*radius,-dx,-dy,5,art_gold)
            }
        }
        return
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

art_pointer_pick :: proc(g: ^Game, camera: rl.Camera2D,notice:^rl.Rectangle=nil) -> (Target,rl.Vector2,bool) {
    // A stationary cursor is not a competing controller action. The input
    // handoff switches back immediately on the next real desktop edge.
    if pad_hint_ready() {return {},{},false}
    screen := rl.GetMousePosition()
    return inspect_world_pointer(g,camera,screen,shown_notice=notice)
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
    foot,door:=farm_structure_focus_foot(g.area,target.kind,center)
    radius := clamp(28*camera.zoom,20,52)
    if target.kind!=.Plot {
        if !door {
            foot.y+=30
            if target.kind!=.Gate {foot.x+=26}
        }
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

art_lanterns :: proc(g: ^Game, camera: rl.Camera2D, elapsed,light_clock:f32) {
    strength := clamp((light_clock-435)/45,0,1)
    if strength <= 0 { return }
    if g.area==.Town {
        for p in STALL_POS {
            town_lantern_object({p.x-32,p.y-43},camera,elapsed,strength,g.high_contrast)
        }
        town_lantern_object({GATE_TOWN.x+27,GATE_TOWN.y-37},camera,elapsed,strength,g.high_contrast)
        town_lantern_object({735,421},camera,elapsed,strength,g.high_contrast)
        town_lantern_object({882,421},camera,elapsed,strength,g.high_contrast)
    } else {
        stations := [2]rl.Vector2{BED_POS,PROCESS_POS}
        for p in stations {
            art_glowing_lamp({p.x-24,p.y-37},camera,elapsed,strength)
            art_glowing_lamp({p.x+24,p.y-37},camera,elapsed,strength)
        }
        art_glowing_lamp({GATE_FARM.x-27,GATE_FARM.y-37},camera,elapsed,strength)
    }
}

Weather_Particle_Seed :: struct {x,y,speed:f32}
@(private) weather_seed_cache:[18]Weather_Particle_Seed
@(private) weather_seeds_ready:bool
weather_seed_generate :: proc(i:int)->Weather_Particle_Seed {
    return {art_noise(i+1270),art_noise(i+1420),art_noise(i+1600)}
}
weather_particle_seeds :: proc()->^[18]Weather_Particle_Seed {
    if !weather_seeds_ready {
        for &p,i in weather_seed_cache {p=weather_seed_generate(i)}
        weather_seeds_ready=true
    }
    return &weather_seed_cache
}

art_forecast_weather :: proc(day: int, elapsed: f32, contrast:=false,preview:=Studio_Weather.Live) {
    sky := studio_weather_resolve(day,preview)
    if sky==.Clear { return }
    width, height := rl.GetScreenWidth(), rl.GetScreenHeight()
    rl.DrawRectangle(0,0,width,height,studio_weather_tint(day,preview))
    if sky==.Cloudy { return }
    w, h := f32(width), f32(height)
    for particle,i in weather_particle_seeds()^ {
        x,y,speed:=particle.x,particle.y,particle.speed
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

render_world :: proc(g: ^Game, camera: rl.Camera2D, elapsed: f32, festival_clock:=f32(-1), clean:=false, walk:^Walk_Route=nil,full_view:=false,precision:=false,sky:=Studio_Weather.Live,pointer_hint:^Render_Frame_Pointer=nil,legacy_animals:=false,light_override:=f32(-1),weather_override:=f32(-1),chore_marker:=Farm_Chore_Marker{},notice:^rl.Rectangle=nil) {
    if pointer_hint!=nil {pointer_hint^={}}
    town := g.area == .Town
    theme := 229 if town else 501
    view:=Draw_View{} if full_view else draw_view(camera,f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()))
    rl.BeginMode2D(camera)
    grass_drawn:=terrain_ground_grass_draw(g.area,season(g.day),view)
    art_lawn_view(i32(WORLD_W),i32(WORLD_H),theme,elapsed,view,!grass_drawn)
    light:=light_override if light_override>=0 else g.clock
    resolved_sky:=studio_weather_resolve(g.day,sky)
    world_cloud_shadows_draw(g.area,resolved_sky,light,elapsed,g.high_contrast,view)
    art_edges_view(town,season(g.day),view)
    if town {
        art_town_scene(g,elapsed,view)
        fair_clock:=g.clock if festival_clock<0 else festival_clock
        if festival_decor_open_at(g,fair_clock) {festival_draw_decor(g,elapsed,view)}
    } else {
        art_farm_scene(g,elapsed,view,clean)
        farm_chest_draw_world(g,elapsed,clean,view)
        art_farm_animals(g,elapsed,legacy_animals,view,clean)
        if !clean {art_ready_pens(g)}
    }
    seasonal_flowers_draw(g.area,g.day,g.high_contrast,view)
    world_autumn_wind_draw(g.area,g.day,resolved_sky,elapsed,g.high_contrast,view)
    hover:Target
    foot:rl.Vector2
    reachable:bool
    if !clean && !precision {
        if chore_marker.target.kind==.None || !farm_chores_world_hit(farm_chores_world_mark(g,chore_marker,camera),rl.GetMousePosition()) {
            hover,foot,reachable=art_pointer_pick(g,camera,notice)
        }
        if pointer_hint!=nil {pointer_hint^={target=hover,foot=foot,reachable=reachable,fresh=true}}
        if hover.kind==.None && g.panel==.None {
            key:=target_at(g,g.player)
            if pointer_hint!=nil {pointer_hint.key_target=key;pointer_hint.key_fresh=true}
            farm_batch_footprint_draw(g,key,bulk_held(),view)
            art_focus(g,elapsed,key)
        } else if reachable {
            farm_batch_footprint_draw(g,hover,bulk_held(),view)
        }
        walk_route_draw_world(walk,g,elapsed,view)
        quest_waypoint_world(g,elapsed)
        if chore_marker.target.kind!=.None {farm_chores_world_draw(chore_marker,g)}
    }
    weather_elapsed:=weather_override if weather_override>=0 else elapsed
    rain_impact_draw(resolved_sky,weather_elapsed,town,g.high_contrast,view)
    pond_firefly_draw(g.area,g.day,light,resolved_sky,elapsed,g.high_contrast,view)
    art_player_avatar(g,elapsed)
    art_air(WORLD_W,WORLD_H,elapsed,theme,view)
    rl.EndMode2D()
    if g.high_contrast {
        scenery_daylight(light,true)
        art_forecast_weather(g.day,weather_elapsed,true,sky)
    } else {
        art_forecast_weather(g.day,weather_elapsed,false,sky)
        scenery_daylight(light)
    }
    art_lanterns(g,camera,elapsed,light)
    farm_gate_forecast_draw(g,camera,clean)
    if !clean {farm_world_player_identity(g,camera)}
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
    hud_day_draw(g.day,x+16)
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
    hud_profile_slug_draw(g,r,text_color,marker)
}


art_hud_farm :: proc(g: ^Game) {
    art_info_card(16,16,258,87,g.high_contrast)
    place: cstring = "COZY HOLLOW"
    subtitle: cstring = "FARM"
    if g.area==.Town { subtitle = "SHOP TOWN" }
    art_text(place,31,30,24,art_cream)
    art_text(subtitle,32,62,15,art_leaf)
    hud_wallet_draw(g,subtitle)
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
art_hotbar_badge :: proc(g:^Game,x,y,w:f32,label:cstring,vi_label:string="") {
    fill:=art_gold
    ink:=art_ink
    if g.high_contrast {fill=SCENERY_HC_WHITE;ink=SCENERY_HC_INK}
    art_round(x,y,w,23,0.34,fill)
    if g.vi_ui && vi_label!="" {
        size:=hud_hotbar_vi_size(vi_label,i32(w)-6,14,10)
        vi_draw(vi_label,i32(x)+(i32(w)-vi_width(vi_label,size))/2,i32(y)+1,size,ink)
    } else {art_center(label,x+w/2,y+5,14,ink)}
}
hotbar_item_sprite_allowed :: proc(item:Item,custom,high_contrast:bool)->bool {
    // Custom seed initials are an established non-color identifier.
    return !high_contrast && !(custom && art_hotbar_seed_mark(item)!=nil)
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
            if !hotbar_item_sprite_allowed(item,true,g.high_contrast) ||
               !item_icon_draw(item,left+21,y+15) {
                art_hotbar_custom_icon(item,left+29,y+23,color)
            }
        } else {
            if selected && g.high_contrast {art_line(left+7,y+12,left+37,y+12,2,SCENERY_HC_INK)}
            art_text(cstring(&key_buf[0]),left+5,y+15,14,color)
            if !hotbar_item_sprite_allowed(item,false,g.high_contrast) ||
               !item_icon_draw(item,left+20,y+14) {
                art_tool_icon(item,left+28,y+22,color)
            }
        }
        hud_hotbar_count_draw(g,item,left,y,color)
    }
    return hover
}
art_hotbar_caption :: proc(g:^Game,x,y:f32,pinned:bool,hover:int) {
    item:=selected_item(g)
    item_x:=x+15
    preview:=g.bar_custom && !pinned && hover>=0 && hover!=g.slot
    if pinned {
        // Keep the original uncustomized BAG strip identical.
        if g.bar_custom || g.vi_ui || g.high_contrast {art_hotbar_badge(g,x+13,y+53,36,"BAG","Túi")}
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
    hud_hotbar_ink_caption(g,x,item_x,y,item,preview,pinned)
    if g.vi_ui {
        if g.bar_custom {art_hotbar_badge(g,x+249,y+53,66,"CUSTOM","Tùy chỉnh")}
        left:=x+324 if g.bar_custom else x+310 if pinned else x+192
        name_ink,_:=hud_hotbar_ink_palette(g.high_contrast)
        hint:=hud_hotbar_hint_vi(g.bar_custom || pinned,pad_hint_ready())
        size:=hud_hotbar_vi_size(hint,i32(x+453-left),14,11)
        vi_draw(hint,i32(left),i32(y)+53+(14-size)/2,size,name_ink)
        return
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

art_fit_action_hint :: proc(dst: []u8, hint: cstring, use_click: bool, available: f32, use_pad:=false) -> cstring {
    return action_hint_fit_utf8(dst,hint,use_click,available,use_pad)
}

art_hud_hint :: proc(g: ^Game, camera: rl.Camera2D, sw, sh: f32,precision:=false,pointer_hint:^Render_Frame_Pointer=nil,notice:^HUD_Frame_Notice=nil) {
    if g.panel==.None && !precision {
        target:Target
        pointer_world:rl.Vector2
        reachable:bool
        if pointer_hint!=nil && pointer_hint.fresh {
            target,pointer_world,reachable=pointer_hint.target,pointer_hint.foot,pointer_hint.reachable
        } else {
            target,pointer_world,reachable=art_pointer_pick(g,camera,&notice.rect if notice!=nil else nil)
        }
        using_pad:=pad_hint_ready()
        active:=target
        active_reach:=reachable
        device:=Hud_Action_Device.Pointer
        if target.kind==.None {
            active=pointer_hint.key_target if pointer_hint!=nil && pointer_hint.key_fresh else target_at(g,g.player)
            active_reach=true
            device=.Controller if using_pad else .Keyboard
        }
        bulletin_hint:=g.vi_ui && g.area==.Town && active.kind==.Festival_Board
        neighbor_vi:=""
        if g.vi_ui && active.kind==.NPC {
            _,neighbor_vi=hud_neighbor_prompt(g,active,active_reach,device)
        }
        batch:=bulk_held()
        chest_hint:=hud_chest_hint(g,active,pointer_world)
        chest_en,chest_vi:=hud_chest_copy(chest_hint,using_pad)
        hint:=hud_target_action(g,active,active_reach,batch,device)
        if chest_en!=nil {hint=chest_en}
        if hint==nil || len(string(hint))==0 {hint=hud_idle_hint(g,using_pad)}
        zone := hud_action_strip(sw,sh)
        fill := art_deep
        if (target.kind!=.None && !reachable) || chest_hint==.Far { fill=art_ink }
        if g.high_contrast {scenery_hc_card(zone.x,zone.y,zone.width,zone.height,0.37)}
        else {art_round(zone.x,zone.y,zone.width,zone.height,0.44,rl.Fade(fill,0.97))}
        scratch: [148]u8
        shown := art_fit_action_hint(scratch[:],hint,false,zone.width-44)
        if g.vi_ui && chest_vi!="" {
            vi_draw(chest_vi,i32((sw-f32(vi_width(chest_vi,15)))*0.5),i32(zone.y+2),15,art_cream)
        } else if neighbor_vi!="" {
            vi_draw(neighbor_vi,i32((sw-f32(vi_width(neighbor_vi,15)))*0.5),i32(zone.y+2),15,art_cream)
        } else if g.vi_ui && active.kind==.Stall {
            locale_hud_stall_draw(zone,active.index,active_reach,device)
        } else if g.vi_ui && farm_last_sow_notice(g,active,active_reach,batch) {
            vn:=farm_last_sow_vi(device)
            vi_draw(vn,i32((sw-f32(vi_width(vn,15)))*0.5),i32(zone.y+2),15,art_cream)
        } else if bulletin_hint {
            vn:="E: đọc bảng lễ hội"
            if target.kind==.Festival_Board {
                vn="Nhấp: đọc bảng lễ hội" if reachable else "Hãy lại gần bảng lễ hội"
            } else if using_pad {vn="A: đọc bảng lễ hội"}
            vi_draw(vn,i32((sw-f32(vi_width(vn,15)))*0.5),i32(zone.y+2),15,art_cream)
        } else {art_center(shown,sw/2,zone.y+7,17,art_cream)}
    }
    if notice!=nil {hud_frame_notice_paint(g,notice,sw)}
    else if photo_receipt_current(g) {photo_receipt_draw(g,sw,HUD_PHOTO_RECEIPT_TOP)}
    else {hud_notice_draw(g,sw,sh)}
}

art_hud_ledger :: proc(g: ^Game, sw: f32) {
    if g.area!=.Farm { return }
    summary := farm_ledger(g)
    x := (sw-342)/2
    art_info_card(x,16,342,47,g.high_contrast)
    if g.vi_ui {
        crops,animals:=farm_world_ledger_vi(summary)
        title,ink:=art_gold,art_cream
        if g.high_contrast {title,ink=SCENERY_HC_WHITE,SCENERY_HC_WHITE}
        vi_draw("Ô ĐẤT",i32(x)+12,19,12,title)
        vi_draw("VẬT NUÔI",i32(x)+12,39,12,title)
        size:=farm_world_ledger_text_size(crops,animals)
        vi_draw(crops,i32(x)+98,19,size,ink)
        vi_draw(animals,i32(x)+98,39,size,ink)
        return
    }
    art_text("PLOTS",x+12,24,14,art_gold)
    art_text("ANIMALS",x+12,43,14,art_gold)
    crops: [64]u8
    stock: [64]u8
    fmt.bprintf(crops[:63],"%d ready  /  %d growing  /  %d empty",summary.plots_ready,summary.plots_growing,summary.plots_empty)
    fmt.bprintf(stock[:63],"%d ready  /  %d fed  /  %d hungry",summary.animals_ready,summary.animals_working,summary.animals_hungry)
    art_text(cstring(&crops[0]),x+84,24,14,art_cream)
    art_text(cstring(&stock[0]),x+84,43,14,art_cream)
}

render_hud :: proc(g: ^Game, camera: rl.Camera2D = {},precision:=false,pointer_hint:^Render_Frame_Pointer=nil,notice:^HUD_Frame_Notice=nil) {
    sw, sh := f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight())
    if g.vi_ui {locale_hud_farm_draw(g)} else {art_hud_farm(g)}
    art_hud_profile(g)
    if g.vi_ui {locale_hud_time_draw(g,sw)} else {art_hud_time(g,sw)}
    art_hud_ledger(g,sw)
    art_hud_bottom(g,sw,sh)
    art_hud_hint(g,camera,sw,sh,precision,pointer_hint,notice)
    if !precision {quest_waypoint_hud(g)}
}




