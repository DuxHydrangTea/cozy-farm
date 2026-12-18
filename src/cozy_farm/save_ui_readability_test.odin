package cozy_farm_runtime

import "core:fmt"
import "core:strings"
import "core:testing"

// root-odin-test: save_ui_profile_copy_test
save_ui_profile_copy_test :: proc(t:^testing.T) {
    g:=new_game()
    g.day=1_000_000;g.level=4;g.save_profile="zzzzzzzzzzzzzzzzzzzzzzzz"
    capacity:=beast_capacity(g.level)
    for &a,i in g.animals {a.kind=Beast(1+i/capacity);a.progress=1}
    info:=farm_profile_summary(&g)
    before:=g
    vi:=profile_panel_preview(info,true)
    en:=profile_panel_preview(info,false)
    lines:=[6]string{vi.day,vi.plots,vi.pens,vi.bag,profile_panel_safe_label(&g,true),profile_panel_safe_label(&g,false)}
    fits:=true
    for line in lines {fits=fits && vi_supported(line) && vi_width(line,17)<=674}
    for beast in Beast {
        if beast==.None {continue}
        row:=info.species[beast]
        label,detail:=profile_panel_species(beast,row,true)
        fits=fits && vi_supported(label) && vi_width(label,15)<=300 &&
            vi_supported(detail) && vi_width(detail,13)<=300 && row.open==0
    }
    testing.expect(t,fits && g==before && info.animals_open==0 && info.species[.Chicken].ready==capacity &&
        strings.contains(vi.day,"1000000") && strings.contains(vi.plots,"36 ô") &&
        strings.contains(en.plots,"still locked") && strings.contains(en.pens,"0 actual spaces"))
    g.save_profile="../private/file"
    testing.expect(t,profile_panel_safe_label(&g,true)=="Hồ sơ đã đặt tên" &&
        !strings.contains(profile_panel_safe_label(&g,false),"private"))
    g.demo_mode=true
    testing.expect(t,profile_panel_safe_label(&g,true)=="Nông trại chơi thử")
}

// root-odin-test: save_ui_health_reasons_test
save_ui_health_reasons_test :: proc(t:^testing.T) {
    cases_ok:=true
    candidates:=[2]bool{false,true}
    for p in Save_Health_Status {
        for b in Save_Health_Status {
            for candidate in candidates {
                h:=Save_Health_Summary{primary=p,backup=b,can_restore=candidate}
                want:=candidate && save_health_usable(b) && (p==.Missing || p==.Malformed)
                vi,en:=save_health_recovery_reason(h,true),save_health_recovery_reason(h,false)
                ok:=vi!="" && vi_supported(vi) && vi_width(vi,18)<=600 &&
                    (strings.contains(vi,"F8")==want) && (strings.contains(en,"F8")==want)
                if !ok && cases_ok {fmt.printf("Health case %v/%v eligible=%v width=%d\n",p,b,candidate,vi_width(vi,18))}
                cases_ok=cases_ok && ok
            }
        }
    }
    compare:=save_health_toggle_rect(true,960,600)
    review,_:=read_panel_bounds(.Save_Health,true,960,600)
    testing.expect(t,cases_ok,"all supported reasons fit and only eligible F8 is shown")
    testing.expect(t,save_review_value_differs(true,true,0,1) && !save_review_value_differs(true,true,1,1) &&
        !save_review_value_differs(true,false,0,1),"difference only for two valid observations")
    testing.expect(t,review.x+25+f32(vi_width(SAVE_REVIEW_VI_FOOTER,16))+10<=review.x+330,"footer and legend keep separate")
    testing.expect(t,review.x+330+f32(vi_width("! Tệp chính khác phiên này",13))+10<=compare.x,"legend does not touch the toggle")
    testing.expect(t,review.y+50+f32(vi_line_height(17))<=review.y+85,"intro and columns stay separate")
}
