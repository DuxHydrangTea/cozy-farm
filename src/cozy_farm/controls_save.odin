package cozy_farm_runtime

import "core:fmt"
import "core:strings"

// Reference copy only. Opening the controls guide never calls save/option APIs.
controls_save_rows :: proc() -> [7]Control_Row {
    return {
        {action = "Preferences",    keys = "F4",       pad = "-", note = "Use Save options; demo stays temporary."},
        {action = "Save progress",  keys = "F5",       pad = "-", note = "Save current profile; disabled in demo."},
        {action = "Export snapshot", keys = "F6",      pad = "-", note = "Separate copy; disabled in demo."},
        {action = "Restore backup", keys = "F8 then F8", pad = "-", note = "Confirm if offered; disabled in demo."},
        {action = "Reload progress", keys = "F9",      pad = "-", note = "May discard unsaved play; off in demo."},
        {action = "Farm profile",   keys = "F10",      pad = "LT+D-pad Left", note = "Read-only; does not switch profiles."},
        {action = "Save health",    keys = "F12",      pad = "RB in Farm Profile", note = "Read-only; demo skips file checks."},
    }
}

controls_save_ascii_fit :: proc(raw: cstring, limit: int) -> bool {
    s := string(raw)
    if len(s) == 0 || len(s) > limit { return false }
    for i in 0..<len(s) {
        if s[i] < 32 || s[i] > 126 { return false }
    }
    return true
}

test_controls_save :: proc() {
    rows := controls_save_rows()
    known := [7]string{"F4", "F5", "F6", "F8 then F8", "F9", "F10", "F12"}
    known_pad:=[7]string{"-","-","-","-","-","LT+D-pad Left","RB in Farm Profile"}
    for r, i in rows {
        test_require(controls_save_ascii_fit(r.action, 22) && controls_save_ascii_fit(r.keys, 23) &&
                     controls_save_ascii_fit(r.pad, 22) && controls_save_ascii_fit(r.note, 45),
                     "save control reference stays ASCII within all four column budgets")
        test_require(string(r.keys) == known[i] && string(r.pad) == known_pad[i],
            "only read-only Profile and Save Health have added controller routes")
    }
    unique := true
    for a, i in rows {
        for j in 0..<i {
            if string(a.action) == string(rows[j].action) || string(a.keys) == string(rows[j].keys) {
                unique = false
            }
        }
    }
    test_require(unique, "save reference action names and keyboard labels are unique")
    test_require(strings.contains(string(rows[0].note), "Save options") && strings.contains(string(rows[0].note), "temporary"),
                 "preferences distinguish explicit options save from demo-only changes")
    test_require(strings.contains(string(rows[2].note), "Separate copy") && strings.contains(string(rows[3].note), "if offered"),
                 "snapshot is separate and recovery only confirms if offered")
    test_require(strings.contains(string(rows[4].note), "unsaved") && strings.contains(string(rows[4].note), "demo"),
                 "reload warns about unsaved progress and demo refusal")
    test_require(strings.contains(string(rows[5].note), "Read-only") && strings.contains(string(rows[5].note), "does not switch"),
                 "profile summary is read-only and does not switch profiles")
    test_require(strings.contains(string(rows[6].note), "Read-only") && strings.contains(string(rows[6].note), "demo skips file checks"),
                 "save health is read-only and does not inspect files in demo")
    fmt.println("QA_TEST_PASS")
}
