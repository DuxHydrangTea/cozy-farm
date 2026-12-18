package cozy_farm_runtime

import "core:fmt"
import "core:os"
import rl "vendor:raylib"

// Existing field math is an oracle for every plot/level and each action
// pattern; this test catches row wrap and newly unlocked partial rows.
test_runtime_neighbors :: proc() {
    same:=true
    cases:=0
    for level in 0..=4 {
        g:=new_game();g.level=level
        for &p,i in g.plots {
            m:=i%4
            if m!=0 {p={crop=.Wheat,growth=1 if m==1 else 0.4,fertilized=m==2}}
        }
        for index in 0..<plot_capacity(level) {
            for action in Farm_Plot_Action {
                if action==.None {continue}
                item:=Item.Fertilizer if action==.Fertilize else Item.Wheat_Seed
                old:[5]int
                old_count:=0
                for i in 0..<plot_capacity(level) {
                    if distance_sq(plot_pos(i),plot_pos(index))>PLOT_NEIGHBOR_RADIUS*PLOT_NEIGHBOR_RADIUS ||
                       farm_plot_action(g.plots[i],item)!=action {continue}
                    old[old_count]=i;old_count+=1
                }
                got,n:=nearby_plots(&g,index,item,action)
                same=same && n==old_count && got==old
                cases+=1
            }
        }
    }
    test_require(same && cases==306,"runtime-work/cardinal batching matches all 306 old row-major cases (5 candidates vs 36)")
}

RUNTIME_WORK_TEST_MARKER :: "qa-runtime-work-synthetic.marker"
RUNTIME_WORK_TEST_OWNER :: "synthetic-runtime-work-fixtures"

runtime_fx_fixture :: proc(s:^Session) {
    s.fx[0]={.Harvested,plot_pos(0),1.1}
    s.fx_head=1
}
runtime_fx_side_effects :: proc(s:^Session) {
    test_require(read_same_save_health(RUNTIME_WORK_TEST_MARKER,transmute([]byte)string(RUNTIME_WORK_TEST_OWNER)) &&
         profile_entry_status(SAVE_FILE,false)==.Missing &&
         profile_entry_status(ROUND5_BACKUP,false)==.Missing,
         "runtime-work/FX persistence test requires empty explicitly owned synthetic scope")
    s.game.demo_mode=true
    runtime_fx_fixture(s)
    qa_press_key(s,.F9)
    test_require(s.fx_head==1 && s.fx[0].life>0,"runtime-work/no reload leaves present effects alone")
    s.game.demo_mode=false
    round5_write_game(SAVE_FILE,529)
    qa_press_key(s,.F9)
    test_require(s.fx_head==0 && s.fx=={} && s.game.coins==529,
        "runtime-work/valid F9 replaces progress and discards old effects")
    invalid :: "{owned-malformed-work-fixture"
    test_require(os.write_entire_file(SAVE_FILE,invalid)==nil,"runtime-work/prepare malformed synthetic primary")
    round5_write_game(ROUND5_BACKUP,777)
    runtime_fx_fixture(s)
    qa_press_key(s,.F8)
    armed:=s.fx_head==1 && s.backup_review.valid
    qa_press_key(s,.F8)
    test_require(armed && s.fx=={} && s.fx_head==0 && s.game.coins==777,
        "runtime-work/F8 preview keeps FX, successful confirmed restore clears FX")
    s.game.demo_mode=true;s.game.clock=DUSK
    runtime_fx_fixture(s)
    _=apply_target(s,{.Bed,0})
    test_require(s.game.day==2 && s.fx=={},"runtime-work/direct sleep clears prior day particles")
    runtime_fx_fixture(s);s.fade=0.25;s.swapped=false
    step(s,0.02)
    test_require(s.game.area==.Town && s.fx=={},"runtime-work/area transition clears prior-area effects")
}

runtime_work_render :: proc(g:^Game,cam:rl.Camera2D,path:cstring,full:bool) {
    for _ in 0..<8 {
        rl.BeginDrawing()
        rl.ClearBackground({43,58,46,255})
        render_world(g,cam,2.40,full_view=full,clean=true)
        rl.EndDrawing()
    }
    qa_write_png(path)
}

test_runtime_work :: proc(o:Options) {
    test_require(read_same_save_health(RUNTIME_WORK_TEST_MARKER,transmute([]byte)string(RUNTIME_WORK_TEST_OWNER)),
        "runtime-work/requires a dedicated synthetic folder marker")
    test_runtime_neighbors()
    test_require(photo_drawable(960,600,960,600,false) && !photo_drawable(960,600,960,600,true) &&
        !photo_drawable(960,600,960,0,false),"runtime-work/photo rejects minimized or unusable framebuffer")
    test_require(fx_projected_visible({-50,40},960,600,30) && !fx_projected_visible({-100,40},960,600,30) &&
        fx_projected_visible({20,640},960,600,30) && !fx_projected_visible({20,680},960,600,30),
        "runtime-work/FX clip retains partial label or particles but excludes remote groups")
    test_require(!trade_needs_menu(false,false,false,0) && trade_needs_menu(true,false,false,0) &&
        trade_needs_menu(false,true,false,0) && trade_needs_menu(false,false,true,0) &&
        trade_needs_menu(false,false,false,1),"runtime-work/idle shop skips update menu; all inputs still need fresh rows")
    test_require(lawn_cache_index(1600,1000,501)==0 && lawn_cache_index(1600,1000,229)==1 &&
        lawn_cache_index(1600,1000,17)<0 && lawn_cache_index(960,600,501)<0,
        "runtime-work/static lawn cache indexes exact world layouts, not unrecognized dimensions")
    temp_name::"qa-runtime-photo-collision"
    test_require(profile_entry_status(temp_name,false)==.Missing && photo_preflight_status(temp_name)==.OK,
        "runtime-work/screenshot preflight accepts missing directory without creating it")
    sentinel::"synthetic-picture-directory-collision"
    test_require(os.write_entire_file(temp_name,sentinel)==nil && photo_preflight_status(temp_name)==.Protected &&
        read_same_save_health(temp_name,transmute([]byte)string(sentinel)),
        "runtime-work/blocked screenshot preflight leaves file intact")
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    runtime_fx_side_effects(&s)
    s=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.O);qa_press_key(&s,.TAB)
    test_require(s.studio.anchor==0 && s.studio.anchor_label!=nil && s.studio.anchor_next==1,
        "runtime-work/Studio caches selected landmark and advances separate cursor")
    qa_press_key(&s,.RIGHT)
    test_require(s.studio.anchor==-1 && s.studio.anchor_label==nil && s.studio.anchor_next==1,
        "runtime-work/panning clears stale label while preserving landmark cycle")
    qa_press_key(&s,.TAB)
    test_require(s.studio.anchor==1 && string(s.studio.anchor_label)=="Crop field" && s.game==g,
        "runtime-work/next landmark survives manual pan; game remains unchanged")

    g.area=.Town;g.day=7;g.clock=235;g.high_contrast=true
    w,h:=f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight())
    cam:=rl.Camera2D{target=FOUNTAIN_POS+{355,13},offset={w*0.5,h*0.5},zoom=2.8}
    view:=draw_view(cam,w,h)
    total,kept:=0,0
    for row in 0..<4 {for col in 0..<37 {
        x:=119+f32(col)*36+f32(row%2)*17;y:=475+f32(row)*19
        total+=1
        if art_avenue_visible(view,x,y) {kept+=1}
    }}
    test_require(total==148 && kept>0 && kept<total &&
        !festival_decor_visible(view,FOUNTAIN_POS,.Bunting),
        "runtime-work/camera retains some masonry but excludes far festival canopy")
    fmt.printf("QA_MASONRY_GROUPS=%d/%d\n",kept,total)
    runtime_work_render(&g,cam,"runtime-work-town-full.png",true)
    runtime_work_render(&g,cam,"runtime-work-town-cull.png",false)
    test_require(scenery_png_equal("runtime-work-town-full.png","runtime-work-town-cull.png"),
        "runtime-work/compact Town high-contrast and festival culling is pixel exact")
    cam.target=FOUNTAIN_POS+{205,0}
    test_require(festival_decor_visible(draw_view(cam,w,h),FOUNTAIN_POS,.Bunting),
        "runtime-work/edge of festival canopy stays in view")
    runtime_work_render(&g,cam,"runtime-work-festival-full.png",true)
    runtime_work_render(&g,cam,"runtime-work-festival-cull.png",false)
    test_require(scenery_png_equal("runtime-work-festival-full.png","runtime-work-festival-cull.png"),
        "runtime-work/partial festival canopy, lanterns and petals retain exact pixels")
    fmt.println("QA_TEST_PASS")
}
