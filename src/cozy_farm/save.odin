package cozy_farm_runtime

import "base:runtime"
import "core:encoding/json"
import "core:fmt"
import "core:os"
import "core:strings"
import "core:strconv"

Save_Status :: enum { OK, Missing, Invalid, Unsupported_Version, Protected, IO_Error, Busy }

SAVE_VERSION :: 6
SAVE_MAX_BYTES :: 128 * 1024
SAVE_MAX_DEPTH :: 16

// Keep runtime UI state out of the persisted schema. Bump the version when changing the layout.
Save_Data :: struct {
    order_claim_day: int,
    market_supply_day: int,
    day, level, coins, slot: int,
    clock: f32,
    player: [2]f32,
    area: Area,
    inv: [Item]int,
    stash: [Item]int,
    plots: [36]Plot,
    animals: [20]Animal,
    quests: Quest_State,
}

Save_Envelope :: struct {
    version: int,
    farm: Save_Data,
}

save_game :: proc(g: ^Game, path: string) -> Save_Status {
    lease, lock_status:=save_write_enter()
    if lock_status!=.OK {return lock_status}
    defer save_write_leave(lease)
    payload, status := save_payload(g)
    if status != .OK { return status }
    defer delete(payload)
    return save_rotate_primary(path, payload)
}

// User-triggered external copy. Does not read, rotate or replace the primary save or its backup.
// Caller owns the returned path on success; the snapshot has the same portable JSON schema.
export_save_snapshot :: proc(g: ^Game, primary_path: string, written: ^Progress_Stamp = nil) -> (string, Save_Status) {
    if primary_path == "" { return "", .IO_Error }
    payload, status := save_payload(g)
    if status != .OK { return "", status }
    defer delete(payload)
    pattern := fmt.aprintf("%s.snapshot-*.json", os.stem(primary_path))
    defer delete(pattern)
    path, result := publish_companion(primary_path, pattern, payload)
    if written != nil && result == .OK { written^ = progress_stamp(payload) }
    return path, result
}

save_payload :: proc(g: ^Game) -> ([]byte, Save_Status) {
    if !save_validate(g) { return nil, .Invalid }
    snapshot := Save_Envelope{version = SAVE_VERSION, farm = {
        day = g.day, level = g.level, coins = g.coins, slot = g.slot, order_claim_day = g.order_claim_day, market_supply_day = g.market_supply_day,
        clock = g.clock, player = {g.player.x, g.player.y}, area = g.area, inv = g.inv, stash = g.stash,
        plots = g.plots, animals = g.animals, quests = g.quests,
    }}
    payload, err := json.marshal(snapshot, {spec = .JSON, pretty = true, use_spaces = true, spaces = 2})
    if err != nil { return nil, .Invalid }
    if len(payload) == 0 || len(payload) > SAVE_MAX_BYTES {
        delete(payload)
        return nil, .Invalid
    }
    return payload, .OK
}

load_game :: proc(g: ^Game, path: string) -> Save_Status {
    payload, read_status := save_read(path)
    if read_status != .OK { return read_status }
    defer delete(payload)
    return save_apply(g, payload)
}

save_apply :: proc(g: ^Game, payload: []byte) -> Save_Status {
    snapshot: Save_Envelope
    status := save_decode(payload, &snapshot)
    if status != .OK { return status }

    s := &snapshot.farm
    candidate := g^
    candidate.day, candidate.level, candidate.coins, candidate.slot = s.day, s.level, s.coins, s.slot
    candidate.order_claim_day = s.order_claim_day
    candidate.market_supply_day = s.market_supply_day
    candidate.clock = s.clock
    candidate.player = {s.player[0], s.player[1]}
    candidate.area, candidate.inv, candidate.stash = s.area, s.inv, s.stash
    candidate.plots, candidate.animals, candidate.quests = s.plots, s.animals, s.quests
    candidate.animal_roster_revision+=1 // A load invalidates even an identical prior roster preview.
    if !save_validate(&candidate) { return .Invalid }
    g^ = candidate
    return .OK
}

// Keep the last valid revision, but never use a corrupt primary as the next backup.
// If the final primary rename is denied after rotation, the primary remains unchanged
// and the rollback copy holds that same known-good revision. Write callers hold a lease.
save_rotate_primary :: proc(path: string, payload: []byte) -> Save_Status {
    previous, read_status := save_read(path)
    if read_status == .Missing { return save_write_atomic(path, payload) }
    if read_status == .Invalid { return .Protected }
    if read_status != .OK { return read_status }
    defer delete(previous)

    previous_game: Game
    old_status := save_apply(&previous_game, previous)
    if old_status == .Invalid { return .Protected }
    if old_status != .OK { return old_status }
    if string(previous) == string(payload) { return .OK }

    backup_path := fmt.aprintf("%s.bak", path)
    defer delete(backup_path)
    backup_status := save_can_replace_backup(backup_path)
    if backup_status != .OK { return backup_status }
    status := save_write_atomic(backup_path, previous)
    if status != .OK { return status }
    return save_write_atomic(path, payload)
}

save_can_replace_backup :: proc(path: string) -> Save_Status {
    snapshot, read_status := save_read(path)
    if read_status == .Missing { return .OK }
    if read_status == .Invalid { return .Protected }
    if read_status != .OK { return read_status }
    defer delete(snapshot)
    probe: Game
    status := save_apply(&probe, snapshot)
    if status == .Invalid { return .OK }
    return status
}

// Backup preview never writes and leaves the destination game unchanged on failure.
load_backup :: proc(g: ^Game, path: string) -> Save_Status {
    if path == "" { return .IO_Error }
    backup_path := fmt.aprintf("%s.bak", path)
    defer delete(backup_path)
    return load_game(g, backup_path)
}

// Explicit recovery only. Never replace a healthy or future-version primary.
// An unreadable primary within the read limit is archived byte-for-byte first.
restore_backup :: proc(g: ^Game, path: string, review: Backup_Review = {}, stale: ^bool = nil) -> Save_Status {
    if stale != nil { stale^ = false }
    lease, lock_status:=save_write_enter()
    if lock_status!=.OK {return lock_status}
    defer save_write_leave(lease)
    if path == "" { return .IO_Error }
    if review.valid {
        scope := progress_files_status(path)
        if scope != .OK { return scope }
    }
    backup_path := fmt.aprintf("%s.bak", path)
    defer delete(backup_path)
    recovery, read_status := save_read(backup_path)
    if read_status != .OK {
        if stale != nil && review.valid { stale^ = true }
        return read_status
    }
    defer delete(recovery)
    if review.valid && progress_stamp(recovery) != review.backup {
        if stale != nil { stale^ = true }
        return .Protected
    }
    candidate := g^
    recovery_status := save_apply(&candidate, recovery)
    if recovery_status != .OK { return recovery_status }

    protected := save_archive_invalid_primary(path, review, stale)
    if protected != .OK { return protected }
    status := save_write_atomic(path, recovery)
    if status != .OK { return status }
    g^ = candidate
    return .OK
}

save_archive_invalid_primary :: proc(path: string, review: Backup_Review, stale: ^bool) -> Save_Status {
    original, read_status := save_read(path)
    defer delete(original)
    if review.valid {
        observed: Progress_Stamp
        if read_status == .Missing { observed = {known = true} }
        if read_status == .OK { observed = progress_stamp(original) }
        if observed != review.primary {
            if stale != nil { stale^ = true }
            return .Protected
        }
    }
    if read_status == .Missing { return .OK }
    if read_status == .Invalid { return .Protected }
    if read_status != .OK { return read_status }
    probe: Game
    status := save_apply(&probe, original)
    if status == .OK { return .Protected }
    if status != .Invalid { return status }
    pattern := fmt.aprintf("%s.corrupt-*.json", os.base(path))
    defer delete(pattern)
    archive_path, archive_status := publish_companion(path, pattern, original)
    defer delete(archive_path)
    return archive_status
}

// Replace only after closing a flushed, same-directory temporary file. An interrupted write
// cannot leave a half-written destination, and two processes never share a staging path.
save_write_atomic :: proc(path: string, payload: []byte) -> Save_Status {
    stage_path, status := save_stage(path, ".cozy-farm-*.tmp", payload)
    if status != .OK { return status }
    defer delete(stage_path)
    if os.rename(stage_path, path) != nil {
        _ = os.remove(stage_path)
        return .IO_Error
    }
    return .OK
}

save_stage :: proc(path, pattern: string, payload: []byte) -> (string, Save_Status) {
    if path == "" { return "", .IO_Error }
    dir := os.dir(path)
    if dir == "" { dir = "." }
    file, open_err := os.create_temp_file(dir, pattern)
    if open_err != nil { return "", .IO_Error }

    write_ok: bool
    temp_path, name_err := strings.clone(os.name(file))
    if name_err == nil {
        n, write_err := os.write(file, payload)
        write_ok = write_err == nil && n == len(payload) && os.sync(file) == nil
    } else {
        // Remove only our newly created path; the name string belongs to the live handle.
        _ = os.remove(os.name(file))
    }
    close_err := os.close(file)
    if name_err != nil { return "", .IO_Error }
    if !write_ok || close_err != nil {
        _ = os.remove(temp_path)
        delete(temp_path)
        return "", .IO_Error
    }
    return temp_path, .OK
}

// Read a bounded regular file instead of trusting the size of an arbitrary input.
save_read :: proc(path: string, limit: int = SAVE_MAX_BYTES) -> ([]byte, Save_Status) {
    if path == "" { return nil, .IO_Error }
    file, err := os.open(path)
    if err == .Not_Exist { return nil, .Missing }
    if err != nil { return nil, .IO_Error }
    defer os.close(file)

    info, stat_err := os.fstat(file, context.allocator)
    if stat_err != nil { return nil, .IO_Error }
    defer os.file_info_delete(info, context.allocator)
    if info.type != .Regular || info.size < 0 || info.size > i64(limit) { return nil, .Invalid }
    data, alloc_err := make([]byte, int(info.size))
    if alloc_err != nil { return nil, .IO_Error }
    if len(data) > 0 {
        n, read_err := os.read_full(file, data)
        if read_err != nil || n != len(data) {
            delete(data)
            return nil, .IO_Error
        }
    }
    trailing: [1]byte
    more, end_err := os.read(file, trailing[:])
    if more != 0 || (end_err != nil && end_err != .EOF) {
        delete(data)
        return nil, .IO_Error
    }
    return data, .OK
}

// core:encoding/json provides the grammar; cap lexical nesting before its recursive parser.
save_bounded_tokens :: proc(data: []byte) -> bool {
    t := json.make_tokenizer(string(data), .JSON, true)
    depth := 0
    for {
        token, err := json.get_token(&t)
        if token.kind == .EOF { return depth == 0 && (err == nil || err == .EOF) }
        if err != nil || token.kind == .Invalid { return false }
        #partial switch token.kind {
        case .Open_Brace, .Open_Bracket: depth += 1
        case .Close_Brace, .Close_Bracket: depth -= 1
        case .Integer:
            if len(token.text) > 11 { return false }
            n, ok := strconv.parse_i64(token.text, 10)
            if !ok || n < -1_000_000_000 || n > 1_000_000_000 { return false }
        case .Float:
            n, ok := strconv.parse_f64(token.text)
            if !ok || !(n >= -1_000_000_000 && n <= 1_000_000_000) { return false }
        }
        if depth < 0 || depth > SAVE_MAX_DEPTH { return false }
    }
}

// Verify required keys and fixed array lengths before deserialization can default missing values.
save_shape_matches :: proc(expected, actual: json.Value) -> bool {
    switch left in expected {
    case json.Object:
        right, ok := actual.(json.Object)
        if !ok || len(left) != len(right) { return false }
        for key, value in left {
            other, present := right[key]
            if !present || !save_shape_matches(value, other) { return false }
        }
        return true
    case json.Array:
        right, ok := actual.(json.Array)
        if !ok || len(left) != len(right) { return false }
        for value, index in left {
            if !save_shape_matches(value, right[index]) { return false }
        }
        return true
    case json.Integer:
        _, ok := actual.(json.Integer)
        return ok
    case json.Float:
        _, is_integer := actual.(json.Integer)
        _, is_float := actual.(json.Float)
        return is_integer || is_float
    case json.String:
        _, ok := actual.(json.String)
        return ok
    case json.Boolean:
        _, ok := actual.(json.Boolean)
        return ok
    case json.Null:
        _, ok := actual.(json.Null)
        return ok
    }
    return false
}

save_decode :: proc(data: []byte, out: ^Save_Envelope) -> Save_Status {
    if !save_bounded_tokens(data) { return .Invalid }
    // The DTO is value-only. End the arena on all paths, including core JSON errors
    // that may leave partially decoded allocations behind (such as duplicate keys).
    scratch: runtime.Arena
    if runtime.arena_init(&scratch, uint(clamp(len(data)+4096, 4096, 64*1024)), context.allocator) != nil {
        return .IO_Error
    }
    defer runtime.arena_destroy(&scratch)
    context.allocator = runtime.arena_allocator(&scratch)
    p := json.make_parser(data, .JSON, true)
    actual, parse_err := json.parse_value(&p)
    if parse_err != nil || p.curr_token.kind != .EOF { return .Invalid }
    header, ok := actual.(json.Object)
    if !ok { return .Invalid }
    version, version_ok := header["version"].(json.Integer)
    if !version_ok || version < 1 { return .Invalid }
    if version == 1 {return save_decode_v1(data,actual,out)}
    if version == 2 {return save_decode_v2(data,actual,out)}
    if version == 3 {return save_decode_v3(data,actual,out)}
    if version == 4 {return save_decode_v4(data,actual,out)}
    if version == 5 {return save_decode_v5(data,actual,out)}
    if version != SAVE_VERSION { return .Unsupported_Version }

    schema, marshal_err := json.marshal(Save_Envelope{}, {spec = .JSON})
    if marshal_err != nil { return .Invalid }
    expected, shape_err := json.parse(schema, .JSON, true)
    if shape_err != nil || !save_shape_matches(expected, actual) { return .Invalid }
    if json.unmarshal(data, out, .JSON) != nil { return .Invalid }
    return .OK
}

save_validate :: proc(g: ^Game) -> bool {
    if g.order_claim_day < 0 || g.order_claim_day > g.day { return false }
    if g.market_supply_day < 0 || g.market_supply_day > g.day { return false }
    if !playable_day(g.day) || g.level < 0 || g.level > 4 { return false }
    if g.coins < 0 || g.coins > 1_000_000_000 || g.slot < 0 || g.slot > 8 { return false }
    if !(g.clock >= 0 && g.clock <= DAY_LENGTH) { return false }
    if g.area != .Farm && g.area != .Town { return false }
    if !(g.player.x >= 0 && g.player.x <= WORLD_W && g.player.y >= 0 && g.player.y <= WORLD_H) {
        return false
    }
    for count in g.inv {
        if count < 0 || count > INV_LIMIT { return false }
    }
    for count in g.stash {
        if count < 0 || count > STASH_ITEM_LIMIT { return false }
    }
    if g.inv[.None] != 0 || g.stash[.None] != 0 { return false }
    open_plots := plot_capacity(g.level)
    for plot, index in g.plots {
        if plot.crop < .None || plot.crop > .Moon_Plum || !(plot.growth >= 0 && plot.growth <= 1) {
            return false
        }
        if plot.crop>=.Snow_Turnip && g.level<crop_unlock(plot.crop) {return false}
        if index >= open_plots && plot.crop != .None { return false }
        if plot.crop == .None && (plot.growth != 0 || plot.fertilized) { return false }
    }
    return save_validate_animals(g) && quest_validate(g)
}

save_validate_animals :: proc(g: ^Game) -> bool {
    counts: [Beast]int
    for animal in g.animals {
        if animal.kind < .None || animal.kind > .Bee || !(animal.progress >= 0 && animal.progress <= 1) {
            return false
        }
        if animal.kind == .None {
            if animal.feed != 0 || animal.progress != 0 { return false }
            continue
        }
        if beast_unlock(animal.kind) > g.level || !(animal.feed >= 0 && animal.feed <= beast_feed_seconds(animal.kind)) {
            return false
        }
        counts[animal.kind] += 1
        if counts[animal.kind] > beast_capacity(g.level) { return false }
    }
    return true
}


// Frozen V1 inventory keys and crop ordinal ceiling. A legacy read never writes.
Legacy_Item_V1 :: enum {None,Wheat_Seed,Berry_Seed,Melon_Seed,Pumpkin_Seed,Wheat,Berry,Melon,Pumpkin,Egg,Milk,Wool,Duck_Egg,Honey,Fertilizer,Bread,Cheese,Wool_Cake}
Legacy_Save_Data_V1 :: struct {
    day, level, coins, slot: int,
    clock: f32,
    player: [2]f32,
    area: Area,
    inv: [Legacy_Item_V1]int,
    plots: [36]Plot,
    animals: [20]Animal,
    quests: Quest_State,
}
Legacy_Save_Envelope_V1 :: struct {version:int, farm:Legacy_Save_Data_V1}
save_decode_v1 :: proc(data:[]byte,actual:json.Value,out:^Save_Envelope)->Save_Status {
    schema,err:=json.marshal(Legacy_Save_Envelope_V1{}, {spec=.JSON})
    if err!=nil {return .Invalid}
    expected,shape_err:=json.parse(schema,.JSON,true)
    if shape_err!=nil || !save_shape_matches(expected,actual) {return .Invalid}
    old:Legacy_Save_Envelope_V1
    if json.unmarshal(data,&old,.JSON)!=nil {return .Invalid}
    s:=&old.farm
    for p in s.plots {
        if p.crop<.None || p.crop>.Pumpkin {return .Invalid}
    }
    if !legacy_quest_items_fit(s.quests,.Wool_Cake) {return .Invalid}
    migrated:=Save_Envelope{version=SAVE_VERSION,farm=Save_Data{
        day=s.day,level=s.level,coins=s.coins,slot=s.slot,clock=s.clock,
        player=s.player,area=s.area,plots=s.plots,animals=s.animals,quests=s.quests,
    }}
    for n,i in s.inv {migrated.farm.inv[Item(i)]=n}
    out^=migrated
    return .OK
}



