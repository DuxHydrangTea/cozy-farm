package cozy_farm_runtime

import "core:encoding/json"
import "core:fmt"
import "core:strings"

// Counts occupied plots/animal slots and item units in the independent bag/chest.
// claim_day=0 means never claimed; all-zero detail with valid=false means absent.
Save_Review_Detail :: struct {
    valid: bool,
    day, level, coins, planted, animals, bag_total, chest_total, claim_day: int,
}

// In-session view: validate the candidate without serializing it or touching disk.
save_review_project :: proc(g: ^Game) -> Save_Review_Detail {
    if g == nil || !save_validate(g) { return {} }
    return project_valid_save_review(g)
}

// The disk-health probe may reuse save_apply's already validated Game.
project_valid_save_review :: proc(g: ^Game) -> Save_Review_Detail {
    d := Save_Review_Detail{valid = true, day = g.day, level = g.level, coins = g.coins, claim_day = g.order_claim_day}
    for p in g.plots { if p.crop != .None { d.planted += 1 } }
    for a in g.animals { if a.kind != .None { d.animals += 1 } }
    for quantity, item in g.inv { if item != .None { d.bag_total += quantity } }
    for quantity, item in g.stash { if item != .None { d.chest_total += quantity } }
    return d
}

test_save_review_projection :: proc() {
    invalid: Save_Review_Detail
    test_require(save_review_project(nil) == invalid, "save review nil current Game has no metrics")

    g := new_game()
    g.day = 5
    g.level = 4
    g.coins = 337
    g.order_claim_day = 4
    g.inv[.Berry_Tart] = 3
    g.inv[.Egg] = 10
    g.stash[.Egg] = 20
    g.stash[.Moon_Preserve] = 7
    g.plots[0] = {crop = .Wheat, growth = 0.25}
    g.plots[35] = {crop = .Moon_Plum, growth = 1}
    g.animals[0] = {kind = .Chicken}
    g.animals[19] = {kind = .Bee, progress = 1}
    g.save_profile = "projection-fixture"
    g.save_token = {known = true, present = true, bytes = 100, digest = 200}
    g.vi_ui = true
    wanted := Save_Review_Detail{
        valid = true, day = 5, level = 4, coins = 337,
        planted = 2, animals = 2, bag_total = 19, chest_total = 27, claim_day = 4,
    }
    current, status := save_payload(&g)
    defer delete(current)
    test_require(status == .OK && save_review_project(&g) == wanted, "current projection counts mixed stocks, planted plots, housed animals and last order exactly")
    stamp := progress_stamp(current)
    current_entry := inspect_save_payload(current)
    test_require(current_entry.health == .Valid_V6 && current_entry.detail == wanted && current_entry.signature == stamp && !current_entry.restorable,
        "validated V6 probe shows all metrics from its original input and preserves stamp")

    fresh := new_game()
    open := save_review_project(&fresh)
    test_require(open.valid && open.day == 1 && open.claim_day == 0 && open.planted == 0 && open.animals == 0 &&
        open.bag_total == fresh.inv[.Wheat_Seed] && open.chest_total == 0, "valid empty records use zero counts, not unavailable")
    fresh.order_claim_day = fresh.day+1
    test_require(save_review_project(&fresh) == invalid, "invalid in-session candidate yields no partial metrics")

    older := Legacy_Save_Envelope_V4{version = 4, farm = {
        order_claim_day = 3, day = 3, level = 2, coins = 81,
        player = {FARM_START.x, FARM_START.y},
    }}
    older.farm.inv[.Wheat_Seed] = 9
    older.farm.plots[0] = {crop = .Berry, growth = 0.5}
    older.farm.animals[0] = {kind = .Duck}
    older_payload, err := json.marshal(older, {spec = .JSON})
    defer delete(older_payload)
    test_require(err == nil, "build in-memory V4 fixture from its frozen schema")
    v4 := inspect_save_payload(older_payload)
    test_require(v4.health == .Valid_V4 && v4.detail == (Save_Review_Detail{
        valid = true, day = 3, level = 2, coins = 81, planted = 1, animals = 1, bag_total = 9, claim_day = 3,
    }), "legacy probe keeps disk version and real metrics, with migrated empty chest")

    pair := combine_save_health(current_entry, v4, stamp)
    test_require(pair.primary == .Valid_V6 && pair.primary_detail == wanted && pair.backup == .Valid_V4 &&
        pair.backup_detail == v4.detail && pair.comparable && !pair.conflict && !pair.can_restore,
        "review separates current primary and older backup, preserving healthy-primary protection")
    changed := combine_save_health(v4, current_entry, stamp)
    test_require(changed.conflict && changed.comparable && changed.primary_detail == v4.detail &&
        changed.backup_detail == wanted && !changed.can_restore, "different raw bytes flag conflict without granting restore of a healthy primary")

    bad, allocated := strings.replace_all(string(current), "\"coins\": 337", "\"coins\": -1")
    defer if allocated { delete(bad) }
    test_require(allocated, "synthetic fixture differs only by one invalid value")
    malformed := inspect_save_payload(transmute([]byte)bad)
    test_require(malformed.health == .Malformed && malformed.restorable && malformed.detail == invalid,
        "well-formed JSON with a bad field never exposes partial decoded values")
    later := "{\"version\":7,\"farm\":{\"day\":1,\"coins\":999}}"
    unsupported := inspect_save_payload(transmute([]byte)later)
    test_require(unsupported.health == .Unsupported && !unsupported.restorable && unsupported.detail == invalid,
        "unsupported version never exposes speculative counts or changes the restore policy")

    missing := Save_Health_Entry{health = .Missing, restorable = true, signature = {known = true}}
    restore := combine_save_health(missing, v4, stamp)
    test_require(restore.can_restore && restore.conflict && restore.primary_detail == invalid && restore.backup_detail == v4.detail,
        "missing primary never borrows backup detail; valid backup remains an explicit restore candidate")
    recoverable := combine_save_health(malformed, v4, stamp)
    test_require(recoverable.can_restore && recoverable.conflict && recoverable.primary_detail == invalid,
        "projection does not interfere with existing malformed-primary recovery policy")
    future := combine_save_health(unsupported, v4, stamp)
    test_require(!future.can_restore && future.conflict && future.primary_detail == invalid, "projection cannot weaken unsupported-version protection")
    forged := combine_save_health({health = .Unavailable, detail = wanted}, {health = .Malformed, detail = wanted}, {})
    test_require(!forged.comparable && !forged.can_restore && forged.primary_detail == invalid && forged.backup_detail == invalid,
        "failed status discards even a stray external projection for both columns")

    after, later_status := save_payload(&g)
    defer delete(after)
    test_require(later_status == .OK && string(current) == string(after) && stamp == progress_stamp(current) &&
        g.save_profile == "projection-fixture" && g.save_token.digest == 200 && g.vi_ui,
        "build and inspection leave V6 bytes and unrelated runtime fields untouched")
    fmt.println("QA_TEST_PASS")
}
