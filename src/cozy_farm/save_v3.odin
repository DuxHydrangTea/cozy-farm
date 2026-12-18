package cozy_farm_runtime

import "core:encoding/json"

// Exact V3 envelope: the three cooked goods exist, but no town-order claim is recorded.
Legacy_Item_V3 :: enum {
    None, Wheat_Seed, Berry_Seed, Melon_Seed, Pumpkin_Seed,
    Wheat, Berry, Melon, Pumpkin, Egg, Milk, Wool, Duck_Egg, Honey, Fertilizer,
    Bread, Cheese, Wool_Cake, Snow_Turnip_Seed, Sunflower_Seed, Moon_Plum_Seed,
    Snow_Turnip, Sunflower, Moon_Plum, Berry_Tart, Sunflower_Crunch, Moon_Preserve,
}
#assert(int(Item.Moon_Preserve) == int(Legacy_Item_V3.Moon_Preserve))

Legacy_Save_Data_V3 :: struct {
    day, level, coins, slot: int,
    clock: f32,
    player: [2]f32,
    area: Area,
    inv: [Legacy_Item_V3]int,
    plots: [36]Plot,
    animals: [20]Animal,
    quests: Quest_State,
}
Legacy_Save_Envelope_V3 :: struct { version: int, farm: Legacy_Save_Data_V3 }

save_decode_v3 :: proc(data: []byte, actual: json.Value, out: ^Save_Envelope) -> Save_Status {
    schema, err := json.marshal(Legacy_Save_Envelope_V3{}, {spec = .JSON})
    if err != nil { return .Invalid }
    expected, shape_err := json.parse(schema, .JSON, true)
    if shape_err != nil || !save_shape_matches(expected, actual) { return .Invalid }
    old: Legacy_Save_Envelope_V3
    if json.unmarshal(data, &old, .JSON) != nil { return .Invalid }
    s := &old.farm
    for p in s.plots {
        if p.crop < .None || p.crop > .Moon_Plum { return .Invalid }
    }
    if !legacy_quest_items_fit(s.quests, .Moon_Preserve) { return .Invalid }
    migrated := Save_Envelope{version = SAVE_VERSION, farm = Save_Data{
        day = s.day, level = s.level, coins = s.coins, slot = s.slot, clock = s.clock,
        player = s.player, area = s.area, plots = s.plots, animals = s.animals, quests = s.quests,
        order_claim_day = 0,
    }}
    for n, i in s.inv { migrated.farm.inv[Item(i)] = n }
    out^ = migrated
    return .OK
}
