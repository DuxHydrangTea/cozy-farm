package cozy_farm_runtime

import "core:fmt"

test_journal_summary_pure :: proc() {
    test_journal_day_items()
    test_journal_day_summary()
    test_journal_summary_copy()
    test_journal_summary_art()
    test_journal_summary_transient()
    test_journal_chest_summary()
    fmt.println("PASS: journal summary pure")
}
