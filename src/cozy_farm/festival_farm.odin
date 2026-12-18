package cozy_farm_runtime

import "core:strings"

@(rodata) FESTIVAL_FARM_FIELD_NOTES := [4]cstring{
    "Spring is berry season; wheat can be sown year-round.",
    "Summer is melon season; level 3 also unlocks sunflower.",
    "Fall brings pumpkin at level 1 and moon plum at level 4.",
    "Snow turnip is a winter crop from level 2; wheat works too.",
}

FESTIVAL_CARRY_FIELD_NOTE :: "Crops already planted keep growing after the season turns."

festival_field_carry :: proc(g:^Game)->(count:int) {
    next:=playable_day_after(g.day,1)
    if next>0 && festival_day(g) {
        for i in 0..<plot_capacity(g.level) {
            p := g.plots[i]
            if p.crop==.None || p.growth>=1 do continue
            if can_plant_crop(p.crop,g.day,g.level) && !can_plant_crop(p.crop,next,g.level) {count+=1}
        }
    }
    return
}

festival_farm_tip :: proc(g:^Game)->cstring {
    if festival_field_carry(g)>0 {return FESTIVAL_CARRY_FIELD_NOTE}
    return FESTIVAL_FARM_FIELD_NOTES[season(g.day)]
}

festival_field_copy :: proc(g:^Game,vi:bool)->string {
    if !vi {return string(festival_farm_tip(g))}
    if festival_field_carry(g)>0 {return "Cây đã gieo vẫn lớn khi sang mùa mới."}
    lines:=[4]string{
        "Mùa xuân gieo dâu; lúa mì gieo quanh năm.",
        "Mùa hè gieo dưa; cấp 3 mở hạt hướng dương.",
        "Mùa thu: bí ngô cấp 1, mận trăng cấp 4.",
        "Mùa đông: củ cải tuyết từ cấp 2, hoặc gieo lúa mì.",
    }
    return lines[season(g.day)]
}

test_festival_farm_tip :: proc() {
    g := new_game()
    g.day=7
    test_require(string(festival_farm_tip(&g))==string(FESTIVAL_FARM_FIELD_NOTES[0]) &&
        strings.contains(string(festival_farm_tip(&g)),"berry"),
        "festival field note names spring berry sowing")
    g.day=14
    test_require(strings.contains(string(festival_farm_tip(&g)),"melon") &&
        strings.contains(string(festival_farm_tip(&g)),"level 3"),
        "festival field note states summer sunflower level")
    g.day=21
    test_require(strings.contains(string(festival_farm_tip(&g)),"pumpkin at level 1") &&
        strings.contains(string(festival_farm_tip(&g)),"moon plum at level 4"),
        "festival field note states both fall unlocks")
    g.day=28
    test_require(strings.contains(string(festival_farm_tip(&g)),"winter crop from level 2") &&
        strings.contains(string(festival_farm_tip(&g)),"wheat"),
        "festival field note gives the winter unlock and wheat fallback")
    g.day=35
    g.plots[0]={crop=.Berry,growth=0.4}
    before := g.plots
    test_require(string(festival_farm_tip(&g))==FESTIVAL_CARRY_FIELD_NOTE && g.plots==before &&
        g.day==35, "festival note reassures about actual crop carryover without mutation")
    g.plots[0].growth=1
    g.plots[35]={crop=.Berry,growth=0.3}
    test_require(string(festival_farm_tip(&g))==string(FESTIVAL_FARM_FIELD_NOTES[0]),
        "festival note ignores already-ripe crops and locked plots")
    g.plots[0]={crop=.Wheat,growth=0.4}
    test_require(string(festival_farm_tip(&g))==string(FESTIVAL_FARM_FIELD_NOTES[0]),
        "festival note does not treat year-round wheat as season-bound")
}

