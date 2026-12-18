package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Chest_View_QA_Scene :: enum {Body,Shadow,Offscreen,Contrast}
qa_chest_scene_label :: proc(scene:Chest_View_QA_Scene)->string {
    switch scene {
    case .Body: return "body"
    case .Shadow: return "shadow"
    case .Offscreen: return "offscreen"
    case .Contrast: return "contrast"
    }
    return ""
}

qa_chest_view_fixture :: proc(o:Options) {
    qa_object_art_begin_hidden(o)
    defer rl.CloseWindow()
    loaded:=farm_structure_assets_open()
    defer farm_structure_assets_close()
    test_require(loaded<=1,"the exact chest probe loads at most one synthetic sheet")
    w,h:=f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight())
    p:=FARM_CHEST_POS
    g:=new_game();g.demo_mode=true;g.player=p+{FARM_CHEST_RADIUS,0}
    test_require(farm_chest_near(&g),"the exact chest reach is available in every visual variant")
    before_target:=target_at(&g,g.player)
    for scene in Chest_View_QA_Scene {
        current:=g
        current.high_contrast=scene==.Contrast
        camera:=rl.Camera2D{target=p,offset={w/2,h/2},zoom=1}
        if scene==.Offscreen || scene==.Shadow {
            camera={target=p+{58 if scene==.Offscreen else 20,7},offset={0,h/2},zoom=2}
        }
        view:=draw_view(camera,w,h)
        test_require(view.valid && farm_chest_draw_visible(view,p)==(scene!=.Offscreen),
            "the union skips a fully offscreen chest but retains a partial shadow")
        before:=current
        variants:=[2]bool{true,false}
        for full in variants {
            drawn:=Draw_View{} if full else view
            for _ in 0..<3 {
                // Complete buffer rotation before the checked framebuffer read.
                rl.BeginDrawing()
                rl.ClearBackground({24,33,40,255})
                rl.BeginMode2D(camera)
                farm_chest_draw_world(&current,1,scene==.Shadow,drawn)
                rl.EndMode2D()
                rl.EndDrawing()
            }
            qa_write_png(fmt.ctprintf("qa-chest-view-%s-%s.png",qa_chest_scene_label(scene),"full" if full else "culled"))
        }
        test_require(current==before && target_at(&current,current.player)==before_target && farm_chest_near(&current),
            "chest view culling leaves actual reach, target and session state unchanged")
    }
    test_require(qa_window_is_hidden(),"chest culling QA stayed hidden")
    fmt.printf("QA_CHEST_VIEW_LOADED=%d\n",loaded)
    fmt.println("QA_CHEST_VIEW_PASS")
}
