package cozy_farm_runtime
import "core:fmt"

rare_trade_unlock :: proc(g:^Game) {
    test_require(!buy_seed(g,.Snow_Turnip_Seed),"new farm cannot buy rare winter crop")
    test_require(!buy_seed(g,.Sunflower_Seed),"new farm cannot buy rare summer crop")
    test_require(!buy_seed(g,.Moon_Plum_Seed),"new farm cannot buy rare autumn crop")
}
test_rare_harvest_on_unlocked_farm :: proc(g:^Game) {
    test_require(g.level==4,"rare seed playthrough runs after all normal upgrades")
    kinds:=[3]Crop{.Snow_Turnip,.Sunflower,.Moon_Plum}
    seasons:=[3]int{3,1,2}
    produce:=[3]Item{.Snow_Turnip,.Sunflower,.Moon_Plum}
    for crop,i in kinds {
        seed:=crop_seed(crop)
        for _ in 0..<29 {
            if season(g.day)==seasons[i] {break}
            advance_day(g)
        }
        if g.clock+125>DUSK {advance_day(g)}
        // If sleep crossed the season boundary, wait for the reopened season.
        for _ in 0..<29 {
            if season(g.day)==seasons[i] {break}
            advance_day(g)
        }
        test_require(plant_rare_and_sell(g,seed,produce[i],i),"buy, plant, harvest and sell level-unlocked rare seed")
    }
    fmt.println("NOTE rare trade completed across winter, summer and autumn")
}
plant_rare_and_sell :: proc(g:^Game,seed,produce:Item,i:int) -> bool {
    before:=g.coins
    count:=g.inv[produce]
    if !buy_seed(g,seed) {return false}
    farm_plot(g,i,seed)
    world_step(g,122)
    if g.plots[i].growth<1 {return false}
    farm_plot(g,i,.None)
    if g.inv[produce]!=count+1 || !sell(g,produce) {return false}
    return g.coins>before
}

