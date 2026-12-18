package cozy_farm_runtime

import "core:strings"
import "core:testing"

// root-odin-test: hud_named_stall_actions_test
hud_named_stall_actions_test :: proc(t:^testing.T) {
    g:=new_game()
    g.area=.Town
    key_prefix:=[Hud_Action_Device]string{.Keyboard="E  Open ",.Pointer="Click  Open ",.Controller="A  Open "}
    vi_prefix:=[Hud_Action_Device]string{.Keyboard="E: mở ",.Pointer="Nhấp: mở ",.Controller="A: mở "}
    english:=[5]string{"Seed Shop","Livestock","Tools & Land","Harvest Market","Recipe Stall"}
    viet:=[5]string{"Quầy hạt giống","Quầy vật nuôi","Dụng cụ và đất","Chợ nông sản","Quầy công thức"}
    available:=i32(hud_action_strip(960,600).width)-24
    positions:=STALL_POS
    for point,i in positions {
        target:=Target{.Stall,i}
        g.player=point
        testing.expect(t,target_at(&g,g.player)==target && string(focus_target_label(&g,target))==english[i] &&
            focus_stall_vi(i)==viet[i],"stall identity agrees with interaction, English sign and Vietnamese Focus")
        for device in Hud_Action_Device {
            var:[96]u8
            lit:=string(hud_target_action(&g,target,true,false,device))
            testing.expect(t,strings.has_prefix(lit,key_prefix[device]) && lit[len(key_prefix[device]):]==english[i],
                "in range, the active device confirms the exact named stall")
            far:=string(hud_target_action(&g,target,false,false,device))
            testing.expect(t,strings.has_prefix(far,"Move closer: ") && far[len("Move closer: "):]==english[i],
                "out of range names the stall without advertising an action")
            local:=locale_hud_stall_copy(var[:],i,true,device)
            testing.expect(t,strings.has_prefix(local,vi_prefix[device]) && local[len(vi_prefix[device]):]==viet[i] &&
                vi_supported(local) && vi_width(local,15)<=available,"Vietnamese action fits 960px at normal size with accents")
            local=locale_hud_stall_copy(var[:],i,false,device)
            testing.expect(t,strings.has_prefix(local,"Hãy lại gần: ") && local[len("Hãy lại gần: "):]==viet[i] &&
                vi_supported(local) && vi_width(local,15)<=available,"Vietnamese out-of-range status fits without losing its name")
        }
    }
    var:[96]u8
    testing.expect(t,string(hud_target_action(&g,{.Stall,-1},false,false,.Pointer))=="Move closer to the stall" &&
        string(hud_target_action(&g,{.Stall,len(STALL_POS)},true,false,.Keyboard))=="E  Open stall" &&
        locale_hud_stall_copy(var[:],-1,true,.Keyboard)=="E: mở quầy","invalid stall data degrades without indexing the table")
}
