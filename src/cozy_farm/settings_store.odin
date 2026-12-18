package cozy_farm_runtime

import "base:runtime"
import "core:encoding/json"
import "core:fmt"
import "core:os"
import "core:reflect"
import "core:strings"

SETTINGS_FILE :: "cozy-options.json"
SETTINGS_VERSION :: 3
SETTINGS_MAX_BYTES :: 4096

Game_Settings :: struct {
    reduced_motion, overview, high_contrast, diagnostics: bool,
    bar_custom: bool,
    bar_layout: [9]Item,
    vietnamese_ui: bool,
}

Settings_Envelope :: struct {
    version: int,
    preferences: Game_Settings,
}

// Independent from progress. The input driver must skip both reading and saving in demo.
load_settings :: proc(path: string) -> (Game_Settings, Progress_Stamp, Save_Status) {
    entry := profile_entry_status(path, false)
    if entry == .Missing { return {}, {known = true}, entry }
    if entry != .OK { return {}, {}, entry }
    payload, state := save_read(path, SETTINGS_MAX_BYTES)
    if state == .Missing { return {}, {known = true}, state }
    if state != .OK { return {}, {}, state }
    defer delete(payload)
    settings, parsed := decode_settings(payload)
    if parsed != .OK { return {}, {}, parsed }
    return settings, progress_stamp(payload), .OK
}

// Explicit preference save only. The shared writer lease serializes cooperating options and
// progress writers. The observed stamp still catches external edits made before this check.
save_settings :: proc(options: Game_Settings, path: string, stamp: ^Progress_Stamp) -> Save_Status {
    if stamp == nil || !stamp.known { return .Protected }
    normalized, valid := settings_normalized(options)
    if !valid { return .Invalid }
    lease, lock_status := save_write_enter()
    if lock_status != .OK { return lock_status }
    defer save_write_leave(lease)
    current, observed, state := load_settings(path)
    if state != .OK && state != .Missing { return state }
    if observed != stamp^ { return .Protected }
    if state == .OK && current == normalized { return .OK } // Preserve original formatting on no-op.
    envelope := Settings_Envelope{version = SETTINGS_VERSION, preferences = normalized}
    payload, err := json.marshal(envelope, {spec = .JSON, pretty = true, use_spaces = true, spaces = 2})
    if err != nil { return .Invalid }
    defer delete(payload)
    result := save_write_atomic(path, payload)
    if result == .OK { stamp^ = progress_stamp(payload) }
    return result
}

decode_settings :: proc(data: []byte) -> (Game_Settings, Save_Status) {
    if len(data) == 0 || len(data) > SETTINGS_MAX_BYTES || !save_bounded_tokens(data) { return {}, .Invalid }
    scratch: runtime.Arena
    if runtime.arena_init(&scratch, 4096, context.allocator) != nil { return {}, .IO_Error }
    defer runtime.arena_destroy(&scratch)
    context.allocator = runtime.arena_allocator(&scratch)
    p := json.make_parser(data, .JSON, true)
    value, err := json.parse_value(&p)
    if err != nil || p.curr_token.kind != .EOF { return {}, .Invalid }
    doc, object_ok := value.(json.Object)
    if !object_ok { return {}, .Invalid }
    version, version_ok := doc["version"].(json.Integer)
    if !version_ok || version < 1 { return {}, .Invalid }
    if version != 1 && version != 2 && version != SETTINGS_VERSION { return {}, .Unsupported_Version }
    pref, pref_ok := doc["preferences"].(json.Object)
    expected := 4
    if version == 2 { expected = 6 }
    if version == SETTINGS_VERSION { expected = 7 }
    if len(doc) != 2 || !pref_ok || len(pref) != expected { return {}, .Invalid }
    motion, motion_ok := pref["reduced_motion"].(json.Boolean)
    overview, overview_ok := pref["overview"].(json.Boolean)
    contrast, contrast_ok := pref["high_contrast"].(json.Boolean)
    diagnostics, diagnostics_ok := pref["diagnostics"].(json.Boolean)
    if !(motion_ok && overview_ok && contrast_ok && diagnostics_ok) { return {}, .Invalid }
    options := Game_Settings{
        reduced_motion = motion, overview = overview, high_contrast = contrast, diagnostics = diagnostics,
    }
    if version >= 2 && !decode_settings_bar(pref, &options) { return {}, .Invalid }
    if version == SETTINGS_VERSION {
        vietnamese, valid := pref["vietnamese_ui"].(json.Boolean)
        if !valid { return {}, .Invalid }
        options.vietnamese_ui = vietnamese
    }
    return options, .OK
}

settings_normalized :: proc(options: Game_Settings) -> (Game_Settings, bool) {
    normalized := options
    if !normalized.bar_custom {
        normalized.bar_layout = {}
        return normalized, true
    }
    return normalized, hotbar_validate(normalized.bar_layout)
}

decode_settings_bar :: proc(pref: json.Object, options: ^Game_Settings) -> bool {
    custom, custom_ok := pref["bar_custom"].(json.Boolean)
    raw, raw_ok := pref["bar_layout"].(json.Array)
    if !custom_ok || !raw_ok || len(raw) != 9 { return false }
    options.bar_custom = custom
    for token, index in raw {
        number, number_ok := token.(json.Integer)
        if !number_ok || number < 0 || number >= i64(len(ITEM_NAMES)) { return false }
        options.bar_layout[index] = Item(number)
    }
    normalized, valid := settings_normalized(options^)
    if valid { options^ = normalized }
    return valid
}

// All paths below are fixtures in the dedicated --test-settings working directory.
test_settings_store :: proc() {
    path :: "qa-ui-options.json"
    default, stamp, missing := load_settings(path)
    test_require(missing == .Missing && default == {} && stamp == {known = true}, "missing options load safe defaults without creating a file")
    _, _, still_missing := load_settings(path)
    test_require(still_missing == .Missing, "reading no options has no creation side effect")
    unknown: Progress_Stamp
    test_require(save_settings({}, path, &unknown) == .Protected, "write without a known observation is refused")
    settings := Game_Settings{reduced_motion = true, high_contrast = true, diagnostics = true}
    absent := stamp
    test_require(save_settings(settings, path, &stamp) == .OK && stamp.known && stamp.present, "explicit options action creates an independent file")
    first, token, state := load_settings(path)
    test_require(state == .OK && first == settings && token == stamp, "strict options roundtrip")
    test_require(save_settings({}, path, &absent) == .Protected, "another session's first options write is not overwritten")

    formatted :: `{ "preferences": {"diagnostics":true,"high_contrast":true,"overview":false,"reduced_motion":true}, "version":1 }`
    test_require(os.write_entire_file(path, formatted) == nil, "write benign standalone reformat fixture")
    test_require(save_settings(settings, path, &stamp) == .Protected, "outside reformat is stale even if preferences are equal")
    same, now, read := load_settings(path)
    test_require(read == .OK && same == settings && !same.bar_custom && same.bar_layout == {}, "V1 loads unchanged booleans with default hotbar")
    test_require(settings_test_version(path) == 1 && now == progress_stamp(transmute([]byte)string(formatted)), "V1 load stamps the exact file without rewriting")
    test_require(save_settings(same, path, &now) == .OK, "unchanged preferences are accepted without rewrite")
    test_require(settings_test_same_bytes(path, formatted), "no-op explicit save preserves manually formatted bytes")
    same.overview = true
    test_require(save_settings(same, path, &now) == .OK, "explicit preference revision replaces atomically")
    updated, _, updated_state := load_settings(path)
    test_require(updated_state == .OK && updated == same && updated.overview, "the new revision is independently readable")
    test_require(settings_test_version(path) == 3, "a changed explicit save upgrades the old options to V3")
    test_settings_bar(path, updated, &now)
    test_settings_invalid(path, &now)
    fmt.println("QA_TEST_PASS")
}

test_settings_invalid :: proc(path: string, prior: ^Progress_Stamp) {
    malformed :: `{"version":1,"preferences":{"reduced_motion":1,"overview":false,"high_contrast":false,"diagnostics":false}}`
    test_require(os.write_entire_file(path, malformed) == nil, "write isolated strict-type fixture")
    fallback, unknown, state := load_settings(path)
    test_require(state == .Invalid && fallback == {} && !unknown.known, "invalid preference types fall back to defaults")
    test_require(save_settings({}, path, prior) == .Invalid && settings_test_same_bytes(path, malformed), "invalid outside file is not replaced")
    test_require(save_settings({}, path, &unknown) == .Protected, "startup on invalid options disables overwrite")

    future :: `{"version":4,"external_value":"hold"}`
    test_require(os.write_entire_file(path, future) == nil, "write isolated future preference fixture")
    fallback, unknown, state = load_settings(path)
    test_require(state == .Unsupported_Version && fallback == {} && !unknown.known, "future preferences return protected defaults")
    test_require(save_settings({}, path, prior) == .Unsupported_Version && settings_test_same_bytes(path, future), "future preference bytes are preserved")

    extras :: `{"version":1,"preferences":{"reduced_motion":true,"overview":false,"high_contrast":false,"diagnostics":false,"extra":false}}`
    missing_key :: `{"version":1,"preferences":{"reduced_motion":true,"high_contrast":false,"diagnostics":false}}`
    duplicate :: `{"version":1,"version":1,"preferences":{"reduced_motion":true,"overview":false,"high_contrast":false,"diagnostics":false}}`
    trailing :: `{"version":1,"preferences":{"reduced_motion":true,"overview":false,"high_contrast":false,"diagnostics":false}} {}`
    cases:=[4]string{extras, missing_key, duplicate, trailing}
    for bad in cases {
        _, result := decode_settings(transmute([]byte)bad)
        test_require(result == .Invalid, "strict preference schema rejects extra/missing/duplicate/trailing data")
    }
    long := [SETTINGS_MAX_BYTES + 1]byte{}
    _, oversized := decode_settings(long[:])
    test_require(oversized == .Invalid, "preference decoder enforces its small size bound")
}

test_settings_bar :: proc(path: string, options: Game_Settings, stamp: ^Progress_Stamp) {
    changed := options
    changed.bar_custom = true
    changed.bar_layout = TOOL_ITEMS
    changed.bar_layout[1], changed.bar_layout[2] = changed.bar_layout[2], changed.bar_layout[1]
    test_require(save_settings(changed, path, stamp) == .OK, "valid rearranged hotbar persists in the options file")
    applied, observed, status := load_settings(path)
    test_require(status == .OK && applied == changed && observed == stamp^, "custom bar and existing preferences round-trip together")
    bad := changed
    bad.bar_layout[0] = .Wheat_Seed
    test_require(save_settings(bad, path, stamp) == .Invalid, "custom layout cannot replace hands in slot 1")
    bad = changed
    bad.bar_layout[3] = .Egg
    test_require(save_settings(bad, path, stamp) == .Invalid, "unassignable item cannot be saved to custom bar")
    applied, observed, status = load_settings(path)
    test_require(status == .OK && applied == changed && observed == stamp^, "invalid custom edits leave previous bytes and stamp intact")
    changed.bar_custom = false
    test_require(save_settings(changed, path, stamp) == .OK, "reset mode ignores the old custom assignment")
    changed.bar_layout = {}
    applied, observed, status = load_settings(path)
    test_require(status == .OK && applied == changed && observed == stamp^, "noncustom mode is stored as canonical zero layout")
    test_settings_bar_decode()
}

test_settings_bar_decode :: proc() {
    cases := [8]struct{ layout, label: string }{
        {"[1,1,2,3,4,14,5,6,7]", "reject non-Hands item in the first slot"},
        {"[0,0,2,3,4,14,5,6,7]", "reject Hands in custom assignable slot"},
        {"[0,9,2,3,4,14,5,6,7]", "reject an unassignable Egg enum"},
        {"[0,-1,2,3,4,14,5,6,7]", "reject negative hotbar ordinals"},
        {"[0,999,2,3,4,14,5,6,7]", "reject out-of-range hotbar ordinals"},
        {"[0,1.0,2,3,4,14,5,6,7]", "reject float matching an integer hotbar ordinal"},
        {"[0,true,2,3,4,14,5,6,7]", "reject noninteger hotbar entry"},
        {"[0,1,2,3,4,14,5,6]", "reject short hotbar array"},
    }
    for entry in cases {
        raw := fmt.aprintf(`{"version":2,"preferences":{"reduced_motion":false,"overview":false,"high_contrast":false,"diagnostics":false,"bar_custom":true,"bar_layout":%s}}`, entry.layout)
        defer delete(raw)
        _, parsed := decode_settings(transmute([]byte)raw)
        test_require(parsed == .Invalid, entry.label)
    }
    no_bar :: `{"version":2,"preferences":{"reduced_motion":false,"overview":false,"high_contrast":false,"diagnostics":false,"bar_custom":false}}`
    _, no_bar_status := decode_settings(transmute([]byte)string(no_bar))
    test_require(no_bar_status == .Invalid, "V2 parser rejects a missing hotbar layout")
    fake_legacy :: `{"version":1,"preferences":{"reduced_motion":false,"overview":false,"high_contrast":false,"diagnostics":false,"bar_custom":false,"bar_layout":[0,0,0,0,0,0,0,0,0]}}`
    _, fake_status := decode_settings(transmute([]byte)string(fake_legacy))
    test_require(fake_status == .Invalid, "V1 parser rejects forged V2 keys")
    noncustom :: `{"version":2,"preferences":{"reduced_motion":false,"overview":false,"high_contrast":false,"diagnostics":false,"bar_custom":false,"bar_layout":[0,1,2,3,4,14,5,6,7]}}`
    normalized, valid := decode_settings(transmute([]byte)string(noncustom))
    test_require(valid == .OK && normalized == {}, "noncustom V2 accepts and ignores harmless residual assignments")
}

settings_test_version :: proc(path: string) -> int {
    actual, state := save_read(path)
    if state != .OK { return 0 }
    defer delete(actual)
    header: struct { version: int }
    if json.unmarshal(actual, &header, .JSON) != nil { return 0 }
    return header.version
}

settings_test_same_bytes :: proc(path, expected: string) -> bool {
    actual, state := save_read(path)
    defer delete(actual)
    return state == .OK && string(actual) == expected
}


// Dedicated --test-locale-settings fixture; it never opens cozy-options.json.
test_vietnamese_preferences :: proc() {
    path :: "qa-ui-locale.json"
    defaults, _, absent := load_settings(path)
    test_require(absent == .Missing && !defaults.vietnamese_ui, "locale fixture is isolated and English by default")
    legacy :: `{ "version":2, "preferences": {"reduced_motion":true, "overview":false, "high_contrast":false, "diagnostics":true, "bar_custom":true, "bar_layout":[0,2,1,3,4,14,5,6,7]} }`
    test_require(os.write_entire_file(path, legacy) == nil, "create exact isolated V2 custom hotbar fixture")
    old, stamp, opened := load_settings(path)
    expected := Game_Settings{
        reduced_motion = true, diagnostics = true, bar_custom = true,
        bar_layout = {.None,.Berry_Seed,.Wheat_Seed,.Melon_Seed,.Pumpkin_Seed,.Fertilizer,.Wheat,.Berry,.Melon},
    }
    test_require(opened == .OK && old == expected && !old.vietnamese_ui, "V2 custom hotbar loads intact with default English")
    original := progress_stamp(transmute([]byte)string(legacy))
    test_require(stamp == original && settings_test_version(path) == 2 && settings_test_same_bytes(path, legacy),
                 "V2 opening records raw bytes and never upgrades on read")
    test_require(save_settings(old, path, &stamp) == .OK && stamp == original && settings_test_same_bytes(path, legacy),
                 "explicit no-op keeps the exact legacy V2 file")

    old.vietnamese_ui = true
    test_require(save_settings(old, path, &stamp) == .OK && settings_test_version(path) == 3,
                 "changed language explicitly upgrades options to V3")
    updated, next, loaded := load_settings(path)
    test_require(loaded == .OK && updated == old && updated.vietnamese_ui && next == stamp && next != original,
                 "V3 roundtrip preserves Vietnamese and all legacy UI options and hotbar slots")
    test_locale_progress_isolation()
    test_locale_malformed(path, &stamp)
    fmt.println("QA_TEST_PASS")
}

test_locale_progress_isolation :: proc() {
    test_require(reflect.struct_field_by_name(Game, "vi_ui").type != nil &&
                 reflect.struct_field_by_name(Save_Data, "vi_ui").type == nil &&
                 reflect.struct_field_by_name(Save_Data, "vietnamese_ui").type == nil,
                 "runtime language does not belong to the V5 progress schema")
    g := new_game()
    first, raw := save_payload(&g)
    defer delete(first)
    g.vi_ui = true
    second, translated := save_payload(&g)
    defer delete(second)
    test_require(raw == .OK && translated == .OK && string(first) == string(second),
                 "changing UI language leaves exact V5 progress bytes unchanged")
    fresh := new_game()
    test_require(save_apply(&fresh, second) == .OK && !fresh.vi_ui,
                 "progress load does not inject the language from a different runtime")
    fresh.vi_ui = true
    test_require(save_apply(&fresh, first) == .OK && fresh.vi_ui,
                 "progress reload preserves the current independently selected language")
}

test_locale_malformed :: proc(path: string, stamp: ^Progress_Stamp) {
    raw, result := save_read(path)
    test_require(result == .OK, "read valid V3 locale fixture for strict guard")
    defer delete(raw)
    bad_values := [4]string{"1", "\"true\"", "null", "[]"}
    for value in bad_values {
        replacement := fmt.aprintf("\"vietnamese_ui\": %s", value)
        defer delete(replacement)
        bad, owns_bad := strings.replace_all(string(raw), `"vietnamese_ui": true`, replacement)
        defer if owns_bad { delete(bad) }
        decoded, status := decode_settings(transmute([]byte)bad)
        test_require(owns_bad && status == .Invalid && !decoded.vietnamese_ui,
                     "V3 language setting must be a JSON boolean")
    }

    missing, owns_missing := strings.replace_all(string(raw), `"vietnamese_ui": true`, `"unknown_locale": true`)
    defer if owns_missing { delete(missing) }
    _, missing_status := decode_settings(transmute([]byte)missing)
    test_require(owns_missing && missing_status == .Invalid, "V3 rejects a missing language field even when key count matches")
    mislabeled, owns_legacy := strings.replace_all(string(raw), `"version": 3`, `"version": 2`)
    defer if owns_legacy { delete(mislabeled) }
    _, mislabeled_status := decode_settings(transmute([]byte)mislabeled)
    test_require(owns_legacy && mislabeled_status == .Invalid, "V2 cannot smuggle in the V3 language field")

    malformed, owns_malformed := strings.replace_all(string(raw), `"vietnamese_ui": true`, `"vietnamese_ui": 1`)
    defer if owns_malformed { delete(malformed) }
    test_require(owns_malformed && os.write_entire_file(path, malformed) == nil, "write isolated malformed language fixture")
    safe, unknown, malformed_status := load_settings(path)
    test_require(malformed_status == .Invalid && safe == {} && !unknown.known &&
                 save_settings({}, path, stamp) == .Invalid && settings_test_same_bytes(path, malformed),
                 "malformed language fails to defaults and blocks overwrite of original bytes")
}


