package cozy_farm_runtime

import "core:fmt"
import "core:strings"

Care_Favorite_Feed :: struct {
    item:Item,
    bag, chest, ripe:int,
}

care_favorite_feed :: proc(g:^Game,b:Beast)->(v:Care_Favorite_Feed) {
    if g==nil || !care_beast_valid(b) || g.level<beast_unlock(b) {return}
    item:=BEAST_RULES[b].food
    if !favorite_ration(b,item) {return}
    v.item,v.bag,v.chest=item,g.inv[item],g.stash[item]
    for p in g.plots[:plot_capacity(g.level)] {
        if p.crop!=.None && crop_produce(p.crop)==item && p.growth>=1 {v.ripe+=1}
    }
    return
}

care_favorite_feed_copy :: proc(v:Care_Favorite_Feed,vi:bool)->string {
    if v.item==.None {return ""}
    if vi {
        return fmt.tprintf("Chọn %s: giảm 15%% thời gian | túi %d | ruộng chín %d | rương %d",
            chest_vi_item(v.item),v.bag,v.ripe,v.chest)
    }
    return fmt.tprintf("Select %s for 15%% less work | bag %d | ripe plants %d | chest %d",
        item_name(v.item),v.bag,v.ripe,v.chest)
}

test_care_favorite_feed :: proc() {
    g:=new_game()
    g.inv[.Melon]=1
    test_require(care_favorite_feed(&g,.Duck).item==.None &&
        care_favorite_feed(&g,.Chicken).item==.None,
        "Farm R2 favorite source line ignores locked animals and universal wheat")
    g.level=1
    g.inv[.Melon]=0
    g.stash[.Melon]=2
    g.plots[1]={crop=.Melon,growth=1}
    g.plots[2]={crop=.Melon,growth=0.99}
    g.plots[13]={crop=.Melon,growth=1}
    initial:=g
    preview:=care_favorite_feed(&g,.Duck)
    vi:=care_favorite_feed_copy(preview,true)
    en:=care_favorite_feed_copy(preview,false)
    test_require(preview==Care_Favorite_Feed{item=.Melon,bag=0,chest=2,ripe=1} &&
        animal_food(&g,.Duck,.Melon)==.None && g==initial,
        "Farm R2 favorite source names ready field and chest supplies without making them edible in bag")
    test_require(strings.contains(en,"bag 0") && strings.contains(en,"ripe plants 1") &&
        strings.contains(vi,"rương 2") && care_vi_text_fits(vi,14,735),
        "Farm R2 favorite source line fits localized Care and keeps each source separate")
    g.inv[.Melon]=1
    g.plots[2].growth=1
    test_require(care_favorite_feed(&g,.Duck)=={item=.Melon,bag=1,chest=2,ripe=2} &&
        animal_food(&g,.Duck,.Melon)==.Melon,
        "Farm R2 adding bag stock exposes the real selected feed without changing its bonus")
}
