package cozy_farm_runtime

import "core:fmt"
import "core:os"
import rl "vendor:raylib"

Draw_View :: struct {left,top,right,bottom:f32,valid:bool}
DRAW_VIEW_GUARD :: f32(2)

draw_view_finite :: proc(v:f32)->bool {
    return v>=-1.0e8 && v<=1.0e8
}

draw_view :: proc(camera:rl.Camera2D,w,h:f32)->Draw_View {
    if !(w>=2 && h>=2 && draw_view_finite(w) && draw_view_finite(h)) {return {}}
    if !(camera.zoom>=0.025 && camera.zoom<=16 && camera.rotation==0) {return {}}
    if !draw_view_finite(camera.target.x) || !draw_view_finite(camera.target.y) ||
       !draw_view_finite(camera.offset.x) || !draw_view_finite(camera.offset.y) {return {}}
    factor:=1/camera.zoom
    x:=camera.target.x-camera.offset.x*factor
    y:=camera.target.y-camera.offset.y*factor
    right:=x+w*factor;bottom:=y+h*factor
    if !draw_view_finite(x) || !draw_view_finite(y) || !draw_view_finite(right) || !draw_view_finite(bottom) ||
       !(right>x && bottom>y) {return {}}
    return {x,y,right,bottom,true}
}

draw_view_hits :: proc(v:Draw_View,left,top,right,bottom:f32)->bool {
    if !v.valid {return true}
    if !draw_view_finite(v.left) || !draw_view_finite(v.top) || !draw_view_finite(v.right) ||
       !draw_view_finite(v.bottom) || !(v.right>v.left && v.bottom>v.top) {return true}
    if !draw_view_finite(left) || !draw_view_finite(top) || !draw_view_finite(right) ||
       !draw_view_finite(bottom) || !(right>=left && bottom>=top) {return true}
    return right>=v.left-DRAW_VIEW_GUARD && bottom>=v.top-DRAW_VIEW_GUARD &&
        left<=v.right+DRAW_VIEW_GUARD && top<=v.bottom+DRAW_VIEW_GUARD
}

scenery_view_test_draw :: proc(g:^Game,cam:rl.Camera2D,path:cstring,full:bool,elapsed:f32,clean:=true) {
    for _ in 0..<8 {
        rl.BeginDrawing()
        rl.ClearBackground({43,58,46,255})
        render_world(g,cam,elapsed,clean=clean,full_view=full,precision=true)
        rl.EndDrawing()
    }
    qa_write_png(path)
}

scenery_png_equal :: proc(a,b:cstring)->bool {
    x,ex:=os.read_entire_file(string(a),context.allocator)
    defer delete(x)
    y,ey:=os.read_entire_file(string(b),context.allocator)
    defer delete(y)
    return ex==nil && ey==nil && len(x)>100 && string(x)==string(y)
}

test_scenery_view_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    farm_structure_assets_qa_open(o.qa_farm_structures)
    defer farm_structure_assets_close()
    terrain_ground_qa_open(o.qa_terrain_assets)
    defer terrain_ground_assets_close()
    w,h:=f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight())
    g:=new_game()
    g.level=4;g.day=15;g.clock=170
    g.plots[9]={.Moon_Plum,1,true};g.plots[10]={.Sunflower,0.62,false}
    g.player={285,425}
    cam:=rl.Camera2D{target=g.player,offset={w*0.5,h*0.5},zoom=1.85}
    scenery_view_test_draw(&g,cam,"qa-view-farm-full.png",true,2.40)
    scenery_view_test_draw(&g,cam,"qa-view-farm-cull.png",false,2.40)
    test_require(scenery_png_equal("qa-view-farm-full.png","qa-view-farm-cull.png"),"Farm plot and perimeter culling is pixel exact")
    if o.qa_farm_structures {
        g.player=PROCESS_POS+{0,50};cam.target=g.player;cam.zoom=1.7
        scenery_view_test_draw(&g,cam,"qa-view-workshop-full.png",true,2.40)
        scenery_view_test_draw(&g,cam,"qa-view-workshop-cull.png",false,2.40)
        test_require(scenery_png_equal("qa-view-workshop-full.png","qa-view-workshop-cull.png"),
            "Farm workshop structure culling is pixel exact")
        scenery_view_test_draw(&g,cam,"qa-view-workshop-anvil-full.png",true,2.40,clean=false)
        scenery_view_test_draw(&g,cam,"qa-view-workshop-anvil-cull.png",false,2.40,clean=false)
        test_require(scenery_png_equal("qa-view-workshop-anvil-full.png","qa-view-workshop-anvil-cull.png"),
            "The nearby workbench anvil marker is pixel exact")
        g.player=pen_pos(.Sheep)+{0,20};cam.target=g.player;cam.zoom=2.15
        scenery_view_test_draw(&g,cam,"qa-view-sheep-shelter-full.png",true,2.40)
        scenery_view_test_draw(&g,cam,"qa-view-sheep-shelter-cull.png",false,2.40)
        test_require(scenery_png_equal("qa-view-sheep-shelter-full.png","qa-view-sheep-shelter-cull.png"),
            "Farm sheep shelter culling is pixel exact")
        g.clock=DUSK;g.player=BED_POS+{0,-45};cam.target=g.player;cam.zoom=2.45
        scenery_view_test_draw(&g,cam,"qa-view-chimney-full.png",true,0,clean=false)
        scenery_view_test_draw(&g,cam,"qa-view-chimney-cull.png",false,0,clean=false)
        test_require(scenery_png_equal("qa-view-chimney-full.png","qa-view-chimney-cull.png"),
            "Reduced-motion farmhouse smoke has exact full and culled pixels")
        g.day=7;g.clock=FESTIVAL_OPEN+10;g.vi_ui=true
        g.player=GATE_FARM-rl.Vector2{40,0};cam.target=g.player;cam.zoom=1.75
        scenery_view_test_draw(&g,cam,"qa-view-gate-forecast-vi.png",false,0,clean=false)
        g.vi_ui=false
        scenery_view_test_draw(&g,cam,"qa-view-gate-forecast-en.png",false,0,clean=false)
    }
    g.area=.Town;g.day=7;g.clock=235;g.player={730,461};cam.target=g.player;cam.zoom=1.65
    scenery_view_test_draw(&g,cam,"qa-view-town-full.png",true,3.15)
    scenery_view_test_draw(&g,cam,"qa-view-town-cull.png",false,3.15)
    test_require(scenery_png_equal("qa-view-town-full.png","qa-view-town-cull.png"),"Town stalls, actors and festival are pixel exact")
    g.high_contrast=true;g.day=28;g.clock=535;g.player={770,590};cam.target=g.player;cam.zoom=1.58
    scenery_view_test_draw(&g,cam,"qa-view-night-full.png",true,0)
    scenery_view_test_draw(&g,cam,"qa-view-night-cull.png",false,0)
    test_require(scenery_png_equal("qa-view-night-full.png","qa-view-night-cull.png"),"High contrast night culling is pixel exact")
    test_autumn_wind_draw_pixels()
    test_require(profile_entry_status(SAVE_FILE,false)==.Missing,"render output never opens gameplay progress")
    fmt.println("QA_TEST_PASS")
}
