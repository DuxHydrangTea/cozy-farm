package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

// Reachable ground south of the fountain body, away from both NPC talk hubs.
FESTIVAL_PLAZA_POINT :: rl.Vector2{FOUNTAIN_POS.x,FOUNTAIN_POS.y+56}
FESTIVAL_BULLETIN_REACH :: f32(42)
Festival_Visit :: struct {valid:bool,area:Area,origin:rl.Vector2,farm,town:Town_Errand_Leg}
Festival_Arrival :: enum {Unavailable,Early,Open,Late}

festival_arrival_phase :: proc(clock:f32)->Festival_Arrival {
    if !(clock>=0) {return .Unavailable}
    if clock<FESTIVAL_OPEN {return .Early}
    if clock<FESTIVAL_CLOSE {return .Open}
    return .Late
}

festival_visit_pump :: proc(s:^Session) {
    g:=&s.game
    phase:=festival_phase(g)
    if phase!=.Before_Open && phase!=.Open {return}
    v:=&s.festival_visit
    if !v.valid || v.area!=g.area || v.origin!=g.player {
        v^={valid=true,area=g.area,origin=g.player}
        if g.area==.Town {v.farm={state=.Found}}
    }
    // At most one path search per update; the display never runs pathfinding.
    if v.farm.state==.Pending {v.farm=town_errand_leg(.Farm,g.player,GATE_FARM);return}
    if v.farm.state==.No_Path || v.town.state!=.Pending {return}
    start:=TOWN_START if g.area==.Farm else g.player
    v.town=town_errand_leg(.Town,start,FESTIVAL_PLAZA_POINT)
}

festival_arrival_copy :: proc(g:^Game,v:Festival_Visit,vi:bool)->string {
    phase:=festival_phase(g)
    if phase!=.Before_Open && phase!=.Open {return ""}
    if !v.valid || v.area!=g.area || v.origin!=g.player {
        return "Đang tính đường đến quảng trường..." if vi else "Measuring the route to the plaza..."
    }
    total:=town_errand_leg_join(v.farm,v.town)
    if total.state==.Pending {return "Đang tính đường đến quảng trường..." if vi else "Measuring the route to the plaza..."}
    if total.state!=.Found {return "Không tìm được đường đi đến quảng trường." if vi else "No walkable route to the plaza."}
    walk,sprint:=g.clock+total.world_units/WALKING_SPEED,g.clock+total.world_units/SPRINTING_SPEED
    aw,ar:=festival_arrival_phase(walk),festival_arrival_phase(sprint)
    words:=[Festival_Arrival]string{.Early="early",.Open="open",.Late="too late",.Unavailable="unavailable"}
    local:=[Festival_Arrival]string{.Early="chưa mở",.Open="đang mở",.Late="quá muộn",.Unavailable="chưa rõ"}
    wm,sm:=festival_vi_minute(walk),festival_vi_minute(sprint)
    return fmt.tprintf("Đi đến %02d:%02d (%s) | Chạy đến %02d:%02d (%s)",wm/60,wm%60,local[aw],sm/60,sm%60,local[ar]) if vi else
        fmt.tprintf("Walk arrives %02d:%02d (%s) | Sprint %02d:%02d (%s)",wm/60,wm%60,words[aw],sm/60,sm%60,words[ar])
}

festival_board_rect :: proc()->rl.Rectangle {
    r,_:=read_panel_bounds(.Festival,false,rl.GetScreenWidth(),rl.GetScreenHeight())
    return r
}
festival_pin_rect :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+r.width-228,r.y+383,202,34}}

festival_pin_caption_vi :: proc(pad,pinned:bool)->string {
    if pinned {return "Đã ghim"}
    return "A: ghim" if pad else "Enter: ghim"
}

festival_pin_plaza :: proc(g:^Game) {
    g.guide.pin,g.guide.focus,g.guide.keyboard=.Plaza,.Plaza,false
    g.guide.roadmap_pin={}
}

festival_board_input :: proc(s:^Session) {
    festival_visit_pump(s)
    if frame_pointer_guard {return}
    if frame_mouse_pressed(.LEFT) {
        if rl.CheckCollisionPointRec(rl.GetMousePosition(),festival_pin_rect(festival_board_rect())) {
            festival_pin_plaza(&s.game)
        }
        return
    }
    if ui_accept() {festival_pin_plaza(&s.game)}
}

festival_bulletin_visible :: proc(p:rl.Vector2,view:Draw_View)->bool {
    return draw_view_hits(view,p.x-22,p.y-40,p.x+22,p.y+13)
}

festival_bulletin_draw :: proc(g:^Game,view:Draw_View) {
    p:=FESTIVAL_PLAZA_POINT
    if !festival_bulletin_visible(p,view) {return}
    if town_bulletin_sprite(p,g.high_contrast) {
        // Keep a small paper cue so this still reads as the notice board.
        art_round(p.x-5,p.y-27,10,6,0.24,art_cream)
        art_line(p.x-3,p.y-25,p.x+3,p.y-25,0.80,art_umber)
        art_line(p.x-3,p.y-23,p.x+2,p.y-23,0.80,art_umber)
        return
    }
    dark,face:=art_umber,art_cream
    if g.high_contrast {dark,face=SCENERY_HC_INK,SCENERY_HC_WHITE}
    art_round(p.x-3,p.y-13,6,15,0.25,dark)
    art_round(p.x-13,p.y-29,26,20,0.26,dark)
    art_round(p.x-10,p.y-26,20,14,0.21,face)
    art_line(p.x-5,p.y-23,p.x+5,p.y-23,1.2,dark)
    art_line(p.x-5,p.y-19,p.x+5,p.y-19,1.2,dark)
    art_line(p.x-5,p.y-15,p.x+1,p.y-15,1.2,dark)
}
