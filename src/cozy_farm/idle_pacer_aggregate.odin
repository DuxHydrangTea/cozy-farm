package cozy_farm_runtime

import "core:fmt"

test_idle_pacer :: proc() {
    test_idle_pacer_benchmark_scope()
    test_idle_pacer_farm()
    test_idle_pacer_state()
    test_idle_pacer_help()
    test_idle_pacer_telemetry()
    fmt.println("QA_TEST_PASS")
}
