package cozy_farm_runtime

import "core:fmt"
import "core:math"
import "core:testing"
import rl "vendor:raylib"

Route_ETA :: struct {shown,reached,available,to_gate:bool,seconds:int}

walk_route_eta :: proc(s:^Session)->Route_ETA {
    if s==nil {return {}}
    g:=&s.game
    pin:=g.guide.pin
    if !s.walk_line || s.focus_active || s.window_pause.blocked || s.studio.active ||
       s.fade>0 || g.panel!=.None || pin<=.None || pin>.Corner_Flowers {return {}}
    if s.walk_pin!=pin || s.walk_area!=g.area {return {shown=true}}
    area,_:=quest_landmark(g,pin)
    to_gate:=area!=g.area
    path:=&s.walk_path
    if !path.found {return {shown=true,to_gate=to_gate}}
    if path.count==0 {return {shown=true,available=true,reached=true,to_gate=to_gate}}
    if !walk_route_art_current(path) || !walk_route_segment_clear(g.area,g.player,path.points[0]) {
        return {shown=true,to_gate=to_gate}
    }
    remaining:=path.art.total+math.sqrt(distance_sq(g.player,path.points[0]))
    return {shown=true,available=true,reached=remaining<4,to_gate=to_gate,
        seconds=int(math.ceil(remaining/WALKING_SPEED))}
}

walk_route_eta_copy :: proc(eta:Route_ETA,vi:bool)->string {
    if !eta.available {return "Đường đi: --" if vi else "Route: --"}
    if eta.reached {
        if eta.to_gate {return "Đã tới cổng" if vi else "At the gate"}
        return "Đã đến điểm ghim" if vi else "At the pin"
    }
    if vi {
        return fmt.tprintf("Tới cổng: ~%d giây",eta.seconds) if eta.to_gate else fmt.tprintf("Đi bộ: ~%d giây",eta.seconds)
    }
    return fmt.tprintf("To gate: ~%d s",eta.seconds) if eta.to_gate else fmt.tprintf("Walk: ~%d s",eta.seconds)
}

walk_route_eta_rect :: proc(w,h:f32)->rl.Rectangle {
    if w<600 || h<430 {return {}}
    // Above the existing chores bearing and pinned target badges.
    return {16,h-124,210,26}
}

walk_route_eta_draw :: proc(s:^Session) {
    eta:=walk_route_eta(s)
    if !eta.shown {return}
    r:=walk_route_eta_rect(f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()))
    if r.width<=0 {return}
    g:=&s.game
    art_info_card(r.x,r.y,r.width,r.height,g.high_contrast)
    ink:=SCENERY_HC_WHITE if g.high_contrast else art_cream
    label:=walk_route_eta_copy(eta,g.vi_ui)
    if g.vi_ui {
        vi_draw(label,i32(r.x)+10,i32(r.y)+1,13,ink)
    } else {
        art_text(fmt.ctprintf("%s",label),r.x+10,r.y+5,15,ink)
    }
}

// root-odin-test: walk_route_eta_headless_test
walk_route_eta_headless_test :: proc(t:^testing.T) {
    g:=new_game()
    g.guide.pin=.Market
    s:=Session{game=g,walk_line=true}
    waiting:=walk_route_eta(&s)
    testing.expect(t,waiting.shown && !waiting.available)
    route_refresh(&s,0)
    eta:=walk_route_eta(&s)
    testing.expect(t,eta.shown && eta.available && eta.to_gate && eta.seconds>0)
    testing.expect(t,s.game==g)
    s.game.area=.Town
    s.game.player=TOWN_START
    testing.expect(t,!walk_route_eta(&s).available)
    route_refresh(&s,0)
    local:=walk_route_eta(&s)
    testing.expect(t,local.shown && local.available && !local.to_gate && local.seconds>0)
    s.game.panel=.Map
    testing.expect(t,!walk_route_eta(&s).shown)
    s.game.panel=.None
    s.walk_path={}
    testing.expect(t,walk_route_eta(&s).shown && !walk_route_eta(&s).available)
    s.walk_path.found=true
    testing.expect(t,walk_route_eta(&s).reached)
    s.walk_line=false
    testing.expect(t,!walk_route_eta(&s).shown)
    rect:=walk_route_eta_rect(960,600)
    bearing:=farm_chores_hint_rect(600)
    testing.expect(t,rect.y+rect.height<bearing.y && rect.x+rect.width<960/2)
    samples:=[4]Route_ETA{{shown=true},{shown=true,available=true,seconds=999},
        {shown=true,available=true,to_gate=true,seconds=999},{shown=true,available=true,reached=true}}
    for kind in samples {
        vi:=walk_route_eta_copy(kind,true)
        testing.expect(t,vi_supported(vi) && vi_width(vi,13)<i32(rect.width)-20)
    }
}
