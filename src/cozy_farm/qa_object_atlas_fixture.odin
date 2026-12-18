package cozy_farm_runtime

import "core:fmt"
import "core:os"
import rl "vendor:raylib"

qa_object_art_guard :: proc() {
    guard,err:=os.read_entire_file("cozy-object-art-fixture.guard",context.allocator)
    test_require(err==nil,"object art QA requires its isolated synthetic fixture")
    defer delete(guard)
    test_require(string(guard)=="COZY_SYNTHETIC_OBJECT_ART_V1","synthetic object art fixture guard did not match")
}

qa_object_art_begin_hidden :: proc(o:Options) {
    qa_object_art_guard()
    init_screen(o,true,true)
    test_require(qa_window_is_hidden(),"object art QA requires an unfocused hidden viewport")
    fmt.println("QA_HIDDEN_WINDOW_CONFIRMED")
}

qa_object_atlas_fixture :: proc(o:Options) {
    qa_object_art_begin_hidden(o)
    defer rl.CloseWindow()
    trees:=scenery_tree_assets_open()
    chicken:=farm_chicken_assets_open()
    town_bench_assets_open()
    bench:=town_bench_atlas.texture.id!=0
    defer scenery_tree_assets_close()
    defer farm_chicken_assets_close()
    defer town_bench_assets_close()

    farm:=new_game()
    farm.demo_mode=true
    farm.clock=160
    farm.animals={}
    farm.animals[0]={.Chicken,50,0}
    town:=new_game()
    town.demo_mode=true
    town.area=.Town
    f,t:=farm,town
    here:=animal_pos(&farm,0,0)
    for _ in 0..<3 {
        rl.BeginDrawing()
        rl.ClearBackground({24,33,40,255})
        for kind in Scenery_Tree_Kind {
            art_tree(150+190*f32(kind),195,1,art_leaf,kind,0)
        }
        rl.BeginMode2D({target=TOWN_BENCH_POINT,offset={320,430},zoom=1})
        town_bench_post_draw(&town,{})
        rl.EndMode2D()
        rl.BeginMode2D({target=here,offset={620,430},zoom=1})
        art_farm_animals(&farm,0,clean=true)
        rl.EndMode2D()
        rl.EndDrawing()
    }
    test_require(farm==f && town==t,"object atlas QA kept gameplay unchanged")
    test_require(qa_window_is_hidden(),"object atlas QA window stayed hidden and unfocused")
    qa_write_png("qa-object-atlas.png")
    // Use bounded counts only; do not output paths from a private installation.
    fmt.printf("QA_OBJECT_ATLAS=%d,%d,%d\n",trees,int(chicken),int(bench))
    fmt.println("QA_OBJECT_ATLAS_PASS")
}
