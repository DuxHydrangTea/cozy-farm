package cozy_farm_runtime
import rl "vendor:raylib"
import "core:math"

FARM_RETURN_POS :: rl.Vector2{1355,510}
SPRINTING_SPEED :: f32(310)

Target_Kind :: enum {None,Gate,Bed,Process,Plot,Pen,Stall,NPC,Festival_Board}
Target :: struct {kind:Target_Kind,index:int}
distance_sq :: proc(a,b:rl.Vector2) -> f32 { x:=a.x-b.x; y:=a.y-b.y; return x*x+y*y }

target_at :: proc(g:^Game,p:rl.Vector2,pointer:=false,npcs:^[len(QUEST_NPCS)]rl.Vector2=nil) -> Target {
    t := Target{}
    best := f32(1e9)
    if g.area == .Farm {
        t,best = consider(t,best,p,GATE_FARM,85,.Gate)
        t,best = consider(t,best,p,BED_POS,75,.Bed)
        t,best = consider(t,best,p,PROCESS_POS,80,.Process)
        for i in 0..<plot_capacity(g.level) { t,best = consider(t,best,p,plot_pos(i),(32 if pointer else 42),.Plot,i) }
        for k in 1..=int(Beast.Bee) { t,best = consider(t,best,p,pen_pos(Beast(k)),90,.Pen,k) }
    } else {
        t,best = consider(t,best,p,GATE_TOWN,85,.Gate)
        for pos,i in STALL_POS { t,best = consider(t,best,p,pos,87,.Stall,i) }
        if t.kind==.None {
            i:=-1
            if !pointer {i=npc_nearest(g)}
            else if npcs==nil {i=npc_nearest_point(g,p,28)}
            else {
                // Use the same half-open radius and deterministic index order
                // as the live NPC search, but against last presented points.
                d:=f32(28*28)
                for point,index in npcs^ {
                    q:=distance_sq(point,p)
                    if q<d {i=index;d=q}
                }
            }
            if i>=0 {t={.NPC,i}}
            else {t,best=consider(t,best,p,FESTIVAL_PLAZA_POINT,28 if pointer else FESTIVAL_BULLETIN_REACH,.Festival_Board)}
        }
    }
    return t
}
consider :: proc(t:Target,d:f32,p,center:rl.Vector2,r:f32,kind:Target_Kind,index:=0) -> (Target,f32) {
    q:=distance_sq(p,center)
    if q<=r*r && q<d { return {kind,index},q }
    return t,d
}
interaction_hint :: proc(g:^Game) -> cstring {
    return interaction_hint_for(g,target_at(g,g.player))
}
interaction_hint_for :: proc(g:^Game,t:Target) -> cstring {
    switch t.kind {
    case .None: return nil
    case .Gate: if g.area==.Farm {return "E  Visit Shop Town"}; return "E  Return to the farm"
    case .Bed: return "E  Sleep after dusk"
    case .Process: return "E  Use the workshop"
    case .Plot: return farm_plot_hint(g,t.index,selected_item(g),bulk_held())
    case .Pen: return farm_pen_hint(g,Beast(t.index),selected_item(g),bulk_held())
    case .Stall: return "E  Open stall"
    case .NPC: return "E  Talk"
    case .Festival_Board: return "E  Read festival bulletin"
    }
    return ""
}
interact :: proc(g:^Game,t:Target) -> bool {
    switch t.kind {
    case .None: tell(g,"Move closer to an object.")
    case .Gate: return true
    case .Bed: start_sleep(g)
    case .Process: shop_reset();g.panel=.Processor
    case .Plot: farm_plot(g,t.index,selected_item(g),bulk_held())
    case .Pen: farm_animals(g,Beast(t.index),selected_item(g),bulk_held())
    case .Stall: shop_reset();g.panel=STALL_PANELS[t.index]
    case .NPC: npc_open(g,t.index)
    case .Festival_Board:
        if g.area==.Town && distance_sq(g.player,FESTIVAL_PLAZA_POINT)<=FESTIVAL_BULLETIN_REACH*FESTIVAL_BULLETIN_REACH {g.panel=.Festival}
    }
    return false
}
swap_area :: proc(g:^Game) {
    if g.area==.Farm {g.area=.Town; g.player=TOWN_START}
    else {g.area=.Farm; g.player=FARM_RETURN_POS}
}
move_player :: proc(g:^Game,dt:f32) {
    x:=f32(int(rl.IsKeyDown(.D)||rl.IsKeyDown(.RIGHT))-int(rl.IsKeyDown(.A)||rl.IsKeyDown(.LEFT)))
    y:=f32(int(rl.IsKeyDown(.S)||rl.IsKeyDown(.DOWN))-int(rl.IsKeyDown(.W)||rl.IsKeyDown(.UP)))
    if x!=0 && y!=0 {x*=0.70710678; y*=0.70710678}
    if x==0 && y==0 {move:=pad_motion();x=move.x;y=move.y}
    speed:=WALKING_SPEED
    if shift_held() || pad_hold(.LEFT_THUMB) {speed=SPRINTING_SPEED}
    if x==0 && y==0 {return}
    old:=g.player
    slide_footstep(g,{x*speed*dt,y*speed*dt})
    moved:=g.player-old
    g.is_walking=distance_sq(g.player,old)>0.001
    if !g.is_walking {return}
    if abs(moved.x)>abs(moved.y) {g.avatar_dir=.East if moved.x>0 else .West}
    else {g.avatar_dir=.South if moved.y>0 else .North}
}
fit_camera :: proc(target,player:rl.Vector2,dt:f32,overview:=false,still:=false) -> rl.Camera2D {
    return fit_camera_in_view(target,player,dt,f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()),overview,still)
}

fit_camera_in_view :: proc(target,player:rl.Vector2,dt,w,h:f32,overview:=false,still:=false)->rl.Camera2D {
    if !(w>0 && w<=1e6 && h>0 && h<=1e6) {return {}}
    normal:=max(w/1280,h/720)
    z:=max(max(w/WORLD_W,h/WORLD_H),normal*(0.78 if overview else 1))
    xlim,ylim:=min(WORLD_W/2,w/(2*z)),min(WORLD_H/2,h/(2*z))
    x,y:=clamp(player.x,xlim,WORLD_W-xlim),clamp(player.y,ylim,WORLD_H-ylim)
    if still {return {offset={w/2,h/2},target={x,y},zoom=z}}
    a:=f32(1)-math.exp(-10*dt) if dt>0 && dt<1e6 else 0
    return {offset={w/2,h/2},target={clamp(target.x+(x-target.x)*a,xlim,WORLD_W-xlim),clamp(target.y+(y-target.y)*a,ylim,WORLD_H-ylim)},zoom=z}
}









shift_held :: proc() -> bool {return rl.IsKeyDown(.LEFT_SHIFT)||rl.IsKeyDown(.RIGHT_SHIFT)}




bulk_held :: proc() -> bool {return shift_held() || pad_hold(.RIGHT_TRIGGER_2)}


