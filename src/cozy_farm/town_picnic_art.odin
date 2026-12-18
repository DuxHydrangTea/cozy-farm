package cozy_farm_runtime

import rl "vendor:raylib"

TOWN_PICNIC_CLOSED :: rl.Rectangle{3,1,11,13}
@(private) town_picnic_atlas:Character_Atlas

town_picnic_assets_open :: proc()->bool {
    return character_atlas_open(&town_picnic_atlas,"assets/Outdoor decoration/Picnic_Basket.png",32,16)
}

town_picnic_assets_close :: proc() {character_atlas_close(&town_picnic_atlas)}

town_picnic_badge :: proc(r:rl.Rectangle,contrast:bool)->bool {
    // Title accessory only; no world prop, inventory icon or click target.
    return !contrast && character_atlas_draw(&town_picnic_atlas,TOWN_PICNIC_CLOSED,
        {r.x+r.width-86,r.y+52},2)
}

test_town_picnic_preview :: proc() {
    g:=new_game();g.area=.Town;g.clock=30;g.player=TOWN_BENCH_POINT
    snapshot:=g
    en,vi:=town_bench_clock_copy(&g)
    test_require(string(en)=="Clock: 06:52 to 07:18" && vi=="Giờ: 06:52 đến 07:18" &&
        vi_supported(vi) && vi_width(vi,15)<335 && g==snapshot,
        "bench time preview shows the same world clock as the HUD without advancing it")
    g.clock=DUSK
    en,vi=town_bench_clock_copy(&g)
    test_require(en==nil && vi=="","no clock is promised for a disabled wait")
    r:=town_bench_rect(960,600)
    test_require(TOWN_PICNIC_CLOSED=={3,1,11,13} &&
        r.x+r.width-86-11>r.x+354 &&
        r.x+r.width-86+11<read_panel_close_rect(r).x &&
        !rl.CheckCollisionRecs({r.x+r.width-97,r.y+26,22,26},town_bench_action_rect(r,true)),
        "the reviewed picnic icon remains in a separate, noninteractive header rail")
}
