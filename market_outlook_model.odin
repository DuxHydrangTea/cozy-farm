package cozy_farm

// The save validator accepts current game days 1 through 1,000,000. Valid
// outlooks always show today's quote plus six calendar days.
MARKET_OUTLOOK_MAX_GAME_DAY :: 1_000_000

Market_Outlook_Entry :: struct {day,unit:int,peak:bool}
Market_Outlook_View :: struct {
    item:Item,
    days:[7]Market_Outlook_Entry,
    count,bag,best:int,
}

market_outlook_sellable :: proc(item:Item) -> bool {
    if int(item)<=0 || int(item)>=len(ITEM_NAMES) {return false}
    return market_quote(item,1)>0
}

market_outlook :: proc(g:^Game,item:Item) -> Market_Outlook_View {
    if g==nil || g.day<1 || g.day>MARKET_OUTLOOK_MAX_GAME_DAY || !market_outlook_sellable(item) {
        return {best=-1}
    }
    view:=Market_Outlook_View{item=item,bag=max(0,g.inv[item]),best=-1}
    favored:=market_peak_season(item)
    for i in 0..<len(view.days) {
        day:=g.day+i
        unit:=market_quote(item,day)
        view.days[i]={day,unit,favored>=0 && season(day)==favored}
        if view.best<0 || unit>view.days[view.best].unit {view.best=i}
        view.count+=1
    }
    return view
}

market_outlook_items :: proc() -> ([len(ITEM_NAMES)]Item,int) {
    items:[len(ITEM_NAMES)]Item
    count:=0
    for item in Item {
        if !market_outlook_sellable(item) {continue}
        items[count]=item
        count+=1
    }
    return items,count
}

market_outlook_selected_from :: proc(g:^Game,view:^Trade_View) -> Item {
    if g==nil || view==nil || g.panel!=.Market || view.panel!=.Market ||
        view.key.kind!=.Item || view.focus<0 {return .Wheat}
    item:=view.key.item
    // Same membership rules as trade_sale_rows; never copy a sibling's array index.
    if !market_outlook_sellable(item) || !has(g,item,1) {return .Wheat}
    if view.filter!=.All && trade_item_category(item)!=view.filter {return .Wheat}
    return item
}

market_outlook_selected :: proc(g:^Game) -> Item {
    return market_outlook_selected_from(g,&trade_view)
}

test_market_outlook_model :: proc() {
    g:=new_game()
    g.day=DAYS_PER_SEASON-1
    g.clock=DUSK
    g.inv[.Berry]=3
    g.stash[.Berry]=12
    before:=g
    berry:=market_outlook(&g,.Berry)
    real:=berry.item==.Berry && berry.count==7 && berry.bag==3
    for entry,i in berry.days {
        day:=before.day+i
        real=real && entry.day==day && entry.unit==market_quote(.Berry,day) && entry.peak==(i<2)
    }
    test_require(real && berry.days[0].unit==sell_price(&g,.Berry) &&
        g.day==before.day && g.clock==before.clock && g.coins==before.coins &&
        g.inv==before.inv && g.stash==before.stash && g.order_claim_day==before.order_claim_day &&
        g.save_token==before.save_token,
        "Market Outlook uses seven actual quotes across a season without mutating farm or stock")

    g.day=3*DAYS_PER_SEASON+1
    wheat:=market_outlook(&g,.Wheat)
    test_require(wheat.best==1 && wheat.days[1].unit==wheat.days[3].unit &&
        wheat.days[1].unit==wheat.days[6].unit && wheat.days[0].unit<wheat.days[1].unit,
        "Market Outlook selects the first of tied real highest quotes")

    items,count:=market_outlook_items()
    pos:=0
    catalog_ok:=true
    for item in Item {
        if market_quote(item,1)<=0 {continue}
        if pos>=count || items[pos]!=item {catalog_ok=false}
        pos+=1
    }
    egg:=market_outlook(&g,.Egg)
    for row in egg.days {catalog_ok=catalog_ok && !row.peak}
    test_require(catalog_ok && pos==count && egg.count==7 && egg.bag==0,
        "Market Outlook catalogs all normal sellable items including unowned and nonseasonal goods")

    seed:=market_outlook(&g,.Wheat_Seed)
    bad_item:=market_outlook(&g,Item(-1))
    g.day=0
    bad_day:=market_outlook(&g,.Wheat)
    g.day=MARKET_OUTLOOK_MAX_GAME_DAY
    upper:=market_outlook(&g,.Wheat)
    g.day+=1
    huge:=market_outlook(&g,.Wheat)
    test_require(seed.count==0 && seed.best==-1 && bad_item.count==0 && bad_item.best==-1 &&
        bad_day.count==0 && bad_day.best==-1 && huge.count==0 && huge.best==-1 &&
        upper.count==7 && upper.days[6].day==MARKET_OUTLOOK_MAX_GAME_DAY+6,
        "Market Outlook rejects invalid item and date input without indexing or overflowing")

    g.day=1
    g.panel=.Market
    g.inv[.Egg]=2
    view:=Trade_View{panel=.Market,filter=.Pen,focus=0,key={kind=.Item,item=.Egg}}
    picked:=market_outlook_selected_from(&g,&view)
    view.filter=.Harvest
    filtered:=market_outlook_selected_from(&g,&view)
    view.filter=.Pen
    g.inv[.Egg]=0
    sold:=market_outlook_selected_from(&g,&view)
    g.inv[.Egg]=2
    g.panel=.None
    elsewhere:=market_outlook_selected_from(&g,&view)
    test_require(picked==.Egg && filtered==.Wheat && sold==.Wheat && elsewhere==.Wheat,
        "Market Outlook follows a real keyed Market row and falls back on missing focus")
}
