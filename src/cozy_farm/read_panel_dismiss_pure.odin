package cozy_farm_runtime

import "core:fmt"

test_read_panel_dismiss_pure :: proc() {
    test_read_panel_dismiss_core()
    test_read_panel_dismiss_art()
    test_read_panel_farm()
    test_read_panel_market()
    test_read_panel_vi_layout()
    test_read_panel_save()
    fmt.println("PASS: read-only modal mouse dismissal")
}
