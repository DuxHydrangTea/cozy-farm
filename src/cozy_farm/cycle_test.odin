package cozy_farm_runtime
test_cycle_resources :: proc() {
    test_farm_berry_regrowth()
    test_farm_wheat_seed_bonus()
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


test_farm_berry_regrowth :: proc() {
    g:=Game{day=1}
    g.plots[0]={crop=.Berry,growth=1,fertilized=true}
    test_require(farm_plot_prompt(&g,0,.None).regrows,"ripened fertilized spring berry previews regrowth")
    g.inv[.Berry]=INV_LIMIT
    before:=g.plots
    farm_plot(&g,0,.None)
    test_require(g.plots==before && g.inv[.Berry]==INV_LIMIT,"full berry stack leaves ripe bush untouched")
    g.inv[.Berry]=INV_LIMIT-1
    farm_plot(&g,0,.None)
    test_require(g.inv[.Berry]==INV_LIMIT && g.plots[0]==Plot{crop=.Berry,growth=BERRY_REGROWTH_START},
        "harvest awards exactly one berry and leaves an unfertilized bush at 35 percent")
    g.inv[.Berry]=0
    update_farm(&g,102)
    farm_plot(&g,0,.None)
    test_require(g.plots[0]==Plot{} && g.inv[.Berry]==1,"regrown berry without new fertilizer clears after picking")
    g.day=8
    g.plots[0]={crop=.Berry,growth=1,fertilized=true}
    farm_plot(&g,0,.None)
    test_require(g.plots[0]==Plot{} && g.inv[.Berry]==2,"out-of-season fertilized berry still clears")
    g.day=1
    g.plots[0]={crop=.Berry,growth=1,fertilized=true}
    g.plots[1]={crop=.Wheat,growth=1,fertilized=true}
    g.inv[.Wheat]=INV_LIMIT
    before=g.plots
    farm_plot(&g,0,.None,true)
    test_require(g.plots==before && g.inv[.Berry]==2,"blocked mixed harvest leaves the entire batch untouched")
    g.inv[.Wheat]=0
    farm_plot(&g,0,.None,true)
    test_require(g.plots[0]==Plot{crop=.Berry,growth=BERRY_REGROWTH_START} && g.plots[1]==Plot{} &&
        g.inv[.Berry]==3 && g.inv[.Wheat]==1,"mixed harvest grants each item and regrows only the fertilized spring berry")
}
test_farm_wheat_seed_bonus :: proc() {
    g:=Game{day=2}
    g.plots[0]={crop=.Wheat,growth=1,fertilized=true}
    test_require(!farm_plot_prompt(&g,0,.None).save_seed,"Farm R2 seed saving starts at farm level one")
    farm_plot(&g,0,.None)
    test_require(g.inv[.Wheat]==1 && g.inv[.Wheat_Seed]==0,"Farm R2 starter wheat behavior is unchanged")
    g.level=1
    g.plots[0]={crop=.Wheat,growth=1,fertilized=true}
    g.inv[.Wheat]=INV_LIMIT
    farm_plot(&g,0,.None)
    test_require(g.plots[0].crop==.Wheat && g.inv[.Wheat_Seed]==0,"Farm R2 a full produce stack gives nothing and keeps crop")
    g.inv[.Wheat]-=1
    test_require(farm_plot_prompt(&g,0,.None).save_seed,"Farm R2 single preview agrees with available bonus")
    farm_plot(&g,0,.None)
    test_require(g.inv[.Wheat]==INV_LIMIT && g.inv[.Wheat_Seed]==1 && g.plots[0]==Plot{},
        "Farm R2 harvest saves exactly one seed")
    g.inv[.Wheat]=0
    g.inv[.Wheat_Seed]=INV_LIMIT-1
    g.plots[0]={crop=.Wheat,growth=1,fertilized=true}
    g.plots[1]=g.plots[0]
    g.plots[2]={crop=.Wheat,growth=1}
    g.plots[10]={crop=.Berry,growth=1,fertilized=true}
    _,targets,n:=farm_batch_targets(&g,1,.None)
    test_require(n==4 && farm_batch_seed_bonus(&g,targets[:n])==1,
        "Farm R2 batch preflight counts bonus only up to seed capacity")
    farm_plot(&g,1,.None,true)
    test_require(g.inv[.Wheat]==3 && g.inv[.Wheat_Seed]==INV_LIMIT && g.inv[.Berry]==1 &&
        g.plots[10]==Plot{crop=.Berry,growth=BERRY_REGROWTH_START},
        "Farm R2 bag seed limits do not block wheat or nearby berry regrowth")
    g.plots[0]={crop=.Wheat,growth=1,fertilized=true}
    farm_plot(&g,0,.None)
    test_require(g.inv[.Wheat]==4 && g.inv[.Wheat_Seed]==INV_LIMIT && g.plots[0]==Plot{},
        "Farm R2 full seed stack never blocks single harvest")
}
