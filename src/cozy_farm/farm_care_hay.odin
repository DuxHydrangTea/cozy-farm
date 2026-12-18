package cozy_farm_runtime

import "core:strings"
import rl "vendor:raylib"

CARE_HAY_SHEET :: "assets/Outdoor decoration/Hay_Bales.png"
CARE_HAY_FRAME :: rl.Rectangle{0,0,16,16}
CARE_HAY_LABEL_GAP :: i32(22)
CARE_HAY_LABEL_RAIL :: i32(735)
@(private) care_hay_atlas:Character_Atlas

farm_care_hay_assets_open :: proc()->bool {
    return character_atlas_open(&care_hay_atlas,CARE_HAY_SHEET,48,16)
}
farm_care_hay_assets_close :: proc() {
    character_atlas_close(&care_hay_atlas)
}

// A category pictogram only. Actual feed names, quantities and eligibility
// remain in the existing Care copy and feed model, never in the icon.
farm_care_hay_draw :: proc(pos:rl.Vector2,summary:Care_Summary,contrast:bool)->bool {
    if contrast || summary.capacity<=0 {return false}
    return character_atlas_draw(&care_hay_atlas,CARE_HAY_FRAME,pos,1,false,{0,0})
}

test_farm_care_hay :: proc() {
    g:=new_game();g.level=4
    g.inv[.Wheat]=3;g.inv[.Sunflower]=2;g.inv[.Melon]=4
    for b in Beast {
        if b==.None {continue}
        test_require(care_vi_text_fits(care_feed_line_vi(&g,b),15,CARE_HAY_LABEL_RAIL-CARE_HAY_LABEL_GAP),
            "Farm R5 Care feed line leaves room for the hay pictogram in Vietnamese")
    }
    chicken:=care_feed_stock(&g,.Chicken)
    duck:=care_feed_stock(&g,.Duck)
    test_require(chicken.total==5 && duck.total==9 && CARE_HAY_FRAME=={0,0,16,16} &&
        !farm_care_hay_draw({},care_summary(&g,.Chicken),false),
        "Farm R5 hay pictogram is not an item and the different species keep their existing feed options")
    g.inv[.Wheat]=0;g.inv[.Sunflower]=0;g.inv[.Melon]=0;g.stash[.Wheat]=22
    g.level=3
    keep:=g
    test_require(care_feed_stock(&g,.Duck).total==0 &&
        strings.contains(string(care_feed_line(&g,.Duck)),"chest does not count") &&
        !farm_care_hay_draw({},care_summary(&g,.Bee),false) &&
        !farm_care_hay_draw({},care_summary(&g,.Duck),true) && g==keep,
        "Farm R5 Care view keeps chest-only feed excluded and uses the unmodified label when locked or high contrast")
}
