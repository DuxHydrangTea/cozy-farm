package cozy_farm_runtime

import "core:encoding/json"

// Frozen V2 inventory names and numeric crop/quest ceilings; V3 adds three goods.
// Read in memory only. The existing atomic rotation is what preserves raw old bytes.
Legacy_Item_V2 :: enum {
    None, Wheat_Seed, Berry_Seed, Melon_Seed, Pumpkin_Seed,
    Wheat, Berry, Melon, Pumpkin, Egg, Milk, Wool, Duck_Egg, Honey, Fertilizer,
    Bread, Cheese, Wool_Cake, Snow_Turnip_Seed, Sunflower_Seed, Moon_Plum_Seed,
    Snow_Turnip, Sunflower, Moon_Plum,
}
#assert(int(Item.Moon_Plum) == int(Legacy_Item_V2.Moon_Plum))
#assert(int(Item.Berry_Tart) == int(Legacy_Item_V2.Moon_Plum) + 1)

Legacy_Save_Data_V2 :: struct {
    day, level, coins, slot: int,
    clock: f32,
    player: [2]f32,
    area: Area,
    inv: [Legacy_Item_V2]int,
    plots: [36]Plot,
    animals: [20]Animal,
    quests: Quest_State,
}
Legacy_Save_Envelope_V2 :: struct { version: int, farm: Legacy_Save_Data_V2 }

legacy_quest_items_fit :: proc(q: Quest_State, ceiling: Item) -> bool {
    for board in q.records {
        for record in board {
            if record.item < .None || record.item > ceiling { return false }
        }
    }
    return true
}

save_decode_v2 :: proc(data: []byte, actual: json.Value, out: ^Save_Envelope) -> Save_Status {
    schema, err := json.marshal(Legacy_Save_Envelope_V2{}, {spec = .JSON})
    if err != nil { return .Invalid }
    expected, shape_err := json.parse(schema, .JSON, true)
    if shape_err != nil || !save_shape_matches(expected, actual) { return .Invalid }
    old: Legacy_Save_Envelope_V2
    if json.unmarshal(data, &old, .JSON) != nil { return .Invalid }
    s := &old.farm
    for p in s.plots {
        if p.crop < .None || p.crop > .Moon_Plum { return .Invalid }
    }
    if !legacy_quest_items_fit(s.quests, .Moon_Plum) { return .Invalid }
    migrated := Save_Envelope{version = SAVE_VERSION, farm = Save_Data{
        day = s.day, level = s.level, coins = s.coins, slot = s.slot, clock = s.clock,
        player = s.player, area = s.area, plots = s.plots, animals = s.animals, quests = s.quests,
    }}
    for n, i in s.inv { migrated.farm.inv[Item(i)] = n }
    out^ = migrated
    return .OK
}
