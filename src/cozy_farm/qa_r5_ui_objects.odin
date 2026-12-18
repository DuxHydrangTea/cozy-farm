package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

R5_ICON_PROBE_ITEMS :: [11]Item{.Wheat,.Wheat_Seed,.Berry,.Berry_Seed,.Pumpkin,.Pumpkin_Seed,
    .Sunflower,.Sunflower_Seed,.Egg,.Milk,.Cheese}

qa_r5_ui_objects :: proc(o:Options) {
    qa_object_art_begin_hidden(o)
    defer rl.CloseWindow()
    icons:=item_icon_assets_open()
    planters:=town_planter_assets_open()
    defer item_icon_assets_close()
    defer town_planter_assets_close()
    fixture:=Session{game=new_game()}
    fixture.game.demo_mode=true
    fixture.game.vi_ui=true
    fixture.game.inv[.Sunflower_Seed]=7
    fixture.game.stash[.Cheese]=2
    fixture.bag_focus=.Sunflower_Seed
    before:=fixture.game
    label:=chest_vi_item(.Sunflower_Seed)
    width:=vi_width(label,16)
    test_require(width>0 && vi_supported(label),"actual accented item caption can be measured")
    modes:=[2]bool{false,true}
    for contrast in modes {
        for _ in 0..<3 {
            rl.BeginDrawing()
            rl.ClearBackground({24,33,40,255})
            for item,i in R5_ICON_PROBE_ITEMS {
                x,y:=f32(70+(i%6)*140),f32(82+(i/6)*88)
                test_require(item_icon_draw(item,x,y)==icons,"reviewed icon follows the native sheet state")
            }
            // Isolate unsupported glyphs from the real caption rail below
            // the supported probes so a legitimate text shift cannot mask it.
            test_require(!item_icon_draw(.None,120,328) && !item_icon_draw(.Duck_Egg,152,328),
                "unsupported item never aliases a real icon")
            roomy:=item_icon_caption_offset(.Sunflower_Seed,72,247,width,width+32)
            tight:=item_icon_caption_offset(.Sunflower_Seed,420,247,width,width+21)
            test_require(roomy==(22 if icons else 0) && tight==0,
                "long Vietnamese caption keeps its tight text rail and only takes roomy icon padding")
            vi_draw(label,72+i32(roomy),246,16,art_cream)
            vi_draw(label,420,246,16,art_cream)
            for p,i in TOWN_PLANTER_FEET {
                camera:=rl.Camera2D{target=p,offset={270+f32(i)*400,464},zoom=1.8}
                rl.BeginMode2D(camera)
                town_planter_object(i,contrast,{})
                rl.EndMode2D()
            }
            rl.EndDrawing()
        }
        qa_write_png("qa-r5-ui-objects-contrast.png" if contrast else "qa-r5-ui-objects-default.png")
    }
    test_require(fixture.game==before && fixture.bag_focus==.Sunflower_Seed &&
        qa_window_is_hidden(),"optional icons and props never transfer stock or steal native focus")
    fmt.printf("QA_R5_UI_OBJECTS=%d,%d\n",int(icons),int(planters))
    fmt.println("QA_R5_UI_OBJECTS_PASS")
}
