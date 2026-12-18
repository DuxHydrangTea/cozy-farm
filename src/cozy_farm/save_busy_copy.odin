package cozy_farm_runtime

import "core:strings"
import "core:testing"

Save_Busy_Action :: enum {Manual,Morning,Recovery,Exit,Options}

SAVE_BUSY_PREFIX :: "Another Cozy Farm window is writing. "
SAVE_BUSY_MAX_LEN :: 84
SAVE_BUSY_MANUAL :: SAVE_BUSY_PREFIX + "Wait, then try F5."
SAVE_BUSY_MORNING :: SAVE_BUSY_PREFIX + "Morning not saved; wait, then try F5."
SAVE_BUSY_RECOVERY :: SAVE_BUSY_PREFIX + "Backup not restored; retry later."
SAVE_BUSY_EXIT :: SAVE_BUSY_PREFIX + "This window skipped its exit save."
SAVE_BUSY_OPTIONS :: SAVE_BUSY_PREFIX + "Options not saved; retry in Options."

save_busy_notice :: proc(action:Save_Busy_Action) -> string {
    switch action {
    case .Manual: return SAVE_BUSY_MANUAL
    case .Morning: return SAVE_BUSY_MORNING
    case .Recovery: return SAVE_BUSY_RECOVERY
    case .Exit: return SAVE_BUSY_EXIT
    case .Options: return SAVE_BUSY_OPTIONS
    }
    return SAVE_BUSY_MANUAL
}

save_busy_copy_contract :: proc() -> bool {
    for action in Save_Busy_Action {
        copy:=save_busy_notice(action)
        if !strings.has_prefix(copy,SAVE_BUSY_PREFIX) || len(copy)>SAVE_BUSY_MAX_LEN ||
           strings.contains(copy,"Progress saved") || strings.contains(copy,"Save succeeded") {
            return false
        }
        for r in copy {if r<32 || r>126 {return false}}
    }
    return strings.contains(save_busy_notice(.Manual),"try F5") &&
           strings.contains(save_busy_notice(.Morning),"Morning not saved") &&
           strings.contains(save_busy_notice(.Morning),"try F5") &&
           strings.contains(save_busy_notice(.Recovery),"Backup not restored") &&
           strings.contains(save_busy_notice(.Recovery),"retry later") &&
           strings.contains(save_busy_notice(.Exit),"skipped its exit save") &&
           !strings.contains(save_busy_notice(.Exit),"F5") &&
           strings.contains(save_busy_notice(.Options),"Options not saved") &&
           strings.contains(save_busy_notice(.Options),"retry in Options")
}

test_save_busy_copy :: proc() {
    assert(save_busy_copy_contract(),"busy write copy is compact and never confirms an unperformed save")
}

// root-odin-test: save_busy_copy_headless_test
save_busy_copy_headless_test :: proc(t:^testing.T) {
    testing.expect(t,save_busy_copy_contract(),"five distinct actionable messages fit the 84-character bound")
}

