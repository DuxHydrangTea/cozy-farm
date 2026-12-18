package cozy_farm_runtime

import "core:testing"
import rl "vendor:raylib"

FARM_GATE_FORECAST_REACH :: f32(112)
Farm_Gate_Forecast :: struct {kind:Weather,next_day:bool,shown:bool}

farm_gate_forecast :: proc(g:^Game,clean:bool)->Farm_Gate_Forecast {
    if clean || g.panel!=.None || g.area!=.Farm ||
       distance_sq(g.player,GATE_FARM)>FARM_GATE_FORECAST_REACH*FARM_GATE_FORECAST_REACH {return {}}
    if g.day>=LAST_PLAYABLE_DAY {return {shown=true}}
    return {kind=weather(g.day+1),next_day=true,shown=true}
}

farm_gate_forecast_copy :: proc(f:Farm_Gate_Forecast)->(en:cstring,vi:string) {
    if !f.next_day {return "No next day","Hết lịch"}
    switch f.kind {
    case .Clear: return "Tomorrow: Clear","Mai: Quang"
    case .Cloudy: return "Tomorrow: Cloudy","Mai: Có mây"
    case .Rain: return "Tomorrow: Rain","Mai: Mưa"
    case .Flurries: return "Tomorrow: Flurries","Mai: Tuyết nhẹ"
    }
    return "",""
}

farm_gate_forecast_icon :: proc(f:Farm_Gate_Forecast,x,y:f32,ink:rl.Color) {
    if !f.next_day {art_line(x-4,y,x+4,y,1.7,ink);return}
    switch f.kind {
    case .Clear:
        rl.DrawRing({x,y},3,4.5,0,360,12,ink)
        art_line(x-7,y,x-5.5,y,1.2,ink)
        art_line(x+5.5,y,x+7,y,1.2,ink)
        art_line(x,y-7,x,y-5.5,1.2,ink)
        art_line(x,y+5.5,x,y+7,1.2,ink)
    case .Cloudy,.Rain:
        art_dot(x-3,y,4.0,ink)
        art_dot(x+2,y-2,4.1,ink)
        art_dot(x+5,y+1,2.9,ink)
        if f.kind==.Rain {
            art_line(x-3,y+5,x-4,y+7.5,1.6,ink)
            art_line(x+2,y+5,x+1,y+7.5,1.6,ink)
        }
    case .Flurries:
        art_line(x-6,y,x+6,y,1.6,ink)
        art_line(x-4,y-4,x+4,y+4,1.6,ink)
        art_line(x+4,y-4,x-4,y+4,1.6,ink)
    }
}

farm_gate_forecast_draw :: proc(g:^Game,camera:rl.Camera2D,clean:bool) {
    f:=farm_gate_forecast(g,clean)
    if !f.shown {return}
    w,h:=f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight())
    if w<300 || h<330 {return}
    // A floating observation beside the exit, not another interactable.
    p:=rl.GetWorldToScreen2D(GATE_FARM,camera)
    if p.x<0 || p.x>w || p.y<0 || p.y>h {return}
    fest:=farm_gate_festival(g,f.shown)
    width:=f32(201 if fest.shown else 173)
    extra:=f32(24 if fest.shown else 0)
    x:=clamp(p.x-115,8,w-width-8)
    y:=clamp(p.y+48,118,h-111-extra)
    ink:=SCENERY_HC_WHITE if g.high_contrast else art_cream
    art_info_card(x,y,width,34+extra,g.high_contrast)
    farm_gate_forecast_icon(f,x+13,y+17,ink)
    en,vi:=farm_gate_forecast_copy(f)
    locale_ui_text(g.vi_ui,en,vi,i32(x)+25,i32(y)+(4 if g.vi_ui else 7),14,ink)
    if fest.shown {
        en_fest,vi_fest:=farm_gate_festival_copy(fest)
        fx,fy:=x+13,y+39
        art_line(fx-3,fy-6,fx-3,fy+6,1.6,ink)
        rl.DrawTriangle({fx-3,fy-6},{fx-3,fy+1},{fx+6,fy-2},ink)
        locale_ui_text(g.vi_ui,en_fest,vi_fest,i32(x)+25,i32(y)+(29 if g.vi_ui else 33),13,ink)
    }
}

test_farm_gate_forecast_ambience :: proc(t:^testing.T) {
    g:=new_game()
    g.player=GATE_FARM
    g.day=2
    testing.expect(t,farm_gate_forecast(&g,false)=={kind=.Rain,next_day=true,shown=true})
    before:=g
    testing.expect(t,target_at(&g,g.player).kind==.Gate && interact(&g,{kind=.Gate}))
    testing.expect(t,g.area==before.area && g.player==before.player && g.day==before.day)
    swap_area(&g)
    testing.expect(t,g.area==.Town && !farm_gate_forecast(&g,false).shown)
    g.player=GATE_TOWN
    testing.expect(t,target_at(&g,g.player).kind==.Gate && interact(&g,{kind=.Gate}))
    swap_area(&g)
    testing.expect(t,g.area==.Farm)
    g.player=GATE_FARM
    g.day=23
    g.clock=DUSK
    g.high_contrast=true
    testing.expect(t,farm_gate_forecast(&g,false).kind==.Flurries)
    g.day=21
    testing.expect(t,farm_gate_forecast(&g,false).kind==.Clear)
    testing.expect(t,!farm_gate_forecast(&g,true).shown)
    g.player.x-=FARM_GATE_FORECAST_REACH+1
    testing.expect(t,!farm_gate_forecast(&g,false).shown)
    g.player=GATE_FARM
    g.day=LAST_PLAYABLE_DAY
    last:=farm_gate_forecast(&g,false)
    testing.expect(t,last.shown && !last.next_day)
    en,vi:=farm_gate_forecast_copy(last)
    testing.expect(t,en!=nil && vi_supported(vi) && vi_width(vi,14)<=140)
    for kind in Weather {
        en_text,vi_text:=farm_gate_forecast_copy({kind=kind,next_day=true,shown=true})
        testing.expect(t,len(string(en_text))<=22 && vi_supported(vi_text) && vi_width(vi_text,14)<=140)
    }
}
