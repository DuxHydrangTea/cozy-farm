package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

// One pressed pulse, then one neutral frame. All state is local to the QA replay.
qa_chord_frame :: proc(s:^Session,pressed:rl.GamepadButton,modifier:=rl.GamepadButton(0)) {
    pad_frame={connected=true}
    if int(modifier)>0 {pad_frame.down[modifier]=true}
    if int(pressed)>0 {
        pad_frame.down[pressed]=true
        pad_frame.pressed[pressed]=true
    }
    qa_tick(s,0.017)
    pad_frame={connected=true}
    qa_tick(s,0.017)
}

test_controller_matrix_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    pad_mock=true
    pad_enabled=true
    defer {pad_mock=false;pad_enabled=true;pad_frame={}}
    test_controller_farm_matrix()
    test_controller_town_matrix()
    test_controller_nav_matrix()
    test_controller_save_matrix()
    test_controller_overlay_matrix()
    fmt.println("QA_TEST_PASS")
}
