package cozy_farm_runtime

import "core:testing"
import rl "vendor:raylib"

Studio_Scenic_Tip :: enum {Farm_Dawn,Farm_Rain,Farm_Fireflies,Town_Market_Rain,Town_Snow,Town_Lanterns,Town_Plaza}

studio_scenic_tip :: proc(g:^Game,light:f32,sky_mode:Studio_Weather)->Studio_Scenic_Tip {
    sky:=studio_weather_resolve(g.day,sky_mode)
    if g.area==.Town {
        if sky==.Flurries || season(g.day)==3 {return .Town_Snow}
        if sky==.Rain {return .Town_Market_Rain}
        if night(light) {return .Town_Lanterns}
        return .Town_Plaza
    }
    if g.level>=beast_unlock(.Duck) && pond_fireflies_active(g.area,g.day,light,sky) {return .Farm_Fireflies}
    if sky==.Rain {return .Farm_Rain}
    return .Farm_Dawn
}

studio_scenic_tip_copy :: proc(tip:Studio_Scenic_Tip)->(en:cstring,vi:string) {
    switch tip {
    case .Farm_Dawn: return "Try Dawn light over the farmhouse","Thử ánh bình minh bên nhà nông trại"
    case .Farm_Rain: return "Frame the workshop roof in the rain","Chụp mái xưởng dưới mưa"
    case .Farm_Fireflies: return "Look for fireflies by the duck pond","Tìm đom đóm bên ao vịt"
    case .Town_Market_Rain: return "Frame the market awning in the rain","Chụp mái che chợ dưới mưa"
    case .Town_Snow: return "Try the fountain plaza for a winter frame","Thử chụp quảng trường vào mùa đông"
    case .Town_Lanterns: return "Frame the lanterns along Market Street","Chụp hàng đèn lồng trên phố chợ"
    case .Town_Plaza: return "Try framing the fountain from the avenue","Thử chụp đài phun nước từ đường chính"
    }
    return "", ""
}

studio_scenic_tip_box :: proc(footer:rl.Rectangle)->rl.Rectangle {
    return {footer.x+12,footer.y+43,footer.width-24,footer.height-45}
}

studio_scenic_tip_draw :: proc(g:^Game,footer:rl.Rectangle,light:f32,sky:Studio_Weather) {
    r:=studio_scenic_tip_box(footer)
    if r.width<200 || r.height<22 {return}
    tip:=studio_scenic_tip(g,light,sky)
    en,vi:=studio_scenic_tip_copy(tip)
    ink:=SCENERY_HC_WHITE if g.high_contrast else art_gold
    if g.vi_ui {
        photo_overlay_vi_center(vi,r,r.y,13,ink)
    } else {
        size:=i32(13)
        if f32(rl.MeasureText(en,size))<=r.width {
            art_center(en,r.x+r.width/2,r.y+3,size,ink)
        }
    }
}

test_studio_scenic_tip :: proc(t:^testing.T) {
    g:=new_game()
    g.day=8
    g.clock=DUSK-1
    testing.expect(t,studio_scenic_tip(&g,DUSK,.Clear)==.Farm_Dawn)
    g.level=beast_unlock(.Duck)
    before:=g
    testing.expect(t,studio_scenic_tip(&g,DUSK,.Clear)==.Farm_Fireflies)
    testing.expect(t,studio_scenic_tip(&g,g.clock,.Clear)==.Farm_Dawn)
    testing.expect(t,studio_scenic_tip(&g,DUSK,.Rain)==.Farm_Rain)
    testing.expect(t,g==before)
    g.area=.Town
    g.day=3
    testing.expect(t,studio_scenic_tip(&g,200,.Live)==.Town_Market_Rain)
    testing.expect(t,studio_scenic_tip(&g,DUSK,.Clear)==.Town_Lanterns)
    testing.expect(t,studio_scenic_tip(&g,DUSK-1,.Clear)==.Town_Plaza)
    testing.expect(t,studio_scenic_tip(&g,DUSK-1,.Flurries)==.Town_Snow)
    g.day=22
    testing.expect(t,studio_scenic_tip(&g,DUSK-1,.Clear)==.Town_Snow)
    l:=photo_overlay_layout(960,600)
    rect:=studio_scenic_tip_box(l.footer)
    testing.expect(t,rect.y>=l.footer.y+42 && rect.y+rect.height<=l.footer.y+l.footer.height &&
        l.bottom<l.footer.y && l.footer.y+l.footer.height<=600-16)
    for tip in Studio_Scenic_Tip {
        en,vi:=studio_scenic_tip_copy(tip)
        testing.expect(t,len(string(en))>0 && len(string(en))*13<=int(rect.width) &&
            vi_supported(vi) && photo_overlay_vi_size(vi,rect.width,13)==13)
    }
}
