package cozy_farm_runtime

import rl "vendor:raylib"
import "core:strings"

// QA callers initialize the real viewport and mouse automation first.
click_farm_matrix_camera :: proc(point, pixel: rl.Vector2) -> rl.Camera2D {
    return {target=point,offset=pixel,zoom=1}
}

click_farm_matrix_fixture :: proc(point, pixel: rl.Vector2) -> (s: Session) {
    s.game = new_game()
    s.game.demo_mode = true
    s.game.slot = 1
    s.game.player = plot_pos(0)
    s.camera = click_farm_matrix_camera(point,pixel)
    return
}

test_click_farm_matrix :: proc() {
    w,h := f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight())
    middle := rl.Vector2{w*0.5,h*0.5}
    grid:=click_farm_matrix_fixture(plot_pos(0),middle)
    grid.game.level=4
    grid_plots:=[3]int{0,1,len(grid.game.plots)-1}
    for i,step_index in grid_plots {
        grid.game.player=plot_pos(i)
        grid.camera=click_farm_matrix_camera(plot_pos(i),middle)
        if step_index==1 {qa_press_key(&grid,.E)} else {qa_click_world(&grid,plot_pos(i))}
        test_require(grid.game.plots[i].crop==.Wheat,"aligned plot receives its selected seed by click or E")
    }
    world_step(&grid.game,84)
    for i,step_index in grid_plots {
        grid.game.player=plot_pos(i)
        grid.camera=click_farm_matrix_camera(plot_pos(i),middle)
        if step_index==1 {qa_click_world(&grid,plot_pos(i))} else {qa_press_key(&grid,.E)}
        test_require(grid.game.plots[i].crop==.None,"aligned plot clears after harvesting by click or E")
    }
    test_require(grid.game.plots=={} && grid.game.inv[.Wheat_Seed]==3 && grid.game.inv[.Wheat]==3,
        "first, adjacent and last plots consume and produce exactly one each")

    close := click_farm_matrix_fixture(plot_pos(0),middle)
    seed_count := close.game.inv[.Wheat_Seed]
    qa_click_world(&close,plot_pos(0))
    planted := farm_ledger(&close.game)
    test_require(close.game.demo_mode && close.game.panel==.None && close.game.plots[0].crop==.Wheat &&
        planted.plots_growing==1 && planted.plots_ready==0 && close.game.inv[.Wheat_Seed]==seed_count-1 &&
        close.game.player==plot_pos(0),
        "click-matrix/farm/in-reach click plants exactly one equipped seed")

    remote := click_farm_matrix_fixture(plot_pos(3),middle)
    remote_before := remote.game
    qa_click_world(&remote,plot_pos(3))
    test_require(remote.game.panel==.None && remote.game.inv==remote_before.inv &&
        remote.game.plots==remote_before.plots && remote.game.player==remote_before.player &&
        strings.contains(remote.game.notice,"Move closer"),
        "click-matrix/farm/out-of-reach clickable plot cannot consume or plant a seed")

    cell := hud_hotbar_slot(w,h,1)
    hot_pixel := rl.Vector2{f32(i32(cell.x+cell.width*0.5)),f32(i32(cell.y+cell.height*0.5))}
    hot := click_farm_matrix_fixture(plot_pos(0),hot_pixel)
    hot.game.slot=0
    hot.game.tool_pin=.Wheat_Seed
    hot_before := hot.game
    aligned := target_at(&hot.game,rl.GetScreenToWorld2D(hot_pixel,hot.camera),true)
    qa_click_screen(&hot,hot_pixel)
    test_require(aligned==(Target{.Plot,0}) && distance_sq(hot_before.player,plot_pos(0))==0 &&
        hot.game.slot==1 && hot.game.tool_pin==.None && hot.game.inv==hot_before.inv &&
        hot.game.plots==hot_before.plots && hot.game.panel==.None,
        "click-matrix/farm/hotbar hit selects wheat without sowing the plot under it")

    // The modal is opened at the real chest, with the bed also in world mouse reach.
    bed_pixel := rl.Vector2{8,f32(i32(h*0.5))}
    chest := click_farm_matrix_fixture(BED_POS,bed_pixel)
    chest.game.player=FARM_CHEST_POS
    chest.game.clock=DUSK
    chest_open(&chest)
    chest_before := chest.game
    underlying := target_at(&chest.game,rl.GetScreenToWorld2D(bed_pixel,chest.camera),true)
    bed_center, reach := target_reach(underlying,BED_POS,.Farm)
    valid_probe := chest_before.panel==.Chest && underlying.kind==.Bed &&
        distance_sq(chest_before.player,bed_center)<=reach*reach &&
        !rl.CheckCollisionPointRec(bed_pixel,chest_rect()) && !hud_intercepts(&chest.game,bed_pixel)
    qa_click_screen(&chest,bed_pixel)
    test_require(valid_probe && chest.game.panel==.Chest && chest.game.demo_mode &&
        chest.game.day==chest_before.day && chest.game.clock==chest_before.clock &&
        chest.game.player==chest_before.player && chest.game.inv==chest_before.inv &&
        chest.game.stash==chest_before.stash,
        "click-matrix/farm/open chest blocks a click through to the reachable bed")
}

