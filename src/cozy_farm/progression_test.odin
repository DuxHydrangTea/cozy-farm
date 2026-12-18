package cozy_farm_runtime
import "core:fmt"

sim_wheat :: proc(g:^Game,keep:int) -> bool {
    count:=min(plot_capacity(g.level),g.inv[.Wheat_Seed]+g.coins/seed_price(.Wheat_Seed))
    if count<=0 {return false}
    if g.clock+86>DUSK {advance_day(g)}
    needed:=max(0,count-g.inv[.Wheat_Seed])
    if needed>0 && !buy_seed(g,.Wheat_Seed,needed) {return false}
    for i in 0..<count {farm_plot(g,i,.Wheat_Seed)}
    world_step(g,85)
    for i in 0..<count {
        if g.plots[i].growth<1 {return false}
        farm_plot(g,i,.None)
    }
    available:=max(0,g.inv[.Wheat]-keep)
    if available>0 {return sell(g,.Wheat,available)}
    return true
}
sim_fund :: proc(g:^Game,target:int,keep:=26) -> bool {
    for i in 0..<50 {
        if g.coins>=target+2*plot_capacity(g.level)*seed_price(.Wheat_Seed) && g.inv[.Wheat]>=keep {return true}
        slots:=plot_capacity(g.level)
        rest:=max(0,keep-g.inv[.Wheat])
        reserve_budget:=(max(2,(rest+slots-1)/slots+2))*slots*seed_price(.Wheat_Seed)
        reserve:=0 if g.coins<reserve_budget && g.inv[.Wheat]<keep else keep
        if !sim_wheat(g,reserve) {return false}
    }
    return false
}
sim_gather :: proc(g:^Game,beast:Beast,quantity:int) -> bool {
    goal:=g.inv[beast_product(beast)]+quantity
    for i in 0..<quantity {
        until:=beast_feed_seconds(beast)+1
        if g.clock+until>DUSK {advance_day(g)}
        farm_animals(g,beast)
        world_step(g,until)
        farm_animals(g,beast)
    }
    return g.inv[beast_product(beast)]==goal
}
test_full_progression :: proc() {
    g:=new_game()
    rare_trade_unlock(&g)
    first_quote:=animal_price(.Chicken)
    target_first:=first_quote+plot_capacity(g.level)*seed_price(.Wheat_Seed)
    buys:=0
    for g.coins<target_first && buys<12 {
        test_require(sim_wheat(&g,0),"starter harvest and sale")
        buys+=1
    }
    test_require(g.coins>=target_first && buys>=4 && buys<=8,"starter chicken remains reachable without quest or cash fixture")
    fmt.printf("NOTE first chicken after %d wheat harvests, excluding real walking\n",buys)
    test_require(buy_animal(&g,.Chicken),"buy starter chicken with earned coins")
    test_require(sim_fund(&g,scaled_trade_price(TRADE_UPGRADES[0].coins)),"earn first upgrade and stock feed")
    test_require(sim_gather(&g,.Chicken,6),"produce six eggs and fertilizer")
    test_require(upgrade(&g) && g.level==1,"unlock 12 plots and ducks with grown materials")
    test_require(sim_fund(&g,animal_price(.Duck)+scaled_trade_price(TRADE_UPGRADES[1].coins)),"fund duck and second upgrade")
    test_require(buy_animal(&g,.Duck) && sim_gather(&g,.Duck,2),"duck produces required eggs")
    test_require(craft(&g,.Bread,2),"combine wheat and chicken eggs into bread")
    test_require(upgrade(&g) && g.level==2,"deliver bread, duck eggs, fertilizer and coins")
    test_require(sim_fund(&g,animal_price(.Cow)+scaled_trade_price(TRADE_UPGRADES[2].coins)),"fund cow and third upgrade")
    test_require(buy_animal(&g,.Cow) && sim_gather(&g,.Cow,7),"cow produces milk")
    test_require(sim_gather(&g,.Chicken,6) && craft(&g,.Cheese,5),"turn milk and eggs into required cheese")
    test_require(upgrade(&g) && g.level==3,"open sheepfold with cheese, milk and fertilizer")
    test_require(sim_fund(&g,animal_price(.Sheep)+scaled_trade_price(TRADE_UPGRADES[3].coins)),"fund sheep and fourth upgrade")
    test_require(buy_animal(&g,.Sheep) && sim_gather(&g,.Sheep,3),"sheep produce required wool")
    test_require(craft(&g,.Bread,3),"prepare bread for final upgrade")
    test_require(upgrade(&g) && g.level==4 && plot_capacity(g.level)==36,"open all 36 plots and apiary")
    test_require(sim_fund(&g,animal_price(.Bee)),"fund apiary")
    test_require(buy_animal(&g,.Bee) && sim_gather(&g,.Bee,1) && sim_gather(&g,.Sheep,1),"generate honey and wool from grown feed")
    test_require(craft(&g,.Wool_Cake) && sell(&g,.Wool_Cake),"sell completed final product")
    test_rare_harvest_on_unlocked_farm(&g)
}




