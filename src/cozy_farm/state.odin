package cozy_farm_runtime
import rl "vendor:raylib"

Game :: struct {
    order_claim_day,market_supply_day:int,
    save_profile:string,
    bar_custom:bool,
    bar_layout:[9]Item,
    day:int,
    clock:f32,
    timing:World_Timing, // Runtime-only precision; Save_Data keeps the existing portable schema.
    level:int,
    coins:int,
    inv:[Item]int,
    stash:[Item]int,
    plots:[36]Plot,
    animals:[20]Animal,
    animal_roster_revision:u64, // Runtime identity, not part of Save_Data.
    player:rl.Vector2,
    area:Area,
    slot:int,
    quests:Quest_State,
    guide:Quest_Guide,
    notice:string,
    notice_t:f32,
    recent_notices:Recent_Notices, // session-only copy; never part of progress
    save_feedback:Save_Feedback, // typed session feedback; not projected into a save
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
tell :: proc(g:^Game,s:string) {
    recent_notice_record(g,s)
    g.notice=s; g.notice_t=3.5;g.save_feedback.active=false
}
advance_day :: proc(g:^Game) -> bool {
    next:=playable_day_after(g.day,1)
    if next<0 {return false}
    g.day,g.clock=next,0
    g.timing.clock={}
    return true
}
world_step :: proc(g:^Game,dt:f32) {world_step_precise(g,f64(dt))}

world_step_precise :: proc(g:^Game,dt:f64) {
    if !(dt>0 && dt<1e8) {return}
    exact:=&g.timing.clock
    start:=timing_exact(exact,g.clock)
    daylight:=min(dt,max(0,f64(DUSK)-start))
    if daylight>0 {
        advance_plots(g,daylight)
        advance_rations(g,daylight)
    }
    g.clock=timing_publish(exact,min(f64(DAY_LENGTH),start+dt))
    npc_update(g,f32(dt))
}















