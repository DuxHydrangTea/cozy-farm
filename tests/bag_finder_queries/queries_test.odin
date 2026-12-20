package bag_finder_queries

import "core:testing"
import farm "../../src/cozy_farm"

check :: proc(t:^testing.T,g:^farm.Game,query:string,expected:[]farm.Item) {
    result:=farm.bag_search_list(g,query)
    testing.expect(t,result.count==len(expected),query)
    for item,i in expected {
        if i<result.count {testing.expect(t,result.items[i]==item,query)}
    }
}

@(test)
inventory_families_and_language :: proc(t:^testing.T) {
    g:=farm.Game{}
    for item in farm.Item {if item!=.None {g.inv[item]=3}}
    g.inv[.None]=12
    seeds:=[]farm.Item{.Wheat_Seed,.Berry_Seed,.Melon_Seed,.Pumpkin_Seed,.Snow_Turnip_Seed,.Sunflower_Seed,.Moon_Plum_Seed}
    crops:=[]farm.Item{.Wheat,.Berry,.Melon,.Pumpkin,.Snow_Turnip,.Sunflower,.Moon_Plum}
    animal:=[]farm.Item{.Egg,.Milk,.Wool,.Duck_Egg,.Honey}
    crafted:=[]farm.Item{.Bread,.Cheese,.Wool_Cake,.Berry_Tart,.Sunflower_Crunch,.Moon_Preserve}
    locales:=[2]bool{false,true}
    for vi in locales {
        g.vi_ui=vi
        check(t,&g,"seeds",seeds); check(t,&g,"hạt giống",seeds)
        check(t,&g,"crops",crops); check(t,&g,"nông sản",crops)
        check(t,&g,"animal",animal); check(t,&g,"chăn nuôi",animal)
        check(t,&g,"crafted",crafted); check(t,&g,"chế biến",crafted)
        check(t,&g,"supplies",{.Fertilizer}); check(t,&g,"vật tư",{.Fertilizer})
        check(t,&g,"sunflower hạt giống",{.Sunflower_Seed})
        check(t,&g,"hạt wheat",{.Wheat_Seed})
        check(t,&g,"wheat chăn nuôi",{})
        check(t,&g,"animal crops",{}); check(t,&g,"seeds seeds",seeds)
    }
}

@(test)
quantities_and_stock_scope :: proc(t:^testing.T) {
    g:=farm.Game{}
    g.inv[.Wheat_Seed]=8;g.inv[.Wheat]=3;g.inv[.Egg]=1;g.inv[.Berry]=2
    g.stash[.Cheese]=7
    before:=g
    check(t,&g,"min 3",{.Wheat_Seed,.Wheat});check(t,&g,"max 2",{.Berry,.Egg})
    check(t,&g,"max 8 min 3",{.Wheat_Seed,.Wheat})
    check(t,&g,"min 3 min 7 max 8",{.Wheat_Seed})
    check(t,&g,"tối đa 3 nông sản ít nhất 3",{.Wheat})
    check(t,&g,"crop min 2 max 3",{.Wheat,.Berry})
    check(t,&g,"max 0",{});check(t,&g,"max 10 cheese",{})
    check(t,&g,"min",{});check(t,&g,"max eggs",{});check(t,&g,"min 3 max 1",{})
    check(t,&g,"min 99999999999999999999999999",{})
    check(t,&g,"0",{});check(t,&g,"min 0003",{.Wheat_Seed,.Wheat})
    // A failed or contradictory filter never writes to the live inventory or currency.
    testing.expect(t,g.inv==before.inv && g.stash==before.stash && g.coins==before.coins)
}

@(test)
rank_and_legacy_search :: proc(t:^testing.T) {
    g:=farm.Game{}
    for item in farm.Item {if item!=.None {g.inv[item]=1}}
    check(t,&g,"wheat",{.Wheat,.Wheat_Seed})
    check(t,&g,"egg",{.Egg,.Duck_Egg})
    check(t,&g,"moon plum",{.Moon_Plum,.Moon_Plum_Seed})
    check(t,&g,"seed wheat",{.Wheat_Seed})
    check(t,&g,"urnip",{.Snow_Turnip_Seed,.Snow_Turnip})
    testing.expect(t,farm.bag_find_word_rank("moon plum","moon")==1)
    testing.expect(t,farm.bag_find_word_rank("moon plum","plu")==2)
    testing.expect(t,farm.bag_find_word_rank("moon plum","lum")==3)
    testing.expect(t,farm.bag_find_word_rank("moon plum","milk")==4)
}
