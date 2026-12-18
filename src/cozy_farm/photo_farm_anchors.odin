package cozy_farm_runtime

import rl "vendor:raylib"

Photo_Anchor :: struct {
    target: rl.Vector2,
    label: cstring,
}

// Keep composition centered on open land, not the dormant ends of the grid.
// As plots open by rows, the final plot is not necessarily the farthest right.
photo_field_center :: proc(level: int) -> rl.Vector2 {
    low := plot_pos(0)
    high := low
    for i in 1..<plot_capacity(level) {
        p := plot_pos(i)
        low.x, low.y = min(low.x,p.x),min(low.y,p.y)
        high.x, high.y = max(high.x,p.x),max(high.y,p.y)
    }
    return (low+high)*0.5
}

photo_farm_anchors :: proc(g: ^Game) -> [4]Photo_Anchor {
    enclosure := Photo_Anchor{pen_pos(.Chicken),"Henhouse"}
    if g.level>=beast_unlock(.Duck) do enclosure={pen_pos(.Duck),"Duck pond"}
    return {
        {BED_POS,"Farmhouse"},
        {photo_field_center(g.level),"Crop field"},
        enclosure,
        {PROCESS_POS,"Workshop"},
    }
}

test_photo_farm_anchors :: proc() {
    g := new_game()
    g.player = {512,640}
    g.clock = 321
    a := photo_farm_anchors(&g)
    test_require(a[0].target==BED_POS && string(a[0].label)=="Farmhouse" &&
        a[3].target==PROCESS_POS && string(a[3].label)=="Workshop",
        "farm photo anchors match farmhouse and workshop landmarks")
    test_require(a[1].target==(plot_pos(0)+plot_pos(5))*0.5 &&
        a[2].target==pen_pos(.Chicken) && string(a[2].label)=="Henhouse",
        "farm photo starter field and pen only reflect unlocked land")
    g.level=1
    a=photo_farm_anchors(&g)
    first, right, bottom := plot_pos(0),plot_pos(8),plot_pos(11)
    test_require(a[1].target==rl.Vector2{(first.x+right.x)*0.5,(first.y+bottom.y)*0.5} &&
        a[2].target==pen_pos(.Duck) && string(a[2].label)=="Duck pond",
        "farm photo partial-row field uses true bounds and unlocked pond")
    g.level=4
    g.area=.Town
    a=photo_farm_anchors(&g)
    all_inside := true
    for anchor in a {
        if anchor.label==nil || anchor.target.x<0 || anchor.target.x>WORLD_W ||
           anchor.target.y<0 || anchor.target.y>WORLD_H {
            all_inside=false
        }
    }
    test_require(all_inside && a[1].target==(plot_pos(0)+plot_pos(35))*0.5 &&
        a[1].target!=a[0].target && a[2].target!=a[3].target,
        "farm photo full field stays centered with distinct in-world landmarks")
    test_require(g.player==rl.Vector2{512,640} && g.level==4 && g.area==.Town && g.clock==321,
        "farm photo anchor selection is read-only and never moves the player")
}

