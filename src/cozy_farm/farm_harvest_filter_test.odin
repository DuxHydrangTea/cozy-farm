package cozy_farm_runtime

import "core:strings"

test_farm_harvest_filter :: proc() {
    g:=Game{day=1,level=1,tool_pin=.Wheat_Seed}
    g.inv[.Wheat_Seed]=5
    g.plots[0]={crop=.Berry,growth=1,fertilized=true}
    g.plots[1]={crop=.Wheat,growth=1,fertilized=true}
    g.plots[2]={crop=.Wheat,growth=1}
    g.plots[10]=g.plots[0]
    _,all,all_count:=farm_batch_targets(&g,1,.None)
    _,different,different_count:=farm_batch_targets(&g,1,.Berry_Seed)
    view:=farm_batch_footprint(&g,{.Plot,1},true,false)
    test_require(all_count==4 && different_count==all_count && all==different &&
        view.count==2 && view.tiles[0]==1 && view.tiles[1]==2 &&
        strings.contains(string(farm_batch_preview(&g,1,.Wheat_Seed)),"Wheat x2"),
        "Farm R3 selected variety is the exact overlay; hands or mismatching seeds preserve mixed harvest")
    g.inv[.Wheat]=INV_LIMIT-1
    before:=g.plots
    farm_plot(&g,1,.Wheat_Seed,true)
    test_require(g.plots==before && g.inv[.Wheat_Seed]==5,"Farm R3 selective harvest remains atomic at produce cap")
    g.inv[.Wheat]=0
    farm_plot(&g,1,.Wheat_Seed,true)
    test_require(g.inv[.Wheat]==2 && g.inv[.Wheat_Seed]==6 && g.inv[.Berry]==0 &&
        g.plots[1]==Plot{} && g.plots[0]==before[0] && g.plots[10]==before[10],
        "Farm R3 matching harvest does not spend seed, still returns bonus, and keeps other varieties growing")
    farm_plot(&g,0,.Wheat_Seed)
    test_require(g.inv[.Berry]==1 && g.plots[0]==Plot{crop=.Berry,growth=BERRY_REGROWTH_START},
        "Farm R3 ordinary E keeps original harvest and regrowth even if holding other seeds")
}
