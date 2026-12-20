package cozy_farm_runtime

import "core:fmt"
import "core:strings"

Care_Feed_Stock :: struct {
    items:[3]Item,
    amounts:[3]int,
    count,kinds,total:int,
}

care_beast_valid :: proc(b:Beast) -> bool {
    return b>.None && int(b)<len(BEAST_RULES)
}

care_feed_stock :: proc(g:^Game,b:Beast) -> Care_Feed_Stock {
    stock:Care_Feed_Stock
    if !care_beast_valid(b) { return stock }
    seen:[Item]bool
    for item in animal_food_choices(b,.None) {
        if !has(g,item,1) || seen[item] { continue }
        seen[item]=true
        stock.kinds+=1
        stock.total+=g.inv[item]
        if stock.count<len(stock.items) {
            stock.items[stock.count]=item
            stock.amounts[stock.count]=g.inv[item]
            stock.count+=1
        }
    }
    return stock
}

care_feed_line :: proc(g:^Game,b:Beast) -> cstring {
    if !care_beast_valid(b) { return "Choose a pen to see feed options." }
    stock:=care_feed_stock(g,b)
    if stock.count==0 { return "Auto feed: no suitable crops in bag (chest does not count)." }
    parts:[3]cstring
    for i in 0..<stock.count {
        parts[i]=fmt.ctprintf("%s %d",item_name(stock.items[i]),stock.amounts[i])
    }
    extra:cstring=""
    if stock.kinds>stock.count { extra=fmt.ctprintf(" +%d more",stock.kinds-stock.count) }
    switch stock.count {
    case 1: return fmt.ctprintf("Auto feed in bag: %s",parts[0])
    case 2: return fmt.ctprintf("Auto feed in bag: %s | %s",parts[0],parts[1])
    case 3: return fmt.ctprintf("Auto feed in bag: %s | %s | %s%s",parts[0],parts[1],parts[2],extra)
    }
    return ""
}

care_feed_line_vi :: proc(g:^Game,b:Beast)->string {
    if !care_beast_valid(b) {return "Chọn loài để xem thức ăn."}
    stock:=care_feed_stock(g,b)
    if stock.count==0 {return "Không có thức ăn phù hợp trong túi. Đồ trong rương không tính."}
    parts:[3]string
    for i in 0..<stock.count {
        parts[i]=fmt.tprintf("%s %d",chest_vi_item(stock.items[i]),stock.amounts[i])
    }
    switch stock.count {
    case 1: return fmt.tprintf("Thức ăn trong túi: %s",parts[0])
    case 2: return fmt.tprintf("Thức ăn trong túi: %s | %s",parts[0],parts[1])
    case 3: return fmt.tprintf("Thức ăn: %s | %s | %s%s",parts[0],parts[1],parts[2],
        fmt.tprintf(" +%d loại",stock.kinds-stock.count) if stock.kinds>stock.count else "")
    }
    return ""
}

Care_Feed_Plan :: struct {need, supplied, missing: int}
care_feed_plan :: proc(g:^Game,b:Beast)->(out:Care_Feed_Plan) {
    if !care_beast_valid(b) || g.level<beast_unlock(b) do return
    plan:=pen_batch_plan(g,b,.None)
    if plan.action!=.Feed do return
    out.need=plan.count
    for count in plan.costs {out.supplied+=count}
    out.missing=max(0,out.need-out.supplied)
    return
}

care_feed_plan_line :: proc(g:^Game,b:Beast,vi:bool)->string {
    p:=care_feed_plan(g,b)
    if p.need<=0 {return ""}
    if vi {return fmt.tprintf("Cho cả chuồng ăn: cần %d phần | đủ %d | thiếu %d.",p.need,p.supplied,p.missing)}
    return fmt.tprintf("Feed the pen: %d portions needed  |  %d available  |  %d short.",p.need,p.supplied,p.missing)
}

Care_Batch_Disposition :: struct {
    batch:Pen_Batch,
    delivery:Delivery_Change,
}

care_batch_disposition :: proc(g:^Game,b:Beast,choice:Item)->(p:Care_Batch_Disposition) {
    if g==nil || !care_beast_valid(b) || g.level<beast_unlock(b) {return}
    batch:=pen_batch_plan(g,b,choice)
    if batch.action!=.Feed {return}
    p.batch=batch
    if !batch.enough {return}
    // This mirrors validated allocations rather than the total suitable stock.
    next:=g^
    for n,item in batch.costs {if n>0 {next.inv[item]-=n}}
    p.delivery=delivery_change(g,&next)
    return
}

care_batch_disposition_copy :: proc(p:Care_Batch_Disposition,vi:bool)->string {
    if p.batch.count==0 {return ""}
    if !p.batch.enough {
        supplied:=0
        for n in p.batch.costs {supplied+=n}
        missing:=max(0,p.batch.count-supplied)
        return fmt.tprintf("Cho ăn: thiếu %d phần phù hợp. Không dùng gì.",missing) if vi else
            fmt.tprintf("Feed: short by %d suitable portions. Nothing spent.",missing)
    }
    materials:=disposition_items_copy(p.batch.costs,vi)
    return fmt.tprintf("Nếu cho ăn %d con: dùng %s.",p.batch.count,materials) if vi else
        fmt.tprintf("If feeding %d: use %s.",p.batch.count,materials)
}

Care_Collection_Stock :: struct {
    product:Item,
    ready,product_room,fertilizer_room,collectible:int,
    single,batch:bool,
}

care_collection_stock :: proc(g:^Game,b:Beast) -> Care_Collection_Stock {
    stock:Care_Collection_Stock
    if !care_beast_valid(b) || g.level<beast_unlock(b) { return stock }
    stock.product=beast_product(b)
    stock.product_room=clamp(INV_LIMIT-g.inv[stock.product],0,INV_LIMIT)
    stock.fertilizer_room=clamp(INV_LIMIT-g.inv[.Fertilizer],0,INV_LIMIT)
    plan:=pen_batch_plan(g,b,.None)
    if plan.action!=.Collect { return stock }
    stock.ready=plan.count
    stock.collectible=min(stock.ready,stock.product_room,stock.fertilizer_room)
    stock.single=stock.collectible>=1
    stock.batch=stock.ready>=2 && stock.collectible==stock.ready
    return stock
}

care_collection_line :: proc(g:^Game,b:Beast) -> cstring {
    if !care_beast_valid(b) { return "Choose a pen to see collections." }
    if g.level<beast_unlock(b) { return fmt.ctprintf("Enclosure opens at farm Lv.%d.",beast_unlock(b)) }
    stock:=care_collection_stock(g,b)
    product:=item_name(stock.product)
    if stock.ready<=0 {
        return fmt.ctprintf("Nothing ready. Bag room: %s %d + fertilizer %d.",product,stock.product_room,stock.fertilizer_room)
    }
    if !stock.single {
        return fmt.ctprintf("Blocked, %d ready. Bag room: %s %d + fertilizer %d.",stock.ready,product,stock.product_room,stock.fertilizer_room)
    }
    if stock.ready>1 && !stock.batch {
        if q:=care_collect_fit_quote(g,b);q.status==.Ready {
            return fmt.ctprintf("%s",care_collect_fit_exact_caption(q,false))
        }
        return fmt.ctprintf("%d ready; batch blocked. Use E for %d one at a time.",stock.ready,stock.collectible)
    }
    return fmt.ctprintf("%d ready. Bag room: %s %d + fertilizer %d.",stock.ready,product,stock.product_room,stock.fertilizer_room)
}

care_collection_line_vi :: proc(g:^Game,b:Beast)->string {
    if !care_beast_valid(b) {return "Chọn khu nuôi để xem sản phẩm."}
    if g.level<beast_unlock(b) {return fmt.tprintf("Khu nuôi mở ở cấp %d.",beast_unlock(b))}
    stock:=care_collection_stock(g,b)
    product:=chest_vi_item(stock.product)
    if stock.ready<=0 {
        return fmt.tprintf("Chưa thu được. Túi còn chỗ: %s %d + phân %d.",product,stock.product_room,stock.fertilizer_room)
    }
    if !stock.single {
        return fmt.tprintf("Có %d phần. Túi thiếu chỗ: %s %d + phân %d.",stock.ready,product,stock.product_room,stock.fertilizer_room)
    }
    if stock.ready>1 && !stock.batch {
        if q:=care_collect_fit_quote(g,b);q.status==.Ready {
            return care_collect_fit_exact_caption(q,true)
        }
        return fmt.tprintf("Có %d phần. Dùng E để thu từng phần, tối đa %d.",stock.ready,stock.collectible)
    }
    return fmt.tprintf("Có %d phần. Túi còn chỗ: %s %d + phân %d.",stock.ready,product,stock.product_room,stock.fertilizer_room)
}

test_care_feed_examples :: proc() {
    g:=new_game()
    g.level=4
    g.inv[.Wheat]=4
    g.inv[.Melon]=3
    g.inv[.Berry]=2
    g.inv[.Snow_Turnip]=1
    g.inv[.Sunflower]=6
    g.inv[.Moon_Plum]=5
    duck:=care_feed_stock(&g,.Duck)
    cow:=care_feed_stock(&g,.Cow)
    test_require(duck.items==[3]Item{.Wheat,.Melon,.Berry} && duck.amounts==[3]int{4,3,2} &&
        duck.kinds==5 && duck.total==16 && strings.contains(string(care_feed_line(&g,.Duck)),"+2 more"),
        "Care feed previews in-bag Duck choices in actual automatic order and labels omitted alternatives")
    test_require(cow.count==2 && cow.items[0]==.Wheat && cow.items[1]==.Snow_Turnip && cow.total==5,
        "Care feed never suggests Duck/Bee alternatives as Cow feed")
    g.inv={}
    g.stash[.Sunflower]=8
    test_require(care_feed_stock(&g,.Duck).count==0 && animal_food(&g,.Duck,.None)==.None &&
        strings.contains(string(care_feed_line(&g,.Duck)),"chest does not count"),
        "Care preview excludes suitable crops stored only in the chest")
    g.inv[.Moon_Plum]=5
    test_require(care_feed_stock(&g,.Sheep).items[0]==.Moon_Plum && care_feed_stock(&g,.Bee).total==5 &&
        care_feed_stock(&g,.Chicken).total==0,"Care respects rare-crop compatibility by species")
}

test_care_collection_room :: proc() {
    g:=new_game()
    g.level=4
    _=add_animal(&g,.Duck)
    _=add_animal(&g,.Duck)
    g.animals[0].progress=1
    g.animals[1].progress=1
    g.inv[.Fertilizer]=INV_LIMIT
    before:=g
    stock:=care_collection_stock(&g,.Duck)
    test_require(stock.ready==2 && !stock.single && !stock.batch && stock.product_room==INV_LIMIT &&
        stock.fertilizer_room==0 && strings.contains(string(care_collection_line(&g,.Duck)),"Blocked"),
        "Care collection requires fertilizer room even with an empty product stack")
    test_require(g.animals==before.animals && g.inv==before.inv && g.stash==before.stash && g.coins==before.coins &&
        g.day==before.day && g.clock==before.clock,"Care previews do not collect or modify game state")
    g.inv[.Fertilizer]=0
    g.inv[.Duck_Egg]=INV_LIMIT
    stock=care_collection_stock(&g,.Duck)
    test_require(!stock.single && stock.product_room==0 && stock.fertilizer_room==INV_LIMIT,
        "Care collection also blocks when only the product stack is full")
    g.inv[.Duck_Egg]=INV_LIMIT-1
    stock=care_collection_stock(&g,.Duck)
    test_require(stock.single && stock.collectible==1 && !stock.batch &&
        strings.contains(string(care_collection_line(&g,.Duck)),"Use E for 1"),
        "Care distinguishes one legal collection from a blocked paired batch")
    g.animals[1].progress=0
    stock=care_collection_stock(&g,.Duck)
    test_require(stock.ready==1 && stock.single && !stock.batch &&
        !strings.contains(string(care_collection_line(&g,.Duck)),"batch blocked"),
        "one ready animal is correctly a single paired collection, not a batch")
}

test_care_pen_projection :: proc() {
    g:=new_game()
    g.level=2;g.inv[.Wheat]=1
    g.animals[0]={kind=.Cow,progress=0.9999}
    g.animals[1]={kind=.Cow};g.animals[2]={kind=.Cow};g.animals[3]={kind=.Cow}
    before:=g
    test_require(care_feed_plan(&g,.Cow)=={3,1,2} &&
        strings.contains(care_feed_plan_line(&g,.Cow,true),"thiếu 2"),
        "Care previews exact whole-pen feed demand without counting a paid cow")
    test_require(g.animals==before.animals && g.inv==before.inv && g.clock==before.clock,
        "feed previews do not spend a ration or advance time")
    g.animals[0].progress=1;g.animals[1].progress=1;g.animals[2].progress=1
    g.inv[.Milk]=INV_LIMIT-2
    stock:=care_collection_stock(&g,.Cow)
    test_require(care_feed_plan(&g,.Cow)=={} && stock.ready==3 && stock.collectible==2 && !stock.batch &&
        strings.contains(care_collection_line_vi(&g,.Cow),"tối đa 2"),
        "Care prioritizes collection and shows exactly two possible single pickups")
    farm_animals(&g,.Cow)
    farm_animals(&g,.Cow)
    stock=care_collection_stock(&g,.Cow)
    test_require(stock.ready==1 && stock.collectible==0 && g.inv[.Milk]==INV_LIMIT && g.inv[.Fertilizer]==2,
        "two E collections match the forecast and leave the last product safe")
}

test_care_feed_stock :: proc() {
    test_care_feed_examples()
    test_care_collection_room()
    test_care_pen_projection()
    g:=new_game()
    g.level=4
    for item in Item {
        if item!=.None { g.inv[item]=INV_LIMIT }
    }
    compact:=true
    for b in Beast {
        if len(string(care_feed_line(&g,b)))>75 || len(string(care_collection_line(&g,b)))>75 { compact=false }
    }
    test_require(compact,"Care feed and collection captions remain short at full bag counts")
}

