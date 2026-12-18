package cozy_farm_runtime
import "core:fmt"

SOAK_FRAMES :: 300_000
SOAK_STEP :: f32(1.0/60.0)

soak_game :: proc() {
    g:=new_game()
    g.level=4
    g.coins=2000
    g.inv[.Wheat_Seed]=180
    g.inv[.Wheat]=90
    for i in 0..<20 {test_require(add_animal(&g,Beast(1+i%5)),"soak animals fit max farm")}
    for i in 0..<36 {farm_plot(&g,i,.Wheat_Seed)}
    for frame in 0..<SOAK_FRAMES {
        world_step(&g,SOAK_STEP)
        if g.clock>=DAY_LENGTH {advance_day(&g)}
        if frame%120==0 {soak_actions(&g,frame)}
        if frame%600==0 && !save_validate(&g) {
            fmt.printf("FAIL invalid simulated state at frame %d, day %d\n",frame,g.day)
            test_require(false,"soak invariants")
        }
    }
    test_require(g.day>=8 && season(g.day)==1,"soak crosses multiple days and a season boundary")
    test_require(beast_count(&g,.None)==0 && plot_capacity(g.level)==36,"soak stays at 36 plot and 20 animal capacity")
    test_require(save_validate(&g),"end-of-soak progress passes persistence validation")
    test_require(g.coins>2000,"soak economy produces market value")
    fmt.printf("NOTE simulated %d fixed 60 Hz frames (%.0f in-game seconds); no GPU or real save\n",SOAK_FRAMES,f64(SOAK_FRAMES)*f64(SOAK_STEP))
    fmt.println("QA_TEST_PASS")
}
soak_actions :: proc(g:^Game,frame:int) {
    if frame%600==0 {
        for i in 0..<len(g.plots) {
            if g.plots[i].growth>=1 {farm_plot(g,i,.None)}
            if g.plots[i].crop==.None {farm_plot(g,i,.Wheat_Seed)}
            if i%4==3 && g.inv[.Fertilizer]>0 {farm_plot(g,i,.Fertilizer)}
        }
        if g.inv[.Wheat_Seed]<45 { _=buy_seed(g,.Wheat_Seed,72) }
        if g.inv[.Wheat]>120 { _=sell(g,.Wheat,20) }
        if g.inv[.Egg]>26 { _=sell(g,.Egg,5) }
        if g.inv[.Wool]>20 { _=sell(g,.Wool,4) }
    }
    for i in 1..=int(Beast.Bee) {
        farm_animals(g,Beast(i),.None,true)
    }
}

