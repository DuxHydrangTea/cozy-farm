package cozy_farm_runtime

import "core:strings"

// Advisory only. A usable backup is not a completed or guaranteed restore.
// This helper has no farm values to show and performs no checks or writes itself.
save_review_copy :: proc(h:Save_Health_Summary,demo:bool)->(top,bottom:cstring) {
    if demo do return "Demo does not read progress or backup files.", ""

    if h.comparable && h.conflict {
        top="The primary changed since this session last checked it."
    } else {
        switch h.primary {
        case .Missing: top="No primary save was found."
        case .Malformed: top="Primary data is invalid; no farm details are shown."
        case .Unsupported: top="Primary version is unsupported; no farm details are shown."
        case .Unavailable: top="The primary could not be inspected."
        case .Valid_V1,.Valid_V2,.Valid_V3,.Valid_V4,.Valid_V5,.Valid_V6: top=""
        }
    }

    if h.can_restore && save_health_usable(h.backup) && (h.primary==.Missing || h.primary==.Malformed) {
        return top,"Close this panel. F8 reviews backup; F8 again can confirm."
    }
    switch h.backup {
    case .Missing: bottom="No backup was found."
    case .Malformed: bottom="Backup data is invalid; no details or restore offer."
    case .Unsupported: bottom="Backup version is unsupported; no details or restore offer."
    case .Unavailable: bottom="The backup could not be inspected; no restore offer."
    case .Valid_V1,.Valid_V2,.Valid_V3,.Valid_V4,.Valid_V5,.Valid_V6:
        bottom="The backup is readable, but a restore is not offered."
    }
    return
}

test_save_review_copy :: proc() {
    demo_top,demo_bottom:=save_review_copy({primary=.Malformed,backup=.Valid_V5,
        comparable=true,conflict=true,can_restore=true},true)
    test_require(strings.contains(string(demo_top),"does not read") && string(demo_bottom)=="",
        "save review Demo suppresses any cached primary or backup state")

    conflict_top,conflict_bottom:=save_review_copy({primary=.Valid_V5,backup=.Valid_V4,
        comparable=true,conflict=true},false)
    unknown_top,unknown_bottom:=save_review_copy({primary=.Valid_V5,backup=.Valid_V4,conflict=true},false)
    test_require(strings.contains(string(conflict_top),"changed since this session") &&
        string(unknown_top)=="" && conflict_bottom==unknown_bottom &&
        !strings.contains(string(conflict_bottom),"F8"),
        "save review reports a conflict only against a known comparable session stamp")

    recover_top,recover_bottom:=save_review_copy({primary=.Malformed,backup=.Valid_V3,can_restore=true},false)
    newer_top,newer_bottom:=save_review_copy({primary=.Unsupported,backup=.Valid_V5,can_restore=true},false)
    invalid_top,invalid_bottom:=save_review_copy({primary=.Malformed,backup=.Malformed,can_restore=true},false)
    test_require(strings.contains(string(recover_top),"no farm details") &&
        strings.contains(string(recover_bottom),"Close this panel. F8 reviews backup") &&
        strings.contains(string(recover_bottom),"F8 again can confirm") &&
        strings.contains(string(newer_top),"unsupported; no farm details") &&
        strings.contains(string(invalid_bottom),"no details or restore offer") &&
        !strings.contains(string(newer_bottom),"F8") && !strings.contains(string(invalid_bottom),"F8"),
        "save review offers only separate F8 validation for recoverable data and shows no invalid details")

    samples:=[5]Save_Health_Summary{
        {primary=.Unavailable,backup=.Unavailable},
        {primary=.Missing,backup=.Missing},
        {primary=.Malformed,backup=.Unsupported},
        {primary=.Missing,backup=.Valid_V1,can_restore=true},
        {primary=.Unsupported,backup=.Malformed,comparable=true,conflict=true},
    }
    for sample in samples {
        top,bottom:=save_review_copy(sample,false)
        test_require((string(top)=="" || controls_nav_ascii(top,88)) &&
            (string(bottom)=="" || controls_nav_ascii(bottom,88)),
            "save review copy stays within the compact ASCII line limit")
    }
}
