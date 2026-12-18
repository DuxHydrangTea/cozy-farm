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

farm_gate_board_box :: proc(screen,anchor:rl.Vector2,forecast_w,festival_w:f32,festival:bool)->(rl.Rectangle,bool) {
    if !(screen.x>=300 && screen.y>=330 && anchor.x>=0 && anchor.x<=screen.x &&
         anchor.y>=0 && anchor.y<=screen.y && forecast_w>=0 && festival_w>=0) {return {},false}
    // 25 px left for the symbol, 10 px at right for the text.
    width:=max(142,max(forecast_w,festival_w if festival else 0)+35)
    height:=f32(58 if festival else 34)
    if width>screen.x-16 {return {},false}
    x:=clamp(anchor.x-width*0.64,8,screen.x-width-8)
    y:=clamp(anchor.y+41,118,screen.y-111-height)
    return {x,y,width,height},true
}

farm_gate_text_width :: proc(vi:bool,en:cstring,text:string,size:i32)->f32 {
    return f32(vi_width(text,size) if vi else rl.MeasureText(en,size))
}

farm_gate_forecast_draw :: proc(g:^Game,camera:rl.Camera2D,clean:bool) {
    f:=farm_gate_forecast(g,clean)
    if !f.shown {return}
    w,h:=f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight())
    // A floating observation beside the exit, not another interactable.
    p:=rl.GetWorldToScreen2D(GATE_FARM,camera)
    fest:=farm_gate_festival(g,f.shown)
    en,vi:=farm_gate_forecast_copy(f)
    en_fest,vi_fest:=farm_gate_festival_copy(fest)
    forecast_size,festival_size:=i32(14),i32(13)
    forecast_w:=farm_gate_text_width(g.vi_ui,en,vi,forecast_size)
    festival_w:=farm_gate_text_width(g.vi_ui,en_fest,vi_fest,festival_size) if fest.shown else 0
    // Keep the full forecast/festival texts even if the font grows in future.
    for forecast_w>w-51 && forecast_size>11 {
        forecast_size-=1;forecast_w=farm_gate_text_width(g.vi_ui,en,vi,forecast_size)
    }
    for festival_w>w-51 && festival_size>11 {
        festival_size-=1;festival_w=farm_gate_text_width(g.vi_ui,en_fest,vi_fest,festival_size)
    }
    board,visible:=farm_gate_board_box({w,h},p,forecast_w,festival_w,fest.shown)
    if !visible {return}
    x,y:=board.x,board.y
    ink:=SCENERY_HC_WHITE if g.high_contrast else art_cream
    art_info_card(x,y,board.width,board.height,g.high_contrast)
    farm_gate_forecast_icon(f,x+13,y+17,ink)
    locale_ui_text(g.vi_ui,en,vi,i32(x)+25,i32(y)+(4 if g.vi_ui else 7),forecast_size,ink)
    if fest.shown {
        fx,fy:=x+13,y+39
        art_line(fx-3,fy-6,fx-3,fy+6,1.6,ink)
        rl.DrawTriangle({fx-3,fy-6},{fx-3,fy+1},{fx+6,fy-2},ink)
        locale_ui_text(g.vi_ui,en_fest,vi_fest,i32(x)+25,i32(y)+(29 if g.vi_ui else 33),festival_size,ink)
    }
}

test_farm_gate_forecast_ambience :: proc(t:^testing.T) {
    screens:=[3]rl.Vector2{{300,330},{960,600},{3840,2160}}
    for screen in screens {
        anchors:=[2]rl.Vector2{{0,0},screen}
        for anchor in anchors {
            board,ok:=farm_gate_board_box(screen,anchor,156,221,true)
            testing.expect(t,ok && board.x>=8 && board.x+board.width<=screen.x-8 &&
                board.y>=118 && board.y+board.height<=screen.y-111 &&
                board.width-35>=221 && board.height==58)
        }
    }
    simple,ok:=farm_gate_board_box({960,600},{480,560},111,0,false)
    testing.expect(t,ok && simple.width==146 && simple.height==34 && simple.y+simple.height==489)
    _,lost:=farm_gate_board_box({960,600},{961,560},111,0,false)
    testing.expect(t,!lost)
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
    g.player.x-=FARM_GATE_FORECAST_REACH
    testing.expect(t,farm_gate_forecast(&g,false).shown)
    g.player.x-=1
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
