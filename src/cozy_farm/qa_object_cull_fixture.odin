package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

// Use the authored perimeter coordinates for this sample, not a mock sprite
// near an arbitrary point. If production placement changes the marker must
// still appear at this camera edge or the pixel test fails.
qa_south_tree :: proc(col:int)->(anchor:rl.Vector2,scale:f32) {
    base:=0.72+art_noise(col+224)*0.35
    return {46+f32(col)*108,997-art_noise(col+622)*22},0.84+base*0.2
}

qa_object_cull_pair :: proc(s:^Session,camera:rl.Camera2D,top,anchor:rl.Vector2,studio:bool) {
    w,h:=f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight())
    view:=draw_view(camera,w,h)
    foot_px:=rl.GetWorldToScreen2D(anchor,camera)
    crown_px:=rl.GetWorldToScreen2D(top,camera)
    test_require(view.valid && foot_px.y>h+2 && crown_px.y>=0 && crown_px.y<h && crown_px.x>=0 && crown_px.x<w,
        "real object crown or bench back is visible while the object foot is offscreen")
    test_require(!draw_view_hits(view,anchor.x-1,anchor.y-1,anchor.x+1,anchor.y+1),
        "point-only culling would incorrectly skip the visible object")
    if !studio {
        _,scale:=qa_south_tree(7)
        test_require(scenery_tree_in_view(view,anchor.x,anchor.y,scale),"production culling keeps the real canopy")
    }
    skipped:=0
    for col in 0..<15 {
        p,scale:=qa_south_tree(col)
        if !scenery_tree_in_view(view,p.x,p.y,scale) && scenery_tree_in_view({},p.x,p.y,scale) {skipped+=1}
    }
    test_require(skipped>=2,"culling excludes at least two real offscreen perimeter objects")
    before:=s.game
    local_target:=target_at(&s.game,s.game.player)
    rest_before:=town_bench_can_open(s)
    label:="studio" if studio else "normal"
    variants:=[2]bool{true,false}
    for reference in variants {
        for _ in 0..<3 {
            rl.BeginDrawing()
            rl.ClearBackground({24,33,40,255})
            light:=studio_light_clock(&s.game,&s.studio) if studio else s.game.clock
            render_world(&s.game,camera,0,clean=true,full_view=reference,sky=.Clear, light_override=light, weather_override=0)
            rl.EndDrawing()
        }
        variant:="full" if reference else "culled"
        qa_write_png(fmt.ctprintf("qa-object-cull-%s-%s.png",label,variant))
    }
    test_require(s.game==before && local_target==target_at(&s.game,s.game.player) && rest_before==town_bench_can_open(s),
        "changing culling cannot mutate progression, targeting or bench availability")
    fmt.printf("QA_OBJECT_CULL=%s,%d,%d,%d,%d\n",label,skipped,i32(crown_px.x),i32(crown_px.y),i32(foot_px.y))
}

qa_object_cull_fixture :: proc(o:Options) {
    qa_object_art_begin_hidden(o)
    defer rl.CloseWindow()
    trees:=scenery_tree_assets_open()
    defer scenery_tree_assets_close()
    town_bench_assets_open()
    defer town_bench_assets_close()
    test_require(trees==4 && town_bench_atlas.texture.id!=0,"culling requires real decoded synthetic object textures")
    w,h:=f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight())
    s:=Session{game=new_game()}
    s.game.demo_mode=true
    s.game.clock=258
    s.game.player=plot_pos(0)
    anchor,scale:=qa_south_tree(7)
    // At the usual fit zoom, frame the canopy but put its contact below the
    // normal viewport. Studio makes the same challenge for the Town bench.
    camera:=fit_camera_in_view(anchor,anchor,1,w,h,still=true)
    center:=rl.Vector2{anchor.x,anchor.y-35-h/(2*camera.zoom)}
    camera=fit_camera_in_view(center,center,1,w,h,still=true)
    tree_data:=SCENERY_TREES
    kind:=scenery_tree_kind(false,7+285)
    sprite:=tree_data[kind]
    source_y:=f32(11)
    switch kind {
    case .Oak: source_y=20
    case .Birch: source_y=12
    case .Spruce: source_y=17
    case .Fruit: source_y=18
    }
    tree_crown:=anchor+rl.Vector2{0,14*scale+(source_y-sprite.source.y-sprite.foot.y)*96*scale/sprite.foot.y}
    qa_object_cull_pair(&s,camera,tree_crown,anchor,false)
    s.game.area=.Town
    s.game.player=TOWN_BENCH_POINT
    s.studio={camera={target={TOWN_BENCH_POINT.x,TOWN_BENCH_POINT.y-16-h/4.4},zoom=2.2},light=2,sky=.Clear}
    studio_bound(&s.studio.camera,w,h)
    // The town scenery overlaps the left portion of the bench backing. The
    // authored sprite's right edge remains visible in the real Studio frame.
    bench_crown:=TOWN_BENCH_POINT+rl.Vector2{8,-32}
    qa_object_cull_pair(&s,s.studio.camera,bench_crown,TOWN_BENCH_POINT,true)
    test_require(qa_window_is_hidden(),"object culling QA window stayed hidden and unfocused")
    fmt.println("QA_OBJECT_CULL_PASS")
}
