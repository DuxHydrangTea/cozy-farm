package cozy_farm_runtime

import "core:strings"

Bag_Search_List :: struct {
    items:[len(ITEM_NAMES)]Item,
    count:int,
}

// All tokens must occur in one localized name; no heap allocations per item.
bag_search_tokens_match :: proc(name,query:string)->bool {
    start:=0
    for i in 0..=len(query) {
        if i!=len(query) && query[i]!=' ' {continue}
        if i>start && !strings.contains(name,query[start:i]) {return false}
        start=i+1
    }
    return true
}
bag_search_rank :: proc(item:Item,needle:string)->int {
    if needle=="" {return 1}
    english:=bag_search_normalize(string(item_name(item)))
    vietnamese:=bag_search_normalize(chest_vi_item(item))
    en,vi:=bag_search_value(&english),bag_search_value(&vietnamese)
    if needle==en || needle==vi {return 0}
    if bag_search_tokens_match(en,needle) || bag_search_tokens_match(vi,needle) {return 1}
    return -1
}

// Exact names first; within each group preserve the stable inventory order.
bag_search_list :: proc(g:^Game,query:string)->Bag_Search_List {
    result,partial:Bag_Search_List
    if g==nil {return result}
    normalized:=bag_search_normalize(query)
    needle:=bag_search_value(&normalized)
    for item in Item {
        if item==.None || g.inv[item]<=0 {continue}
        rank:=bag_search_rank(item,needle)
        if rank<0 {continue}
        dst:=&partial
        if rank==0 {dst=&result}
        dst.items[dst.count]=item
        dst.count+=1
    }
    for item in partial.items[:partial.count] {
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
    test_require(english.count==2 && english.items[0]==.Wheat && english.items[1]==.Wheat_Seed &&
        vietnamese==english && no_accents==english && bag_search_list(&g,"Wheat")==english &&
        bag_search_list(&g,"lúa mì")==english,
        "Bag search matches English and accented or unaccented Vietnamese in either UI language")

    shuffled:=bag_search_list(&g,"seed wheat")
    reversed_vi:=bag_search_list(&g,"mì hạt")
    test_require(shuffled.count==1 && shuffled.items[0]==.Wheat_Seed &&
        reversed_vi==shuffled && bag_search_list(&g,"wheat cheese").count==0 &&
        bag_search_list(&g,"chEEse")==bag_search_list(&g,"phô mai"),
        "Finder ranks exact names first and matches reordered English or Vietnamese tokens within one good")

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
