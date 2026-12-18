package cozy_farm_runtime

import "core:testing"

// The caller supplies the timer actually selected, including fallback.
frame_pacer_diagnostic_label :: proc(native:bool) -> cstring {
    return "App timer" if native else "Raylib cap"
}

// root-odin-test: test_frame_pacer_label
test_frame_pacer_label :: proc(t:^testing.T) {
    native := string(frame_pacer_diagnostic_label(true))
    fallback := string(frame_pacer_diagnostic_label(false))
    testing.expect_value(t,native,"App timer")
    testing.expect_value(t,fallback,"Raylib cap")
    testing.expect(t,len(native)<=10 && len(fallback)<=10)
}
