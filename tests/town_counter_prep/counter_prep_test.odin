// Isolated read-only checks: odin test tests/town_counter_prep
package town_counter_prep_tests

import "core:testing"
import farm "../../src/cozy_farm"

@(test)
standard_seed_and_livestock_offers :: proc(t:^testing.T) {
    g:=farm.new_game();g.level=0;g.coins=1000
    p:=farm.town_counter_prep(&g,.Seeds)
    testing.expect(t,p.kind==.Seed && farm.seed_reason(&g,p.item,1)=="" &&
        p.price==farm.seed_price(p.item) && p.balance==g.coins-p.price)
    for item in farm.TRADE_SEEDS {
        if farm.seed_reason(&g,item,1)=="" {testing.expect(t,p.price<=farm.seed_price(item))}
    }
    g.inv[p.item]=farm.INV_LIMIT
    replacement:=farm.town_counter_prep(&g,.Seeds)
    testing.expect(t,replacement.kind==.None || replacement.item!=p.item)
    g.coins=0;testing.expect(t,farm.town_counter_prep(&g,.Seeds).kind==.None)
    g.coins=farm.animal_price(.Chicken)
    a:=farm.town_counter_prep(&g,.Animals)
    testing.expect(t,a.kind==.Animal && a.beast==.Chicken && a.balance==0)
    g.coins-=1;testing.expect(t,farm.town_counter_prep(&g,.Animals).kind==.None)
    g.coins=1000;g.level=1
    for _ in 0..<farm.beast_capacity(g.level) { _=farm.add_animal(&g,.Chicken) }
    testing.expect(t,farm.town_counter_prep(&g,.Animals).beast==.Duck)
}

@(test)
deed_only_counts_bag_for_purchase :: proc(t:^testing.T) {
    g:=farm.new_game();g.inv={};g.stash={};g.level=0;g.coins=0
    u:=farm.TRADE_UPGRADES[0];m:=u.materials[0]
    g.inv[m.item]=1;g.stash[m.item]=1
    p:=farm.town_counter_prep(&g,.Tools)
    testing.expect(t,p.kind==.Deed_Material && p.item==m.item && p.missing==m.count-1 && p.chest==1)
    g.stash[m.item]=farm.INV_LIMIT;p=farm.town_counter_prep(&g,.Tools)
    testing.expect(t,p.chest==p.missing)
    for material in u.materials {if material.item!=.None {g.inv[material.item]=material.count}}
    cost:=farm.scaled_trade_price(u.coins);g.coins=cost-1;p=farm.town_counter_prep(&g,.Tools)
    testing.expect(t,p.kind==.Deed_Coins && p.balance== -1 && p.price==cost)
    g.coins+=1;p=farm.town_counter_prep(&g,.Tools)
    testing.expect(t,p.kind==.Deed_Ready && p.balance==0)
    g.level=len(farm.TRADE_UPGRADES);testing.expect(t,farm.town_counter_prep(&g,.Tools).kind==.None)
}

@(test)
market_fit_order_reservation_and_ties :: proc(t:^testing.T) {
    g:=farm.new_game();g.day=farm.ORDER_OPEN_DAY;g.level=4;g.coins=0;g.inv={};g.stash={}
    o:=farm.order_offer(&g);g.inv[o.item]=o.amount;g.stash[o.item]=20
    testing.expect(t,farm.town_counter_prep(&g,.Market).kind==.Courier_Only)
    g.inv[o.item]+=1;p:=farm.town_counter_prep(&g,.Market)
    testing.expect(t,p.kind==.Sale && p.item==o.item && p.price==farm.sell_price(&g,o.item))
    g.inv[o.item]-=1;g.order_claim_day=g.day
    testing.expect(t,farm.town_counter_prep(&g,.Market).kind==.Sale)
    g.inv={};g.inv[.Honey]=1;g.inv[.Fertilizer]=1;quote:=farm.sell_price(&g,.Fertilizer)
    g.coins=farm.TRADE_COIN_LIMIT-quote
    p=farm.town_counter_prep(&g,.Market)
    testing.expect(t,p.kind==.Sale && p.item==.Fertilizer && p.balance==farm.TRADE_COIN_LIMIT)
    g.coins+=1;testing.expect(t,farm.town_counter_prep(&g,.Market).kind==.None)
    // Choose two items with the same real quote and check stable catalog ordering.
    g.coins=0
    matched:=false
    for day in 2..<30 {
        g.day=day;g.order_claim_day=day
        for first in farm.Item {
            q:=farm.sell_price(&g,first);if q<=0 {continue}
            for second in farm.Item {
                if second<=first || farm.sell_price(&g,second)!=q {continue}
                g.inv={};g.inv[first]=1;g.inv[second]=1
                testing.expect(t,farm.town_counter_prep(&g,.Market).item==first)
                matched=true;break
            }
            if matched {break}
        }
        if matched {break}
    }
    testing.expect(t,matched)
}

@(test)
special_cook_chest_pouch_and_locales :: proc(t:^testing.T) {
    g:=farm.new_game();g.level=0;g.day=2;g.coins=0;g.inv={};g.stash={}
    rec:=farm.TRADE_RECIPES[0];m:=rec.materials[0];g.stash[m.item]=1
    p:=farm.town_counter_prep(&g,.Recipes)
    testing.expect(t,p.kind==.Special_Material && p.item==m.item && p.missing==m.count && p.chest==1)
    for part in rec.materials {if part.item!=.None {g.inv[part.item]=part.count}}
    p=farm.town_counter_prep(&g,.Recipes)
    testing.expect(t,p.kind==.Special_Cook && p.item==rec.output && farm.recipe_reason(&g,rec,1)=="")
    q:=farm.special_quote(&g);g.coins=farm.TRADE_COIN_LIMIT-q+1;g.stash[rec.output]=1
    p=farm.town_counter_prep(&g,.Recipes);testing.expect(t,p.kind==.Special_In_Chest && p.missing==1)
    g.inv[rec.output]=1;g.coins-=1;p=farm.town_counter_prep(&g,.Recipes)
    testing.expect(t,p.kind==.Special_In_Bag && p.missing==0 && p.price==q)
    before:=g
    for kind in farm.Town_Counter_Prep_Kind {
        x:=farm.Town_Counter_Prep{kind=kind,item=.Sunflower_Crunch,beast=.Sheep,price=123,balance=999999999,chest=2,missing=3}
        en,ed:=farm.town_counter_prep_copy(x,false);vn,vd:=farm.town_counter_prep_copy(x,true)
        if kind==.None {testing.expect(t,en=="" && vn=="" && ed=="" && vd=="");continue}
        testing.expect(t,en!="" && ed!="" && vn!="" && vd!="" && en!=vn && ed!=vd)
        testing.expect(t,farm.vi_supported(vn) && farm.vi_supported(vd) &&
            farm.vi_width(vn,14)<=865 && farm.vi_width(vd,13)<=865)
    }
    for stop in farm.Town_Errand_Stop {_=farm.town_counter_prep(&g,stop)}
    testing.expect(t,g==before)
}
