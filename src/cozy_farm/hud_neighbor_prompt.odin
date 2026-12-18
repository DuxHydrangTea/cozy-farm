package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

hud_neighbor_prompt :: proc(g:^Game,target:Target,reachable:bool,device:Hud_Action_Device)->(cstring,string) {
    if g.area!=.Town || target.kind!=.NPC || target.index<0 || target.index>=len(QUEST_NPCS) {return nil,""}
    people:=QUEST_NPCS
    name:=string(people[target.index].name)
    if !reachable {
        return fmt.ctprintf("Move closer to %s",name),fmt.tprintf("Hãy lại gần %s",name)
    }
    en,vi:="E","E"
    switch device {
    case .Keyboard:
    case .Pointer: en,vi="Click","Nhấp"
    case .Controller: en,vi="A","A"
    }
    return fmt.ctprintf("%s  Talk to %s",en,name),fmt.tprintf("%s: nói chuyện với %s",vi,name)
}

test_hud_neighbor_prompt :: proc() {
    g:=new_game();g.area=.Town
    g.player=npc_position(&g,0)
    mira:=target_at(&g,g.player)
    g.clock=80
    g.player=npc_position(&g,1)
    theo:=target_at(&g,g.player)
    before:=g
    en,vi:=hud_neighbor_prompt(&g,theo,true,.Controller)
    test_require(mira==Target{.NPC,0} && theo==Target{.NPC,1} &&
        string(hud_target_action(&g,mira,true,false,.Keyboard))=="E  Talk to Mira" &&
        string(hud_target_action(&g,theo,true,false,.Pointer))=="Click  Talk to Theo" &&
        string(en)=="A  Talk to Theo" && vi=="A: nói chuyện với Theo" && g==before,
        "Town prompts identify the real roaming targets for keyboard, cursor and controller without opening dialogs")
    toofar,localized:=hud_neighbor_prompt(&g,mira,false,.Pointer)
    test_require(string(toofar)=="Move closer to Mira" && localized=="Hãy lại gần Mira" &&
        vi_supported(localized) && vi_width(localized,15)<i32(hud_action_strip(960,600).width)-24,
        "out-of-range hover names the neighbor without offering an action")
    g.player=npc_position(&g,1)+rl.Vector2{0,Q_RADIUS+0.25}
    test_require(npc_nearest(&g)!=1 && string(hud_target_action(&g,{.Stall,0},true,false,.Keyboard))=="E  Open Seed Shop",
        "the strict live talk boundary and ordinary stall hint are unchanged")
    en,vi=hud_neighbor_prompt(&g,{.NPC,-1},true,.Pointer)
    test_require(en==nil && vi=="","invalid NPC indices cannot produce a name")
}
