package cozy_farm
import "core:fmt"
import "core:mem"
import "core:os"
import "core:strings"

// Run only via --test-save-backup in QA's dedicated working directory.
test_save_backup :: proc() {
    path :: "qa-backup-save.json"
    g := new_game()
    test_require(load_game(&g, path) == .Missing && load_backup(&g, path) == .Missing, "isolated backup fixture paths start empty")
    g.coins = 711
    test_require(save_game(&g, path) == .OK && load_backup(&g, path) == .Missing, "first save does not invent a backup")
    g.coins = 940
    test_require(save_game(&g, path) == .OK && save_game(&g, path) == .OK, "save rotation and repeat")
    preview := new_game()
    test_require(load_backup(&preview, path) == .OK && preview.coins == 711 && g.coins == 940, "backup retains previous valid nonidentical revision")
    test_require(restore_backup(&g, path) == .Protected && g.coins == 940, "explicit restore will not overwrite a healthy primary")
    test_save_malformed(path, &g)

    future :: `{"version":99,"farm":{}}`
    test_require(os.write_entire_file(path, future) == nil, "write isolated newer-version fixture")
    test_require(save_game(&g, path) == .Unsupported_Version && restore_backup(&g, path) == .Unsupported_Version, "newer primary protected during save and recovery")
    test_require(load_game(&g, path) == .Unsupported_Version && g.coins == 940, "future file and live progress remain untouched")

    original :: "{truncated"
    test_require(os.write_entire_file(path, original) == nil, "write isolated corrupt fixture")
    test_require(save_game(&g, path) == .Protected && load_game(&g, path) == .Invalid && g.coins == 940, "corrupt primary protected during normal saving")
    test_require(restore_backup(&g, path) == .OK && g.coins == 711, "explicit backup restoration")
    test_save_archive(original)
    test_require(load_game(&preview, path) == .OK && preview.coins == 711, "recovered primary reloads")
    test_require(load_backup(&preview, path) == .OK && preview.coins == 711, "recovery retains its backup")
    fmt.println("QA_TEST_PASS")
}

test_save_archive :: proc(expected: string) {
    archives, err := os.glob("qa-backup-save.json.corrupt-*.json")
    defer {
        for name in archives { delete(name) }
        delete(archives)
    }
    test_require(err == nil && len(archives) == 1, "recovery produced one original archive")
    data, read_err := os.read_entire_file(archives[0], context.allocator)
    defer delete(data)
    test_require(read_err == nil && string(data) == expected, "recovery archived the original bytes intact")
}

// Run only via --test-save-export in QA's dedicated working directory.
test_save_export :: proc() {
    path :: "qa-export-save.json"
    backup :: "qa-export-save.json.bak"
    g := new_game()
    probe := new_game()
    test_require(load_game(&probe, path) == .Missing && load_backup(&probe, path) == .Missing, "isolated snapshot fixture paths start empty")
    g.coins = 100
    test_require(save_game(&g, path) == .OK, "create isolated primary")
    g.coins = 200
    test_require(save_game(&g, path) == .OK, "create isolated rollback backup")
    when ODIN_OS == .Windows { test_save_sharing(path, backup, &g) }

    g.coins = 300
    first, first_status := export_save_snapshot(&g, path)
    defer delete(first)
    test_require(first_status == .OK && first != path && first != backup, "export to a unique path outside autosave")
    g.coins = 400
    second, second_status := export_save_snapshot(&g, path)
    defer delete(second)
    test_require(second_status == .OK && second != first, "repeat exports get separate paths")
    test_require(load_game(&probe, first) == .OK && probe.coins == 300, "first exported snapshot loads independently")
    test_require(load_game(&probe, second) == .OK && probe.coins == 400, "second exported snapshot loads independently")
    test_require(load_game(&probe, path) == .OK && probe.coins == 200, "exports left primary unchanged")
    test_require(load_backup(&probe, path) == .OK, "exports left the rollback backup readable")

    test_require(os.write_entire_file(path, `{"version":99,"farm":{}}`) == nil, "write isolated newer-version save")
    third, third_status := export_save_snapshot(&g, path)
    defer delete(third)
    test_require(third_status == .OK && load_game(&probe, third) == .OK && probe.coins == 400, "export still works when autosave primary is protected")
    test_require(load_game(&probe, path) == .Unsupported_Version, "export did not replace the newer primary")
    fmt.println("QA_TEST_PASS")
}

test_save_sharing :: proc(path, backup: string, g: ^Game) {
    probe := new_game()
    held_backup, backup_err := os.open(backup)
    test_require(backup_err == nil, "open backup with Windows deny-delete sharing")
    g.coins = 250
    backup_save := save_game(g, path)
    _ = os.close(held_backup)
    test_require(backup_save == .IO_Error, "backup lock rejects autosave")
    test_require(load_game(&probe, path) == .OK && probe.coins == 200, "backup lock leaves primary bytes intact")
    test_require(load_backup(&probe, path) == .OK && probe.coins == 100, "backup lock leaves backup bytes intact")

    held_primary, primary_err := os.open(path)
    test_require(primary_err == nil, "open primary with Windows deny-delete sharing")
    primary_save := save_game(g, path)
    _ = os.close(held_primary)
    test_require(primary_save == .IO_Error, "primary lock rejects atomic replacement")
    test_require(load_game(&probe, path) == .OK && probe.coins == 200, "locked primary remains readable")
    test_require(load_backup(&probe, path) == .OK && probe.coins == 200, "failed primary replace preserves a valid rollback copy")
}

test_save_malformed :: proc(valid_path: string, g: ^Game) {
    path :: "qa-save-malformed.json"
    initial_coins := g.coins
    test_require(load_game(g, path) == .Missing, "isolated malformed fixture path starts empty")
    valid, err := os.read_entire_file(valid_path, context.allocator)
    test_require(err == nil, "read known-good serializer fixture")
    defer delete(valid)

    cases := [5]struct{label, payload: string}{
        {"reject missing fields", `{"version":1,"farm":{}}`},
        {"reject consecutive JSON documents", `{"version":1} {"version":1}`},
        {"reject duplicate keys", `{"version":1,"version":1}`},
        {"reject excessive nesting", `[[[[[[[[[[[[[[[[[0]]]]]]]]]]]]]]]]]`},
        {"reject empty JSON", ""},
    }
    for c in cases {
        test_require(os.write_entire_file(path, c.payload) == nil && load_game(g, path) == .Invalid && g.coins == initial_coins, c.label)
    }

    bad_coins := [4]struct{label, replacement: string}{
        {"reject wrapping integer", "18446744073709552556"},
        {"reject negative coins", "-1"},
        {"reject float in integer field", "940.0"},
        {"reject exponential overflow", "1e500"},
    }
    for c in bad_coins {
        text := fmt.aprintf("\"coins\": %s", c.replacement)
        fake, allocated := strings.replace_all(string(valid), "\"coins\": 940", text)
        defer delete(text)
        defer if allocated { delete(fake) }
        test_require(allocated && os.write_entire_file(path, fake) == nil && load_game(g, path) == .Invalid && g.coins == initial_coins, c.label)
    }
    test_save_parse_memory(path, g)
}

test_save_parse_memory :: proc(path: string, g: ^Game) {
    large := strings.repeat("x", 32*1024)
    defer delete(large)
    malformed := fmt.aprintf("{\"version\":1,\"padding\":true,\"padding\":\"%s\",\"farm\":{}}", large)
    defer delete(malformed)
    test_require(os.write_entire_file(path, malformed) == nil, "write a large malformed duplicate-key fixture")
    tracked: mem.Tracking_Allocator
    base := context.allocator
    mem.tracking_allocator_init(&tracked, base, base)
    defer mem.tracking_allocator_destroy(&tracked)
    context.allocator = mem.tracking_allocator(&tracked)
    coins := g.coins
    ok := true
    for _ in 0..<32 { ok = (load_game(g, path) == .Invalid && g.coins == coins) && ok }
    context.allocator = base
    test_require(ok && tracked.current_memory_allocated == 0, "repeated corrupt reads retain no heap allocations or state changes")
}

