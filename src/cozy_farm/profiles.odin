package cozy_farm_runtime

import "core:fmt"
import "core:os"
import win32 "core:sys/windows"

PROFILE_DIRECTORY :: "profiles"
PROFILE_NAME_LIMIT :: 24

valid_save_profile :: proc(name: string) -> bool {
    if len(name) == 0 || len(name) > PROFILE_NAME_LIMIT { return false }
    for i in 0..<len(name) {
        c := name[i]
        if !(('a' <= c && c <= 'z') || ('0' <= c && c <= '9') || c == '-') { return false }
    }
    return true
}

// Named paths live only under one fixed relative directory. The prefix also ensures
// a legal slug such as "con" cannot become an exact Windows device basename.
// Caller must not retain temporary named strings across frame-temp resets.
profile_save_path :: proc(g: ^Game) -> string {
    if g == nil { return "" }
    if g.save_profile == "" || g.save_profile == "main" { return SAVE_FILE }
    if !valid_save_profile(g.save_profile) { return "" }
    return named_save_path(PROFILE_DIRECTORY, g.save_profile)
}

named_save_path :: proc(directory, name: string) -> string {
    return fmt.tprintf("%s/cozy-%s.json", directory, name)
}

// Call before a named load or health probe; returns .Missing if the directory has
// not been created, without creating it. Main keeps its traditional filename.
check_profile_read :: proc(g: ^Game) -> Save_Status {
    return profile_storage_status(g, PROFILE_DIRECTORY, false)
}

// Call only on save/recovery/export paths. This builds no file, merely creates the
// single directory when required; demo and invalid names perform no filesystem calls.
prepare_profile_save :: proc(g: ^Game) -> Save_Status {
    return profile_storage_status(g, PROFILE_DIRECTORY, true)
}

profile_storage_status :: proc(g: ^Game, directory: string, write: bool) -> Save_Status {
    if g == nil || g.demo_mode { return .Protected }
    if g.save_profile == "" || g.save_profile == "main" { return progress_files_status(SAVE_FILE) }
    if !valid_save_profile(g.save_profile) { return .Protected }
    status := profile_entry_status(directory, true)
    if status == .Missing && write {
        made := os.make_directory(directory)
        if made != nil && made != .Exist { return .IO_Error }
        status = profile_entry_status(directory, true)
    }
    if status != .OK { return status }

    // Reparse/symlink checks prevent accidental redirection; this is not a
    // handle-relative sandbox or a defense against simultaneous filesystem races.
    return progress_files_status(named_save_path(directory, g.save_profile))
}

progress_files_status :: proc(path: string) -> Save_Status {
    primary := profile_entry_status(path, false)
    if primary != .OK && primary != .Missing { return primary }
    backup := profile_entry_status(fmt.tprintf("%s.bak", path), false)
    if backup != .OK && backup != .Missing { return backup }
    return .OK
}

profile_entry_status :: proc(path: string, want_directory: bool) -> Save_Status {
    when ODIN_OS == .Windows {
        wide: [260]u16
        name := win32.utf8_to_wstring_buf(wide[:], path)
        if name == nil { return .IO_Error }
        entry: win32.WIN32_FIND_DATAW
        handle := win32.FindFirstFileW(name, &entry)
        if handle == win32.INVALID_HANDLE_VALUE {
            err := win32.GetLastError()
            if err == win32.ERROR_FILE_NOT_FOUND || err == win32.ERROR_PATH_NOT_FOUND { return .Missing }
            return .IO_Error
        }
        defer win32.FindClose(handle)
        attrs := entry.dwFileAttributes
        if attrs & win32.FILE_ATTRIBUTE_REPARSE_POINT != 0 {
            // A name-surrogate tag redirects path resolution: symlinks and junctions.
            // OneDrive cloud metadata tags do not substitute a different path.
            tag := entry.dwReserved0
            if tag == 0 || tag & 0x20000000 != 0 { return .Protected }
        }
        directory := attrs & win32.FILE_ATTRIBUTE_DIRECTORY != 0
        if directory != want_directory { return .Protected }
    } else {
        entry, err := os.lstat(path, context.allocator)
        if err == .Not_Exist { return .Missing }
        if err != nil { return .IO_Error }
        defer os.file_info_delete(entry, context.allocator)
        desired := os.File_Type.Directory if want_directory else os.File_Type.Regular
        if entry.type != desired { return .Protected }
    }
    return .OK
}

// Does not read the main/named save roots: filesystem cases use synthetic names in QA.
test_profile_paths :: proc() {
    good := [6]string{"main", "a", "quiet-farm-19", "abcdefghijklmnopqrstuvwx", "con", "012345"}
    for name in good { test_require(valid_save_profile(name), "accept a safe profile slug") }
    bad := [15]string{
        "", "UPPER", ".", "..", "../main", "farm/next", "farm\\next", "c:main", "farm.json",
        "farm space", "farm\t", "fárm", "farm\x00slug", "abcdefghijklmnopqrstuvwxy", "farm_1",
    }
    for name in bad { test_require(!valid_save_profile(name), "reject unsafe or oversized profile name") }
    g := new_game()
    test_require(profile_save_path(&g) == SAVE_FILE, "empty profile keeps the traditional save filename")
    g.save_profile = "main"
    test_require(profile_save_path(&g) == SAVE_FILE, "explicit main keeps the traditional save filename")
    g.save_profile = "quiet-farm-19"
    test_require(profile_save_path(&g) == "profiles/cozy-quiet-farm-19.json", "named profile uses a prefixed scoped JSON filename")
    g.save_profile = "con"
    test_require(profile_save_path(&g) == "profiles/cozy-con.json", "reserved-looking slug never emits a device basename")
    g.save_profile = "../main"
    test_require(profile_save_path(&g) == "", "invalid input never falls back to the main save")
    test_profile_storage()
    fmt.println("QA_TEST_PASS")
}

test_profile_storage :: proc() {
    directory :: "qa-profile-paths-dir"
    blocked :: "qa-profile-paths-file"
    fixture :: "profile-test-only"
    test_require(profile_entry_status(directory, true) == .Missing && profile_entry_status(blocked, false) == .Missing, "profile fixtures begin in an isolated empty directory")
    g := new_game()
    g.save_profile = "quiet-farm"
    g.demo_mode = true
    test_require(profile_storage_status(&g, directory, false) == .Protected && profile_storage_status(&g, directory, true) == .Protected, "demo neither inspects nor creates a profile directory")
    g.demo_mode = false
    test_require(profile_storage_status(&g, directory, false) == .Missing && profile_entry_status(directory, true) == .Missing, "named read does not create missing storage")
    g.save_profile = "../unsafe"
    test_require(profile_storage_status(&g, directory, true) == .Protected && profile_entry_status(directory, true) == .Missing, "invalid profile cannot create storage")
    g.save_profile = "quiet-farm"
    test_require(profile_storage_status(&g, directory, true) == .OK && profile_entry_status(directory, true) == .OK, "explicit save preparation creates exactly the profile directory")
    test_require(profile_storage_status(&g, directory, false) == .OK && profile_entry_status(named_save_path(directory, g.save_profile), false) == .Missing, "prepare never creates a save payload")
    test_require(os.write_entire_file(blocked, fixture) == nil, "write isolated non-directory collision fixture")
    test_require(profile_storage_status(&g, blocked, false) == .Protected && profile_storage_status(&g, blocked, true) == .Protected, "read and write refuse a file posing as the profile directory")
    payload, state := save_read(blocked)
    defer delete(payload)
    test_require(state == .OK && string(payload) == fixture, "refusing a directory collision preserves its exact bytes")

    // Windows host QA optionally provisions a junction to its own isolated target.
    link :: "qa-profile-dir-link"
    if profile_entry_status(link, true) != .Missing {
        test_require(profile_storage_status(&g, link, false) == .Protected && profile_storage_status(&g, link, true) == .Protected, "read and write refuse a directory junction fixture")
    }
}
