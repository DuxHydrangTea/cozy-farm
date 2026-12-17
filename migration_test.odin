package cozy_farm
import "core:fmt"
import "core:strings"

MIGRATION_PATH :: "qa-migration-v1.json"
test_save_migration :: proc() {
    fixture,original_status:=save_read(MIGRATION_PATH)
    test_require(original_status==.OK,"read synthetic V1 migration fixture")
    defer delete(fixture)
    g:=new_game()
    test_require(load_game(&g,MIGRATION_PATH)==.OK,"V1 record migrates in memory")
    test_require(g.day==3 && g.clock==512 && g.coins==303 && g.inv[.Egg]==11,"older day, clock, coins and stock preserved")
    test_require(g.plots[0].crop==.Wheat && g.plots[0].growth>0 && g.animals[0].kind==.Chicken,"older plant progress and livestock preserved")
    test_require(g.inv[.Snow_Turnip_Seed]==0 && g.inv[.Sunflower]==0 && g.inv[.Moon_Plum]==0,"added V2 items start empty")
    loaded,st:=save_read(MIGRATION_PATH)
    test_require(st==.OK && string(loaded)==string(fixture),"reading V1 does not rewrite original bytes")
    delete(loaded)
    probe:=new_game()
    higher,owns_higher:=strings.replace_all(string(fixture),`"level": 2`,`"level": 4`)
    defer if owns_higher {delete(higher)}
    forged,owns_forged:=strings.replace_all(higher,`"crop": 1`,`"crop": 7`)
    defer if owns_forged {delete(forged)}
    test_require(owns_forged && save_apply(&probe,transmute([]byte)forged)==.Invalid,"V1 forbids a reserved V2 crop ordinal even on a level-4 farm")
    mixed,owns_mixed:=strings.replace_all(string(fixture),`"Wool_Cake": 0`,`"Wool_Cake": 0, "Moon_Plum": 4`)
    defer if owns_mixed {delete(mixed)}
    test_require(owns_mixed && save_apply(&probe,transmute([]byte)mixed)==.Invalid && probe.day==1,"V1 mixed inventory shape is rejected without changing game")
    g.level=4;g.inv[.Snow_Turnip_Seed]=3;g.inv[.Sunflower]=2;g.inv[.Moon_Plum]=1
    g.plots[35]={.Moon_Plum,0.8,true}
    test_require(save_game(&g,MIGRATION_PATH)==.OK,"deliberate save writes V2 rare seed and crop")
    prev,bst:=save_read(MIGRATION_PATH+".bak")
    test_require(bst==.OK && string(prev)==string(fixture),"backup keeps exact untouched V1 bytes")
    delete(prev)
    test_require(load_backup(&g,MIGRATION_PATH)==.OK && g.coins==303 && g.inv[.Moon_Plum]==0,"V1 backup remains readable")
    fmt.println("QA_TEST_PASS")
}
test_save_migration_read :: proc() {
    g:=new_game()
    test_require(load_game(&g,MIGRATION_PATH)==.OK,"fresh process loads upgraded V2")
    test_require(g.day==3 && g.coins==303 && g.level==4 && g.inv[.Egg]==11,"ordinary progress preserved through rewrite")
    test_require(g.inv[.Snow_Turnip_Seed]==3 && g.inv[.Sunflower]==2 && g.inv[.Moon_Plum]==1,"fresh process reads three rare inventory entries")
    test_require(g.plots[35].crop==.Moon_Plum && g.plots[35].fertilized && g.plots[35].growth==0.8,"rare crop stage and fertilizer restored")
    fmt.println("QA_TEST_PASS")
}


