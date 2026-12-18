package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Farm_Structure_Probe :: enum {House,Workshop,Chest}

qa_farm_structure_anchor :: proc(site:Farm_Structure_Probe)->rl.Vector2 {
    switch site {
    case .House: return BED_POS
    case .Workshop: return PROCESS_POS
    case .Chest: return FARM_CHEST_POS
    }
    return {}
}

qa_farm_structure_access :: proc(g:^Game) {
    live:=g^
    live.player=BED_POS+{0,35}
    test_require(target_at(&live,live.player).kind==.Bed && world_blocks(.Farm,live.player,BED_POS+{0,-29}),
        "actual farmhouse action and collision anchor survive the asset variant")
    live.player=PROCESS_POS+{0,36}
    test_require(target_at(&live,live.player).kind==.Process && world_blocks(.Farm,live.player,PROCESS_POS+{0,-25}),
        "actual workshop action and collision anchor survive the asset variant")
    live.player=FARM_CHEST_POS+{FARM_CHEST_RADIUS,0}
    test_require(farm_chest_near(&live) && walk_route_segment_clear(.Farm,BED_POS+{0,12},FARM_CHEST_POS),
        "actual chest reach and walk corridor survive the asset variant")
}

qa_farm_structures_local_fixture :: proc(o:Options) {
    qa_object_art_begin_hidden(o)
    defer rl.CloseWindow()
    count:=farm_structure_assets_open()
    defer farm_structure_assets_close()
    test_require(count<=3,"isolated structure probe loaded only its expected synthetic sheets")
    g:=new_game();g.demo_mode=true;g.clock=238
    before:=g
    qa_farm_structure_access(&g)
    modes:=[2]bool{false,true}
    for contrast in modes {
        current:=g
        current.high_contrast=contrast
        for _ in 0..<3 {
            rl.BeginDrawing()
            rl.ClearBackground({24,33,40,255})
            for site in Farm_Structure_Probe {
                p:=qa_farm_structure_anchor(site)
                x:=i32(site)*320
                camera:=rl.Camera2D{target=p,offset={f32(x)+160,322},zoom=1}
                rl.BeginScissorMode(x,0,320,rl.GetScreenHeight())
                rl.BeginMode2D(camera)
                art_farm_scene(&current,0,clean=true)
                farm_chest_draw_world(&current,0,clean=true)
                rl.EndMode2D()
                rl.EndScissorMode()
            }
            rl.EndDrawing()
        }
        qa_write_png("qa-farm-objects-high-contrast.png" if contrast else "qa-farm-objects-normal.png")
        qa_farm_structure_access(&current)
        current.high_contrast=before.high_contrast
        test_require(current==before && g==before,"rendering variants preserves all in-memory state")
    }
    test_require(qa_window_is_hidden(),"structure probe remained hidden")
    fmt.printf("QA_FARM_OBJECTS_LOAD=%d\n",count)
    fmt.println("QA_FARM_OBJECTS_PASS")
}
