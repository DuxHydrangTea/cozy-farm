package cozy_farm_runtime

import "core:fmt"
import "core:testing"
import rl "vendor:raylib"

Map_Travel_Notice :: enum {Pin_Updated, Line_Off, Need_Pin, No_Path, Line_On}

map_travel_notice :: proc(kind:Map_Travel_Notice,vi,pad:bool)->string {
    switch kind {
    case .Pin_Updated:
        if vi {return "Đã ghim. LB + X bật/tắt đường đi." if pad else "Đã ghim. N bật/tắt đường đi."}
        return "Map pin updated. LB + X toggles the optional walking line." if pad else
            "Map pin updated. N toggles the optional walking line."
    case .Line_Off: return "Đã tắt đường đi." if vi else "Walking line off."
    case .Need_Pin:
        return "Đã bật đường đi. Hãy ghim một nơi trên bản đồ." if vi else
            "Walking line on. Pin a place in the Map to see it."
    case .No_Path:
        return "Không tìm được đường; ghim vẫn được giữ." if vi else
            "No walking line found here. Your map pin remains."
    case .Line_On:
        return "Đã bật đường đi. Cứ đi theo các chấm." if vi else
            "Walking line on. Follow the dots at your own pace."
    }
    return ""
}

map_waypoint_vi :: proc(pin:Quest_Waypoint)->string {
    switch pin {
    case .None: return "Chưa ghim"
    case .Field: return "Luống"
    case .Bed: return "Giường"
    case .Pens: return "Chuồng"
    case .Kitchen: return "Xưởng"
    case .Hive: return "Tổ ong"
    case .Farm_Gate: return "Cổng đông"
    case .Town_Gate: return "Cổng tây"
    case .Seeds: return "Quầy hạt"
    case .Animals: return "Quầy thú"
    case .Tools: return "Dụng cụ"
    case .Market: return "Chợ"
    case .Recipes: return "Công thức"
    case .Mira: return "Mira"
    case .Theo: return "Theo"
    case .Plaza: return "Quảng trường"
    case .Corner_Fountain: return TOWN_CORNERS[.Fountain].title_vi
    case .Corner_Flowers: return TOWN_CORNERS[.Flowers].title_vi
    }
    return ""
}


map_location_copy :: proc(g:^Game,pin:Quest_Waypoint)->(cstring,string) {
    #partial switch pin {
    case .Bed:
        if quest_roadmap_chest_pinned(g) {return "Farmhouse chest","Rương cạnh nhà"}
        return "Farmhouse","Nhà nông trại"
    case .Kitchen: return "Workshop","Xưởng"
    case .Hive: return "Apiary","Tổ ong"
    case: return quest_waypoint_label(pin),map_waypoint_vi(pin)
    }
}

// The world-space target is still resolved by quest_waypoint_target. This
// presentation model only names that route, not a different navigable point.
map_route_copy :: proc(g:^Game)->(en:cstring,vi:string,active:bool) {
    _,leg,ok:=quest_waypoint_target(g)
    if !ok {
        return "No pin. Select a place or use the suggested step.",
            "Chưa ghim. Chọn một nơi hoặc bước gợi ý.",false
    }
    if town_stroll_active(g) {
        en,vi:=town_stroll_map_copy(g,leg)
        return en,vi,true
    }
    if favor,tracked:=favor_track_record(g);tracked {
        en,vi:=favor_track_copy(g,leg,favor)
        return en,vi,true
    }
    pin:=g.guide.pin
    final,final_vi:=map_location_copy(g,pin)
    area,_:=quest_landmark(g,pin)
    if area!=g.area {
        gate:=Quest_Waypoint.Farm_Gate if g.area==.Farm else Quest_Waypoint.Town_Gate
        return fmt.ctprintf("Pinned: %s | First: %s",final,leg),
            fmt.tprintf("Đã ghim: %s | Qua %s trước.",final_vi,map_waypoint_vi(gate)),true
    }
    return fmt.ctprintf("Pinned: %s",final),
        fmt.tprintf("Đã ghim: %s",final_vi),true
}

map_route_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+24,r.y+234,r.width-48,32}
}

map_clear_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    bar:=map_route_rect(r)
    return {bar.x+bar.width-132,bar.y+3,126,26}
}

map_clear_pin :: proc(g:^Game) {
    if town_stroll_active(g) {town_stroll_cancel(g);return}
    favor_track_clear(g,false)
    g.guide.pin=.None
    g.guide.roadmap_pin={}
}

map_vi_size :: proc(text:string,maximum,size:i32)->i32 {
    fit:=size
    for fit>11 && vi_width(text,fit)>maximum {fit-=1}
    return fit
}

map_button :: proc(g:^Game,r:rl.Rectangle,en:cstring,vi:string,enabled:=true) {
    if !g.vi_ui {quest_button(r,en,enabled);return}
    ink,fill:=Q_MUTED,Q_PARCHMENT
    if enabled {
        ink,fill=Q_INK,Q_GOLD
        if rl.CheckCollisionPointRec(rl.GetMousePosition(),r) {fill=Q_GREEN}
    }
    rl.DrawRectangleRounded(r,0.32,6,fill)
    size:=map_vi_size(vi,i32(r.width)-12,14)
    vi_draw(vi,i32(r.x+(r.width-f32(vi_width(vi,size)))*0.5),
        i32(r.y+(r.height-f32(vi_line_height(size)))*0.5),size,ink)
}

map_route_draw :: proc(g:^Game,r:rl.Rectangle) {
    bar:=map_route_rect(r)
    clear:=map_clear_rect(r)
    rl.DrawRectangleRounded(bar,0.36,6,SCENERY_HC_INK if g.high_contrast else Q_DARK)
    ink:=SCENERY_HC_WHITE if g.high_contrast else Q_CREAM
    en,vi,active:=map_route_copy(g)
    tour:=town_stroll_rect(r)
    limit:=i32(tour.x-bar.x)-21
    if g.vi_ui {vi_draw(vi,i32(bar.x)+11,i32(bar.y)+4,map_vi_size(vi,limit,15),ink)}
    else {
        size:=i32(15)
        for size>11 && rl.MeasureText(en,size)>limit {size-=1}
        quest_text(en,bar.x+11,bar.y+8,size,ink)
    }
    using_pad:=pad_hint_ready()
    if town_stroll_active(g) {
        map_button(g,tour,"R3: Stop stroll" if using_pad else "G: Stop stroll",
            "R3: Dừng dạo" if using_pad else "G: Dừng dạo")
    } else {
        map_button(g,tour,"R3: Town stroll" if using_pad else "G: Town stroll",
            "R3: Dạo phố" if using_pad else "G: Dạo phố")
    }
    if active {
        map_button(g,clear,"RT: Clear pin" if using_pad else "C: Clear pin",
            "RT: Bỏ ghim" if using_pad else "C: Bỏ ghim")
    }
}

map_forecast_vi :: proc(g:^Game)->string {
    phase:="Ban ngày"
    if night(g.clock) {phase="Đêm"}
    else if g.clock>=DUSK-QUEST_DUSK_NOTICE {phase="Sắp tối"}
    next:=playable_day_after(g.day,1)
    if next<0 {
        return fmt.tprintf("Nay: %s | Ngày cuối | %s",locale_hud_forecast(weather(g.day),true),phase)
    }
    return fmt.tprintf("Nay: %s | Mai: %s | %s",locale_hud_forecast(weather(g.day),true),
        locale_hud_forecast(weather(next),true),phase)
}

MAP_TITLE_VI :: "BẢN ĐỒ VÀ SỔ TAY"
MAP_TITLE_FORECAST_GAP :: i32(10)

map_forecast_title_rails :: proc(r:rl.Rectangle,forecast:string)->(title_limit:i32,chip:rl.Rectangle) {
    w:=f32(vi_width(forecast,13))+22
    right:=quest_guide_tab_rect(r).x-12
    chip={min(r.x+252,right-w),r.y+24,w,27}
    title_limit=i32(chip.x-r.x)-24-MAP_TITLE_FORECAST_GAP
    return
}

map_journal_header_draw :: proc(g:^Game,r:rl.Rectangle) {
    if !g.vi_ui {
        quest_text("Map & journal",r.x+24,r.y+21,30,Q_INK)
        quest_draw_forecast(g,r)
        return
    }
    forecast:=map_forecast_vi(g)
    title_limit,chip:=map_forecast_title_rails(r,forecast)
    size:=map_vi_size(MAP_TITLE_VI,title_limit,24)
    vi_draw(MAP_TITLE_VI,i32(r.x)+24,i32(r.y)+17,size,Q_INK)
    rl.DrawRectangleRounded(chip,0.57,6,Q_PARCHMENT)
    vi_draw(forecast,i32(chip.x)+11,i32(chip.y)+2,13,Q_DARK)
}

map_controls_foot :: proc(pad:bool)->(cstring,string) {
    if pad {return "D-pad Focus | A Pin | RT Clear | LB Help | B Close",
        "D-pad chọn | A ghim | RT bỏ | LB trợ giúp | B đóng"}
    return "Arrows/Tab Focus | Enter Pin | C Clear | H Help | Esc Close",
        "Mũi tên/Tab chọn | Enter ghim | C bỏ | H trợ giúp | Esc đóng"
}

map_toggle_help_draw :: proc(g:^Game,r:rl.Rectangle,pad:bool) {
    en:=quest_walk_toggle_help(pad)
    vi:="Trong game: LB + X bật/tắt đường đi." if pad else "Trong game: N bật/tắt đường đi."
    if g.vi_ui {vi_draw(vi,i32(r.x+r.width)-24-vi_width(vi,14),i32(r.y)+51,14,Q_MUTED)}
    else {quest_text(en,r.x+r.width-24-f32(rl.MeasureText(en,15)),r.y+56,15,Q_MUTED)}
}

map_pin_action_caption :: proc(active:bool)->(cstring,string) {
    if active {return "Pinned","Đã ghim"}
    return "P: Pin on Map","P: Ghim"
}

map_pin_palette :: proc(active,contrast:bool)->(ink,fill:rl.Color) {
    if contrast {
        return SCENERY_HC_INK if active else SCENERY_HC_WHITE,
            SCENERY_HC_WHITE if active else SCENERY_HC_INK
    }
    return BAG_DEEP if active else BAG_CREAM,BAG_SOFT if active else BAG_DEEP
}

// root-odin-test: map_route_locale_test
map_route_locale_test :: proc(t:^testing.T) {
    test_map_farm_structure_names(t)
    widths:=[2]f32{920,1000}
    for width in widths {
        r:=rl.Rectangle{20,35,width,530}
        bar,button:=map_route_rect(r),map_clear_rect(r)
        limit:=i32(button.x-bar.x)-21
        for area in Area {
            g:=new_game()
            g.area=area
            for pin in Quest_Waypoint {
                g.guide.pin=pin
                before:=g.guide
                en,vi,active:=map_route_copy(&g)
                testing.expect(t,active==(pin!=.None) && len(string(en))>0 &&
                    vi_supported(vi) && vi_width(vi,15)<=limit && g.guide==before,
                    "route names and no-pin captions fit clear-button rail without changing the waypoint")
            }
        }
        g:=new_game()
        clocks:=[3]f32{100,DUSK-5,DUSK+5}
        for day in 1..=(4*DAYS_PER_SEASON) {
            g.day=day
            for clock in clocks {
                g.clock=clock
                forecast:=map_forecast_vi(&g)
                limit,chip:=map_forecast_title_rails(r,forecast)
                size:=map_vi_size(MAP_TITLE_VI,limit,24)
                testing.expect(t,vi_supported(forecast) && vi_supported(MAP_TITLE_VI) &&
                    vi_width(MAP_TITLE_VI,size)<=limit &&
                    r.x+24+f32(vi_width(MAP_TITLE_VI,size)+MAP_TITLE_FORECAST_GAP)<=chip.x &&
                    chip.x+chip.width+12<=quest_guide_tab_rect(r).x,
                    "Vietnamese title, forecast and Help stay in separate rails in every season and light phase")
            }
        }
        modes:=[2]bool{false,true}
        for pad in modes {
            _,vi:=map_controls_foot(pad)
            testing.expect(t,vi_supported(vi) && vi_width(vi,14)<=i32(width)-169,
                "localized controls help leaves a gap for Roadmap")
        }
    }
}

// root-odin-test: map_clear_mouse_scope_test
map_clear_mouse_scope_test :: proc(t:^testing.T) {
    g:=new_game()
    g.panel=.Map
    g.guide.pin=.Pens
    g.guide.roadmap_pin={pin=.Pens,beast=.Duck}
    g.guide.focus=.Market
    r:=rl.Rectangle{20,35,920,530}
    b:=map_clear_rect(r);at:=rl.Vector2{b.x+5,b.y+6}
    old:=g
    quest_map_click(&g,r,{b.x-2,b.y+6})
    testing.expect(t,g.guide==old.guide,"outside the control does not clear a pin")
    g.guide.show_help=true
    quest_map_click(&g,r,at)
    testing.expect(t,g.guide.pin==old.guide.pin,"the same point in Help does not clear a pin")
    g.guide.show_help=false
    g.guide.show_roadmap=true
    quest_map_click(&g,r,at)
    testing.expect(t,g.guide.pin==old.guide.pin,"the same point in Roadmap does not clear a pin")
    g.guide.show_roadmap=false
    quest_map_click(&g,r,at)
    testing.expect(t,g.guide.pin==.None && g.guide.roadmap_pin=={} &&
        g.guide.focus==old.guide.focus && g.panel==old.panel && g.inv==old.inv &&
        g.clock==old.clock && g.coins==old.coins,"click Clear only changes pin data")
}

// root-odin-test: map_pin_caption_notice_test
map_pin_caption_notice_test :: proc(t:^testing.T) {
    options:=[2]bool{false,true}
    for active in options {
        _,vi:=map_pin_action_caption(active)
        ink,fill:=map_pin_palette(active,true)
        a,b:=read_panel_dismiss_luma(ink),read_panel_dismiss_luma(fill)
        testing.expect(t,vi_supported(vi) && vi_width(vi,14)<=149-34-7 &&
            (max(a,b)+0.05)/(min(a,b)+0.05)>=4.5,
            "the two Vietnamese captions fit with padding and each contrast state meets 4.5:1")
    }
    for state in Map_Travel_Notice {
        for pad in options {
            vi:=map_travel_notice(state,true,pad)
            testing.expect(t,len(vi)>0 && vi_supported(vi) && vi_width(vi,17)<=890 &&
                len(map_travel_notice(state,false,pad))>0,
                "all five travel messages fit in both input modes")
        }
    }
    testing.expect(t,map_travel_notice(.Pin_Updated,false,true)!=map_travel_notice(.Pin_Updated,false,false) &&
        map_travel_notice(.Pin_Updated,true,true)!=map_travel_notice(.Pin_Updated,true,false),
        "controller notices name the controller binding rather than N")
}

test_map_farm_structure_names :: proc(t:^testing.T) {
    g:=new_game()
    pins:=[3]Quest_Waypoint{.Bed,.Kitchen,.Hive}
    positions:=[3]rl.Vector2{BED_POS,PROCESS_POS,APIARY_POS}
    want:=[3]string{"Farmhouse","Workshop","Apiary"}
    for pin,i in pins {
        g.guide.pin=pin
        g.guide.focus=pin
        en,vi:=map_location_copy(&g,pin)
        area,loc:=quest_landmark(&g,pin)
        before:=g
        testing.expect(t,string(en)==want[i] && vi_supported(vi) && area==.Farm && loc==positions[i])
        line,_,active:=map_route_copy(&g)
        testing.expect(t,active && string(line)==fmt.tprintf("Pinned: %s",want[i]) && g==before)
    }
    g.guide.pin=.Bed
    g.guide.roadmap_pin={pin=.Bed,action=.Fetch_Ingredient,item=.Honey,count=1}
    en,vi:=map_location_copy(&g,.Bed)
    _,chest:=quest_landmark(&g,.Bed)
    testing.expect(t,string(en)=="Farmhouse chest" && vi_supported(vi) && chest==FARM_CHEST_POS)
    g.area=.Town
    g.guide.pin=.Kitchen
    _,shop:=quest_landmark(&g,.Kitchen)
    leg,_,reachable:=quest_waypoint_target(&g)
    cross,_,active:=map_route_copy(&g)
    testing.expect(t,shop==PROCESS_POS && leg==GATE_TOWN && reachable && active &&
        string(cross)=="Pinned: Workshop | First: West gate" && string(quest_waypoint_label(.Kitchen))=="Kitchen")
}
