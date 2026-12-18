package cozy_farm_runtime

import "core:fmt"
import "core:strings"

// Precomposed Vietnamese text fits the geometry-only vi glyph renderer.
@(rodata) LOCALE_FARM_SEASONS := [4]string{"Mùa xuân","Mùa hè","Mùa thu","Mùa đông"}

locale_farm_calendar_title :: proc() -> string {
    return "LỊCH GIEO TRỒNG"
}

locale_farm_season :: proc(day: int) -> string {
    return LOCALE_FARM_SEASONS[season(day)]
}

locale_farm_season_line :: proc(g: ^Game) -> string {
    season_day,remaining := calendar_season_timing(g.day)
    free_plots := farm_ledger(g).plots_empty
    if remaining<0 {
        return fmt.tprintf("%s, ngày %d/%d · Không còn mùa mới · %d ô trống",
            locale_farm_season(g.day),season_day,DAYS_PER_SEASON,free_plots)
    }
    return fmt.tprintf("%s, ngày %d/%d · Còn %d ngày tới mùa mới · %d ô trống",
        locale_farm_season(g.day),season_day,DAYS_PER_SEASON,remaining,free_plots)
}

locale_farm_glyphs_fit :: proc(text: string, size, max_width: i32) -> bool {
    if vi_width(text,size)>max_width do return false
    for r in text {
        if !vi_decode(r).supported do return false
    }
    return true
}

test_locale_farm :: proc() {
    test_require(locale_farm_season(1)=="Mùa xuân" && locale_farm_season(7)=="Mùa xuân" &&
        locale_farm_season(8)=="Mùa hè" && locale_farm_season(15)=="Mùa thu" &&
        locale_farm_season(22)=="Mùa đông" && locale_farm_season(29)=="Mùa xuân",
        "locale calendar names all four exact season boundaries and wraps year")
    g := new_game()
    line := locale_farm_season_line(&g)
    test_require(strings.contains(line,"Mùa xuân, ngày 1/7") &&
        strings.contains(line,"Còn 7 ngày tới mùa mới") && strings.contains(line,"6 ô trống"),
        "locale calendar intro reports actual opening day and plots")
    g.day=28; g.level=4
    g.plots[0]={crop=.Wheat,growth=0.5}
    before := g.plots
    line=locale_farm_season_line(&g)
    test_require(strings.contains(line,"Mùa đông, ngày 7/7") &&
        strings.contains(line,"Còn 1 ngày tới mùa mới") && strings.contains(line,"35 ô trống") &&
        g.day==28 && g.plots==before,
        "locale calendar intro remains read-only on final day and counts usable land")

    // Existing panel: 858px wide, title starts y+20, intro y+64, next row y+99.
    title := locale_farm_calendar_title()
    test_require(title=="LỊCH GIEO TRỒNG" && locale_farm_glyphs_fit(title,26,810) &&
        vi_line_height(26)<=44, "locale calendar title supports every accent and existing header gap")
    fits := vi_line_height(17)<=35
    for day in 1..=(4*DAYS_PER_SEASON) {
        g.day=day
        if !locale_farm_glyphs_fit(locale_farm_season_line(&g),17,810) do fits=false
    }
    test_require(fits,"locale all calendar intros fit existing geometry with supported glyphs")
}

