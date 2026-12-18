package cozy_farm_runtime

import "core:fmt"
import "core:strings"
import "core:testing"
import rl "vendor:raylib"

// root-odin-test: farm_world_cue_model_test
farm_world_cue_model_test :: proc(t:^testing.T) {
    g:=new_game()
    testing.expect(t,farm_world_plot_cue(&g,5)==.None &&
        farm_world_plot_cue(&g,6)==.Locked && farm_world_plot_cue(&g,35)==.Locked &&
        farm_world_plot_cue(&g,36)==.None)
    g.level=1
    testing.expect(t,farm_world_plot_cue(&g,6)==.None && farm_world_plot_cue(&g,12)==.Locked)
    g.level=4
    g.plots[35]={crop=.Wheat,growth=1}
    g.inv[.Wheat]=INV_LIMIT
    testing.expect(t,farm_world_plot_cue(&g,35)==.Bag_Blocked)
    g.inv[.Wheat]-=1
    testing.expect(t,farm_world_plot_cue(&g,35)==.Ready)
    g.animals[0]={kind=.Chicken,progress=1}
    g.animals[1]={kind=.Chicken,progress=1}
    g.animals[2]={kind=.Bee,progress=1}
    g.inv[.Egg]=INV_LIMIT
    g.inv[.Fertilizer]=INV_LIMIT-1
    model:=farm_world_pen_readiness(&g)
    testing.expect(t,model[.Chicken]==(Farm_World_Pen{2,0,.Bag_Blocked}) &&
        model[.Bee]==(Farm_World_Pen{1,1,.Ready}))
    g.inv[.Egg]-=2
    before:=g
    model=farm_world_pen_readiness(&g)
    testing.expect(t,model[.Chicken]==(Farm_World_Pen{2,1,.Partial}) &&
        model[.Chicken].collectible==care_collection_stock(&g,.Chicken).collectible && g==before)
    g.inv[.Fertilizer]+=1
    model=farm_world_pen_readiness(&g)
    testing.expect(t,model[.Chicken].cue==.Bag_Blocked && model[.Bee].cue==.Bag_Blocked)
    testing.expect(t,farm_world_animal_cue({kind=.Chicken},300)==.Hungry &&
        farm_world_animal_cue({kind=.Chicken},DUSK)==.None &&
        farm_world_animal_cue({kind=.Chicken,progress=0.9999},300)==.None &&
        farm_world_animal_cue({kind=.Bee,progress=1},DUSK)==.Ready)
}

// root-odin-test: farm_world_layout_test
farm_world_layout_test :: proc(t:^testing.T) {
    for sign in Farm_World_Sign {
        en,vi:=farm_world_sign_copy(sign)
        testing.expect(t,en!=nil && vi_supported(vi) && vi_width(vi,15)+19<=176)
    }
    for kind in Fx_Kind {
        if kind==.None {continue}
        en,vi:=fx_caption(kind)
        testing.expect(t,en!=nil && vi_supported(vi) && vi_width(vi,15)<=132)
    }
    crops,animals:=farm_world_ledger_vi({plots_ready=36,plots_growing=36,plots_empty=36,
        animals_ready=20,animals_working=20,animals_hungry=20})
    size:=farm_world_ledger_text_size(crops,animals)
    testing.expect(t,vi_supported(crops) && vi_supported(animals) && size>=11 &&
        vi_width(crops,size)<=FARM_WORLD_LEDGER_TEXT_RAIL && vi_width(animals,size)<=FARM_WORLD_LEDGER_TEXT_RAIL &&
        vi_width("VẬT NUÔI",12)<84)
    l,r,ok:=farm_world_identity_points({400,400},0.6,960,600)
    testing.expect(t,ok && l.x<400 && r.x>400 && l.y==r.y && l.y>400)
    l,r,ok=farm_world_identity_points({400,400},1.8,960,600)
    testing.expect(t,ok && r.x-l.x<=36 && r.x-l.x>=16)
    _,_,ok=farm_world_identity_points({-1,400},1,960,600)
    testing.expect(t,!ok)
}

test_farm_world_access :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game()
    g.vi_ui=true;g.demo_mode=true;g.high_contrast=true;g.day=LAST_PLAYABLE_DAY
    g.clock=DUSK+1;g.player=plot_pos(0);g.plots[0]={crop=.Wheat,growth=0.3}
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.E)
    test_require(s.game.day==LAST_PLAYABLE_DAY && s.game.plots[0]==g.plots[0] &&
        strings.contains(s.game.notice,"Ngày cuối"),"actual terminal dusk interaction does not promise another dawn")
    s.game.tool_pin=.Fertilizer
    s.game.inv[.Fertilizer]=2
    qa_press_key(&s,.E)
    test_require(s.game.plots[0].fertilized && s.game.inv[.Fertilizer]==1 && s.game.plots[0].growth==0.3 &&
        strings.contains(s.game.notice,"không còn đủ nắng"),"terminal fertilizer keeps exact action and reports insufficient remaining daylight")
    s.game.clock=DUSK-18
    s.game.plots[0]={crop=.Wheat,growth=0.99}
    qa_press_key(&s,.E)
    test_require(s.game.plots[0].fertilized && s.game.inv[.Fertilizer]==0 &&
        s.game.notice=="Fertilized. This crop will grow faster.","enough last-day light preserves the original successful boost")
    s.game.day=1;s.game.vi_ui=false;s.game.tool_pin=.None;s.game.clock=DUSK
    qa_press_key(&s,.E)
    test_require(s.game.notice=="This crop will start growing again at dawn." && s.game.day==1,
        "ordinary dusk still forecasts a real next morning")
    report_farm_world_frames(o)
    if o.qa_livestock_assets {test_farm_feed_trough_native()}
    test_require(profile_entry_status(SAVE_FILE,false)==.Missing,"farm access and visual fixtures never create progress")
    fmt.println("QA_TEST_PASS")
}

farm_world_test_camera :: proc(target:rl.Vector2,zoom:f32)->rl.Camera2D {
    return {target=target,zoom=zoom,offset={f32(rl.GetScreenWidth())/2,f32(rl.GetScreenHeight())/2}}
}

farm_world_edge_frame :: proc(g:^Game,cam:rl.Camera2D,name:cstring,full:bool,t:=f32(2.2),clean:=false) {
    for _ in 0..<5 {
        rl.BeginDrawing()
        rl.ClearBackground({43,58,46,255})
        render_world(g,cam,t,clean=clean,precision=true,full_view=full)
        rl.EndDrawing()
    }
    qa_write_png(name)
}

report_farm_world_frames :: proc(o:Options) {
    g:=new_game()
    g.demo_mode=true;g.vi_ui=true;g.high_contrast=true;g.level=2
    g.day=2;g.clock=150;g.player=plot_pos(1)
    g.plots[0]={crop=.Wheat,growth=1}
    g.plots[1]={crop=.Berry,growth=1}
    g.plots[2]={crop=.Wheat,growth=0.4,fertilized=true}
    g.inv[.Wheat]=INV_LIMIT;g.inv[.Egg]=INV_LIMIT;g.inv[.Fertilizer]=INV_LIMIT-1
    g.animals[0]={kind=.Chicken,progress=1};g.animals[1]={kind=.Chicken}
    g.animals[2]={kind=.Cow,progress=1};g.animals[3]={kind=.Cow,progress=1}
    g.animals[4]={kind=.Cow,feed=8,progress=0.65}
    s:=Session{game=g,camera=farm_world_test_camera({800,480},0.56),elapsed=2.2}
    qa_render_panel(&s,"qa-farm-access-wide-vi.png")
    s.camera=farm_world_test_camera({500,497},1.22)
    s.reduced_motion=true
    s.fx[0]={.Planted,plot_pos(3),1.1}
    s.fx[1]={.Harvested,plot_pos(5),1.1}
    s.fx[2]={.Fertilized,plot_pos(10),1.1}
    qa_render_panel(&s,"qa-farm-access-tight-vi.png")
    s.game.vi_ui=false
    qa_render_panel(&s,"qa-farm-access-tight-en.png")
    s.game.vi_ui=true
    s.game.day=1
    for weather(s.game.day)!=.Rain && s.game.day<50 {s.game.day+=1}
    s.game.clock=DUSK+20
    s.game.player=pen_pos(.Cow)+rl.Vector2{50,86}
    s.camera=farm_world_test_camera(pen_pos(.Cow)+rl.Vector2{8,44},1.12)
    s.fx={}
    qa_render_panel(&s,"qa-farm-access-night-vi.png")
    farm_world_edge_frame(&s.game,s.camera,"qa-farm-access-clean-photo.png",false,2.2,true)
    wide:=g
    wide.level=4;wide.day=2
    for &crop in wide.plots {crop={crop=.Wheat,growth=1}}
    for &animal,i in wide.animals {animal={kind=Beast(1+i/5),progress=1}}
    s.game=wide;s.camera=farm_world_test_camera({800,480},0.56)
    qa_render_panel(&s,"qa-farm-access-ledger-max.png")
    cell:=plot_pos(0)
    edge:=farm_world_test_camera({cell.x+f32(rl.GetScreenWidth())/(2*1.2)+20,cell.y},1.2)
    farm_world_edge_frame(&g,edge,"qa-farm-access-edge-plot-full.png",true)
    farm_world_edge_frame(&g,edge,"qa-farm-access-edge-plot-cull.png",false)
    test_require(scenery_png_equal("qa-farm-access-edge-plot-full.png","qa-farm-access-edge-plot-cull.png"),
        "marked crop silhouette and lock cues remain pixel-exact when grazing the culling edge")
    g.level=4
    places:=render_animal_places(&g,2.2)
    a:=places[0]
    edge=farm_world_test_camera({a.x+f32(rl.GetScreenWidth())/(2*1.2)+10,a.y},1.2)
    farm_world_edge_frame(&g,edge,"qa-farm-access-edge-animal-full.png",true)
    farm_world_edge_frame(&g,edge,"qa-farm-access-edge-animal-cull.png",false)
    test_require(scenery_png_equal("qa-farm-access-edge-animal-full.png","qa-farm-access-edge-animal-cull.png"),
        "non-color readiness glyphs and animal shadows remain pixel-exact at a tight culling edge")
}

// Only the explicit private-art probe renders these extra no-save fixtures.
test_farm_feed_trough_native :: proc() {
    present:=farm_feed_trough_assets_open()
    defer farm_feed_trough_assets_close()
    fmt.printf("QA_FEED_TROUGH=%v\n",present)
    g:=new_game()
    g.demo_mode=true;g.day=4;g.level=4;g.clock=150
    g.animals[0]={kind=.Cow}
    p:=pen_pos(.Cow)
    g.player=p+{0,66}
    camera:=farm_world_test_camera(p+{-12,22},1.48)
    farm_world_edge_frame(&g,camera,"qa-feed-trough-hungry.png",false)
    r:=farm_feed_trough_bounds(.Cow)
    edge:=farm_world_test_camera({r.x+5-f32(rl.GetScreenWidth())/(2*1.2),r.y},1.2)
    farm_world_edge_frame(&g,edge,"qa-feed-trough-edge-full.png",true)
    farm_world_edge_frame(&g,edge,"qa-feed-trough-edge-culled.png",false)
    test_require(scenery_png_equal("qa-feed-trough-edge-full.png","qa-feed-trough-edge-culled.png"),
        "Farm R5 empty trough is pixel-exact at the camera edge")
    g.high_contrast=true
    farm_world_edge_frame(&g,camera,"qa-feed-trough-contrast.png",false)
    g.high_contrast=false
    g.inv[.Wheat]=1
    farm_animals(&g,.Cow)
    test_require(!farm_feed_trough_needed(&g,.Cow) && g.inv[.Wheat]==0,
        "Farm R5 native trough cue disappears after paying exactly one ration")
    farm_world_edge_frame(&g,camera,"qa-feed-trough-fed.png",false)
    g.level=beast_unlock(.Sheep);g.clock=190;g.animals[1]={kind=.Sheep}
    p=pen_pos(.Sheep)
    g.player=p+{0,66}
    farm_world_edge_frame(&g,farm_world_test_camera(p+{-12,22},1.48),"qa-feed-trough-sheep.png",false)
}
