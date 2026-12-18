package cozy_farm_runtime

import "core:strings"

STASH_ITEM_LIMIT :: 999
Storage_Filter :: enum { All, Supplies, Crops, Livestock, Artisan }
Storage_List :: struct {
    items: [len(ITEM_NAMES)]Item,
    count: int,
}

storage_filter_label :: proc(filter:Storage_Filter) -> cstring {
    switch filter {
    case .All: return "All"
    case .Supplies: return "Seeds & supplies"
    case .Crops: return "Crops"
    case .Livestock: return "Livestock goods"
    case .Artisan: return "Artisan"
    }
    return "All"
}

storage_category :: proc(item:Item) -> Storage_Filter {
    if item==.Fertilizer || seed_crop(item)!=.None { return .Supplies }
    switch trade_item_category(item) {
    case .Harvest: return .Crops
    case .Pen: return .Livestock
    case .Prepared: return .Artisan
    case .All: return .All
    }
    return .All
}

storage_valid_item :: proc(item:Item) -> bool {
    return int(item)>int(Item.None) && int(item)<len(ITEM_NAMES) && storage_category(item)!=.All
}

storage_list_insert :: proc(list:^Storage_List,item:Item) {
    index:=list.count
    // Alphabetize by the actual item label; enum iteration gives equal names a fixed tie order.
    for index>0 && strings.compare(string(item_name(item)),string(item_name(list.items[index-1])))<0 {
        list.items[index]=list.items[index-1]
        index-=1
    }
    list.items[index]=item
    list.count+=1
}

storage_list_impl :: proc(g:^Game,filter:Storage_Filter,source_only,deposit:bool) -> Storage_List {
    list: Storage_List
    for item in Item {
        if !storage_valid_item(item) { continue }
        if filter!=.All && storage_category(item)!=filter { continue }
        if source_only {
            count:=g.inv[item] if deposit else g.stash[item]
            if count<=0 { continue }
        } else if g.inv[item]<=0 && g.stash[item]<=0 { continue }
        storage_list_insert(&list,item)
    }
    return list
}

storage_list :: proc(g:^Game,filter:=Storage_Filter.All) -> Storage_List {
    return storage_list_impl(g,filter,false,false)
}

storage_source_list :: proc(g:^Game,filter:Storage_Filter,deposit:bool) -> Storage_List {
    return storage_list_impl(g,filter,true,deposit)
}

storage_transfer_limit :: proc(g:^Game,item:Item,deposit:bool) -> int {
    return storage_projection(g,item,0,deposit).limit
}

Storage_Status :: enum {Unavailable, Source_Empty, Destination_Full, Ready}
Storage_Projection :: struct {
    status:Storage_Status,
    amount,limit,bag,chest,bag_after,chest_after:int,
}
storage_projection :: proc(g:^Game,item:Item,wanted:int,deposit:bool)->(out:Storage_Projection) {
    if !storage_valid_item(item) || !farm_chest_near(g) {return}
    out.bag,out.chest=g.inv[item],g.stash[item]
    out.bag_after,out.chest_after=out.bag,out.chest
    if out.bag<0 || out.bag>INV_LIMIT || out.chest<0 || out.chest>STASH_ITEM_LIMIT {return}
    source:=out.bag if deposit else out.chest
    room:=STASH_ITEM_LIMIT-out.chest if deposit else INV_LIMIT-out.bag
    if source==0 {
        out.status=.Source_Empty
        return
    }
    if room==0 {
        out.status=.Destination_Full
        return
    }
    out.status=.Ready
    out.limit=min(source,room)
    out.amount=clamp(wanted,0,out.limit)
    delta:=out.amount if deposit else -out.amount
    out.bag_after=out.bag-delta
    out.chest_after=out.chest+delta
    return
}

storage_transfer :: proc(g:^Game,item:Item,n:int,deposit:bool) -> bool {
    // Reject overflow and incomplete requests; the view can choose an exact capped amount first.
    if n<=0 || n>storage_transfer_limit(g,item,deposit) { return false }
    if deposit {
        g.inv[item]-=n
        g.stash[item]+=n
    } else {
        g.stash[item]-=n
        g.inv[item]+=n
    }
    return true
}

test_storage_lists :: proc() {
    g:=new_game()
    g.inv[.Egg]=1
    g.stash[.Egg]=2
    g.stash[.Berry]=3
    g.stash[.Moon_Preserve]=4
    all:=storage_list(&g)
    test_require(all.count==4 && all.items[0]==.Berry && all.items[1]==.Egg &&
        all.items[2]==.Moon_Preserve && all.items[3]==.Wheat_Seed,
        "Chest categories present a stable alphabetical bag-and-stash union without duplicates")
    supply,crop,pen,dish:=storage_list(&g,.Supplies),storage_list(&g,.Crops),
        storage_list(&g,.Livestock),storage_list(&g,.Artisan)
    test_require(supply.count==1 && supply.items[0]==.Wheat_Seed && crop.count==1 && crop.items[0]==.Berry &&
        pen.count==1 && pen.items[0]==.Egg && dish.count==1 && dish.items[0]==.Moon_Preserve &&
        storage_category(.Fertilizer)==.Supplies,"Chest filter honors seeds, crops, livestock and artisan groups")
    bag:=storage_source_list(&g,.All,true)
    chest:=storage_source_list(&g,.All,false)
    test_require(bag.count==2 && bag.items[0]==.Egg && chest.count==3 && chest.items[0]==.Berry &&
        chest.items[1]==.Egg && chest.items[2]==.Moon_Preserve,"Chest directional view includes only its chosen nonempty source")
}

test_storage_capacity :: proc() {
    g:=new_game()
    g.player=FARM_CHEST_POS
    g.inv[.Wheat]=5
    g.stash[.Wheat]=STASH_ITEM_LIMIT-3
    before:=g
    test_require(storage_transfer_limit(&g,.Wheat,true)==3 && g.inv==before.inv && g.stash==before.stash &&
        !storage_transfer(&g,.Wheat,5,true) && g.inv==before.inv && g.stash==before.stash,
        "Chest deposit gives an exact limit and rejects a partial over-cap order")
    test_require(storage_transfer(&g,.Wheat,3,true) && g.inv[.Wheat]==2 && g.stash[.Wheat]==STASH_ITEM_LIMIT,
        "Chest deposit can fill its independent capacity exactly")
    g.inv[.Wheat]=INV_LIMIT-1
    test_require(storage_transfer_limit(&g,.Wheat,false)==1 && !storage_transfer(&g,.Wheat,2,false) &&
        g.inv[.Wheat]==INV_LIMIT-1 && g.stash[.Wheat]==STASH_ITEM_LIMIT,
        "Chest withdrawal respects the bag's separate cap without consuming stash")
    test_require(storage_transfer(&g,.Wheat,1,false) && g.inv[.Wheat]==INV_LIMIT &&
        g.stash[.Wheat]==STASH_ITEM_LIMIT-1 && g.coins==before.coins && g.clock==before.clock,
        "Chest transfer changes only the selected counts, not cash or game time")
}

test_storage_access :: proc() {
    g:=new_game()
    g.player=FARM_CHEST_POS
    g.inv[.Egg]=1
    before:=g.inv
    test_require(!storage_transfer(&g,.None,1,true) && !storage_transfer(&g,Item(255),1,true) &&
        !storage_transfer(&g,.Egg,0,true) && !storage_transfer(&g,.Egg,-1,true) && g.inv==before,
        "Chest rejects Hands, invalid items, zero and negative amounts")
    g.area=.Town
    test_require(storage_transfer_limit(&g,.Egg,true)==0 && !storage_transfer(&g,.Egg,1,true) &&
        g.inv==before && g.stash[.Egg]==0,"Chest cannot be reached from the same coordinates in Town")
    g.area=.Farm
    g.player=FARM_CHEST_POS+{FARM_CHEST_RADIUS+1,0}
    test_require(storage_transfer_limit(&g,.Egg,true)==0 && !storage_transfer(&g,.Egg,1,true) &&
        g.inv==before && g.stash[.Egg]==0,"Chest transfer cannot be made from beyond the Farm reach radius")
    g.player=FARM_CHEST_POS+{FARM_CHEST_RADIUS,0}
    test_require(storage_transfer(&g,.Egg,1,true) && g.inv[.Egg]==0 && g.stash[.Egg]==1,
        "Chest transfer works at the inclusive Farm reach edge")
    test_require(!has(&g,.Egg,1) && !sell(&g,.Egg,1) && !craft(&g,.Bread,1) && g.stash[.Egg]==1,
        "Stock in the chest is unavailable to the bag, Market and Workshop")
}

test_storage :: proc() {
    test_storage_lists()
    test_storage_capacity()
    test_storage_access()
    test_storage_projection()
    test_chest_list_navigation()
    test_farm_stored_seed_recovery()
}

test_chest_list_navigation :: proc() {
    g:=new_game()
    g.inv[.Egg]=3;g.stash[.Egg]=2
    g.inv[.Wheat]=1;g.stash[.Berry]=1
    s:=Session{game=g,chest_deposit=true}
    a:=chest_items(&s)
    egg:=chest_index_for_item(&a,.Egg,0)
    s.chest_source_only=true
    b:=chest_items(&s)
    test_require(b.count==3 && chest_item_at(&b,chest_index_for_item(&b,.Egg,egg))==.Egg,
        "source-only deposit keeps the selected source item even if its index changes")
    s.chest_deposit=false
    b=chest_items(&s)
    test_require(b.count==2 && chest_item_at(&b,chest_index_for_item(&b,.Egg,0))==.Egg &&
        chest_item_at(&b,chest_index_for_item(&b,.Wheat,99))==.Egg,
        "direction keeps item identity and clamps a missing selection")
    test_require(chest_scroll(0,15,CHEST_PAGE_ROWS,false,false)==7 &&
        chest_scroll(7,15,0,false,true)==14 && chest_scroll(14,15,0,true,false)==0 &&
        chest_page_start(14,15)==8 && chest_page_start(0,2)==0,
        "chest paging and window edges remain valid for short and long stock lists")
}

test_farm_stored_seed_recovery :: proc() {
    g:=Game{day=1,level=0}
    g.stash[.Wheat_Seed]=2
    cal:=planting_calendar(&g)
    test_require(farm_chest_plantable_seed(&g)==.Wheat_Seed && !emergency_seed_available(&g) &&
        cal.rows[.Wheat].seed_stock==0 && cal.rows[.Wheat].status==.No_Seed &&
        strings.contains(vi_farm_priority(&g,farm_ledger(&g)),"rương"),
        "retrievable starter seeds prevent a free duplicate and direct the player to the chest")
    farm_plot(&g,0,.Wheat_Seed)
    test_require(g.plots[0].crop==.None && g.inv[.Wheat_Seed]==0 && g.stash[.Wheat_Seed]==2,
        "stashed seeds cannot sow without an explicit withdrawal")
    g.stash[.Wheat_Seed]=0;g.day=22
    g.stash[.Berry_Seed]=1;g.stash[.Snow_Turnip_Seed]=1
    test_require(farm_chest_plantable_seed(&g)==.None && emergency_seed_available(&g),
        "out-of-season or level-locked chest seeds do not block the rescue")
    g.day=1
    test_require(farm_chest_plantable_seed(&g)==.Berry_Seed && !emergency_seed_available(&g),
        "eligible spring seed becomes an actionable chest fallback when the season changes")
}
test_storage_projection :: proc() {
    g:=new_game()
    g.player=FARM_CHEST_POS
    g.inv[.Wheat]=10;g.stash[.Wheat]=STASH_ITEM_LIMIT-3
    before:=g
    p:=storage_projection(&g,.Wheat,3,true)
    test_require(p.status==.Ready && p.amount==3 && p.limit==3 && p.bag_after==7 && p.chest_after==STASH_ITEM_LIMIT &&
        g.inv==before.inv && g.stash==before.stash,"chest projection explains and never performs an exact capped transfer")
    g.stash[.Wheat]=STASH_ITEM_LIMIT
    test_require(storage_projection(&g,.Wheat,3,true).status==.Destination_Full &&
        storage_projection(&g,.Wheat,3,false).status==.Ready,"full chest cancels deposit but does not block withdrawal")
    g.inv[.Wheat]=INV_LIMIT;g.stash[.Wheat]=5
    p=storage_projection(&g,.Wheat,3,false)
    test_require(p.status==.Destination_Full && p.bag_after==INV_LIMIT && p.chest_after==5,
        "withdrawal diagnoses the full bag and never subtracts stash")
    g.stash[.Wheat]=0
    test_require(storage_projection(&g,.Wheat,2,false).status==.Source_Empty,
        "empty source remains distinct when destination is also full")
}

