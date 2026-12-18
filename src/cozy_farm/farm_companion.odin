package cozy_farm_runtime

FARM_COMPANION_START :: f32(0.10)

farm_cardinal_plots :: proc(index:int)->[5]int {
    c:=index%PLOT_COLUMNS
    return {index-PLOT_COLUMNS,index-1 if c>0 else -1,index,
        index+1 if c<PLOT_COLUMNS-1 else -1,index+PLOT_COLUMNS}
}

farm_companion_plant :: proc(g:^Game,index:int,crop:Crop)->Plot {
    p:=Plot{crop=crop}
    cap:=plot_capacity(g.level)
    if g.level<2 || crop==.None || crop==.Wheat || index<0 || index>=cap ||
        g.plots[index].crop!=.None || !can_plant_crop(crop,g.day,g.level) {return p}
    for i in farm_cardinal_plots(index) {
        if i==index || i<0 || i>=cap {continue}
        n:=g.plots[i]
        if n.crop!=.None && n.crop!=crop && n.growth<1 {
            p.growth=FARM_COMPANION_START
            break
        }
    }
    return p
}

test_farm_companion_plant :: proc() {
    g:=Game{day=1,level=2}
    g.inv[.Berry_Seed]=1
    g.plots[0]={crop=.Wheat,growth=0.4}
    v:=farm_plot_prompt(&g,1,.Berry_Seed)
    test_require(v.companion && v.eta==farm_work_eta(&g,crop_work_left(&g,{crop=.Berry,growth=FARM_COMPANION_START})) &&
        g.plots[1]==Plot{} && g.inv[.Berry_Seed]==1,
        "Farm R3 companion preview forecasts exact real head start without spending a seed")
    farm_plot(&g,1,.Berry_Seed)
    test_require(g.plots[1]==Plot{crop=.Berry,growth=FARM_COMPANION_START} && g.inv[.Berry_Seed]==0 &&
        g.plots[0].growth==0.4,"Farm R3 companion planting spends one seed and leaves its neighbor untouched")
    g.plots[0].growth=1
    test_require(farm_companion_plant(&g,9,.Berry).growth==0,"Farm R3 ripe neighbors do not grant a head start")
    g.plots[0].growth=0.6
    test_require(farm_companion_plant(&g,PLOT_COLUMNS-1,.Berry).growth==0 &&
        farm_companion_plant(&g,10,.Berry).growth==0 && farm_companion_plant(&g,9,.Wheat).growth==0,
        "Farm R3 companion never wraps rows, counts diagonals, or buffs staple wheat")
    g.plots[1]={}
    g.inv[.Berry_Seed]=2
    before:=g.plots
    farm_plot(&g,1,.Berry_Seed,true)
    test_require(g.plots==before && g.inv[.Berry_Seed]==2,"Farm R3 companion batch preflights all seeds")
    g.inv[.Berry_Seed]=3
    farm_plot(&g,1,.Berry_Seed,true)
    test_require(g.plots[1].growth==FARM_COMPANION_START && g.plots[2].growth==0 && g.plots[10].growth==0 &&
        g.inv[.Berry_Seed]==0,"Farm R3 batch rewards real companion plots, never new same-crop neighbors")
    g.level=1
    test_require(farm_companion_plant(&g,9,.Berry).growth==0,"Farm R3 level-one fields do not gain companion bonuses")
}
