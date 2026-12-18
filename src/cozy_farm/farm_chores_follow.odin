package cozy_farm_runtime

import "core:fmt"
import "core:math"
import rl "vendor:raylib"

CHORE_BLUE :: rl.Color{43,91,127,255}
Farm_Chore_Bearing :: struct {active:bool,direction:rl.Vector2}
Farm_Chore_Map_Mark :: struct {active:bool,pixel:rl.Vector2,flag:rl.Rectangle}

farm_chores_hint_rect :: proc(h:f32)->rl.Rectangle {return {16,h-89,214,31}}

farm_chores_bearing :: proc(g:^Game,m:Farm_Chore_Marker,camera:rl.Camera2D,w,h:f32)->(out:Farm_Chore_Bearing) {
    point,ok:=farm_chores_marker_point(g,m)
    if !ok || !draw_view(camera,w,h).valid {return}
    flag:=rl.GetWorldToScreen2D(point+{24,-39},camera)
    if flag.x>=15 && flag.y>=15 && flag.x<=w-15 && flag.y<=h-15 {return}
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
    // Offset the pennant so even a guide pin on this very tile keeps its
    // own shape and exact center hit area. The stem still identifies the tile.
    sign:f32=1 if out.pixel.x+28<farm.x+farm.width else -1
    anchor:=out.pixel+{20*sign,-13}
    out.flag={anchor.x-6,anchor.y-6,12,12}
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
    rl.DrawLineEx(m.pixel,{m.flag.x+3,m.flag.y+10},1.4,ink)
    art_dot(m.pixel.x,m.pixel.y,2.2,ink)
    art_round(m.flag.x-1,m.flag.y-1,m.flag.width+3,m.flag.height+2,0.2,ink)
    farm_chores_flag_art(m.flag,g.high_contrast)
}

farm_chores_map_clear_rect :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+350,r.y+52,186,24}}

farm_chores_map_chrome :: proc(g:^Game,r:rl.Rectangle,m:Farm_Chore_Marker) {
    if !town_errand_is_map(g) {return}
    mark:=farm_chores_map_marker(g,m,quest_map_views(r)[int(Area.Farm)])
    if !mark.active {return}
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
    r:=quest_panel_rect(true)
    mark:=farm_chores_map_marker(g,s.chores.marker,quest_map_views(r)[int(Area.Farm)])
    if !mark.active {return false}
    if frame_mouse_pressed(.LEFT) {
        at:=rl.GetMousePosition()
        if rl.CheckCollisionPointRec(at,farm_chores_map_clear_rect(r)) {
            s.chores.marker={}
            return true
        }
        if rl.CheckCollisionPointRec(at,mark.flag) {
            // The pennant is a legend item, not a second quest pin target.
            return true
        }
    }
    if rl.IsKeyPressed(.DELETE) || pad_press(.RIGHT_FACE_UP) {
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
