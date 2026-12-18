package cozy_farm_runtime

import "core:fmt"

replay_matrix_cases :: proc() {
    test_replay_farm_matrix()
    test_replay_town_matrix()
    test_replay_guide_matrix()
    test_replay_save_matrix()
    test_replay_view_matrix()
}

test_replay_matrix :: proc() {
    replay_matrix_cases()
    fmt.println("QA_TEST_PASS")
}