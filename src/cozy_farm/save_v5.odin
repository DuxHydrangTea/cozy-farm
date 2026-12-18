package cozy_farm_runtime

import "core:encoding/json"

// The frozen V5 field set includes a chest; it predates the Market supply stamp.
Legacy_Save_Data_V5 :: struct {
    order_claim_day: int,
    day, level, coins, slot: int,
    clock: f32,
    player: [2]f32,
    area: Area,
    inv, stash: [Legacy_Item_V3]int,
    plots: [36]Plot,
    animals: [20]Animal,
    quests: Quest_State,
}
Legacy_Save_Envelope_V5 :: struct {version:int,farm:Legacy_Save_Data_V5}

save_decode_v5 :: proc(data:[]byte,actual:json.Value,out:^Save_Envelope)->Save_Status {
    schema,err:=json.marshal(Legacy_Save_Envelope_V5{}, {spec=.JSON})
    if err!=nil {return .Invalid}
    expected,shape_err:=json.parse(schema,.JSON,true)
    if shape_err!=nil || !save_shape_matches(expected,actual) {return .Invalid}
    old:Legacy_Save_Envelope_V5
    if json.unmarshal(data,&old,.JSON)!=nil {return .Invalid}
    s:=&old.farm
    for p in s.plots {if p.crop<.None || p.crop>.Moon_Plum {return .Invalid}}
    if !legacy_quest_items_fit(s.quests,.Moon_Preserve) {return .Invalid}
    migrated:=Save_Envelope{version=SAVE_VERSION,farm=Save_Data{
        order_claim_day=s.order_claim_day,market_supply_day=0,
        day=s.day,level=s.level,coins=s.coins,slot=s.slot,clock=s.clock,
        player=s.player,area=s.area,plots=s.plots,animals=s.animals,quests=s.quests,
    }}
    for n,i in s.inv {migrated.farm.inv[Item(i)]=n}
    for n,i in s.stash {migrated.farm.stash[Item(i)]=n}
    out^=migrated
    return .OK
}
