package cozy_farm

import "core:strings"

Bag_Search_List :: struct {
    items:[len(ITEM_NAMES)]Item,
    count:int,
}

bag_search_item_matches :: proc(item:Item,needle:string)->bool {
    english:=bag_search_normalize(string(item_name(item)))
    if strings.contains(bag_search_value(&english),needle) {return true}
    vietnamese:=bag_search_normalize(chest_vi_item(item))
    return strings.contains(bag_search_value(&vietnamese),needle)
}

// A search narrows the current bag; the Chest, equipped slot, and UI language
// are never inputs to membership. Enum order is the same on every refresh.
bag_search_list :: proc(g:^Game,query:string)->Bag_Search_List {
    result:Bag_Search_List
    if g==nil {return result}
    normalized:=bag_search_normalize(query)
    needle:=bag_search_value(&normalized)
    for item in Item {
        if item==.None || g.inv[item]<=0 {continue}
        if len(needle)>0 && !bag_search_item_matches(item,needle) {continue}
        result.items[result.count]=item
        result.count+=1
    }
    return result
}

test_bag_search_model :: proc() {
    g:=new_game()
    g.inv[.Wheat]=4
    g.inv[.Berry]=2
    g.inv[.Cheese]=2
    g.inv[.Moon_Preserve]=1
    g.stash[.Egg]=8
    g.slot=3
    g.inv[.None]=1
    before:=g
    all:=bag_search_list(&g,"")
    test_require(all.count==5 && all.items[0]==.Wheat_Seed && all.items[1]==.Wheat &&
        all.items[2]==.Berry && all.items[3]==.Cheese && all.items[4]==.Moon_Preserve &&
        bag_search_list(&g,"   ")==all,
        "Bag search empty and whitespace list all stocked bag goods in stable item order, never Hands")

    english:=bag_search_list(&g,"WhEaT")
    vietnamese:=bag_search_list(&g,"LÚA MÌ")
    no_accents:=bag_search_list(&g,"lua mi")
    g.vi_ui=true
    test_require(english.count==2 && english.items[0]==.Wheat_Seed && english.items[1]==.Wheat &&
        vietnamese==english && no_accents==english && bag_search_list(&g,"Wheat")==english &&
        bag_search_list(&g,"lúa mì")==english,
        "Bag search matches English and accented or unaccented Vietnamese in either UI language")

    preserve:=bag_search_list(&g,"mứt mận")
    test_require(preserve.count==1 && preserve.items[0]==.Moon_Preserve &&
        bag_search_list(&g,"preserve")==preserve && bag_search_list(&g,"none").count==0 &&
        bag_search_list(&g,"egg").count==0 && bag_search_list(&g,"trứng gà").count==0 &&
        bag_search_list(nil,"").count==0,
        "Bag search supports partial terms, but unowned, unmatched, and chest-only goods remain hidden")

    test_require(g.inv==before.inv && g.stash==before.stash && g.slot==before.slot &&
        g.tool_pin==before.tool_pin && g.bar_layout==before.bar_layout && g.coins==before.coins &&
        g.day==before.day && g.save_token==before.save_token,
        "Bag search never equips, transfers, spends, or saves goods")
}
