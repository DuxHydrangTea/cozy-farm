package cozy_farm_runtime

import rl "vendor:raylib"
import "core:fmt"

// Dedicated QA entry point: uses only synthetic game state and replay events.
test_runtime_input :: proc(o:Options) {
    test_runtime_route_metrics()
    two:=[4]bool{true,false,true,false}
    test_require(controller_slot(2,two)==2 && controller_slot(1,two)==0 &&
        controller_slot(1,{})==-1,"runtime/controller seat survives lower-index reconnect, switches only if absent")
    mask:Pad_Handoff
    frame:=Controller_Frame{connected=true,stick={1,0}}
    frame.pressed[.RIGHT_FACE_DOWN]=true;frame.down[.RIGHT_FACE_DOWN]=true
    controller_mask_handoff(&frame,&mask,true)
    test_require(!frame.down[.RIGHT_FACE_DOWN] && !frame.pressed[.RIGHT_FACE_DOWN] &&
        frame.stick=={},"runtime/held confirm and axis on new controller do not leak into play")
    next:=Controller_Frame{connected=true}
    controller_mask_handoff(&next,&mask,false)
    next.down[.RIGHT_FACE_DOWN]=true;next.pressed[.RIGHT_FACE_DOWN]=true;next.stick={0.4,0}
    controller_mask_handoff(&next,&mask,false)
    test_require(next.pressed[.RIGHT_FACE_DOWN] && next.stick.x==0.4,"runtime/neutral then fresh confirm is accepted")
    drift:=Controller_Frame{connected=true,stick={0.07,-0.1}}
    test_require(!controller_hint_mode(false,{},drift,false) && controller_hint_mode(false,drift,next,false) &&
        !controller_hint_mode(true,next,next,true) && !controller_hint_mode(true,next,{},false),
        "runtime/hint handoff ignores drift, follows activity, gives same-frame desktop precedence")
    nan:=transmute(f64)u64(0x7ff8000000000000)
    inf:=transmute(f64)u64(0x7ff0000000000000)
    nominal:=FRAME_PACER_PERIOD
    test_require(frame_measured(0.5,nominal)==0.5 && frame_delta_clamped(12,12.5)==0.1 &&
        frame_measured(0,nominal)==f32(nominal) && frame_measured(nan,nominal)==f32(nominal) &&
        frame_measured(inf,nominal)==f32(nominal) && frame_measured(-1,nominal)==f32(nominal),
        "runtime/500ms hitch is measured in full, simulation caps at 100ms; invalid samples use nominal")
    paid:=Animal{kind=.Chicken,progress=0.9999}
    test_require(!art_animal_hungry(paid,150) && art_animal_hungry({kind=.Chicken,progress=0.999},150) &&
        !art_animal_hungry({kind=.Chicken,progress=1},150) && !art_animal_hungry({kind=.Chicken},DUSK+1),
        "runtime/paid residue is not drawn as hungry and night never shows the indicator")
    test_require(art_animal_visible({100,100},{117,99,160,120,true}) &&
        !art_animal_visible({100,100},{140,99,200,120,true}),
        "runtime/sprite edge including shadow is retained, fully separated group is culled")

    init_screen(o,true)
    defer rl.CloseWindow()
    test_runtime_dispatch_views()
    test_presented_action_inputs()
    tools_game:=new_game();tools_game.demo_mode=true;tools_game.player=plot_pos(0)
    tools_session:=Session{game=tools_game,camera=fit_camera(tools_game.player,tools_game.player,1)}
    modal_keys(&tools_session,.TWO,.E)
    test_require(tools_session.game.slot==1 && tools_session.game.plots[0].crop==.None &&
        tools_session.game.inv[.Wheat_Seed]==tools_game.inv[.Wheat_Seed],
        "select plus use is selection only")
    qa_press_key(&tools_session,.E)
    test_require(tools_session.game.plots[0].crop==.Wheat &&
        tools_session.game.inv[.Wheat_Seed]==tools_game.inv[.Wheat_Seed]-1,
        "the fresh use edge plants the selected tool exactly once")
    g:=new_game();g.demo_mode=true;g.level=4;g.slot=1;g.player=(plot_pos(0)+plot_pos(1))*0.5
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    camera:=s.camera;w,h:=f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight())
    bad:=camera;bad.zoom=transmute(f32)u32(0x7fc00000)
    test_require(world_pointer_ok(camera,{0,0},w,h) && world_pointer_ok(camera,{w-1,h-1},w,h) &&
        !world_pointer_ok(camera,{-1,0},w,h) && !world_pointer_ok(camera,{w,0},w,h) &&
        !world_pointer_ok(camera,{0,h},w,h) && !world_pointer_ok(bad,{1,1},w,h),
        "runtime/render and click use one finite half-open viewport guard")
    before:=s.game.inv
    pix:=rl.GetWorldToScreen2D(plot_pos(1),camera)
    rl.PlayAutomationEvent({type=QA_MOUSE_POS,params={i32(pix.x),i32(pix.y),0,0}})
    rl.PlayAutomationEvent({type=QA_MOUSE_DOWN,params={0,0,0,0}})
    step(&s,0.017,true)
    test_require(s.game.plots[0].crop==.None && s.game.plots[1].crop==.None && s.game.inv==before,
        "runtime/click delivered on a resized frame cannot plant either adjacent plot")
    rl.PlayAutomationEvent({type=QA_MOUSE_UP,params={0,0,0,0}})
    qa_tick(&s,0.017)
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.Z),0,0,0}})
    rl.PlayAutomationEvent({type=QA_MOUSE_DOWN,params={0,0,0,0}})
    qa_tick(&s,0.017)
    test_require(s.overview && s.game.inv==before,"runtime/overview plus click never applies an old world point")
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.Z),0,0,0}})
    rl.PlayAutomationEvent({type=QA_MOUSE_UP,params={0,0,0,0}})
    qa_tick(&s,0.017);qa_click_world(&s,plot_pos(1))
    test_require(s.game.plots[1].crop==.Wheat && s.game.plots[0].crop==.None,
        "runtime/fresh click on resized projection plants only the selected plot")
    route:=walk_route_find(.Town,FOUNTAIN_POS+{-95,0},FOUNTAIN_POS+{95,0})
    s.game.area=.Town;s.game.player=FOUNTAIN_POS+{-95,0};s.walk_path=route;s.walk_line=true
    s.camera=fit_camera(s.game.player,s.game.player,1)
    cached_files:=[3]cstring{"runtime-route-cached-0.png","runtime-route-cached-1.png","runtime-route-cached-2.png"}
    plain_files:=[3]cstring{"runtime-route-plain-0.png","runtime-route-plain-1.png","runtime-route-plain-2.png"}
    for i in 0..<3 {
        s.game.high_contrast=i==1;s.reduced_motion=i==2
        left:=cached_files[i]
        qa_render_panel(&s,left)
        s.walk_path.art={}
        right:=plain_files[i]
        qa_render_panel(&s,right)
        test_require(scenery_png_equal(left,right),"runtime/route cache is pixel exact in normal, contrast and still poses")
        s.walk_path=route
    }
    g=new_game();g.demo_mode=true;g.level=4;g.clock=196
    for &a,i in g.animals {a={kind=Beast(i%5+1),progress=1 if i%3==0 else 0.9999}}
    // A ready group is on the border; other occupied pens are outside.
    places:=render_animal_places(&g,2.4)
    edge_cam:=rl.Camera2D{target=places[0],offset={-5,h*0.5},zoom=1.8}
    view:=draw_view(edge_cam,w,h);drawn:=0
    for p in places {if art_animal_visible(p,view) {drawn+=1}}
    test_require(drawn>0 && drawn<len(places),"runtime/herd culling retains straddling groups and reduces draws")
    fmt.printf("QA_EDGE_ANIMAL_GROUPS=%d/%d\n",drawn,len(places))
    scenery_view_test_draw(&g,edge_cam,"runtime-herd-full.png",true,2.4)
    scenery_view_test_draw(&g,edge_cam,"runtime-herd-cull.png",false,2.4)
    test_require(scenery_png_equal("runtime-herd-full.png","runtime-herd-cull.png"),
        "runtime/culling herd boundary including shadows, ready and paid animals is pixel exact")
    fmt.println("QA_TEST_PASS")
}

test_runtime_route_metrics :: proc() {
    // Original whole-grid seeding retained only as an oracle for these fixtures.
    worst:=0;parity:=true
    probes:=[?]rl.Vector2{{36,36},{92,92},{800,445},{966,864},{107.999,107.999},
                           {108,108},{108.001,108.001},{WORLD_W-36,WORLD_H-36}}
    for p in probes {
        bounded,reference:Walk_Route_Search
        walk_route_seed_grid(&bounded,.Farm,p)
        for j in 0..<WALK_ROUTE_CELLS {
            cell:=walk_route_grid_pos(j)
            if distance_sq(p,cell)>WALK_ROUTE_CONNECT*WALK_ROUTE_CONNECT {continue}
            if !walk_route_open(.Farm,cell) {reference.parent[j]=-2}
            else if walk_route_segment_clear(.Farm,p,cell) {walk_route_enqueue(&reference,j,-1)}
        }
        x0,y0,x1,y1:=walk_seed_bounds(p)
        worst=max(worst,(x1-x0+1)*(y1-y0+1))
        parity=parity && reference==bounded
    }
    test_require(parity && worst<=25,"runtime/bounded grid visits at most 25 cells; state and FIFO ordering match full scan")
    fmt.printf("QA_ROUTE_SEED_CELLS=%d/%d (maximum sampled)\n",worst,WALK_ROUTE_CELLS)
    route:=walk_route_find(.Town,FOUNTAIN_POS+{-95,0},FOUNTAIN_POS+{95,0})
    uncached,valid:=walk_route_art_measure(&route)
    test_require(valid && route.count>=2 && walk_route_art_current(&route) && route.art.total==uncached,
        "runtime/generated stable segment lengths equal uncached sum")
    route.points[1].x+=2
    test_require(!walk_route_art_current(&route),"runtime/edited points reject previous render cache")
    route.points[1].x=transmute(f32)u32(0x7fc00000)
    _,ok:=walk_route_art_measure(&route)
    test_require(!ok && !walk_route_art_current(&route),"runtime/malformed changed route is neither drawn nor cached")
}
