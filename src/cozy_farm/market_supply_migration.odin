package cozy_farm_runtime

import "core:encoding/json"
import "core:fmt"
import "core:os"
import "core:strings"

MARKET_SUPPLY_QA_PATH :: "qa-v6-supply-migrated.json"
MARKET_SUPPLY_QA_FUTURE :: "qa-v7-supply-protected.json"

market_supply_legacy_v5_fixture :: proc()->Legacy_Save_Envelope_V5 {
    old:=Legacy_Save_Envelope_V5{version=5,farm={
        order_claim_day=4,day=5,level=4,coins=440,slot=3,clock=234,
        player={STALL_POS[3].x,STALL_POS[3].y+62},area=.Town,
    }}
    old.farm.inv[.Bread]=6
    old.farm.stash[.Honey]=9
    old.farm.plots[0]={crop=.Wheat,growth=0.35}
    for beast,i in MARKET_SUPPLY_CYCLE {old.farm.animals[i]={kind=beast}}
    return old
}

test_market_supply_save_write :: proc() {
    missing,miss:=save_read(MARKET_SUPPLY_QA_PATH);defer delete(missing)
    test_require(miss==.Missing,"V6 supply write fixture starts in an empty isolated directory")
    legacy,err:=json.marshal(market_supply_legacy_v5_fixture(),{spec=.JSON,pretty=true,use_spaces=true,spaces=2})
    defer delete(legacy)
    test_require(err==nil && os.write_entire_file(MARKET_SUPPLY_QA_PATH,legacy)==nil,
        "wrote a true frozen V5 specimen with nonempty independent pockets, Courier claim and livestock")
    game:=new_game()
    stamp:Progress_Stamp
    test_require(load_progress_guarded(&game,MARKET_SUPPLY_QA_PATH,&stamp)==.OK &&
        game.market_supply_day==0 && game.order_claim_day==4 && game.inv[.Bread]==6 &&
        game.stash[.Honey]==9 && game.slot==3 && game.coins==440 && game.plots[0].growth==0.35 &&
        game.animals[4].kind==.Bee && game.clock==234,
        "V5 initializes only the new stamp and keeps independent chest, Courier, progression and animals")
    test_require(stamp==progress_stamp(legacy) && read_same_save_health(MARKET_SUPPLY_QA_PATH,legacy) &&
        inspect_save_entry(MARKET_SUPPLY_QA_PATH).health==.Valid_V5,"V5 pre-purchase inspection and opening preserve bytes")
    game.panel=.Market
    offer:=market_supply_offer(&game)
    test_require(offer.item==.Honey && market_supply_buy(&game) && game.market_supply_day==5 &&
        save_progress_guarded(&game,MARKET_SUPPLY_QA_PATH,&stamp)==.OK,"a legitimate supply purchase writes the V6 stamp")
    test_require(inspect_save_entry(MARKET_SUPPLY_QA_PATH).health==.Valid_V6 &&
        read_same_save_health(MARKET_SUPPLY_QA_PATH+".bak",legacy),"V6 save keeps the exact V5 backup and identifies the correct version")
    actual,status:=save_read(MARKET_SUPPLY_QA_PATH)
    defer delete(actual)
    later,made:=strings.replace_all(string(actual), "\"version\": 6", "\"version\": 7")
    defer if made {delete(later)}
    test_require(status==.OK && made && os.write_entire_file(MARKET_SUPPLY_QA_FUTURE,later)==nil,
        "built a future-version specimen without touching current or old stores")
    fmt.println("QA_TEST_PASS")
}

test_market_supply_save_read :: proc() {
    game:=new_game()
    stamp:Progress_Stamp
    test_require(load_progress_guarded(&game,MARKET_SUPPLY_QA_PATH,&stamp)==.OK &&
        game.market_supply_day==5 && game.inv[.Honey]==1 && game.inv[.Bread]==6 &&
        game.stash[.Honey]==9 && game.order_claim_day==4 && game.coins==440-(market_quote(.Honey,5)*5+3)/4,
        "fresh process reopens the actual V6 debit, goods and daily stamp")
    actual,status:=save_read(MARKET_SUPPLY_QA_PATH)
    defer delete(actual)
    game.panel=.Market
    before:=game
    test_require(market_supply_offer(&game).reason==MARKET_SUPPLY_SOLD && !market_supply_buy(&game) &&
        game==before && status==.OK && stamp==progress_stamp(actual),
        "fresh process cannot buy a second supply item on the same date")
    advance_day(&game)
    test_require(market_supply_buy(&game) && game.market_supply_day==game.day && game.inv[.Egg]==1 &&
        read_same_save_health(MARKET_SUPPLY_QA_PATH,actual),"a new day reopens the rotation without an implicit save")
    older:=new_game()
    test_require(load_backup(&older,MARKET_SUPPLY_QA_PATH)==.OK && older.market_supply_day==0 &&
        older.stash[.Honey]==9 && older.coins==440,"fresh process reads the older backup as V5 with zero supply stamp")
    payload,read:=save_read(MARKET_SUPPLY_QA_FUTURE)
    defer delete(payload)
    locked:=new_game()
    denied:Progress_Stamp
    healthy_backup:=inspect_save_entry(MARKET_SUPPLY_QA_PATH)
    future:=inspect_save_entry(MARKET_SUPPLY_QA_FUTURE)
    summary:=combine_save_health(future,healthy_backup,denied)
    test_require(read==.OK && load_progress_guarded(&locked,MARKET_SUPPLY_QA_FUTURE,&denied)==.Unsupported_Version &&
        !denied.known && save_progress_guarded(&locked,MARKET_SUPPLY_QA_FUTURE,&denied)==.Protected &&
        future.health==.Unsupported && !summary.can_restore && read_same_save_health(MARKET_SUPPLY_QA_FUTURE,payload),
        "fresh process protects V7 original bytes and never offers overwrite or restoration over the newer save")
    bad,made:=strings.replace_all(string(actual),"\"market_supply_day\": 5","\"market_supply_day\": 6")
    defer if made {delete(bad)}
    locked_before:=locked
    test_require(made && save_apply(&locked,transmute([]byte)bad)==.Invalid && locked==locked_before,
        "V6 rejects its own invalid future date atomically instead of migrating it")
    fmt.println("QA_TEST_PASS")
}
