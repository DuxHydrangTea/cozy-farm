package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

test_click_matrix_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    test_click_farm_matrix()
    test_click_town_matrix()
    test_click_guide_matrix()
    test_click_save_matrix()
    test_click_view_matrix()
    fmt.println("QA_TEST_PASS")
}