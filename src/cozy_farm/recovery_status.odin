package cozy_farm_runtime

import "core:encoding/json"
import "core:fmt"

Save_Health_Status :: enum { Missing, Valid_V1, Valid_V2, Malformed, Unsupported, Unavailable, Valid_V3, Valid_V4, Valid_V5, Valid_V6 }

Save_Health_Summary :: struct {
    primary, backup: Save_Health_Status,
    comparable: bool, // A known session stamp can be compared with the observed primary.
    conflict:    bool, // The primary differs from that known session stamp.
    can_restore: bool, // Advisory; explicit recovery rechecks all data before writing.
    primary_detail, backup_detail: Save_Review_Detail,
}

Save_Health_Entry :: struct {
    health:       Save_Health_Status,
    signature:    Progress_Stamp,
    restorable:   bool, // Missing or an invalid primary we can read and archive.
    detail:       Save_Review_Detail,
}

// Explicit status UI only: reads the two local files but never uploads, saves, rotates,
// archives or restores either one. Do not call in demo mode or from a frame draw loop.
// A OneDrive online-only file might be hydrated by the OS when explicitly inspected.
inspect_save_health :: proc(path: string, expected: Progress_Stamp = {}) -> Save_Health_Summary {
    if path == "" { return {primary = .Unavailable, backup = .Unavailable} }
    primary := inspect_save_entry(path)
    backup_path := fmt.aprintf("%s.bak", path)
    defer delete(backup_path)
    backup := inspect_save_entry(backup_path)
    return combine_save_health(primary, backup, expected)
}

combine_save_health :: proc(primary, backup: Save_Health_Entry, expected: Progress_Stamp) -> Save_Health_Summary {
    comparable := expected.known && primary.signature.known
    summary := Save_Health_Summary{
        primary = primary.health, backup = backup.health,
        comparable = comparable,
        conflict = comparable && expected != primary.signature,
        can_restore = primary.restorable && save_health_usable(backup.health),
    }
    if save_health_usable(primary.health) && primary.detail.valid { summary.primary_detail = primary.detail }
    if save_health_usable(backup.health) && backup.detail.valid { summary.backup_detail = backup.detail }
    return summary
}

save_health_usable :: proc(status: Save_Health_Status) -> bool {
    return status == .Valid_V1 || status == .Valid_V2 || status == .Valid_V3 || status == .Valid_V4 || status == .Valid_V5 || status == .Valid_V6
}

inspect_save_entry :: proc(path: string) -> Save_Health_Entry {
    payload, read_status := save_read(path)
    switch read_status {
    case .Missing: return {health = .Missing, signature = {known = true}, restorable = true}
    case .Invalid: return {health = .Malformed} // Unbounded/non-regular input cannot be archived.
    case .OK: break
    case .Unsupported_Version, .Protected, .IO_Error, .Busy: return {health = .Unavailable}
    }
    defer delete(payload)
    return inspect_save_payload(payload)
}

// Each successful decode provides exactly one validated Game for its display
// projection. No extra open/read, no mutation, and no partial details on errors.
inspect_save_payload :: proc(payload: []byte) -> Save_Health_Entry {
    signature := progress_stamp(payload)
    probe: Game
    validity := save_apply(&probe, payload)
    switch validity {
    case .OK:
        health := inspect_valid_save_version(payload)
        entry := Save_Health_Entry{health = health, signature = signature}
        if save_health_usable(health) { entry.detail = project_valid_save_review(&probe) }
        return entry
    case .Invalid:
        return {health = .Malformed, signature = signature, restorable = true}
    case .Unsupported_Version:
        return {health = .Unsupported, signature = signature}
    case .Missing, .Protected, .IO_Error, .Busy:
        return {health = .Unavailable, signature = signature}
    }
    return {health = .Unavailable}
}

inspect_valid_save_version :: proc(payload: []byte) -> Save_Health_Status {
    // The payload was fully validated by save_apply; distinguish its source version
    // without inferring from the migrated in-memory structure or raw text formatting.
    header: struct { version: int }
    if json.unmarshal(payload, &header, .JSON) != nil { return .Unavailable }
    switch header.version {
    case 1: return .Valid_V1
    case 2: return .Valid_V2
    case 3: return .Valid_V3
    case 4: return .Valid_V4
    case 5: return .Valid_V5
    case 6: return .Valid_V6
    }
    return .Unsupported
}
