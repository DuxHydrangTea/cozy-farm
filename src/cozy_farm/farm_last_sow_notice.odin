package cozy_farm_runtime

import "core:strings"
import "core:testing"

farm_last_sow_today :: proc(g:^Game,crop:Crop)->bool {
    if g==nil || !playable_day(g.day) || g.day%DAYS_PER_SEASON!=0 || crop<=.None ||
       int(crop)>=len(CROP_RULES) || CROP_RULES[crop].season_required<0 {return false}
    row:=planting_row(g,crop,1,false)
    return row.status==.Plant_Now && row.season_last_plant_day==g.day
}

farm_last_sow_notice :: proc(g:^Game,target:Target,reachable,bulk:bool)->bool {
    if g==nil || g.area!=.Farm || !reachable || bulk || target.kind!=.Plot ||
        g.day%DAYS_PER_SEASON!=0 {return false}
    v:=farm_plot_prompt(g,target.index,selected_item(g))
    return v.kind==.Plant && farm_last_sow_today(g,v.crop)
}

farm_last_sow_vi :: proc(device:Hud_Action_Device)->string {
    switch device {
    case .Keyboard: return "E: Gieo | Ngày gieo cuối"
    case .Controller: return "A: Gieo | Ngày gieo cuối"
    case .Pointer: return "Nhấp: Gieo | Ngày gieo cuối"
    }
    return ""
}

// root-odin-test: farm_last_sow_notice_headless_test
farm_last_sow_notice_headless_test :: proc(t:^testing.T) {
    g:=new_game()
    g.day=7
    g.clock=171
    g.inv[.Berry_Seed]=2
    g.tool_pin=.Berry_Seed
    target:=Target{.Plot,0}
    before:=g
    testing.expect(t,farm_last_sow_notice(&g,target,true,false))
    binding:=hud_target_action(&g,target,true,false,.Controller)
    testing.expect(t,strings.has_prefix(string(binding),"A ") &&
        strings.contains(string(binding),"Last sowing day") && g==before)
    for device in Hud_Action_Device {
        vi:=farm_last_sow_vi(device)
        testing.expect(t,vi_supported(vi) && vi_width(vi,15)<335)
    }
    testing.expect(t,!farm_last_sow_notice(&g,{.Plot,35},true,false) &&
        !farm_last_sow_notice(&g,target,false,false) && !farm_last_sow_notice(&g,target,true,true))
    g.day=6
    testing.expect(t,!farm_last_sow_notice(&g,target,true,false))
    g.day=8
    testing.expect(t,!farm_last_sow_notice(&g,target,true,false))
    g.day=7;g.tool_pin=.Wheat_Seed
    testing.expect(t,!farm_last_sow_notice(&g,target,true,false))
    g.tool_pin=.Berry_Seed
    farm_plot(&g,0,.Berry_Seed)
    testing.expect(t,g.plots[0].crop==.Berry && g.inv[.Berry_Seed]==1 &&
        !farm_last_sow_notice(&g,target,true,false))
    g.plots[0]={}
    g.inv[.Berry_Seed]=0
    testing.expect(t,!farm_last_sow_notice(&g,target,true,false))
}
