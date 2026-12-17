package cozy_farm

import "core:fmt"

test_chest_review_pure :: proc() {
    test_chest_quest_loss()
    test_chest_courier_loss()
    test_chest_impact_copy()
    test_chest_warning_badge()
    test_chest_review_transient()
    fmt.println("QA_TEST_PASS")
}
