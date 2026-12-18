package cozy_farm_runtime

import "core:testing"
import rl "vendor:raylib"

FARM_WORKSHOP_ANVIL_POS :: rl.Vector2{PROCESS_POS.x+74,PROCESS_POS.y-108}

farm_workshop_anvil_visible :: proc(g:^Game,clean:bool)->bool {
    return !clean && g.area==.Farm && g.panel==.None && target_at(g,g.player).kind==.Process
}

farm_workshop_anvil_draw :: proc(g:^Game,view:Draw_View,clean:bool) {
    p:=FARM_WORKSHOP_ANVIL_POS
    if !farm_workshop_anvil_visible(g,clean) ||
        !draw_view_hits(view,p.x-13,p.y-13,p.x+13,p.y+13) {return}
    if g.high_contrast {scenery_hc_card(p.x-12,p.y-12,24,24,0.25)}
    else {art_round(p.x-12,p.y-12,24,24,0.25,art_deep)}
    if farm_structure_draw(.Anvil,p,g.high_contrast,view) {return}
    ink:=SCENERY_HC_WHITE if g.high_contrast else art_cream
    art_line(p.x-7,p.y-4,p.x+7,p.y-4,2.4,ink)
    art_rect(p.x-4,p.y-3,8,5,ink)
    art_line(p.x-6,p.y+5,p.x+6,p.y+5,2.2,ink)
    art_line(p.x,p.y+1,p.x,p.y+5,2,ink)
}

test_workshop_anvil :: proc(t:^testing.T) {
    g:=new_game()
    g.demo_mode=true
    g.player=PROCESS_POS+{0,80}
    before:=g
    r:=farm_structure_bounds(.Anvil,FARM_WORKSHOP_ANVIL_POS)
    testing.expect(t,r=={FARM_WORKSHOP_ANVIL_POS.x-10,FARM_WORKSHOP_ANVIL_POS.y-10,20,20} &&
        FARM_WORKSHOP_ANVIL_POS.x>PROCESS_POS.x+60)
    testing.expect(t,farm_workshop_anvil_visible(&g,false) && !farm_workshop_anvil_visible(&g,true) &&
        !farm_structure_draw(.Anvil,FARM_WORKSHOP_ANVIL_POS,false,{}) && g==before)
    g.high_contrast=true
    testing.expect(t,farm_workshop_anvil_visible(&g,false) && !farm_structure_draw(.Anvil,FARM_WORKSHOP_ANVIL_POS,true,{}))
    g.player.y+=0.1
    testing.expect(t,!farm_workshop_anvil_visible(&g,false))
    g.player=PROCESS_POS+{0,80}
    _=interact(&g,target_at(&g,g.player))
    testing.expect(t,g.panel==.Processor && !farm_workshop_anvil_visible(&g,false))
    g.panel=.None
    g.area=.Town
    testing.expect(t,!farm_workshop_anvil_visible(&g,false))
}
