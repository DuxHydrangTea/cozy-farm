package cozy_farm_runtime

import "core:strings"
import rl "vendor:raylib"

chore_access_fixture :: proc()->Game {
    g:=new_game()
    g.level=2;g.day=9;g.clock=240;g.demo_mode=true
    g.plots[0]={crop=.Wheat,growth=1};g.plots[9]={crop=.Berry,growth=1}
    g.plots[10]={crop=.Wheat,growth=1};g.plots[18]={crop=.Melon,growth=1}
    g.animals[0]={kind=.Chicken,progress=1};g.animals[1]={kind=.Duck,progress=1}
    return g
}

test_chore_access_model :: proc() {
    g:=chore_access_fixture()
    plot_flag:=Farm_Chore_Marker{target={kind=.Plot,index=9},crop=.Berry}
    above:=plot_pos(0)
    g.player=above
    wrong:=plot_pos(9)+{18,-42}
    camera:=rl.Camera2D{target={576,430},offset={480,300},zoom=f32(5.0/6.0)}
    mark:=farm_chores_world_mark(&g,plot_flag,camera)
    test_require(target_at(&g,wrong,true)=={kind=.Plot,index=0} &&
        farm_chores_world_hit(mark,rl.GetWorldToScreen2D(wrong,camera)) &&
        !farm_chores_world_hit(mark,rl.GetWorldToScreen2D(above,camera)),
        "painted world diamond covers a real adjacent harvest without covering its ordinary plot center")
    test_require(!farm_chores_world_hit({},rl.GetWorldToScreen2D(wrong,camera)),
        "same world click remains an ordinary field action when no temporary mark was presented")

    g.guide.pin=.Field;g.guide.roadmap_pin={pin=.Field,plot=1}
    box:=quest_map_views({20,35,920,530})
    m:=Farm_Chore_Marker{target={kind=.Plot,index=18},crop=.Melon}
    live:=quest_map_point(box[0],plot_pos(1))+{0,3}
    drawn:=farm_chores_map_marker(&g,m,box[0])
    old_rect:=rl.Rectangle{drawn.pixel.x+14,drawn.pixel.y-19,12,12}
    test_require(rl.CheckCollisionPointRec(live,old_rect) && drawn.flag.width>0 &&
        !rl.CheckCollisionPointRec(live,drawn.flag) &&
        quest_map_pick(&g,box,live)==.Field && drawn.pixel==quest_map_point(box[0],plot_pos(18)),
        "alternate Map quadrant avoids another live Field hit center without moving the marked dot")
    g.player={460,430}
    pen:=Farm_Chore_Marker{target={kind=.Pen,index=int(Beast.Chicken)}}
    drawn_world:=farm_chores_world_mark(&g,pen,camera)
    pixel:=rl.GetWorldToScreen2D(drawn_world.anchor,camera)
    test_require(pixel.x>=15 && pixel.y>=15 && pixel.x<945 && pixel.y<585 &&
        rl.CheckCollisionPointRec(pixel,{309,16,342,47}) &&
        farm_chores_bearing(&g,pen,camera,960,600).active,
        "Chicken pennant is geometrically onscreen but the actual farm HUD masks it")
    camera.target.y-=100
    test_require(!farm_chores_bearing(&g,pen,camera,960,600).active,
        "moving the pen's mark clear of the HUD hides the redundant bearing")

    g.plots[9]={};g.plots[18]={}
    v:=farm_chores_survey(&g)
    test_require(farm_chores_next_plot(&v,.Ready,0,1,0)==10 &&
        farm_chores_next_plot(&v,.Ready,10,-1,0)==0 &&
        farm_chores_cycle_plot(&v,.Ready,10,1)==0 &&
        farm_chores_cycle_plot(&v,.Ready,9,-1)==0,
        "disconnected diagonal matches have deterministic arrows and an explicit cyclic order")
    test_require(farm_chores_cycle_plot(&v,.Blocked,9,1)==9 &&
        farm_chores_next_plot(&v,.Blocked,9,1,0)==9,
        "empty filters never move a hidden selection or create a match")
    g.player=pen_pos(.Duck)
    test_require(farm_chores_nearest_pen(&g)==.Duck && farm_chores_nearest(&g)>=0,
        "nearest pen is selected separately even when a ripe field plot also exists")
    g.inv[.Duck_Egg]=INV_LIMIT
    test_require(farm_chores_nearest_pen(&g)==.Chicken,
        "a full product stack skips the closer pen with an otherwise ready animal")
    g.inv[.Fertilizer]=INV_LIMIT
    test_require(farm_chores_nearest_pen(&g)==.None && farm_chores_nearest(&g)>=0,
        "full shared fertilizer stack produces no collectible pen despite available field crops")
    g.inv[.Wheat]=INV_LIMIT-1;g.plots[2]={crop=.Wheat,growth=1}
    v=farm_chores_survey(&g)
    test_require(v.blocked==0 && v.ready==3 && v.collectible==1 &&
        strings.contains(farm_chores_blocked_copy(&v,false),"2 ripe crops") &&
        strings.contains(farm_chores_blocked_copy(&v,true),"2 cây"),
        "partial capacity is reported accurately without assigning failure to particular plots")
    g.inv[.Wheat]=INV_LIMIT
    v=farm_chores_survey(&g)
    test_require(v.blocked==3 && farm_chores_blocked_copy(&v,false)=="" &&
        farm_chores_blocked_copy(&Farm_Chore_Survey{},false)=="No ripe plots to collect.",
        "fully blocked plots get actual rows, and no ripe crop has a separate empty reason")
}

test_chore_access_native :: proc() {
    g:=chore_access_fixture()
    g.player=plot_pos(0)
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),
        chores={marker={target={kind=.Plot,index=9},crop=.Berry}}}
    draw_frame(&s)
    trap:=plot_pos(9)+{18,-42}
    at:=rl.GetWorldToScreen2D(trap,s.camera)
    runtime_pointer_event(at,true)
    test_require(presented_chore_hit(&s,at) && prepare_farm_pointer(&s,false).target.kind==.None,
        "actual painted pennant consumes the known neighbor-targeting pointer preflight")
    step(&s,0)
    runtime_pointer_event(at,false);qa_tick(&s,0)
    test_require(s.game.plots==g.plots && s.game.inv==g.inv,
        "clicking the world pennant cannot harvest the adjacent ripe plot")
    s.camera.zoom*=1.25
    draw_frame(&s)
    at=rl.GetWorldToScreen2D(trap,s.camera)
    runtime_pointer_event(at,true);step(&s,0)
    runtime_pointer_event(at,false);qa_tick(&s,0)
    test_require(s.game.plots==g.plots && s.game.inv==g.inv,
        "inert hit uses the exact new presented zoom rather than a previous overlay position")
    qa_click_world(&s,plot_pos(0))
    test_require(s.game.plots[0].crop==.None && s.game.inv[.Wheat]==g.inv[.Wheat]+1 &&
        s.chores.marker.target.index==9,
        "deliberate crop-center click still harvests normally and retains the other plot mark")

    s.game.panel=.Map;s.game.guide.pin=.Field
    s.game.guide.roadmap_pin={pin=.Field,plot=1}
    s.chores.marker={target={kind=.Plot,index=18},crop=.Melon}
    draw_frame(&s)
    view:=quest_map_views(quest_panel_rect(true))[0]
    live:=quest_map_point(view,plot_pos(1))+{0,3}
    qa_click_screen(&s,live)
    test_require(s.game.guide.pin==.None && s.chores.marker.target.index==18 && s.game.panel==.Map,
        "native Field pin hit remains reachable when another marked plot's old pennant would intercept it")

    s.game.panel=.None;s.chores.marker={target={kind=.Pen,index=int(Beast.Chicken)}}
    // This pair isolates the persistent ledger. The ordinary harvest notice
    // from the just-tested click is separately a valid visibility blocker.
    s.game.notice="";s.game.notice_t=0
    w,h:=f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight())
    _,anchor:=farm_chores_world_vertices(pen_pos(.Chicken))
    s.camera={offset={w/2,h/2},target=anchor+{0,h/2-43},zoom=1}
    draw_frame(&s)
    test_require(s.presented_hud.world_chore.drawn && s.presented_hud.chore.width>0,
        "native world draw presents the fallback bearing when the marker overlaps actual HUD art")
    s.camera.target.y-=100;draw_frame(&s)
    test_require(s.presented_hud.chore.width==0,"bearing disappears on the first actual unobstructed draw")

    g=chore_access_fixture();g.plots[9]={};g.plots[18]={};g.panel=.Farm_Chores
    s=Session{game=g,camera=fit_camera(g.player,g.player,1),chores={filter=.Ready,plot=0,pen=.Duck}}
    draw_frame(&s)
    qa_press_key(&s,.RIGHT)
    test_require(s.chores.plot==10 && s.game==g,"native arrows reach a distant diagonal result without marking or mutation")
    runtime_edge(.PAGE_DOWN,true);runtime_edge(.ENTER,true);step(&s,0)
    runtime_edge(.PAGE_DOWN,false);runtime_edge(.ENTER,false);qa_tick(&s,0)
    test_require(s.chores.plot==0 && s.chores.marker.target.kind==.None,
        "keyboard cycling owns the frame even with simultaneous marker confirm")
    old_enabled,old_mock,old_frame:=pad_enabled,pad_mock,pad_frame
    defer {pad_enabled,pad_mock,pad_frame=old_enabled,old_mock,old_frame}
    pad_enabled=true;pad_mock=true;pad_frame={connected=true}
    qa_chord_frame(&s,.LEFT_FACE_RIGHT,.LEFT_TRIGGER_1)
    test_require(s.chores.plot==10 && s.chores.marker.target.kind==.None,
        "gamepad LB and directional cycle reaches the next visible filtered plot")
    s.chores.filter=.Pens;s.game.player=pen_pos(.Chicken)
    qa_chord_frame(&s,.RIGHT_FACE_UP)
    test_require(s.chores.filter==.Pens && s.chores.pen==.Chicken && s.chores.plot==10,
        "gamepad nearest in Pens selects an eligible pen without changing tabs or plot focus")
    s.game.inv[.Fertilizer]=INV_LIMIT
    s.game.player=pen_pos(.Duck)
    qa_chord_frame(&s,.RIGHT_FACE_UP)
    test_require(s.chores.filter==.Pens && s.chores.pen==.Chicken && s.chores.plot==10,
        "gamepad nearest does nothing when no pen is collectible and never jumps to the field")
}

capture_chore_access :: proc() {
    g:=chore_access_fixture();g.player=plot_pos(0)
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),chores={marker={target={kind=.Plot,index=9},crop=.Berry}}}
    qa_render_panel(&s,"qa-chore-access-world-neighbor.png")
    s.chores.marker={target={kind=.Pen,index=int(Beast.Chicken)}}
    w,h:=f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight())
    _,anchor:=farm_chores_world_vertices(pen_pos(.Chicken))
    camera:=s.camera
    s.camera={offset={w/2,h/2},target=anchor+{0,h/2-43},zoom=1}
    qa_render_panel(&s,"qa-chore-access-hud-overlap.png")
    s.camera=camera
    s.game.panel=.Map;s.game.guide.pin=.Field
    s.game.guide.roadmap_pin={pin=.Field,plot=1}
    s.chores.marker={target={kind=.Plot,index=18},crop=.Melon}
    qa_render_panel(&s,"qa-chore-access-map-offset.png")
    s.game.panel=.Farm_Chores;s.game.vi_ui=true;s.chores.filter=.Blocked;s.chores.marker={}
    s.game.inv[.Wheat]=INV_LIMIT-1
    s.game.plots[9]={};s.game.plots[18]={};s.game.plots[2]={crop=.Wheat,growth=1}
    qa_render_panel(&s,"qa-chore-access-partial-bag-vi.png")
    s.chores.filter=.Pens;s.chores.pen=.Chicken
    qa_render_panel(&s,"qa-chore-access-nearest-pen-vi.png")
}
