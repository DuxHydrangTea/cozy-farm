package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

qa_crop_r5_sheets_fixture :: proc(o:Options) {
    qa_object_art_begin_hidden(o)
    defer rl.CloseWindow()
    _=farm_crop_assets_open()
    defer farm_crop_assets_close()
    crops:=[5]Crop{.Wheat,.Berry,.Pumpkin,.Sunflower,.Melon}
    growth:=[4]f32{0,.25,.65,1}
    g:=new_game();g.demo_mode=true;g.level=4;g.clock=238
    first:=plot_pos(0)
    camera:=rl.Camera2D{target=first,offset={110,92},zoom=1.6}
    w,h:=f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight())
    view:=draw_view(camera,w,h)
    for crop,row in crops {
        for fraction,col in growth {
            index:=col*PLOT_COLUMNS+row
            g.plots[index]={crop=crop,growth=fraction}
            p:=plot_pos(index)
            projected:=rl.GetWorldToScreen2D(p,camera)
            world:=rl.GetScreenToWorld2D(projected,camera)
            test_require(projected.x>32 && projected.x<w-32 && projected.y>36 && projected.y<h-36 &&
                target_at(&g,world,true)==Target{.Plot,index} && target_at(&g,p)==Target{.Plot,index},
                "crop camera projection and world picking use the exact same plot")
        }
    }
    before:=g
    test_require(!farm_crop_asset_ready(.Melon),"unsupported melon always keeps geometry and never uses the tomato art row")
    for _ in 0..<3 {
        rl.BeginDrawing()
        rl.ClearBackground({24,33,40,255})
        rl.BeginMode2D(camera)
        art_farm_plots(&g,view,clean=true)
        rl.EndMode2D()
        rl.EndDrawing()
    }
    qa_write_png("qa-r5-crop-sheets.png")
    test_require(g==before && qa_window_is_hidden(),"crop art preserved gameplay and the native viewport stayed hidden")
    fmt.printf("QA_CROP_MATRIX=%d,%d,%d,%d,0\n",int(farm_crop_asset_ready(.Wheat)),
        int(farm_crop_asset_ready(.Berry)),int(farm_crop_asset_ready(.Pumpkin)),int(farm_crop_asset_ready(.Sunflower)))
    fmt.println("QA_R5_CROP_PASS")
}
