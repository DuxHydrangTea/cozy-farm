package cozy_farm_runtime

import "core:testing"
import rl "vendor:raylib"

// Authoritative footprints shared by the surface and its renderer. The
// narrow branches remain unchanged; only the visible main routes qualify.
RAIN_FARM_MAIN_ROAD :: rl.Rectangle{127,363,1380,53}
RAIN_FARM_GATE_ROAD :: rl.Rectangle{1359,378,106,231}
RAIN_TOWN_MAIN_ROAD :: rl.Rectangle{108,467,1390,87}
RAIN_ROAD_INSET :: f32(7)
RAIN_ROAD_WALK_FACTOR :: f32(1.08)

rain_road_inside :: proc(p:rl.Vector2,rect:rl.Rectangle)->bool {
    i:=RAIN_ROAD_INSET
    return p.x>=rect.x+i && p.x<rect.x+rect.width-i &&
           p.y>=rect.y+i && p.y<rect.y+rect.height-i
}

rain_road_firm :: proc(area:Area,p:rl.Vector2,day:int)->bool {
    if weather(day)!=.Rain {return false}
    switch area {
    case .Farm: return rain_road_inside(p,RAIN_FARM_MAIN_ROAD) ||
        rain_road_inside(p,RAIN_FARM_GATE_ROAD)
    case .Town: return rain_road_inside(p,RAIN_TOWN_MAIN_ROAD)
    }
    return false
}

rain_road_walking_speed :: proc(g:^Game,speed:f32)->f32 {
    if speed!=WALKING_SPEED || !rain_road_firm(g.area,g.player,g.day) {return speed}
    return speed*RAIN_ROAD_WALK_FACTOR
}

rain_road_hint_rect :: proc(h:f32)->rl.Rectangle {
    return {16,h-157,210,26}
}

rain_road_hint_draw :: proc(s:^Session) {
    g:=&s.game
    if g.panel!=.None || s.window_pause.blocked || s.studio.active || s.focus_active ||
       s.fade>0 || !rain_road_firm(g.area,g.player,g.day) || rl.GetScreenHeight()<430 {return}
    r:=rain_road_hint_rect(f32(rl.GetScreenHeight()))
    art_info_card(r.x,r.y,r.width,r.height,g.high_contrast)
    ink:=SCENERY_HC_WHITE if g.high_contrast else art_cream
    locale_ui_text(g.vi_ui,"Firm road: walk +8%","Đường: đi bộ +8%",
        i32(r.x)+10,i32(r.y)+(1 if g.vi_ui else 5),13,ink)
}

// root-odin-test: rain_road_speed_headless_test
rain_road_speed_headless_test :: proc(t:^testing.T) {
    g:=new_game()
    at:=rl.Vector2{640,390}
    g.player=at
    g.day=3
    testing.expect(t,rain_road_firm(.Farm,at,3) && rain_road_firm(.Farm,{1420,565},3) &&
        !rain_road_firm(.Farm,{640,363},3) && !rain_road_firm(.Farm,{640,420},3))
    testing.expect(t,rain_road_firm(.Town,{700,510},3) && !rain_road_firm(.Town,{700,390},3) &&
        !rain_road_firm(.Town,{700,510},1) && !rain_road_firm(.Town,{700,510},24))
    testing.expect(t,rain_road_walking_speed(&g,WALKING_SPEED)==WALKING_SPEED*RAIN_ROAD_WALK_FACTOR &&
        rain_road_walking_speed(&g,SPRINTING_SPEED)==SPRINTING_SPEED &&
        rain_road_walking_speed(&g,player_walk_speed(true,true))==player_walk_speed(true,true))
    dry:=g
    dry.day=1
    player_move_step(&g,{1,0},0.25,WALKING_SPEED)
    player_move_step(&dry,{1,0},0.25,WALKING_SPEED)
    testing.expect(t,g.player.x>dry.player.x && g.player.y==dry.player.y &&
        abs((g.player.x-at.x)-(dry.player.x-at.x)*RAIN_ROAD_WALK_FACTOR)<0.01)
    // The route bonus still goes through the original collision solver.
    g.area=.Town
    g.player=FOUNTAIN_POS+{0,76}
    player_move_step(&g,{0,-1},0.55,WALKING_SPEED)
    testing.expect(t,g.player.y>=FOUNTAIN_POS.y+24 && g.player.x==FOUNTAIN_POS.x)
    r:=rain_road_hint_rect(600)
    eta:=walk_route_eta_rect(960,600)
    testing.expect(t,r.y+r.height<eta.y && vi_supported("Đường: đi bộ +8%") &&
        vi_width("Đường: đi bộ +8%",13)<=i32(r.width)-20)
}
