package cozy_farm_runtime

import "core:testing"
import rl "vendor:raylib"

Map_Marker_Icon :: enum {You,Pin,Focus}

map_marker_icon :: proc(p:rl.Vector2,kind:Map_Marker_Icon,size:f32,ink:rl.Color) {
    x,y:=p.x,p.y
    d:=size
    switch kind {
    case .You:
        rl.DrawRing(p,d-1.5,d,0,360,20,ink)
        art_line(x-d-3,y,x-d+1,y,1.8,ink)
        art_line(x+d-1,y,x+d+3,y,1.8,ink)
        art_line(x,y-d-3,x,y-d+1,1.8,ink)
        art_line(x,y+d-1,x,y+d+3,1.8,ink)
    case .Pin:
        art_line(x,y-d,x+d,y,2,ink)
        art_line(x+d,y,x,y+d,2,ink)
        art_line(x,y+d,x-d,y,2,ink)
        art_line(x-d,y,x,y-d,2,ink)
    case .Focus:
        // Four square corners are visually distinct from the pin diamond.
        for i in -1..=1 {
            if i==0 {continue}
            for j in -1..=1 {
                if j==0 {continue}
                dx,dy:=f32(i),f32(j)
                art_line(x+dx*d,y+dy*d,x+dx*(d-4),y+dy*d,1.7,ink)
                art_line(x+dx*d,y+dy*d,x+dx*d,y+dy*(d-4),1.7,ink)
            }
        }
    }
}

map_legend_draw :: proc(g:^Game,r:rl.Rectangle) {
    en:=[3]cstring{"You","Pin","Focus"}
    vi:=[3]string{"Bạn","Ghim","Đang chọn"}
    for icon in Map_Marker_Icon {
        i:=int(icon)
        x:=r.x+33+f32(i)*99
        map_marker_icon({x,r.y+63},icon,6,Q_DARK)
        locale_ui_text(g.vi_ui,en[i],vi[i],i32(x)+13,i32(r.y)+(51 if g.vi_ui else 55),14,Q_MUTED)
    }
}

map_caption_box :: proc(view:rl.Rectangle,p:rl.Vector2,w,h:f32,used:[]rl.Rectangle)->(rl.Rectangle,bool) {
    if w<=0 || h<=0 || w>view.width-8 || h>view.height-8 {return {},false}
    xs:=[9]f32{p.x-w*0.5,p.x-w*0.5,p.x+12,p.x-w-12,p.x-w*0.5,p.x+12,p.x-w-12,p.x+12,p.x-w-12}
    ys:=[9]f32{p.y+12,p.y-h-12,p.y-h*0.5,p.y-h*0.5,p.y+23,p.y+7,p.y+7,p.y-h-7,p.y-h-7}
    for x,i in xs {
        box:=rl.Rectangle{clamp(x,view.x+4,view.x+view.width-w-4),
            clamp(ys[i],view.y+4,view.y+view.height-h-4),w,h}
        hit:=false
        for other in used {
            if rl.CheckCollisionRecs(box,other) {hit=true;break}
        }
        if !hit {return box,true}
    }
    return {},false
}

Map_Marker_Row :: struct {world:rl.Vector2,pixel:rl.Vector2,area:Area,mark:Quest_Waypoint}

map_view_marks :: proc(g:^Game,views:[2]rl.Rectangle,temporary:=Farm_Chore_Marker{}) {
    rows:[int(Quest_Waypoint.Corner_Flowers)]Map_Marker_Row
    total:=0
    used:[2][2*int(Quest_Waypoint.Corner_Flowers)+4]rl.Rectangle
    seen:=[2]int{1,1}
    for view,i in views {used[i][0]={view.x+4,view.y+4,110,24}}
    for pin in Quest_Waypoint {
        // Corners are selected only in their own discovery panel. Render a marker
        // here only for the explicitly pinned destination.
        if pin==.None || (pin>.Plaza && pin!=g.guide.pin) {continue}
        area,pos:=quest_landmark(g,pin)
        q:=quest_map_point(views[int(area)],pos)
        rows[total]={pos,q,area,pin}
        total+=1
        radius:=f32(8)
        if (g.guide.keyboard && g.guide.focus==pin) || g.guide.pin==pin {radius=11}
        idx:=int(area)
        used[idx][seen[idx]]={q.x-radius,q.y-radius,radius*2,radius*2}
        seen[idx]+=1
        map_draw_marker(g,q,pin)
    }
    player:=quest_map_point(views[int(g.area)],g.player)
    area:=int(g.area)
    used[area][seen[area]]={player.x-9,player.y-9,18,18}
    seen[area]+=1
    farm:=int(Area.Farm)
    chore:=farm_chores_map_marker(g,temporary,views[farm])
    if chore.active {
        if chore.flag.width>0 {
            used[farm][seen[farm]]=chore.flag
            seen[farm]+=1
        }
        farm_chores_map_draw_mark(g,chore)
    }
    hover:=quest_map_pick(g,views,rl.GetMousePosition())
    // A pinned, focused, or hovered destination has first claim on caption
    // space. Low-priority crowded captions never obscure those choices.
    for pass in 0..<2 {
        for row in rows[:total] {
            important:=row.mark==g.guide.pin || row.mark==hover ||
                (g.guide.keyboard && row.mark==g.guide.focus)
            if important!=(pass==0) {continue}
            idx:=int(row.area)
            en:=quest_waypoint_label(row.mark)
            vi:=map_waypoint_vi(row.mark)
            size:=i32(13)
            width:=rl.MeasureText(en,size) if !g.vi_ui else vi_width(vi,size)
            height:=size+2 if !g.vi_ui else vi_line_height(size)
            box,ok:=map_caption_box(views[idx],row.pixel,f32(width)+2,f32(height),used[idx][:seen[idx]])
            if !ok {continue}
            used[idx][seen[idx]]=box
            seen[idx]+=1
            ink:=SCENERY_HC_INK if g.high_contrast else Q_DARK
            locale_ui_text(g.vi_ui,en,vi,i32(box.x)+1,i32(box.y),size,ink)
        }
    }
    palette:=SCENERY_HC_INK if g.high_contrast else Q_RED
    art_dot(player.x,player.y,3,palette)
    map_marker_icon(player,.You,6,palette)
}

map_draw_marker :: proc(g:^Game,pos:rl.Vector2,mark:Quest_Waypoint) {
    pin:=g.guide.pin==mark
    focus:=g.guide.keyboard && g.guide.focus==mark
    dot:=Q_GREEN
    if mark==.Farm_Gate || mark==.Town_Gate {dot=Q_GOLD}
    if mark==.Mira {dot=QUEST_NPCS[0].tint}
    if mark==.Theo {dot=QUEST_NPCS[1].tint}
    ink:=Q_DARK
    if g.high_contrast {ink,dot=SCENERY_HC_INK,SCENERY_HC_WHITE}
    art_dot(pos.x,pos.y,5,ink)
    art_dot(pos.x,pos.y,3,dot)
    if pin {map_marker_icon(pos,.Pin,8,ink)}
    if focus {map_marker_icon(pos,.Focus,11,ink)}
}

// root-odin-test: map_caption_layout_test
map_caption_layout_test :: proc(t:^testing.T) {
    view:=rl.Rectangle{44,117,429,142}
    box,ok:=map_caption_box(view,{80,view.y+view.height-5},70,23,nil)
    testing.expect(t,ok && box.y>=view.y+4 && box.y+box.height<=view.y+view.height-4,
        "label at lower edge stays inside the map")
    initial,has_first:=map_caption_box(view,{120,170},79,22,nil)
    used:=[1]rl.Rectangle{initial}
    next,found:=map_caption_box(view,{122,171},72,22,used[:])
    testing.expect(t,has_first && found && !rl.CheckCollisionRecs(initial,next),
        "adjacent markers can place captions without overlapping")
    _,invalid:=map_caption_box(view,{200,150},view.width+2,24,nil)
    testing.expect(t,!invalid,"overwide labels never draw outside the view")
}
