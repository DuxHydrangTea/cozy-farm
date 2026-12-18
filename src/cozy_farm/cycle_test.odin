package cozy_farm_runtime
test_cycle_resources :: proc() {
    g:=new_game()
    test_require(add_animal(&g,.Chicken),"buyable starter livestock can be housed")
    for i in 0..<6 {farm_plot(&g,i,.Wheat_Seed)}
    t:=g.clock
    world_step(&g,83)
    test_require(g.plots[0].growth<1 && g.clock==t+83,"no premature crop harvest")
    world_step(&g,1)
    for i in 0..<6 {farm_plot(&g,i,.None)}
    test_require(g.inv[.Wheat]==6,"six plots produce six wheat")
    farm_animals(&g,.Chicken)
    test_require(g.inv[.Wheat]==5 && g.animals[0].feed>0,"feeding consumes grown wheat")
    world_step(&g,64)
    farm_animals(&g,.Chicken)
    test_require(g.inv[.Egg]==1 && g.inv[.Fertilizer]==1,"fed chicken produces egg and fertilizer")
    test_require(give(&g,.Wheat_Seed,2),"seed fixture")
    farm_plot(&g,0,.Wheat_Seed)
    farm_plot(&g,1,.Wheat_Seed)
    farm_plot(&g,1,.Fertilizer)
    world_step(&g,60)
    test_require(g.plots[0].growth<1 && g.plots[1].growth>=1,"fertilizer speeds crop maturation")
    test_require(g.inv[.Fertilizer]==0,"fertilizer is consumed once")
}


