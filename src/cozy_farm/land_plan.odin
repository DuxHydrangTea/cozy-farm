package cozy_farm_runtime

import "core:math"

Land_Plan_Need :: struct {item:Item,required,bag,chest,seek,held,keep_gap:int}
Land_Plan_Goal :: enum {
    None, Make_Room, Buy_Bees, Bee_Pen_Full, Save_Bee_Coins, Find_Bee_Feed, Feed_Bees,
    Await_Honey, Free_Fertilizer_Space, Collect_Honey, Fetch_Honey, Gather_Wool, Harvest_Wheat, Craft_Cake, Sell_Cake,
    Fetch_Cake, Fetch_Wool, Buy_Sheep, Sheep_Pen_Full, Save_Sheep_Coins, Find_Sheep_Feed, Feed_Sheep,
    Await_Wool, Free_Wool_Fertilizer, Fetch_Wheat,
}
Land_Plan_View :: struct {
    valid,achieved,next:bool,
    target,coin_cost,coin_gap,plots_now,plots_target,animals_now,animals_target:int,
    wheat_now,wheat_target:int,
    pens_now,pens_target:[Beast]int,
    direct:[Item]int,
    raw:[Item]int,
    needs:[3]Land_Plan_Need,
    disposition:Disposition_Preview,
    goal:Land_Plan_Goal,
}

land_plan_wheat_seconds :: proc(level:int)->int {
    snapshot:=Game{level=level}
    return int(math.ceil(crop_work_left(&snapshot,{crop=.Wheat})))
}

land_plan_animals :: proc(level:int,slots:int)->(by_kind:[Beast]int,total:int) {
    for beast in Beast {
        if beast==.None || beast_unlock(beast)>level {continue}
        by_kind[beast]=min(beast_capacity(level),slots)
        total+=by_kind[beast]
    }
    total=min(slots,total)
    return
}

// This is a planning simulation. The recipe graph is acyclic today. The depth
// guard safely treats unknown/cyclic ingredients as things still to source.
land_plan_ingredients :: proc(item:Item,quantity:int,stock,raw:^[Item]int,depth:=0) {
    need:=max(0,quantity)
    used:=min(need,max(0,stock[item]))
    need-=used;stock[item]-=used
    if need<=0 {return}
    if depth<len(TRADE_RECIPES) {
        for recipe in TRADE_RECIPES {
            if recipe.output!=item {continue}
            for material in recipe.materials {
                if material.item!=.None {land_plan_ingredients(material.item,material.count*need,stock,raw,depth+1)}
            }
            return
        }
    }
    raw[item]+=need
}

land_plan_end_goal :: proc(g:^Game)->Land_Plan_Goal {
    if g.inv[.Wool_Cake]>0 {
        return .Sell_Cake if trade_sale_reason(g,.Wool_Cake,1,sell_price(g,.Wool_Cake))=="" else .Make_Room
    }
    if g.stash[.Wool_Cake]>0 {return .Fetch_Cake}
    if g.inv[.Honey]==0 {
        if g.stash[.Honey]>0 {return .Fetch_Honey}
        ready,hungry,busy:=animal_activity(g,.Bee)
        if ready!=nil {
            return .Free_Fertilizer_Space if g.inv[.Fertilizer]>=INV_LIMIT else .Collect_Honey
        }
        if hungry!=nil && animal_food(g,.Bee,.None)!=.None {return .Feed_Bees}
        if busy {return .Await_Honey}
        if hungry!=nil {return .Find_Bee_Feed}
        // This branch only runs after all deeds are owned; the only remaining
        // purchase blockers are the shared animal cap and the listed price.
        if !animal_can_add(g,.Bee) {return .Bee_Pen_Full}
        if animal_reason(g,.Bee)!="" {return .Save_Bee_Coins}
        return .Buy_Bees
    }
    if g.inv[.Wool]==0 {
        if g.stash[.Wool]>0 {return .Fetch_Wool}
        ready,hungry,busy:=animal_activity(g,.Sheep)
        if ready!=nil {
            return .Free_Wool_Fertilizer if g.inv[.Fertilizer]>=INV_LIMIT else .Gather_Wool
        }
        if hungry!=nil && animal_food(g,.Sheep,.None)!=.None {return .Feed_Sheep}
        if busy {return .Await_Wool}
        if hungry!=nil {return .Find_Sheep_Feed}
        if !animal_can_add(g,.Sheep) {return .Sheep_Pen_Full}
        if animal_reason(g,.Sheep)!="" {return .Save_Sheep_Coins}
        return .Buy_Sheep
    }
    if g.inv[.Wheat]<2 {
        if g.stash[.Wheat]>=2-g.inv[.Wheat] {return .Fetch_Wheat}
        return .Harvest_Wheat
    }
    return .Craft_Cake
}

land_plan_view :: proc(g:^Game,target:int)->(v:Land_Plan_View) {
    if g==nil || g.level<0 || g.level>len(TRADE_UPGRADES) || target<1 || target>len(TRADE_UPGRADES) {return}
    v.valid=true;v.target=target;v.achieved=target<=g.level;v.next=target==g.level+1
    v.plots_now=plot_capacity(g.level);v.plots_target=plot_capacity(target)
    v.wheat_now=land_plan_wheat_seconds(g.level);v.wheat_target=land_plan_wheat_seconds(target)
    v.pens_now,v.animals_now=land_plan_animals(g.level,len(g.animals))
    v.pens_target,v.animals_target=land_plan_animals(target,len(g.animals))

    for index in g.level..<max(g.level,target) {
        u:=TRADE_UPGRADES[index]
        v.coin_cost+=scaled_trade_price(u.coins)
        for material in u.materials {
            if material.item!=.None {v.direct[material.item]+=material.count}
        }
    }
    v.coin_gap=max(0,v.coin_cost-g.coins)
    stock:=g.inv
    // Reserve all direct requirements first; a crafted material may also be a
    // direct input to another level. Only the remainder can feed new recipes.
    craft_short:[Item]int
    for item in Item {
        used:=min(max(0,stock[item]),v.direct[item])
        stock[item]-=used
        craft_short[item]=v.direct[item]-used
    }
    for item in Item {
        if craft_short[item]>0 {land_plan_ingredients(item,craft_short[item],&stock,&v.raw)}
    }
    selected:=TRADE_UPGRADES[target-1]
    due:=quest_due_reserve(g)
    held:=quest_hold_due_stock(g,&due)
    courier:=order_offer(g)
    if courier.status==.Ready {
        held[courier.item]+=min(courier.amount,max(0,g.inv[courier.item]-held[courier.item]))
    }
    for material,i in selected.materials {
        item:=material.item
        if item==.None {continue}
        owned:=max(0,g.inv[item]);bag_gap:=max(0,material.count-owned)
        chest:=min(max(0,g.stash[item]),bag_gap)
        protected:=held[item] if v.next else 0
        v.needs[i]={item,material.count,owned,chest,bag_gap-chest,protected,max(0,material.count-max(0,owned-protected))}
    }
    if v.next {
        snapshot:=g^
        snapshot.panel=.Tools
        v.disposition=trade_disposition_preview(&snapshot,{count=1})
    }
    if g.level==len(TRADE_UPGRADES) {v.goal=land_plan_end_goal(g)}
    return
}

test_land_plan :: proc() {
    g:=new_game()
    orig:=g
    p:=land_plan_view(&g,4)
    test_require(p.coin_cost==scaled_trade_price(180)+scaled_trade_price(325)+scaled_trade_price(520)+scaled_trade_price(790) &&
        p.direct[.Bread]==5 && p.direct[.Cheese]==5 && p.direct[.Fertilizer]==6 && g==orig,
        "Land plan sums all remaining deeds and stacks repeated ingredients without mutation")
    g.level=2
    p=land_plan_view(&g,4)
    test_require(p.coin_cost==scaled_trade_price(520)+scaled_trade_price(790) && land_plan_view(&g,1).coin_cost==0 &&
        land_plan_view(&g,2).achieved && !land_plan_view(&g,0).valid && !land_plan_view(nil,1).valid,
        "Land plan excludes purchased levels, distinguishes a deed already earned and rejects invalid input")
    g.level=3
    g.inv[.Bread]=1
    p=land_plan_view(&g,4)
    test_require(p.raw[.Wheat]==4 && p.raw[.Egg]==5 && p.raw[.Milk]==3 && p.raw[.Wool]==3,
        "Land plan expands only missing prepared goods using the actual recipe ingredients")
    g=new_game();g.inv[.Wheat]=1;g.stash[.Wheat]=2;g.coins=scaled_trade_price(180)
    p=land_plan_view(&g,1)
    test_require(p.needs[0].chest==2 && p.needs[0].seek==1 && upgrade_reason(&g)!="" && g.stash[.Wheat]==2,
        "Land plan separates the bag and chest without treating future withdrawals as owned ingredients")
    g.inv[.Wheat]=4
    g.inv[.Egg]=2
    g.day=2
    p=land_plan_view(&g,1)
    test_require(p.needs[0].held>0 && p.needs[0].keep_gap==p.needs[0].held && upgrade_reason(&g)=="",
        "Land plan identifies due delivery stock a deed would use without changing purchase eligibility")
    m:=land_plan_view(&g,4)
    test_require(p.plots_now==6 && p.plots_target==12 && m.plots_target==36 &&
        p.wheat_now==84 && p.wheat_target==land_plan_wheat_seconds(1) &&
        m.animals_target==len(g.animals) && p.pens_now[.Duck]==0 &&
        p.pens_target[.Duck]==beast_capacity(1) && p.pens_target[.Bee]==0,
        "Land plan uses real plots, daylight growth formula and shared and per-species capacity")
    g.level=4
    g.coins=animal_price(.Bee)-1
    test_require(land_plan_view(&g,4).goal==.Save_Bee_Coins,"A bee priced one coin over budget is not offered as immediately purchasable")
    g.coins+=1
    test_require(land_plan_view(&g,4).goal==.Buy_Bees,"At the live bee price the optional purchase becomes feasible")
    for &a,i in g.animals {a.kind=Beast(1+i/beast_capacity(g.level))}
    test_require(!animal_can_add(&g,.Bee) && land_plan_view(&g,4).goal==.Bee_Pen_Full,
        "Four full pens use the shared capacity and cannot silently add bees")
    g.stash[.Honey]=1
    test_require(land_plan_view(&g,4).goal==.Fetch_Honey,"Stashed honey bypasses an unavailable apiary")
    g.stash[.Honey]=0
    g.animals={};g.animals[0]={kind=.Bee}
    g.inv[.Wheat]=0;g.inv[.Berry]=0
    test_require(land_plan_view(&g,4).goal==.Find_Bee_Feed,"Hungry bees with no food show the missing feed, not a feed command")
    g.animals[1]={kind=.Bee,feed=beast_feed_seconds(.Bee)}
    test_require(land_plan_view(&g,4).goal==.Await_Honey,"Without crops, wait for the paid ration rather than sending players for feed")
    g.inv[.Berry]=1
    test_require(land_plan_view(&g,4).goal==.Feed_Bees,"Accepted bag crops enable feeding a hungry bee")
    g.animals[1]={kind=.Bee,progress=1}
    g.inv[.Fertilizer]=INV_LIMIT
    before_goal:=g
    test_require(land_plan_view(&g,4).goal==.Free_Fertilizer_Space && g==before_goal,
        "Ready honey needs room for its paired fertilizer and planning never changes inventory")
    g.inv[.Fertilizer]-=1
    test_require(land_plan_view(&g,4).goal==.Collect_Honey,"Exactly one free fertilizer slot permits collection")
    g.inv[.Honey]=1;g.inv[.Wool]=1;g.inv[.Wheat]=2
    test_require(land_plan_view(&g,4).goal==.Craft_Cake,"Max farm suggests crafting when materials are in the bag")
    g.inv[.Wool_Cake]=1
    test_require(land_plan_view(&g,4).goal==.Sell_Cake,"Max farm suggests selling the prepared cake")
}
