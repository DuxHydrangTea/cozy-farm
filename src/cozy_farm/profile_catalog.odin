package cozy_farm_runtime

import "core:fmt"
import "core:os"
import "core:strings"
import win32 "core:sys/windows"

PROFILE_CATALOG_LIMIT :: 32
PROFILE_CATALOG_SCAN_LIMIT :: 4096
PROFILE_CATALOG_PREFIX :: "cozy-"
PROFILE_CATALOG_EXTENSION :: ".json"

Profile_Catalog :: struct {
    slugs: [PROFILE_CATALOG_LIMIT][PROFILE_NAME_LIMIT]u8,
    lengths: [PROFILE_CATALOG_LIMIT]u8,
    count: int,
    limited: bool,
    status: Save_Status,
}

// A borrowed view; the bytes live in the roster, not in the frame allocator.
// Anyone retaining a name beyond a roster refresh must copy it first.
profile_catalog_name :: proc(c: ^Profile_Catalog, i: int) -> string {
    if c == nil || i < 0 || i >= c.count || i >= PROFILE_CATALOG_LIMIT { return "" }
    n := int(c.lengths[i])
    if n <= 0 || n > PROFILE_NAME_LIMIT { return "" }
    return string(c.slugs[i][:n])
}

profile_catalog_slug :: proc(name: string) -> string {
    min_name := len(PROFILE_CATALOG_PREFIX) + 1 + len(PROFILE_CATALOG_EXTENSION)
    if len(name) < min_name || len(name) >= min_name + PROFILE_NAME_LIMIT { return "" }
    if !strings.has_prefix(name, PROFILE_CATALOG_PREFIX) || !strings.has_suffix(name, PROFILE_CATALOG_EXTENSION) {
        return ""
    }
    slug := name[len(PROFILE_CATALOG_PREFIX):len(name)-len(PROFILE_CATALOG_EXTENSION)]
    if slug == "main" || !valid_save_profile(slug) { return "" }
    return slug
}

profile_catalog_insert :: proc(c: ^Profile_Catalog, slug: string) {
    if c == nil || slug == "main" || !valid_save_profile(slug) { return }
    index := 0
    for index < c.count {
        cmp := strings.compare(slug, profile_catalog_name(c, index))
        if cmp == 0 { return }
        if cmp < 0 { break }
        index += 1
    }
    if c.count == PROFILE_CATALOG_LIMIT {
        c.limited = true
        if index >= PROFILE_CATALOG_LIMIT { return }
    } else {
        c.count += 1
    }
    for at := c.count-1; at > index; at -= 1 {
        c.slugs[at] = c.slugs[at-1]
        c.lengths[at] = c.lengths[at-1]
    }
    c.slugs[index] = {}
    copy(c.slugs[index][:], transmute([]u8)slug)
    c.lengths[index] = u8(len(slug))
}

when ODIN_OS == .Windows {
    profile_catalog_win_entry :: proc(c: ^Profile_Catalog, entry: ^win32.WIN32_FIND_DATAW) {
        attrs := entry.dwFileAttributes
        if attrs & win32.FILE_ATTRIBUTE_DIRECTORY != 0 {
            return
        }
        // Mirror profile_entry_status without reopening each entry. Windows
        // returns a link's own attributes; a non-surrogate cloud tag is safe
        // for metadata listing and does not require opening/hydrating the file.
        if attrs & win32.FILE_ATTRIBUTE_REPARSE_POINT != 0 {
            tag := entry.dwReserved0
            if tag == 0 || tag & 0x20000000 != 0 { return }
        }

        // Only ASCII can be canonical; use the long name, never the DOS alias.
        ascii: [len(PROFILE_CATALOG_PREFIX)+PROFILE_NAME_LIMIT+len(PROFILE_CATALOG_EXTENSION)]u8
        n := 0
        for unit in entry.cFileName {
            if unit == 0 {
                slug := profile_catalog_slug(string(ascii[:n]))
                if len(slug) != 0 { profile_catalog_insert(c, slug) }
                return
            }
            if unit > 0x7f || n == len(ascii) { return }
            ascii[n] = u8(unit)
            n += 1
        }
    }
}

// Read only names and metadata, never save content. Main is implicit and not
// listed. Keep the alphabetically first 32 eligible names from at most 4096
// directory entries (any type); "limited" marks either omitted names or a
// scan cut short. The production caller always uses the fixed profiles folder.
// This is an advisory roster, not a validation of a save or a race-proof
// filesystem sandbox. Recheck the normal named-load path on selection.
profile_catalog_read :: proc(directory := PROFILE_DIRECTORY) -> Profile_Catalog {
    if len(directory) == 0 { return {status = .Protected} }
    for i in 0..<len(directory) {
        if directory[i] == 0 || directory[i] == '*' || directory[i] == '?' {
            return {status = .Protected}
        }
    }
    status := profile_entry_status(directory, true)
    if status != .OK { return {status = status} }

    c := Profile_Catalog{status = .OK}
    when ODIN_OS == .Windows {
        pattern := fmt.tprintf("%s/*", directory)
        wide: [260]u16
        name := win32.utf8_to_wstring_buf(wide[:], pattern)
        if name == nil { return {status = .IO_Error} }
        entry: win32.WIN32_FIND_DATAW
        handle := win32.FindFirstFileW(name, &entry)
        if handle == win32.INVALID_HANDLE_VALUE {
            err := win32.GetLastError()
            if err == win32.ERROR_FILE_NOT_FOUND {
                // No directory entries, or removed since the first check.
                return {status = profile_entry_status(directory, true)}
            }
            if err == win32.ERROR_PATH_NOT_FOUND { return {status = .Missing} }
            return {status = .IO_Error}
        }
        defer win32.FindClose(handle)

        for i in 0..<PROFILE_CATALOG_SCAN_LIMIT {
            profile_catalog_win_entry(&c, &entry)
            if !win32.FindNextFileW(handle, &entry) {
                if win32.GetLastError() != win32.ERROR_NO_MORE_FILES { return {status = .IO_Error} }
                return c
            }
        }
        c.limited = true
    } else {
        dir, err := os.open(directory)
        if err != nil { return {status = .IO_Error} }
        defer os.close(dir)
        iterator := os.read_directory_iterator_create(dir)
        defer os.read_directory_iterator_destroy(&iterator)
        for entry, i in os.read_directory_iterator(&iterator) {
            if i >= PROFILE_CATALOG_SCAN_LIMIT {
                c.limited = true
                break
            }
            slug := profile_catalog_slug(entry.name)
            if len(slug) != 0 && profile_entry_status(entry.fullpath, false) == .OK {
                profile_catalog_insert(&c, slug)
            }
        }
        _, read_error := os.read_directory_iterator_error(&iterator)
        if read_error != nil { return {status = .IO_Error} }
    }
    return c
}

test_profile_catalog :: proc() {
    fixture :: "qa-profile-catalog-dir"
    blocked :: "qa-profile-catalog-blocked"
    junction :: "qa-profile-catalog-junction"
    test_require(profile_entry_status(fixture, true) == .Missing && profile_entry_status(blocked, false) == .Missing, "catalog fixtures start isolated")
    missing := profile_catalog_read(fixture)
    test_require(missing.status == .Missing && missing.count == 0 && !missing.limited && profile_entry_status(fixture, true) == .Missing, "missing catalog never creates a directory")
    test_require(profile_catalog_read("").status == .Protected && profile_catalog_read("qa-profile-catalog-*").status == .Protected, "catalog rejects path wildcard and empty input before lookup")
    test_require(os.make_directory(fixture) == nil, "create only the owned catalog fixture")
    empty := profile_catalog_read(fixture)
    test_require(empty.status == .OK && empty.count == 0 && !empty.limited, "empty ordinary directory is readable")
    test_require(profile_catalog_name(nil, 0) == "" && profile_catalog_name(&empty, -1) == "" && profile_catalog_name(&empty, 0) == "", "invalid catalog indices return empty")

    names := [?]string{
        "cozy-zebra.json", "cozy-aa.json", "cozy-farm-19.json", "cozy-main.json",
        "cozy-Upper.json", "cozy-tab.JSON", "older-aa.json", "cozy-aa.json.bak",
        "cozy-aa.snapshot-20270101.json", "cozy-abcdefghijklmnopqrstuvwxy.json",
        "cozy-aa_sync.json", "cozy-.json", "cozy-abcdefghijklmnopqrstuvwx.json",
        "cozy-aa.json.snapshot", "cozy-rose-snapshot-20270101.png",
    }
    for name in names {
        test_require(os.write_entire_file(fmt.tprintf("%s/%s", fixture, name), "not parsed") == nil, "seed owned catalog file fixture")
    }
    test_require(os.make_directory(fmt.tprintf("%s/cozy-hidden.json", fixture)) == nil, "seed canonical-looking subdirectory fixture")
    test_require(os.write_entire_file(blocked, "not a directory") == nil, "seed protected path fixture")
    test_require(profile_catalog_read(blocked).status == .Protected, "file pretending to be catalog directory is rejected")

    c := profile_catalog_read(fixture)
    test_require(c.status == .OK && c.count == 4 && !c.limited, "catalog ignores backups, snapshots, alias, invalid names, and subdirectories")
    want := [?]string{"aa", "abcdefghijklmnopqrstuvwx", "farm-19", "zebra"}
    for name, i in want {
        test_require(profile_catalog_name(&c, i) == name, "only canonical slugs, in exact ascending order, with bytes owned by the roster")
    }
    test_require(profile_catalog_name(&c, c.count) == "", "past-end catalog index returns empty")
    when ODIN_OS == .Windows {
        w: win32.WIN32_FIND_DATAW
        w.dwFileAttributes = win32.FILE_ATTRIBUTE_REPARSE_POINT
        link := "cozy-linked.json"
        for i in 0..<len(link) { w.cFileName[i] = u16(link[i]) }
        w.dwReserved0 = 0xa000000c // Windows symlink, a name-surrogate tag.
        profile_catalog_win_entry(&c, &w)
        test_require(c.count == 4, "metadata filter excludes file link without opening its target")
        w.dwReserved0 = 0x9000001a // OneDrive cloud metadata, not a surrogate.
        profile_catalog_win_entry(&c, &w)
        test_require(c.count == 5 && profile_catalog_name(&c, 3) == "linked", "ordinary cloud placeholder is discoverable without hydration")
    }
    // The isolated Windows harness may supply an actual junction to its own
    // fixture target; production/default paths are never touched by this test.
    if profile_entry_status(junction, true) != .Missing {
        protected := profile_catalog_read(junction)
        test_require(protected.status == .Protected && protected.count == 0, "existing fixture junction is rejected")
    }

    for i in 0..<40 {
        path := fmt.tprintf("%s/cozy-batch-%02d.json", fixture, 39-i)
        test_require(os.write_entire_file(path, "") == nil, "seed isolated fixed-cap catalog files")
    }
    bounded := profile_catalog_read(fixture)
    test_require(bounded.status == .OK && bounded.count == PROFILE_CATALOG_LIMIT && bounded.limited, "catalog reports truncation and never exceeds its fixed size")
    test_require(profile_catalog_name(&bounded, 0) == "aa" && profile_catalog_name(&bounded, 2) == "batch-00" && profile_catalog_name(&bounded, 31) == "batch-29", "first 32 lexicographic names retained despite reverse insertion")
    profile_catalog_insert(&bounded, "aa")
    test_require(bounded.count == PROFILE_CATALOG_LIMIT && profile_catalog_name(&bounded, 1) == "abcdefghijklmnopqrstuvwx", "duplicate insertion preserves bounded roster")
    fmt.println("QA_TEST_PASS")
}
