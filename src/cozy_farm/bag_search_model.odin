package cozy_farm_runtime

Bag_Search_List :: struct {
    items:[len(ITEM_NAMES)]Item,
    count:int,
}

// Exact names first, followed by whole-word, prefix and substring matches.
// Preserve inventory order within a band and never inspect chest stock.
bag_search_list :: proc(g:^Game,query:string)->(result:Bag_Search_List) {
    if g==nil {return}
    normalized:=bag_search_normalize(query)
    q:=bag_find_compile(bag_search_value(&normalized))
    if !q.valid {return}
    groups:[4]Bag_Search_List
    for item in Item {
        stock:=g.inv[item]
        if item==.None || stock<=0 || stock<q.least || stock>q.most {continue}
        rank:=bag_find_rank(item,&q)
        if rank<0 {continue}
        band:=&groups[rank]
        band.items[band.count]=item; band.count+=1
    }
    for &band in groups {
        result.count+=copy(result.items[result.count:],band.items[:band.count])
    }
    return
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
