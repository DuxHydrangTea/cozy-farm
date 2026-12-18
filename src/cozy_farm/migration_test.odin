package cozy_farm_runtime

import "core:fmt"
import "core:strings"

MIGRATION_PATH :: "qa-migration-v1.json"
MIGRATION_V2_PATH :: "qa-migration-v2.json"

test_save_migration :: proc() {
    fixture, original_status := save_read(MIGRATION_PATH)
    test_require(original_status == .OK, "read isolated V1 migration fixture")
    defer delete(fixture)
    g := new_game()
    token: Progress_Stamp
    test_require(load_progress_guarded(&g, MIGRATION_PATH, &token) == .OK, "V1 record migrates in memory")
    test_require(g.day == 3 && g.clock == 512 && g.coins == 303 && g.inv[.Egg] == 11 && g.order_claim_day == 0 && migration_chest_is_empty(&g), "older day, clock, coins and stock preserved")
    test_require(g.plots[0].crop == .Wheat && g.plots[0].growth > 0 && g.animals[0].kind == .Chicken, "older plant progress and livestock preserved")
    test_require(g.inv[.Snow_Turnip_Seed] == 0 && g.inv[.Sunflower] == 0 && g.inv[.Moon_Plum] == 0 && new_goods_empty(&g), "items introduced in V2 and V3 start empty")
    test_require(token == progress_stamp(fixture) && read_same_save_health(MIGRATION_PATH, fixture), "guarded V1 opening stamps but never rewrites original bytes")
    test_save_migration_v1_forgery(fixture)
    g.level = 4
    g.inv[.Snow_Turnip_Seed] = 3; g.inv[.Sunflower] = 2; g.inv[.Moon_Plum] = 1
    g.inv[.Berry_Tart] = 2
    g.plots[35] = {.Moon_Plum, 0.8, true}
    test_require(save_progress_guarded(&g, MIGRATION_PATH, &token) == .OK, "deliberate guarded V1 save writes V5")
    test_require(read_same_save_health(MIGRATION_PATH + ".bak", fixture), "first V5 rotation keeps the untouched V1 bytes")
    test_require(load_backup(&g, MIGRATION_PATH) == .OK && g.coins == 303 && g.inv[.Moon_Plum] == 0 && new_goods_empty(&g), "V1 backup remains independently readable")
    fmt.println("QA_TEST_PASS")
}

test_save_migration_v1_forgery :: proc(fixture: []byte) {
    probe := new_game()
    higher, owns_higher := strings.replace_all(string(fixture), `"level": 2`, `"level": 4`)
    defer if owns_higher { delete(higher) }
    forged, owns_forged := strings.replace_all(higher, `"crop": 1`, `"crop": 7`)
    defer if owns_forged { delete(forged) }
    test_require(owns_forged && save_apply(&probe, transmute([]byte)forged) == .Invalid, "V1 rejects reserved crop ordinals despite level-4 gate")
    mixed, owns_mixed := strings.replace_all(string(fixture), `"Wool_Cake": 0`, `"Wool_Cake": 0, "Moon_Plum": 4`)
    defer if owns_mixed { delete(mixed) }
    test_require(owns_mixed && save_apply(&probe, transmute([]byte)mixed) == .Invalid && probe.day == 1, "V1 rejects mixed V2 inventory shape without mutation")
    forgery, owns_forgery := strings.replace_all(string(fixture), `"Wool_Cake": 0`, `"Berry_Tart": 1`)
    defer if owns_forgery { delete(forgery) }
    test_require(owns_forgery && save_apply(&probe, transmute([]byte)forgery) == .Invalid && probe.day == 1, "V1 rejects a same-size forged V3 key without mutation")
}

new_goods_empty :: proc(g: ^Game) -> bool {
    return g.inv[.Berry_Tart] == 0 && g.inv[.Sunflower_Crunch] == 0 && g.inv[.Moon_Preserve] == 0
}

test_save_migration_read :: proc() {
    g := new_game()
    test_require(load_game(&g, MIGRATION_PATH) == .OK, "fresh process loads V5 upgraded from V1")
    test_require(g.day == 3 && g.coins == 303 && g.level == 4 && g.inv[.Egg] == 11, "ordinary progress preserved through rewrite")
    test_require(g.inv[.Snow_Turnip_Seed] == 3 && g.inv[.Sunflower] == 2 && g.inv[.Moon_Plum] == 1, "fresh process reads three rare inventory entries")
    test_require(g.plots[35].crop == .Moon_Plum && g.plots[35].fertilized && g.plots[35].growth == 0.8 && g.inv[.Berry_Tart] == 2, "rare crop stage, fertilizer and V3 dish restored")
    fmt.println("QA_TEST_PASS")
}

// The input is copied byte-for-byte from the isolated, released R9 V2 QA run.
test_save_migration_v2 :: proc() {
    fixture, original_status := save_read(MIGRATION_V2_PATH)
    test_require(original_status == .OK, "read generated R9 V2 migration fixture")
    defer delete(fixture)
    g := new_game()
    token: Progress_Stamp
    test_require(load_progress_guarded(&g, MIGRATION_V2_PATH, &token) == .OK, "V2 record migrates in memory through normal guarded loader")
    test_require(g.day == 3 && g.clock == 512 && g.coins == 303 && g.level == 2 && g.slot == 5 && g.area == .Town && g.order_claim_day == 0 && migration_chest_is_empty(&g), "V2 day, clock, coins, level, location and tool slot preserved")
    test_require(g.inv[.Egg] == 11 && g.inv[.Wheat_Seed] == 5 && g.plots[0].crop == .Wheat && g.animals[0].kind == .Chicken && new_goods_empty(&g), "old progression preserved and all V3 inventory values default to zero")
    health := inspect_save_health(MIGRATION_V2_PATH, token)
    test_require(token == progress_stamp(fixture) && health.primary == .Valid_V2 && !health.conflict && read_same_save_health(MIGRATION_V2_PATH, fixture), "guarded V2 opening and health inspection never rewrite original bytes")
    test_save_migration_v2_forgery(fixture)
    g.inv[.Berry_Tart] = 7; g.inv[.Sunflower_Crunch] = 8; g.inv[.Moon_Preserve] = 9
    g.inv[.Moon_Plum] = 3
    test_require(save_progress_guarded(&g, MIGRATION_V2_PATH, &token) == .OK, "deliberate guarded save writes V5 with all new goods")
    health = inspect_save_health(MIGRATION_V2_PATH, token)
    test_require(health.primary == .Valid_V5 && health.backup == .Valid_V2 && !health.conflict, "health distinguishes the V5 primary from its V2 backup")
    test_require(read_same_save_health(MIGRATION_V2_PATH + ".bak", fixture), "first V5 rotation keeps the untouched V2 bytes")
    test_require(load_backup(&g, MIGRATION_V2_PATH) == .OK && g.coins == 303 && g.inv[.Egg] == 11 && new_goods_empty(&g), "V2 backup remains independently readable")
    fmt.println("QA_TEST_PASS")
}

test_save_migration_v2_forgery :: proc(fixture: []byte) {
    probe := new_game()
    rare, owns_rare := strings.replace_all(string(fixture), `"Moon_Plum": 0`, `"Moon_Plum": 13`)
    defer if owns_rare { delete(rare) }
    test_require(owns_rare && save_apply(&probe, transmute([]byte)rare) == .OK && probe.inv[.Moon_Plum] == 13, "nonzero V2 rare inventory is preserved")
    keys := [3]string{"Berry_Tart", "Sunflower_Crunch", "Moon_Preserve"}
    for key in keys {
        replacement := fmt.aprintf("\"%s\": 1", key)
        defer delete(replacement)
        mixed, owns_mixed := strings.replace_all(string(fixture), `"Moon_Plum": 0`, replacement)
        defer if owns_mixed { delete(mixed) }
        test_require(owns_mixed && save_apply(&probe, transmute([]byte)mixed) == .Invalid && probe.inv[.Moon_Plum] == 13, "V2 rejects each same-sized forged V3 inventory key")
    }
}

test_save_migration_v2_read :: proc() {
    g := new_game()
    token: Progress_Stamp
    test_require(load_progress_guarded(&g, MIGRATION_V2_PATH, &token) == .OK, "fresh process loads V5 upgraded from V2")
    test_require(inspect_save_health(MIGRATION_V2_PATH, token).primary == .Valid_V5, "fresh process verifies V5 primary")
    test_require(g.day == 3 && g.clock == 512 && g.coins == 303 && g.inv[.Egg] == 11 && g.inv[.Moon_Plum] == 3, "fresh process preserves legacy and rare values")
    test_require(g.inv[.Berry_Tart] == 7 && g.inv[.Sunflower_Crunch] == 8 && g.inv[.Moon_Preserve] == 9, "fresh process reads all three V3 goods")
    fmt.println("QA_TEST_PASS")
}

MIGRATION_V3_PATH :: "qa-migration-v3.json"

// This fixture is an exact copy of R12's isolated V3 migration output.
test_save_migration_v3 :: proc() {
    fixture, original := save_read(MIGRATION_V3_PATH)
    test_require(original == .OK, "read generated R12 V3 fixture")
    defer delete(fixture)
    g := new_game()
    g.order_claim_day = 1
    token: Progress_Stamp
    test_require(load_progress_guarded(&g, MIGRATION_V3_PATH, &token) == .OK, "V3 opens through normal guarded loader without a write")
    test_require(g.order_claim_day == 0 && migration_chest_is_empty(&g) && g.day == 3 && g.clock == 512 && g.coins == 303, "V3 migration initializes claim day to zero without losing progress")
    test_require(g.inv[.Berry_Tart] == 7 && g.inv[.Sunflower_Crunch] == 8 && g.inv[.Moon_Preserve] == 9 && g.inv[.Moon_Plum] == 3, "V3 rare produce and all cooked goods are retained")
    health := inspect_save_health(MIGRATION_V3_PATH, token)
    test_require(health.primary == .Valid_V3 && !health.conflict && token == progress_stamp(fixture) && read_same_save_health(MIGRATION_V3_PATH, fixture), "V3 opening and health check preserve original bytes and stamp")

    forged, owns_forged := strings.replace_all(string(fixture), `"slot": 5`, `"order_claim_day": 3`)
    defer if owns_forged { delete(forged) }
    mixed, owns_mixed := strings.replace_all(string(fixture), `"slot": 5`, `"slot": 5, "order_claim_day": 3`)
    defer if owns_mixed { delete(mixed) }
    test_require(owns_forged && owns_mixed && save_apply(&g, transmute([]byte)forged) == .Invalid && save_apply(&g, transmute([]byte)mixed) == .Invalid && g.order_claim_day == 0, "V3 rejects missing, substituted, or extra V4 claim fields")
    bad := g
    bad.order_claim_day = -1
    test_require(save_progress_guarded(&bad, MIGRATION_V3_PATH, &token) == .Invalid, "runtime refuses a negative claim day")
    bad.order_claim_day = g.day + 1
    test_require(save_progress_guarded(&bad, MIGRATION_V3_PATH, &token) == .Invalid && read_same_save_health(MIGRATION_V3_PATH, fixture), "runtime refuses future claim day without overwriting legacy bytes")

    g.order_claim_day = g.day
    test_require(save_progress_guarded(&g, MIGRATION_V3_PATH, &token) == .OK, "explicit guarded save writes claimed order in V4")
    health = inspect_save_health(MIGRATION_V3_PATH, token)
    test_require(health.primary == .Valid_V5 && health.backup == .Valid_V3 && health.comparable && !health.conflict, "V5 primary and untouched V3 backup are distinguished")
    test_require(read_same_save_health(MIGRATION_V3_PATH + ".bak", fixture), "V5 rotation keeps the exact original V3 bytes")
    backup := g
    test_require(load_backup(&backup, MIGRATION_V3_PATH) == .OK && backup.order_claim_day == 0 && backup.inv[.Berry_Tart] == 7, "V3 backup remains loadable and not falsely claimed")
    test_v4_claim_rejections(&g)
    fmt.println("QA_TEST_PASS")
}

test_v4_claim_rejections :: proc(g: ^Game) {
    payload, status := save_read(MIGRATION_V3_PATH)
    test_require(status == .OK, "read valid current fixture for strict claim checks")
    defer delete(payload)
    rejected := [5]string{"-1", "4", "3.0", "\"3\"", "null"}
    for v in rejected {
        replacement := fmt.aprintf("\"order_claim_day\": %s", v)
        defer delete(replacement)
        forged, owned := strings.replace_all(string(payload), `"order_claim_day": 3`, replacement)
        defer if owned { delete(forged) }
        candidate := g^
        test_require(owned && save_apply(&candidate, transmute([]byte)forged) == .Invalid && candidate.order_claim_day == 3, "V5 rejects a forged type or invalid claim range without mutation")
    }
    absent, owned := strings.replace_all(string(payload), `"order_claim_day": 3,`, "")
    defer if owned { delete(absent) }
    candidate := g^
    test_require(owned && save_apply(&candidate, transmute([]byte)absent) == .Invalid && candidate.order_claim_day == 3, "V5 requires its claim field")
}

test_save_migration_v3_read :: proc() {
    g := new_game()
    token: Progress_Stamp
    test_require(load_progress_guarded(&g, MIGRATION_V3_PATH, &token) == .OK, "fresh process loads V5 migrated from V3")
    test_require(g.day == 3 && g.order_claim_day == 3 && g.inv[.Berry_Tart] == 7 && g.inv[.Moon_Preserve] == 9, "fresh process remembers the claimed day and inventory")
    health := inspect_save_health(MIGRATION_V3_PATH, token)
    test_require(health.primary == .Valid_V5 && health.backup == .Valid_V3 && !health.conflict, "fresh process sees stable V5 token and retained V3 backup")
    g.day += 1
    payload, status := save_payload(&g)
    defer delete(payload)
    candidate := new_game()
    test_require(status == .OK && save_apply(&candidate, payload) == .OK && candidate.day == 4 && candidate.order_claim_day == 3, "previous-day claims are legal and retained after advancing")
    fmt.println("QA_TEST_PASS")
}

MIGRATION_V4_PATH :: "qa-migration-v4.json"
MIGRATION_V4_PROFILES :: "qa-migration-v4-profiles"

migration_chest_is_empty :: proc(g: ^Game) -> bool {
    return g.stash == {}
}

// This fixture is the exact V4 result from R18's isolated guarded migration run.
test_save_migration_v4 :: proc() {
    fixture, original := save_read(MIGRATION_V4_PATH)
    test_require(original == .OK, "read generated R18 V4 claim fixture")
    defer delete(fixture)
    g := new_game()
    g.stash[.Egg] = 42
    token: Progress_Stamp
    test_require(load_progress_guarded(&g, MIGRATION_V4_PATH, &token) == .OK, "V4 opens through normal guarded loader without a write")
    test_require(g.day == 3 && g.order_claim_day == 3 && g.coins == 303 && g.inv[.Berry_Tart] == 7 &&
                 migration_chest_is_empty(&g), "V4 preserves claims, money and dishes and initializes an empty chest")
    health := inspect_save_health(MIGRATION_V4_PATH, token)
    test_require(health.primary == .Valid_V4 && !health.conflict && token == progress_stamp(fixture) &&
                 read_same_save_health(MIGRATION_V4_PATH, fixture), "V4 opening and health check preserve original bytes and stamp")
    mixed, owns_mixed := strings.replace_all(string(fixture), `"slot": 5`, `"slot": 5, "stash": {}`)
    defer if owns_mixed { delete(mixed) }
    test_require(owns_mixed && save_apply(&g, transmute([]byte)mixed) == .Invalid && migration_chest_is_empty(&g),
                 "strict V4 rejects an added V5 chest key without mutation")

    bad := g
    bad.stash[.None] = 1
    test_require(save_progress_guarded(&bad, MIGRATION_V4_PATH, &token) == .Invalid, "Hands cannot hold chest stock")
    bad = g; bad.stash[.Egg] = -1
    test_require(save_progress_guarded(&bad, MIGRATION_V4_PATH, &token) == .Invalid, "negative chest stock cannot be saved")
    bad.stash[.Egg] = STASH_ITEM_LIMIT + 1
    test_require(save_progress_guarded(&bad, MIGRATION_V4_PATH, &token) == .Invalid && read_same_save_health(MIGRATION_V4_PATH, fixture),
                 "overflowing chest stock cannot overwrite the original V4 bytes")

    g.inv[.Egg] = INV_LIMIT; g.stash[.Egg] = STASH_ITEM_LIMIT
    g.stash[.Berry_Tart] = 4; g.stash[.Moon_Preserve] = 21
    test_require(save_progress_guarded(&g, MIGRATION_V4_PATH, &token) == .OK, "explicit guarded V5 save accepts independent full bag and chest stacks")
    health = inspect_save_health(MIGRATION_V4_PATH, token)
    test_require(health.primary == .Valid_V5 && health.backup == .Valid_V4 && health.comparable && !health.conflict,
                 "V5 primary and untouched V4 backup are distinguished")
    test_require(read_same_save_health(MIGRATION_V4_PATH + ".bak", fixture), "V5 rotation keeps the exact original V4 bytes")
    backup := g
    test_require(load_backup(&backup, MIGRATION_V4_PATH) == .OK && backup.order_claim_day == 3 && migration_chest_is_empty(&backup),
                 "untouched V4 backup still loads with its claim and an empty chest")
    test_v5_chest_schema(&g)
    test_v5_named_chest_write(&g)
    fmt.println("QA_TEST_PASS")
}

test_v5_chest_schema :: proc(g: ^Game) {
    payload, status := save_read(MIGRATION_V4_PATH)
    test_require(status == .OK, "read valid V5 fixture for strict chest checks")
    defer delete(payload)
    rejected := [5]string{"-1", "1000", "4.0", "\"4\"", "null"}
    for v in rejected {
        replacement := fmt.aprintf("\"Berry_Tart\": %s", v)
        defer delete(replacement)
        forged, owned := strings.replace_all(string(payload), `"Berry_Tart": 4`, replacement)
        defer if owned { delete(forged) }
        candidate := g^
        test_require(owned && save_apply(&candidate, transmute([]byte)forged) == .Invalid && candidate.stash[.Berry_Tart] == 4,
                     "V5 rejects invalid chest type or amount without mutation")
    }
    missing, owned := strings.replace_all(string(payload), `"Berry_Tart": 4,`, "")
    defer if owned { delete(missing) }
    candidate := g^
    test_require(owned && save_apply(&candidate, transmute([]byte)missing) == .Invalid && candidate.stash[.Berry_Tart] == 4,
                 "V5 requires every chest inventory key")
    unknown, owns_unknown := strings.replace_all(string(payload), `"Berry_Tart": 4`, `"Unknown_Chest_Good": 4`)
    defer if owns_unknown { delete(unknown) }
    test_require(owns_unknown && save_apply(&candidate, transmute([]byte)unknown) == .Invalid,
                 "V5 rejects an unknown chest key even when field count matches")
}

test_v5_named_chest_write :: proc(source: ^Game) {
    test_require(profile_entry_status(MIGRATION_V4_PROFILES, true) == .Missing, "named chest fixtures start empty and separate from live profiles")
    g := source^
    g.save_profile = "r20-chest"
    test_require(profile_save_path(&g) == "profiles/cozy-r20-chest.json", "named chest uses canonical profile path construction")
    test_require(profile_storage_status(&g, MIGRATION_V4_PROFILES, true) == .OK, "create only injected QA profile storage")
    primary := named_save_path(MIGRATION_V4_PROFILES, g.save_profile)
    token: Progress_Stamp
    test_require(load_progress_guarded(&g, primary, &token) == .Missing && save_progress_guarded(&g, primary, &token) == .OK,
                 "write full chest to synthetic named profile")
    separate := new_game()
    separate.save_profile = "r20-empty"
    elsewhere := named_save_path(MIGRATION_V4_PROFILES, separate.save_profile)
    other_token: Progress_Stamp
    test_require(elsewhere != primary && load_progress_guarded(&separate, elsewhere, &other_token) == .Missing &&
                 save_progress_guarded(&separate, elsewhere, &other_token) == .OK, "a distinct profile writes its own empty chest")
}

test_save_migration_v4_read :: proc() {
    g := new_game()
    token: Progress_Stamp
    test_require(load_progress_guarded(&g, MIGRATION_V4_PATH, &token) == .OK, "fresh process loads V5 migrated from V4")
    test_require(g.day == 3 && g.order_claim_day == 3 && g.inv[.Egg] == INV_LIMIT && g.stash[.Egg] == STASH_ITEM_LIMIT &&
                 g.stash[.Berry_Tart] == 4 && g.stash[.Moon_Preserve] == 21 && g.stash[.None] == 0,
                 "fresh process preserves independent chest, bag and order claim")
    health := inspect_save_health(MIGRATION_V4_PATH, token)
    test_require(health.primary == .Valid_V5 && health.backup == .Valid_V4 && !health.conflict, "fresh process has stable V5 token and retained V4 backup")
    named := new_game()
    named.save_profile = "r20-chest"
    primary := named_save_path(MIGRATION_V4_PROFILES, named.save_profile)
    test_require(profile_storage_status(&named, MIGRATION_V4_PROFILES, false) == .OK &&
                 load_progress_guarded(&named, primary, &token) == .OK && named.save_profile == "r20-chest" && named.stash == g.stash,
                 "fresh process reopens full chest via its own named profile")
    separate := new_game()
    separate.save_profile = "r20-empty"
    separate.stash[.Egg] = 1
    elsewhere := named_save_path(MIGRATION_V4_PROFILES, separate.save_profile)
    test_require(load_progress_guarded(&separate, elsewhere, &token) == .OK && separate.save_profile == "r20-empty" &&
                 migration_chest_is_empty(&separate) && named.stash[.Egg] == STASH_ITEM_LIMIT,
                 "switching fixture save reloads its distinct chest without leaking stock")
    fmt.println("QA_TEST_PASS")
}
