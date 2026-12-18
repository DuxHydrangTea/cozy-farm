package cozy_farm_runtime

import "core:fmt"
import "core:math"
import rl "vendor:raylib"

CHORE_BLUE :: rl.Color{43,91,127,255}
Farm_Chore_Bearing :: struct {active:bool,direction:rl.Vector2}
Farm_Chore_Map_Mark :: struct {active:bool,pixel:rl.Vector2,flag:rl.Rectangle}
CHORE_MARK_RADIUS :: f32(12)
Farm_Chore_World_Mark :: struct {drawn:bool,stem,anchor:rl.Vector2,camera:rl.Camera2D}

farm_chores_world_vertices :: proc(point:rl.Vector2)->(stem,anchor:rl.Vector2) {
    return point+{0,-18},point+{24,-39}
}

farm_chores_world_mark :: proc(g:^Game,m:Farm_Chore_Marker,camera:rl.Camera2D)->(seen:Farm_Chore_World_Mark) {
    if m.target.kind==.None || !(camera.zoom>0) {return}
    point,valid:=farm_chores_marker_point(g,m)
    if !valid {return}
    seen.stem,seen.anchor=farm_chores_world_vertices(point)
    seen.drawn,seen.camera=true,camera
    return
}

farm_chores_world_hit :: proc(seen:Farm_Chore_World_Mark,at:rl.Vector2)->bool {
    if !seen.drawn {return false}
    world:=rl.GetScreenToWorld2D(at,seen.camera)
    d:=world-seen.anchor
    if abs(d.x)+abs(d.y)<=CHORE_MARK_RADIUS {return true}
    // Ignore clicks on precisely the painted stem, not on the crop center.
    line:=seen.anchor-seen.stem
    p:=world-seen.stem
    fraction:=clamp((p.x*line.x+p.y*line.y)/(line.x*line.x+line.y*line.y),0,1)
    return distance_sq(world,seen.stem+line*fraction)<=7
}

farm_chores_hint_rect :: proc(h:f32)->rl.Rectangle {return {16,h-89,214,31}}

farm_chores_bearing :: proc(g:^Game,m:Farm_Chore_Marker,camera:rl.Camera2D,w,h:f32)->(out:Farm_Chore_Bearing) {
    point,ok:=farm_chores_marker_point(g,m)
    if !ok || !draw_view(camera,w,h).valid {return}
    _,anchor:=farm_chores_world_vertices(point)
    flag:=rl.GetWorldToScreen2D(anchor,camera)
    radius:=CHORE_MARK_RADIUS*camera.zoom+2
    bounds:=rl.Rectangle{flag.x-radius,flag.y-radius,2*radius,2*radius}
    obscured:=bounds.x<0 || bounds.y<0 || bounds.x+bounds.width>w || bounds.y+bounds.height>h
    if !obscured {
        for r in hud_interaction_rects(g,w,h) {
            if r.width>0 && r.height>0 && rl.CheckCollisionRecs(r,bounds) {obscured=true;break}
        }
    }
    if !obscured {return}
    delta:=point-g.player
    distance:=math.sqrt(distance_sq(point,g.player))
    if distance<1 {return}
    out.active=true
    out.direction=delta/distance
    return
}

farm_chores_marker_name :: proc(m:Farm_Chore_Marker,vi:bool)->string {
    #partial switch m.target.kind {
    case .Plot:
        return fmt.tprintf("Ô %02d",m.target.index+1) if vi else fmt.tprintf("Plot %02d",m.target.index+1)
    case .Pen:
        i:=m.target.index
        if i>int(Beast.None) && i<len(BEAST_RULES) {
            b:=Beast(i)
            return care_beast_vi(b) if vi else string(beast_name(b))
        }
    }
    return ""
}

farm_chores_draw_bearing :: proc(s:^Session,m:Farm_Chore_Marker)->rl.Rectangle {
    g:=&s.game
    if m.target.kind==.None || s.window_pause.blocked {return {}}
    w,h:=f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight())
    b:=farm_chores_bearing(g,m,s.camera,w,h)
    if !b.active {return {}}
    r:=farm_chores_hint_rect(h)
    palette:=CHORE_BLUE if !g.high_contrast else SCENERY_HC_INK
    ink:=SCENERY_HC_WHITE
    art_round(r.x,r.y,r.width,r.height,0.44,palette)
    c:=rl.Vector2{r.x+17,r.y+r.height/2}
    wing:=rl.Vector2{-b.direction.y,b.direction.x}
    head:=c+b.direction*8
    for leg in -1..=1 {
        if leg!=0 {rl.DrawLineEx(head,c+b.direction*2+wing*f32(leg)*4,2,ink)}
    }
    rl.DrawLineEx(c-b.direction*6,head,1.8,ink)
    field_draft_text(g.vi_ui,fmt.tprintf("Temp: %s",farm_chores_marker_name(m,false)),
        fmt.tprintf("Dấu tạm: %s",farm_chores_marker_name(m,true)),r.x+31,r.y+8,r.width-39,14,ink)
    return r
}

farm_chores_map_marker :: proc(g:^Game,m:Farm_Chore_Marker,farm:rl.Rectangle)->(out:Farm_Chore_Map_Mark) {
    point,valid:=farm_chores_marker_point(g,m)
    if !valid {return}
    out.active=true
    out.pixel=quest_map_point(farm,point)
    // Keep the projected dot exact. Find a quadrant for the decorative flag
    // that leaves every real landmark's visible click center available.
    keepout:[len(Quest_Waypoint)+1]rl.Vector2
    count:=0
    for pin in Quest_Waypoint {
        if pin==.None {continue}
        area,p:=quest_landmark(g,pin)
        if area!=.Farm {continue}
        keepout[count]=quest_map_point(farm,p)+{0,3}
        count+=1
    }
    keepout[count]=quest_map_point(farm,g.player)
    count+=1
    offsets:=[8]rl.Vector2{{20,-13},{-20,-13},{20,13},{-20,13},{0,-25},{0,25},{28,0},{-28,0}}
    for offset in offsets {
        anchor:=out.pixel+offset
        flag:=rl.Rectangle{anchor.x-6,anchor.y-6,12,12}
        margin:=rl.Rectangle{flag.x-5,flag.y-5,flag.width+10,flag.height+10}
        if margin.x<farm.x || margin.y<farm.y ||
            margin.x+margin.width>farm.x+farm.width || margin.y+margin.height>farm.y+farm.height {continue}
        occupied:=false
        for p in keepout[:count] {
            if rl.CheckCollisionPointRec(p,margin) {occupied=true;break}
        }
        if !occupied {out.flag=flag;break}
    }
    return
}

farm_chores_flag_art :: proc(rect:rl.Rectangle,contrast:bool) {
    fill:=CHORE_BLUE if !contrast else SCENERY_HC_INK
    ink:=SCENERY_HC_WHITE
    x,y:=rect.x+2,rect.y+1
    art_line(x,y,x,y+10,1.9,ink)
    rl.DrawTriangle({x+1,y},{x+1,y+8},{x+10,y+4},ink)
    rl.DrawTriangle({x+2,y+1.8},{x+2,y+6.2},{x+7.4,y+4},fill)
}
farm_chores_map_draw_mark :: proc(g:^Game,m:Farm_Chore_Map_Mark) {
    if !m.active {return}
    ink:=CHORE_BLUE if !g.high_contrast else SCENERY_HC_INK
    art_dot(m.pixel.x,m.pixel.y,2.2,ink)
    if m.flag.width<=0 {return}
    rl.DrawLineEx(m.pixel,{m.flag.x+3,m.flag.y+10},1.4,ink)
    art_round(m.flag.x-1,m.flag.y-1,m.flag.width+3,m.flag.height+2,0.2,ink)
    farm_chores_flag_art(m.flag,g.high_contrast)
}

farm_chores_map_clear_rect :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+350,r.y+52,186,24}}

farm_chores_map_chrome :: proc(g:^Game,r:rl.Rectangle,m:Farm_Chore_Marker) {
    if !town_errand_is_map(g) {return}
    if _,valid:=farm_chores_marker_point(g,m);!valid {return}
    b:=farm_chores_map_clear_rect(r)
    paper:=CHORE_BLUE if !g.high_contrast else SCENERY_HC_INK
    art_round(b.x,b.y,b.width,b.height,0.22,paper)
    farm_chores_flag_art({b.x+7,b.y+6,12,12},g.high_contrast)
    pad:=pad_hint_ready()
    field_draft_text(g.vi_ui,"Clear temp mark / Y" if pad else "Clear temp mark / Del",
        "Bỏ dấu tạm / Y" if pad else "Bỏ dấu tạm / Del",b.x+24,b.y+6,b.width-30,13,SCENERY_HC_WHITE)
}

farm_chores_map_input :: proc(s:^Session)->bool {
    g:=&s.game
    if !town_errand_is_map(g) || s.chores.marker.target.kind==.None {return false}
    click:=frame_mouse_pressed(.LEFT)
    clear:=rl.IsKeyPressed(.DELETE) || pad_press(.RIGHT_FACE_UP)
    if !click && !clear {return false}
    r:=quest_panel_rect(true)
    mark:=farm_chores_map_marker(g,s.chores.marker,quest_map_views(r)[int(Area.Farm)])
    if !mark.active {return false}
    if click {
        at:=rl.GetMousePosition()
        if rl.CheckCollisionPointRec(at,farm_chores_map_clear_rect(r)) {
            s.chores.marker={}
            return true
        }
        if mark.flag.width>0 && rl.CheckCollisionPointRec(at,mark.flag) {
            // The pennant is a legend item, not a second quest pin target.
            return true
        }
    }
    if clear {
        s.chores.marker={}
        return true
    }
    return false
}

farm_chores_direct_rect :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+448,r.y+477,230,31}}

farm_chores_exit_to_field :: proc(s:^Session)->bool {
    if s.game.panel!=.Farm_Chores {return false}
    if _,ok:=farm_chores_marker_point(&s.game,s.chores.marker);!ok {return false}
    // Only dismiss the modal; never move the avatar or activate the mark.
    s.game.panel=.None
    return true
}
