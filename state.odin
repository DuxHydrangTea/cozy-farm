package cozy_farm
import rl "vendor:raylib"

Game :: struct {
    order_claim_day:int,
    save_profile:string,
    bar_custom:bool,
    bar_layout:[9]Item,
    day:int,
    clock:f32,
    level:int,
    coins:int,
    inv:[Item]int,
    stash:[Item]int,
    plots:[36]Plot,
    animals:[20]Animal,
    player:rl.Vector2,
    area:Area,
    slot:int,
    quests:Quest_State,
    guide:Quest_Guide,
    notice:string,
    notice_t:f32,
    photo_receipt:Photo_Receipt, // runtime only, never projected into progress
    panel:Panel,
    npc_selected:int,
    save_locked:bool,
    save_token:Progress_Stamp,
    save_conflict_pending:bool,
    last_protected_export:Progress_Stamp, // Runtime only; not part of Save_Data.
    avatar_dir:Avatar_Dir,
    high_contrast:bool,
    vi_ui:bool,
    is_walking:bool,
    demo_mode:bool,
    tool_pin:Item,
}
new_game :: proc() -> Game {
    g := Game{day=1,coins=24,player=FARM_START,npc_selected=-1}
    g.inv[.Wheat_Seed] = 6
    return g
}
selected_item :: proc(g:^Game) -> Item {
    if g.tool_pin!=.None {return g.tool_pin}
    return hotbar_at(g,clamp(g.slot,0,len(TOOL_ITEMS)-1))
}
has :: proc(g:^Game,item:Item,n:int) -> bool {
    return int(item)>0 && int(item)<len(g.inv) && n>=0 && g.inv[item]>=n
}
give :: proc(g:^Game,item:Item,n:int) -> bool {
    if int(item)<=0 || int(item)>=len(g.inv) || n<0 || n>INV_LIMIT-g.inv[item] { return false }
    g.inv[item]+=n
    return true
}
spend :: proc(g:^Game,item:Item,n:int) -> bool {
    if !has(g,item,n) { return false }
    g.inv[item]-=n
    return true
}
tell :: proc(g:^Game,s:string) { g.notice=s; g.notice_t=3.5 }
advance_day :: proc(g:^Game) -> bool {
    next:=playable_day_after(g.day,1)
    if next<0 {return false}
    g.day,g.clock=next,0
    return true
}
world_step :: proc(g:^Game,dt:f32) {
    if dt <= 0 { return }
    daylight := min(dt,max(0,DUSK-g.clock))
    if daylight>0 { update_farm(g,daylight); update_animals(g,daylight) }
    g.clock=min(DAY_LENGTH,g.clock+dt)
    npc_update(g,dt)
}















