package cozy_farm_runtime

import "core:fmt"

test_chest_review_pure :: proc() {
    test_chest_quest_loss()
    test_chest_courier_loss()
    test_chest_impact_copy()
    test_chest_warning_badge()
    test_chest_review_transient()
    test_delivery_disposition()
    test_care_and_deed_disposition()
    fmt.println("QA_TEST_PASS")
}
