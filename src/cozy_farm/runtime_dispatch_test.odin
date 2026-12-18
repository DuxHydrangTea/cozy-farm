package cozy_farm_runtime

import "core:os"
import rl "vendor:raylib"

runtime_edge :: proc(key:rl.KeyboardKey,pressed:bool) {
    rl.PlayAutomationEvent({type=QA_KEY_DOWN if pressed else QA_KEY_UP,params={i32(key),0,0,0}})
}

runtime_pointer_event :: proc(p:rl.Vector2,pressed:bool) {
    rl.PlayAutomationEvent({type=QA_MOUSE_POS,params={i32(p.x),i32(p.y),0,0}})
    rl.PlayAutomationEvent({type=QA_MOUSE_DOWN if pressed else QA_MOUSE_UP,params={0,0,0,0}})
}

test_runtime_dispatch_views :: proc() {
    runtime_modal_click_test()
    runtime_presented_npc_test()
    runtime_receipt_pointer_test()
    runtime_reduced_motion_test()
}

runtime_modal_click_test :: proc() {
    s:=runtime_probe_session()
    s.game.player=plot_pos(0);s.game.slot=1
    s.camera=fit_camera(s.game.player,s.game.player,1)
    focus_select(&s,1)
    card:=focus_art_rect(f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()))
    use:=focus_art_button(card,2)
    pixel:=rl.Vector2{use.x+use.width*0.5,use.y+use.height*0.5}
    runtime_pointer_event(pixel,true)
    step(&s,0.017,true)
    test_require(s.focus_active && s.game.plots[0].crop==.None,
        "runtime-dispatch/stale modal click cannot activate Focus Use during a resize")
    runtime_edge(.ENTER,true)
    step(&s,0.017,true)
    test_require(!s.focus_active && s.game.plots[0].crop==.Wheat,
        "runtime-dispatch/keyboard activation remains live on resized Focus frame")
    runtime_edge(.ENTER,false);runtime_pointer_event(pixel,false);qa_tick(&s,0.017)
    s.game.panel=.Controls
    close,ok:=read_panel_dismiss_rect(.Controls,false,rl.GetScreenWidth(),rl.GetScreenHeight())
    point:=rl.Vector2{close.x+close.width/2,close.y+close.height/2}
    runtime_pointer_event(point,true)
    step(&s,0,true)
    test_require(ok && s.game.panel==.Controls,"runtime-dispatch/stale read panel close is not dispatched")
    runtime_pointer_event(point,false);qa_tick(&s,0.017)
    qa_click_screen(&s,point)
    test_require(s.game.panel==.None,"runtime-dispatch/next deliberate click uses settled modal geometry")
    shop_reset()
    defer shop_reset()
    s.game.panel=.Seeds
    stock,coins:=s.game.inv[.Wheat_Seed],s.game.coins
    row:=trade_row_rect(trade_rect(),0)
    choice:=rl.Vector2{row.x+row.width*0.5,row.y+row.height*0.5}
    runtime_pointer_event(choice,true)
    step(&s,0,true)
    test_require(s.game.inv[.Wheat_Seed]==stock && s.game.coins==coins,
        "runtime-dispatch/stale trade row click spends no coins and buys nothing")
    runtime_pointer_event(choice,false);qa_tick(&s,0)
    qa_click_screen(&s,choice)
    test_require(s.game.inv[.Wheat_Seed]==stock+1 && s.game.coins<coins,
        "runtime-dispatch/fresh click over the same settled trade row buys only one seed")
}

runtime_presented_npc_test :: proc() {
    s:=runtime_probe_session()
    s.game.area=.Town;s.game.day=7;s.game.clock=FESTIVAL_OPEN-0.008
    visible:=npc_position(&s.game,0)
    after:=festival_neighbor_point(0)
    s.game.player=(visible+after)*0.5
    s.camera=fit_camera(s.game.player,s.game.player,1)
    draw_frame(&s)
    old:=rl.GetWorldToScreen2D(visible,s.camera)
    future:=rl.GetWorldToScreen2D(after,s.camera)
    test_require(s.presented_npcs.known && distance_sq(visible,after)>28*28 &&
        !hud_intercepts(&s.game,old) && !hud_intercepts(&s.game,future),
        "runtime-dispatch/festival target jumps between distinct unobstructed screen points")
    runtime_pointer_event(future,true)
    step(&s,0.017)
    test_require(s.game.panel==.None && festival_active(&s.game),
        "runtime-dispatch/next-simulation NPC spot cannot be clicked before it appears")
    runtime_pointer_event(future,false);qa_tick(&s,0.017)
    s.game.clock=FESTIVAL_OPEN-0.008
    draw_frame(&s);runtime_pointer_event(old,true)
    step(&s,0.017)
    test_require(s.game.panel==.NPC && s.game.npc_selected==0 && festival_active(&s.game),
        "runtime-dispatch/last painted NPC remains selectable across opening when still in reach")
    runtime_pointer_event(old,false);qa_tick(&s,0.017)
}

runtime_receipt_pointer_test :: proc() {
    s:=runtime_probe_session()
    g:=&s.game
    g.player=plot_pos(0);g.slot=1;g.demo_mode=false
    w,h:=f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight())
    p:=rl.Vector2{w/2,170}
    s.camera={target=g.player,offset=p,zoom=1}
    photo_receipt_record(g,.Saved,"screenshots/cozy-photo-day000001-farm-studio-71.png")
    normal_notice:=hud_notice_geometry(g,w,h)
    old:=rl.Vector2{normal_notice.rect.x+normal_notice.rect.width*0.5,normal_notice.rect.y+8}
    test_require(normal_notice.count>0 && hud_notice_hit(g,old,w,h) &&
        !hud_intercepts(g,old) && hud_intercepts(g,p),
        "runtime-dispatch/painted receipt consumes its pixels instead of the invisible prior-shaped notice")
    runtime_pointer_event(p,true)
    step(&s,0)
    test_require(g.plots[0].crop==.None,"runtime-dispatch/receipt prevents planting through the card")
    runtime_pointer_event(p,false);step(&s,0);rl.PollInputEvents()
    g.notice_t=0
    runtime_pointer_event(p,true)
    step(&s,0)
    test_require(g.plots[0].crop==.Wheat,"runtime-dispatch/expired receipt releases exactly the same plot point")
    runtime_pointer_event(p,false);step(&s,0);rl.PollInputEvents()

    // Set device selection independently of actual pad hardware; the pointer
    // remains on a real other plot while the controller gets the nearby hint.
    remote:=rl.GetWorldToScreen2D(plot_pos(1),s.camera)
    rl.PlayAutomationEvent({type=QA_MOUSE_POS,params={i32(remote.x),i32(remote.y),0,0}})
    pad_mock=true;pad_enabled=true;pad_frame={connected=true};pad_last_hint=true
    t,_,_:=art_pointer_pick(g,s.camera)
    click_target,_,_:=inspect_world_pointer(g,s.camera,remote)
    test_require(t.kind==.None && click_target==Target{.Plot,1},
        "runtime-dispatch/parked mouse no longer masks pad HUD, but real mouse target remains valid")
    pad_last_hint=false
    t,_,_=art_pointer_pick(g,s.camera)
    test_require(t==Target{.Plot,1},"runtime-dispatch/desktop mode displays the real pointer's target")
    pad_mock=false;pad_frame={};pad_previous={};pad_last_hint=false
}

runtime_reduced_motion_test :: proc() {
    s:=runtime_probe_session()
    s.game.player={775,485}
    old:=rl.Vector2{700,440}
    motion:=fit_camera(old,s.game.player,0.016)
    still:=fit_camera(old,s.game.player,0.016,still=true)
    test_require(still.target==s.game.player && motion.target!=still.target &&
        motion.zoom==still.zoom && motion.offset==still.offset &&
        fit_camera(still.target,s.game.player,0.033,still=true)==still,
        "runtime-dispatch/reduced-motion camera snaps within the same viewport then stays steady")
    s.game.player=GATE_FARM;s.reduced_motion=true
    s.camera=fit_camera(s.game.player,s.game.player,1)
    s.walk_path=walk_route_find(.Farm,FARM_START,GATE_FARM)
    s.fx[0]={.Harvested,plot_pos(0),1.1}
    runtime_edge(.E,true)
    step(&s,0)
    test_require(s.game.area==.Town && s.fade==0 && s.swapped &&
        s.game.player==TOWN_START && s.walk_path.count==0 && s.fx[0].life==0,
        "runtime-dispatch/reduced-motion portal cuts immediately and clears transient source scene")
    draw_frame(&s);step(&s,0)
    test_require(s.game.area==.Town,"runtime-dispatch/held E does not bounce through the other gate")
    runtime_edge(.E,false);qa_tick(&s,0.017)

    s.game.player=GATE_TOWN;s.reduced_motion=false
    focus_select(&s,1)
    runtime_edge(.ENTER,true);step(&s,0)
    test_require(s.game.area==.Town && s.fade==0.48 && !s.swapped,
        "runtime-dispatch/normal Focus gate keeps the visible pre-swap fade")
    runtime_edge(.ENTER,false);step(&s,0.23)
    until_midpoint:=s.game.area==.Town && !s.swapped
    step(&s,0.03)
    test_require(until_midpoint && s.game.area==.Farm && s.swapped && s.fade>0,
        "runtime-dispatch/normal gate transfers exactly once at the original midpoint")
    step(&s,0.25)
}

test_runtime_replacement_atomic :: proc() {
    // Runner has already required the synthetic directory marker. This nested
    // folder is atomically created anew and only contains the two named saves.
    old,cwd_error:=os.get_working_directory(context.allocator)
    path,created:=os.make_directory_temp(old,"cozy-runtime-atomic-*",context.allocator)
    test_require(created==nil && cwd_error==nil && os.set_working_directory(path)==nil,
        "runtime-dispatch/create dedicated disposable replacement fixture")
    defer {
        _=os.remove(SAVE_FILE);_=os.remove(ROUND5_BACKUP)
        _=os.set_working_directory(old);_=os.remove(path)
        delete(old);delete(path)
    }
    original:=new_game();original.clock=93;original.player=plot_pos(0);original.slot=1
    bytes,status:=save_payload(&original)
    defer delete(bytes)
    test_require(status==.OK && os.write_entire_file(SAVE_FILE,bytes)==nil,
        "runtime-dispatch/write synthetic primary onto unshared fixture path")
    s:=runtime_probe_session();s.game.demo_mode=false;s.game.player=GATE_FARM
    runtime_edge(.F9,true);runtime_edge(.E,true);step(&s,0.017)
    test_require(s.game.player==original.player && s.game.plots==original.plots &&
        s.game.inv==original.inv && s.game.clock==original.clock,
        "runtime-dispatch/F9 consumes same-frame E and does not tick the replacement farm")
    runtime_edge(.F9,false);runtime_edge(.E,false);qa_tick(&s,0)
    qa_press_key(&s,.E)
    test_require(s.game.plots[0].crop==.Wheat,"runtime-dispatch/fresh E acts on restored farm")

    _=os.remove(SAVE_FILE)
    test_require(os.write_entire_file(ROUND5_BACKUP,bytes)==nil,
        "runtime-dispatch/write only a synthetic backup, leaving isolated primary missing")
    save_write_fixture_enabled=true
    defer {save_write_fixture_enabled=false}
    qa_press_key(&s,.F8)
    test_require(s.backup_review.valid,"runtime-dispatch/isolated first F8 still reviews exact backup")
    runtime_edge(.F8,true);runtime_edge(.E,true);step(&s,0.017)
    test_require(s.game.plots==original.plots && s.game.inv==original.inv &&
        s.game.clock==original.clock && profile_entry_status(SAVE_FILE,false)==.OK,
        "runtime-dispatch/F8 confirmation consumes same-frame E after exact restore")
    runtime_edge(.F8,false);runtime_edge(.E,false);qa_tick(&s,0)
}
