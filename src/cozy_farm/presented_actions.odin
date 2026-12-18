package cozy_farm_runtime

import rl "vendor:raylib"

Presented_HUD :: struct {notice:rl.Rectangle,viewport:[2]i32,area:Area,day:int,known:bool,chore:rl.Rectangle,world_chore:Farm_Chore_World_Mark}

hud_active_notice_rect :: proc(g:^Game,w,h:f32)->rl.Rectangle {
    if photo_receipt_current(g) {
        r,_,count:=photo_receipt_layout(g,w,HUD_PHOTO_RECEIPT_TOP)
        return r if count>0 else {}
    }
    return hud_notice_geometry(g,w,h).rect
}

record_presented_hud :: proc(s:^Session,chore:=rl.Rectangle{},world_chore:=Farm_Chore_World_Mark{},notice:^rl.Rectangle=nil)->Presented_HUD {
    g:=&s.game
    if g.panel!=.None || s.focus_active || s.fade>0 || s.window_pause.blocked {return {}}
    w,h:=rl.GetScreenWidth(),rl.GetScreenHeight()
    shown:=notice^ if notice!=nil else hud_active_notice_rect(g,f32(w),f32(h))
    return {notice=shown,viewport={w,h},area=g.area,day=g.day,known=true,chore=chore,world_chore=world_chore}
}

presented_hud_for_scene :: proc(s:^Session)->^Presented_HUD {
    v:=&s.presented_hud
    viewport:=[2]i32{rl.GetScreenWidth(),rl.GetScreenHeight()}
    if v.known && v.area==s.game.area && v.day==s.game.day && v.viewport==viewport {return v}
    return nil
}

presented_notice :: proc(s:^Session)->^rl.Rectangle {
    v:=presented_hud_for_scene(s)
    return &v.notice if v!=nil else nil
}

presented_chore_hit :: proc(s:^Session,at:rl.Vector2)->bool {
    v:=presented_hud_for_scene(s)
    return v!=nil && ((v.chore.width>0 && rl.CheckCollisionPointRec(at,v.chore)) || farm_chores_world_hit(v.world_chore,at))
}

Farm_Pointer_Intent :: struct {
    target:Target,
    item:Item,
    plot:Farm_Plot_Action, tiles:[5]int, tile_count:int,
    pen:Pen_Batch,
    topup:bool,
    topup_index:int,
}

farm_pointer_intent :: proc(g:^Game,t:Target)->(plan:Farm_Pointer_Intent) {
    if g.area!=.Farm {return}
    item:=selected_item(g)
    switch t.kind {
    case .Plot:
        if t.index<0 || t.index>=plot_capacity(g.level) {return}
        plan.target=t
        plan.plot=farm_plot_action(g.plots[t.index],item)
        if plan.plot==.Plant || plan.plot==.Fertilize {plan.item=item}
        if bulk_held() && plan.plot!=.None {
            _,plan.tiles,plan.tile_count=farm_batch_targets(g,t.index,item)
        }
    case .Pen:
        if t.index<=0 || t.index>int(Beast.Bee) {return}
        plan.target=t
        beast:=Beast(t.index)
        if bulk_held() {
            batch:=pen_batch_plan(g,beast,item)
            if batch.count>=2 {plan.pen=batch;return}
        }
        ready,hungry,_:=animal_activity(g,beast)
        selected:=ready if ready!=nil else hungry
        if selected!=nil {
            plan.pen.action=.Collect if ready!=nil else .Feed
            plan.pen.count=1
            for &a,i in g.animals {if &a==selected {plan.pen.slots[0]=i;break}}
            if hungry!=nil && ready==nil {plan.item=animal_food(g,beast,item)}
        } else if !bulk_held() {
            top:=farm_ration_topup_plan(g,beast,item)
            if top.valid {plan.topup=true;plan.topup_index=top.index;plan.item=top.item}
        }
    case .None,.Gate,.Bed,.Process,.Stall,.NPC,.Festival_Board:
    }
    return
}

// Called before hotbar/movement/time updates. By comparing the action rather
// than growth floats, steady progress never prevents an ordinary fresh click.
prepare_farm_pointer :: proc(s:^Session,geometry_changed:bool)->Farm_Pointer_Intent {
    if geometry_changed || s.game.area!=.Farm || !frame_mouse_pressed(.LEFT) {return {}}
    at:=rl.GetMousePosition()
    if presented_chore_hit(s,at) {return {}}
    t,_,_:=inspect_world_pointer(&s.game,s.camera,at,shown_notice=presented_notice(s))
    return farm_pointer_intent(&s.game,t)
}

world_pointer_action_changed :: proc(vi:bool)->string {
    return "Thao tác đã đổi. Xem lại rồi nhấp lần nữa." if vi else
        "Action changed. Review it, then click again."
}
