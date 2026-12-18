package cozy_farm_runtime

import "core:os"

// These synthetic markers are only provisioned by the QA runner. Authenticate
// the fixture before opening the game window or touching its ordinary paths.
QA_PERSISTENCE_MARKER :: "qa-persistence-synthetic.marker"
QA_PERSISTENCE_OWNER :: "cozy-fixture-persistence-v1"
QA_PERSISTENCE_SAVE :: "qa-persistence-save.json"
QA_LOCALIZED_UI_MARKER :: "qa-localized-ui-synthetic.marker"
QA_LOCALIZED_UI_OWNER :: "cozy-fixture-localized-ui-v1"
QA_PHOTO_MARKER :: "qa-photo-synthetic.marker"
QA_PHOTO_OWNER :: "cozy-fixture-photo-v1"

qa_cli_fixture_owned :: proc(marker, owner:string)->bool {
    if profile_entry_status(marker,false)!=.OK {return false}
    actual,status:=save_read(marker,len(owner))
    defer if actual!=nil {delete(actual)}
    return status==.OK && string(actual)==owner
}

qa_require_photo_fixture :: proc() {
    test_require(qa_cli_fixture_owned(QA_PHOTO_MARKER,QA_PHOTO_OWNER) &&
        profile_entry_status(PLAYER_PHOTO_DIRECTORY,true)==.Missing,
        "photo replay requires its synthetic marker and an unused screenshot path")
}

qa_create_persistence_fixture :: proc(payload:[]byte)->Save_Status {
    if profile_entry_status(QA_PERSISTENCE_SAVE,false)!=.Missing ||
       profile_entry_status(QA_PERSISTENCE_SAVE+".bak",false)!=.Missing {return .Protected}
    staged,status:=save_stage(QA_PERSISTENCE_SAVE,".qa-persistence-*.tmp",payload)
    if status!=.OK {return status}
    consumed:=false
    defer {
        if !consumed {_=os.remove(staged)}
        delete(staged)
    }
    // Publish complete bytes but never overwrite something that appeared after
    // the checks. This only exercises the fixture's production wire format.
    if !companion_move_no_replace(staged,QA_PERSISTENCE_SAVE) {return .IO_Error}
    when ODIN_OS==.Windows {consumed=true}
    return .OK
}
