package cozy_farm_runtime

import "core:fmt"
import "core:testing"
import rl "vendor:raylib"

Locale_Hud_Clock_Top :: struct {
    season,phase,forecast:string,
    season_px,phase_px,forecast_px:i32,
}
LOCALE_HUD_TOP_SIZE :: i32(14)
LOCALE_HUD_TOP_SPACING :: i32(7)

locale_hud_area :: proc(area:Area) -> string {
    return "Phố chợ" if area==.Town else "Nông trại"
}

locale_hud_forecast :: proc(sky:Weather,short:bool) -> string {
    switch sky {
    case .Clear: return "Quang" if short else "Trời quang"
    case .Cloudy: return "Mây" if short else "Có mây"
    case .Rain: return "Mưa"
    case .Flurries: return "Tuyết" if short else "Tuyết nhẹ"
    }
    return ""
}

locale_hud_phase :: proc(phase:Scenery_Phase,short:bool) -> string {
    switch phase {
    case .Dawn: return "Sớm" if short else "Bình minh"
    case .Day: return "Ngày" if short else "Ban ngày"
    case .Dusk: return "Chiều" if short else "Chạng vạng"
    case .Night: return "Đêm" if short else "Ban đêm"
    }
    return ""
}

locale_hud_clock_top :: proc(season_index:int,phase:Scenery_Phase,sky:Weather,contrast:bool) -> Locale_Hud_Clock_Top {
    seasons:=[4]string{"Xuân","Hạ","Thu","Đông"}
    top:=Locale_Hud_Clock_Top{
        season=seasons[clamp(season_index,0,3)],
        phase=locale_hud_phase(phase,false),
        forecast=locale_hud_forecast(sky,false),
    }
    size:=LOCALE_HUD_TOP_SIZE
    top.season_px=vi_width(top.season,size)
    top.phase_px=vi_width(top.phase,size)
    top.forecast_px=vi_width(top.forecast,size)
    // Between x+16 and x+199; high contrast forecast has a left pill lip.
    available:=183-2*LOCALE_HUD_TOP_SPACING-(4 if contrast else 0)
    if top.season_px+top.phase_px+top.forecast_px>available {
        top.phase=locale_hud_phase(phase,true)
        top.phase_px=vi_width(top.phase,size)
    }
    if top.season_px+top.phase_px+top.forecast_px>available {
        top.forecast=locale_hud_forecast(sky,true)
        top.forecast_px=vi_width(top.forecast,size)
    }
    return top
}

locale_hud_farm_draw :: proc(g:^Game) {
    art_info_card(16,16,258,87,g.high_contrast)
    art_text("COZY HOLLOW",31,30,24,art_cream)
    area:=locale_hud_area(g.area)
    area_color:=art_cream if g.high_contrast else art_leaf
    vi_draw(area,32,55,16,area_color)
    scratch:[40]u8
    coins:=fmt.bprintf(scratch[:],"Xu %d",g.coins)
    size,y:=i32(16),i32(55)
    wallet_width:=vi_width(coins,size)
    if 258-wallet_width-18<32+vi_width(area,16)+5 {
        // Preserve every digit at the trade cap while leaving the area label readable.
        size,y=14,73
        wallet_width=vi_width(coins,size)
    }
    x:=258-wallet_width
    coin_y:=f32(y)+13
    art_dot(f32(x)-10,coin_y,6.2,art_gold)
    art_dot(f32(x)-10,coin_y,3.6,art_umber)
    art_dot(f32(x)-10,coin_y,2.0,art_gold)
    vi_draw(coins,x,y,size,art_gold)
}

locale_hud_draw_clock_top :: proc(g:^Game,x:f32) {
    top:=locale_hud_clock_top(season(g.day),scenery_phase(g.clock),weather(g.day),g.high_contrast)
    size:=LOCALE_HUD_TOP_SIZE
    gap:=f32(LOCALE_HUD_TOP_SPACING)
    season_x:=x+16
    weather_x:=x+199-f32(top.forecast_px)
    phase_min:=season_x+f32(top.season_px)+gap
    phase_max:=weather_x-gap-f32(top.phase_px)-(4 if g.high_contrast else 0)
    vi_draw(top.season,i32(season_x),21,size,art_gold)
    if phase_max>=phase_min {
        phase_x:=clamp(x+105-f32(top.phase_px)*0.5,phase_min,phase_max)
        vi_draw(top.phase,i32(phase_x),21,size,art_cream)
    }
    if g.high_contrast {
        art_round(weather_x-4,22,f32(top.forecast_px)+8,24,0.28,SCENERY_HC_WHITE)
        vi_draw(top.forecast,i32(weather_x),21,size,SCENERY_HC_INK)
    } else {
        vi_draw(top.forecast,i32(weather_x),21,size,art_cream)
    }
}

locale_hud_draw_date :: proc(day:int,x:i32) {
    buf:[40]u8
    day_text:=fmt.bprintf(buf[:],"Ngày %d",day)
    if vi_width(day_text,17)<=93 {vi_draw(day_text,x,47,17,art_cream);return}
    if vi_width(day_text,14)<=93 {vi_draw(day_text,x,48,14,art_cream);return}
    // The save validator permits seven digits. Keep the number intact even
    // when the localized date and the clock glyph cannot share one baseline.
    digits_buf:[28]u8
    digits:=fmt.bprintf(digits_buf[:],"%d",day)
    vi_draw("Ngày",x,42,14,art_cream)
    vi_draw(digits,x,58,14,art_cream)
}

locale_hud_time_draw :: proc(g:^Game,sw:f32) {
    x:=sw-231
    art_info_card(x,16,215,87,g.high_contrast)
    locale_hud_draw_clock_top(g,x)
    locale_hud_draw_date(g.day,i32(x)+16)
    minutes:=360+int(g.clock*1.75)
    if g.clock>=480 {minutes=1200+int((g.clock-480)*2)}
    minutes=clamp(minutes,360,1439)
    time_buf:[12]u8
    full_time:=fmt.bprintf(time_buf[:],"%02d:%02d",minutes/60,minutes%60)
    scenery_clock_glyph(x+121,60,g.clock)
    vi_draw(full_time,i32(x)+135,48,18,art_cream)
    art_round(x+16,83,182,4,0.5,rl.Fade(art_cream,0.22))
    if g.clock>0 {art_round(x+16,83,182*clamp(g.clock/600,0,1),4,0.5,art_gold)}
}

// root-odin-test: locale_hud_headless_test
locale_hud_headless_test :: proc(t:^testing.T) {
    for season_index in 0..<4 {
        for phase in Scenery_Phase {
            for sky in Weather {
                text:=locale_hud_clock_top(season_index,phase,sky,true)
                sum:=text.season_px+text.phase_px+text.forecast_px
                testing.expect(t,vi_supported(text.season) && vi_supported(text.phase) && vi_supported(text.forecast) &&
                               sum<=183-2*LOCALE_HUD_TOP_SPACING-4,"localized clock tags are accent-safe and fit the contrast slots")
            }
        }
    }
    testing.expect(t,vi_supported(locale_hud_area(.Town)) && vi_supported(locale_hud_area(.Farm)) &&
                     vi_width(locale_hud_area(.Farm),16)<105 && vi_width("1000000",14)<=93 &&
                     vi_width("Xu 1000000000",14)<219 && vi_width("23:59",18)<65,
                     "both area labels, maximum date/coins and full time fit")
}


locale_hud_stall_copy :: proc(scratch:[]u8,index:int,reachable:bool,device:Hud_Action_Device)->string {
    name:=focus_stall_vi(index)
    if name=="" {name="quầy"}
    if !reachable {return fmt.bprintf(scratch,"Hãy lại gần: %s",name)}
    prefix:="E" if device==.Keyboard else ("A" if device==.Controller else "Nhấp")
    return fmt.bprintf(scratch,"%s: mở %s",prefix,name)
}

locale_hud_stall_draw :: proc(zone:rl.Rectangle,index:int,reachable:bool,device:Hud_Action_Device) {
    scratch:[96]u8
    copy:=locale_hud_stall_copy(scratch[:],index,reachable,device)
    size:=i32(15)
    if vi_width(copy,size)>i32(zone.width)-24 {size=13}
    vi_draw(copy,i32(zone.x)+max(8,(i32(zone.width)-vi_width(copy,size))/2),i32(zone.y+2),size,art_cream)
}
