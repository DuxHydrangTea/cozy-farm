package vi_first_day_tests

import "core:strings"
import "core:testing"
import farm "../../src/cozy_farm"

empty_farm :: proc()->farm.Game {
    g:=farm.new_game();g.inv={};g.stash={};g.coins=0;g.animals={};g.plots={}
    return g
}

@(test)
stored_and_recovery_seed_sources :: proc(t:^testing.T) {
    g:=empty_farm();g.stash[.Berry_Seed]=99
    before:=g
    lines:=farm.vi_begin_lines(&g)
    testing.expect(t,strings.contains(lines[1],"99 hạt dâu") && strings.contains(lines[1],"Rương cạnh nhà") &&
        !strings.contains(lines[2],"cho gà") && g==before)
    g.day=farm.DAYS_PER_SEASON+1
    lines=farm.vi_begin_lines(&g)
    testing.expect(t,strings.contains(lines[1],"Hạt cứu hộ") && !strings.contains(lines[1],"hạt dâu") &&
        farm.emergency_seed_available(&g))
    g.slot=1;lines=farm.vi_begin_lines(&g)
    testing.expect(t,strings.contains(lines[1],"Hạt cứu hộ: nhấn E") && !strings.contains(lines[1],"Đã chọn"))
    testing.expect(t,strings.contains(farm.vi_begin_plant_line_for(&g,true),"Hạt cứu hộ: bấm A"))
    g.inv[.Wheat_Seed]=1;g.animals[0]={kind=.Chicken};lines=farm.vi_begin_lines(&g)
    testing.expect(t,strings.contains(lines[1],"Đã chọn") && strings.contains(lines[2],"cho gà"))
}

@(test)
actual_plot_room_and_town_handoff :: proc(t:^testing.T) {
    g:=empty_farm()
    for i in 0..<farm.plot_capacity(g.level) {g.plots[i]={crop=.Wheat,growth=0.5}}
    g.plots[0].growth=1;g.inv[.Wheat]=farm.INV_LIMIT
    testing.expect(t,strings.contains(farm.vi_begin_plant_line(&g),"túi đầy"))
    g.inv[.Wheat]-=1
    testing.expect(t,strings.contains(farm.vi_begin_plant_line(&g),"Thu hoạch"))
    g.area=.Town
    testing.expect(t,strings.contains(farm.vi_begin_plant_line(&g),"Về trại"))
    g.plots={};g.inv={};g.stash[.Wheat_Seed]=4
    testing.expect(t,strings.contains(farm.vi_begin_plant_line(&g),"cổng Tây") &&
        strings.contains(farm.vi_farm_brief(&g)[1],"Về trại lấy 4 hạt"))
    g.area=.Farm;g.inv[.Wheat_Seed]=1
    testing.expect(t,strings.contains(farm.vi_begin_plant_line(&g),"Nhấn 2"))
}

@(test)
last_day_real_planting_work :: proc(t:^testing.T) {
    g:=empty_farm();g.day=farm.LAST_PLAYABLE_DAY;g.inv[.Wheat_Seed]=3
    need:=farm.crop_work_left(&g,{crop=.Wheat})
    g.clock=farm.DUSK-need
    testing.expect(t,farm.vi_begin_seed_clock(&g,.Wheat)==.Normal &&
        strings.contains(farm.vi_farm_brief(&g)[1],"Gieo lúa mì"))
    g.clock+=1
    testing.expect(t,farm.vi_begin_seed_clock(&g,.Wheat)==.Too_Late &&
        strings.contains(farm.vi_begin_plant_line(&g),"Ngày cuối"))
    g.inv[.Fertilizer]=1
    testing.expect(t,farm.vi_begin_seed_clock(&g,.Wheat)==.Needs_Fertilizer &&
        strings.contains(farm.vi_begin_context_line(&g),"bón ngay") &&
        strings.contains(farm.vi_farm_brief(&g)[1],"bón ngay"))
    g.clock=farm.DUSK;g.demo_mode=true
    lines:=farm.vi_begin_lines(&g)
    testing.expect(t,strings.contains(lines[3],"không có sáng mai") &&
        strings.contains(farm.vi_farm_brief(&g)[1],"không lưu"))
    g.demo_mode=false;g.save_locked=true
    testing.expect(t,strings.contains(farm.vi_farm_brief(&g)[1],"khóa lưu"))
    g.save_locked=false
    testing.expect(t,strings.contains(farm.vi_farm_brief(&g)[1],"lưu thủ công"))
}

@(test)
active_input_real_feed_and_safe_reader :: proc(t:^testing.T) {
    g:=empty_farm();g.day=2;g.level=1;g.animals[0]={kind=.Duck};g.inv[.Melon]=2
    brief:=farm.vi_farm_brief(&g)
    testing.expect(t,strings.contains(brief[1],"nhấn E ở ao vịt"))
    testing.expect(t,strings.contains(farm.vi_begin_next_line(&g),"Vật nuôi"))
    g.animals[0].feed=farm.beast_feed_seconds(.Duck)
    testing.expect(t,!strings.contains(farm.vi_farm_brief(&g)[1],"ao vịt"))
    testing.expect(t,strings.contains(farm.vi_begin_next_line(&g),"(M)"))
    testing.expect(t,strings.contains(farm.vi_begin_next_line_for(&g,true),"Bấm X") &&
        !strings.contains(farm.vi_begin_next_line_for(&g,true),"(M)"))
    g.animals[0].feed=0
    testing.expect(t,strings.contains(farm.vi_farm_priority_for(&g,farm.farm_ledger(&g),true),"bấm A ở ao vịt"))
    g.area=.Town
    testing.expect(t,strings.contains(farm.vi_farm_brief(&g)[1],"Về trại tới ao vịt"))
    g.save_profile="long-farm-profile-name-24";g.level=4;g.day=farm.LAST_PLAYABLE_DAY;g.stash[.Sunflower_Seed]=99
    s:=farm.Session{game=g}
    before:=s
    compact:=farm.vi_guide_compact_rows(farm.vi_guide_content(&s))
    large:=farm.vi_guide_large_rows(&s)
    testing.expect(t,!compact.truncated && !large.truncated && compact.count>=6 && large.count>=6 && s==before)
    for i in 0..<compact.count {testing.expect(t,farm.vi_supported(compact.lines[i]))}
    for i in 0..<large.count {testing.expect(t,farm.vi_supported(large.lines[i]))}
}
