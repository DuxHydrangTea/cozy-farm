package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Farm_World_Sign :: enum {Field, Farmhouse, Workshop, Hens, Ducks, Cows, Sheep, Apiary, Town_Gate}
farm_world_sign_copy :: proc(sign:Farm_World_Sign)->(cstring,string) {
    switch sign {
    case .Field: return "CROP FIELD","RUỘNG"
    case .Farmhouse: return "FARMHOUSE","NHÀ NÔNG TRẠI"
    case .Workshop: return "WORKSHOP","XƯỞNG"
    case .Hens: return "HENHOUSE","CHUỒNG GÀ"
    case .Ducks: return "DUCK POND","AO VỊT"
    case .Cows: return "DAIRY BARN","CHUỒNG BÒ"
    case .Sheep: return "SHEEP FOLD","CHUỒNG CỪU"
    case .Apiary: return "APIARY","TỔ ONG"
    case .Town_Gate: return "TO TOWN","ĐẾN PHỐ CHỢ"
    }
    return nil,""
}

farm_world_sign :: proc(sign:Farm_World_Sign,x,y:f32,vi,contrast:bool) {
    en,text:=farm_world_sign_copy(sign)
    if !vi {art_label(en,x,y,contrast);return}
    size:=i32(14)
    if contrast {size=15}
    text_width:=vi_width(text,size)
    width:=f32(text_width+19)
    light:=art_cream
    if contrast {
        scenery_hc_card(x-width/2,y,width,25,0.35)
        light=SCENERY_HC_WHITE
    } else {art_round(x-width/2,y,width,23,0.45,rl.Fade(art_deep,0.92))}
    vi_draw(text,i32(x-f32(text_width)/2),i32(y+2),size,light)
}

Farm_World_Cue :: enum {None, Locked, Ready, Hungry, Bag_Blocked, Partial}
farm_world_badge :: proc(cue:Farm_World_Cue,x,y,r:f32,contrast:bool) {
    if cue==.None {return}
    ink,highlight:=art_deep,art_cream
    if contrast {ink,highlight=SCENERY_HC_INK,SCENERY_HC_WHITE}
    art_dot(x,y,r,ink)
    if contrast {rl.DrawRing({x,y},r-0.7,r,0,360,24,highlight)}
    switch cue {
    case .None:
    case .Locked:
        art_round(x-r*0.43,y-r*0.04,r*0.86,r*0.52,0.28,highlight)
        art_line(x-r*0.25,y,x-r*0.25,y-r*0.5,1.2,highlight)
        art_line(x-r*0.25,y-r*0.5,x+r*0.25,y-r*0.5,1.2,highlight)
        art_line(x+r*0.25,y-r*0.5,x+r*0.25,y,1.2,highlight)
    case .Ready:
        art_line(x-r*0.44,y,x+r*0.44,y,1.7,highlight)
        art_line(x,y-r*0.44,x,y+r*0.44,1.7,highlight)
    case .Hungry:
        art_line(x-r*0.52,y-r*0.18,x-r*0.25,y+r*0.43,1.3,highlight)
        art_line(x-r*0.25,y+r*0.43,x+r*0.25,y+r*0.43,1.3,highlight)
        art_line(x+r*0.25,y+r*0.43,x+r*0.52,y-r*0.18,1.3,highlight)
    case .Bag_Blocked:
        art_line(x-r*0.38,y-r*0.38,x+r*0.38,y+r*0.38,1.7,highlight)
        art_line(x+r*0.38,y-r*0.38,x-r*0.38,y+r*0.38,1.7,highlight)
    case .Partial:
        art_line(x-r*0.44,y,x+r*0.44,y,1.7,highlight)
    }
}

farm_world_plot_cue :: proc(g:^Game,index:int)->Farm_World_Cue {
    if index<0 || index>=len(g.plots) {return .None}
    if index>=plot_capacity(g.level) {return .Locked}
    p:=g.plots[index]
    if p.crop==.None || p.growth<1 {return .None}
    return .Bag_Blocked if g.inv[crop_produce(p.crop)]>=INV_LIMIT else .Ready
}

farm_world_animal_cue :: proc(a:Animal,clock:f32)->Farm_World_Cue {
    if a.kind==.None {return .None}
    if a.progress>=1 {return .Ready}
    if art_animal_hungry(a,clock) {return .Hungry}
    return .None
}

farm_world_badge_outline :: proc(x,y,w,h:f32,ink:rl.Color) {
    art_line(x,y,x+w,y,1,ink)
    art_line(x+w,y,x+w,y+h,1,ink)
    art_line(x+w,y+h,x,y+h,1,ink)
    art_line(x,y+h,x,y,1,ink)
}

farm_world_unlock_badge :: proc(x,y:f32,b:Beast,vi,contrast:bool) {
    level:=beast_unlock(b)
    fill,ink:=art_deep,art_cream
    if contrast {fill,ink=SCENERY_HC_INK,SCENERY_HC_WHITE}
    width:=f32(59)
    art_round(x-8,y-10,width,21,0.24,fill)
    if contrast {farm_world_badge_outline(x-8,y-10,width,21,ink)}
    farm_world_badge(.Locked,x+2,y,6,contrast)
    if vi {vi_draw(fmt.tprintf("Cấp %d",level),i32(x+11),i32(y-9),11,ink)}
    else {rl.DrawText(fmt.ctprintf("Lv. %d",level),i32(x+11),i32(y-6),12,ink)}
}

Farm_World_Pen :: struct {total,collectible:int,cue:Farm_World_Cue}

farm_world_pen_readiness :: proc(g:^Game)->(pens:[Beast]Farm_World_Pen) {
    for a in g.animals {
        if a.kind!=.None && a.progress>=1 {pens[a.kind].total+=1}
    }
    fertilizer_room:=max(0,INV_LIMIT-g.inv[.Fertilizer])
    for b in Beast {
        if b==.None || pens[b].total==0 {continue}
        product_room:=max(0,INV_LIMIT-g.inv[beast_product(b)])
        ready:=&pens[b]
        ready.collectible=min(ready.total,product_room,fertilizer_room)
        ready.cue=.Ready if ready.collectible==ready.total else .Partial
        if ready.collectible==0 {ready.cue=.Bag_Blocked}
    }
    return
}

farm_world_pen_badge :: proc(x,y:f32,ready:Farm_World_Pen,contrast:bool) {
    if ready.total==0 {return}
    fill,ink:=art_deep,art_cream
    if contrast {fill,ink=SCENERY_HC_INK,SCENERY_HC_WHITE}
    label:=fmt.ctprintf("%d",ready.total)
    if ready.cue!=.Ready {label=fmt.ctprintf("%d/%d",ready.collectible,ready.total)}
    width:=f32(rl.MeasureText(label,13)+26)
    art_round(x,y,width,23,0.33,fill)
    if contrast {farm_world_badge_outline(x,y,width,23,ink)}
    farm_world_badge(ready.cue,x+10,y+11,6,contrast)
    rl.DrawText(label,i32(x+20),i32(y+5),13,ink)
}

farm_world_identity_points :: proc(p:rl.Vector2,zoom,w,h:f32)->(left,right:rl.Vector2,ok:bool) {
    if !(w>=20 && h>=20 && zoom>0 && zoom<10 && p.x>=0 && p.x<w && p.y>=0 && p.y<h) {return}
    half:=clamp(13*zoom,8,18)
    lift:=clamp(5*zoom,3,9)
    return {p.x-half,p.y+lift},{p.x+half,p.y+lift},true
}

farm_world_player_identity :: proc(g:^Game,camera:rl.Camera2D) {
    if !g.high_contrast || g.panel!=.None {return}
    p:=rl.GetWorldToScreen2D(g.player,camera)
    left,right,ok:=farm_world_identity_points(p,camera.zoom,f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()))
    if !ok {return}
    widths:=[2]f32{5,2}
    for width in widths {
        color:=SCENERY_HC_INK if width>2 else SCENERY_HC_WHITE
        art_line(left.x+5,left.y,left.x,left.y,width,color)
        art_line(left.x,left.y,left.x,left.y-5,width,color)
        art_line(right.x-5,right.y,right.x,right.y,width,color)
        art_line(right.x,right.y,right.x,right.y-5,width,color)
    }
}

farm_world_ledger_vi :: proc(summary:Farm_Ledger)->(crops,animals:string) {
    return fmt.tprintf("Chín %d / Lớn %d / Trống %d",summary.plots_ready,summary.plots_growing,summary.plots_empty),
        fmt.tprintf("Sẵn %d / Đã ăn %d / Đói %d",summary.animals_ready,summary.animals_working,summary.animals_hungry)
}

FARM_WORLD_LEDGER_TEXT_RAIL :: i32(232)
farm_world_ledger_text_size :: proc(crops,animals:string)->i32 {
    size:=i32(13)
    for size>11 && (vi_width(crops,size)>FARM_WORLD_LEDGER_TEXT_RAIL ||
        vi_width(animals,size)>FARM_WORLD_LEDGER_TEXT_RAIL) {size-=1}
    return size
}
