package cozy_farm_runtime

import "core:strings"

test_pantry_capacity :: proc() {
    g:=new_game();g.level=2;g.day=9;g.inv={};g.stash={}
    g.inv[.Wheat]=2;g.inv[.Fertilizer]=INV_LIMIT-1
    for i in 0..<3 {g.animals[i]={kind=.Chicken,progress=1}}
    before:=g
    p:=pantry_plan(&g,.Bread)
    egg:=p.ingredients[1]
    line:=pantry_ingredient_copy(egg)
    test_require(egg.ready==3 && egg.collect_needed==1 && egg.collectible==1 &&
        pantry_collection_room(egg)==.Enough && string(line.source)=="Collect product at pen" &&
        strings.contains(string(line.progress),"need 1/3") && p.capacity.fertilizer_gap==0 && g==before,
        "One requested egg fits one fertilizer space even with three ready chickens")
    g.inv[.Fertilizer]+=1
    egg=pantry_plan(&g,.Bread).ingredients[1]
    test_require(pantry_collection_room(egg)==.Fertilizer && egg.collectible==0,
        "A truly full fertilizer stack still blocks the one needed egg")

    g.animals[0]={kind=.Cow,progress=1};g.inv[.Fertilizer]=INV_LIMIT-1
    p=pantry_plan(&g,.Cheese)
    cap:=p.capacity
    test_require(p.ingredients[0].collectible==1 && p.ingredients[1].collectible==1 &&
        cap.collect_need==2 && cap.collect_fit==1 && cap.fertilizer_gap==1,
        "Ready milk and egg cannot both use the very same fertilizer slot")
    g.stash[.Milk]=1
    p=pantry_plan(&g,.Cheese)
    test_require(p.ingredients[0].chest_cover==1 && p.capacity.collect_need==1 && p.capacity.collect_fit==1 &&
        p.capacity.fertilizer_gap==0,"A chest-covered ingredient never double spends fertilizer room")

    g.level=3;g.inv={};g.stash={};g.inv[.Egg]=1;g.inv[.Wheat_Seed]=1;g.inv[.Sunflower_Seed]=1
    for i in 0..<plot_capacity(g.level)-1 {g.plots[i]={crop=.Berry,growth=0.25}}
    p=pantry_plan(&g,.Sunflower_Crunch)
    test_require(p.ingredients[0].source==.Sow && p.ingredients[2].source==.Sow &&
        p.capacity.plot_need==2 && p.capacity.plot_free==1 && p.capacity.plot_gap==1,
        "Two simultaneous new crops cannot both use the last available plot")
    g.plots[0]={}
    test_require(pantry_plan(&g,.Sunflower_Crunch).capacity.plot_gap==0,
        "Two vacant plots meet exact shared sowing demand")
    g.plots[0]={crop=.Berry,growth=0.25};g.stash[.Wheat]=1
    test_require(pantry_plan(&g,.Sunflower_Crunch).capacity.plot_need==1 &&
        pantry_plan(&g,.Sunflower_Crunch).capacity.plot_gap==0,"Wheat fully covered in chest no longer needs a plot")

    g=new_game();g.day=9;g.level=2;g.inv={};g.stash={};g.coins=animal_price(.Cow)
    p=pantry_plan(&g,.Cheese)
    test_require(p.ingredients[0].source==.Buy_Animal && p.ingredients[1].source==.Buy_Animal &&
        p.capacity.livestock==2 && p.capacity.livestock_cost==animal_price(.Cow)+animal_price(.Chicken) &&
        p.capacity.livestock_coin_gap==animal_price(.Chicken),
        "Individually affordable cow and chicken still have a real combined coin shortfall")
    g.coins=0
    test_require(pantry_plan(&g,.Cheese).ingredients[0].source==.Animal_Coins &&
        pantry_plan(&g,.Cheese).ingredients[0].animal_coin_gap==animal_price(.Cow),
        "An unaffordable individual animal displays its actual price gap")
    g.animals[0]={kind=.Cow};g.inv[.Berry]=1
    test_require(pantry_plan(&g,.Cheese).ingredients[0].source==.Find_Feed,
        "The Pantry does not claim an unsuitable crop can feed the hungry cow")
    g.inv[.Wheat]=1
    test_require(pantry_plan(&g,.Cheese).ingredients[0].source==.Feed,
        "An available accepted ration enables the honest feed advice")
    g.coins=10000;g.level=4
    for &a,i in g.animals {a.kind=Beast(1+i/beast_capacity(g.level))}
    g.inv[.Wool]=1;g.inv[.Wheat]=2;g.inv[.Honey]=0
    p=pantry_plan(&g,.Wool_Cake)
    test_require(p.ingredients[2].source==.Animal_Space && p.capacity.livestock_space==0 &&
        p.capacity.livestock_space_gap==1 && !animal_can_add(&g,.Bee),
        "The Pantry reports the real shared farm cap, not an impossible livestock purchase")

    g=new_game();g.day=LAST_PLAYABLE_DAY;g.clock=DUSK;g.inv[.Wheat_Seed]=2
    g.animals[0]={kind=.Chicken,feed=1}
    p=pantry_plan(&g,.Bread)
    test_require(p.ingredients[0].source==.Too_Late && p.ingredients[1].source==.Too_Late &&
        p.ingredients[1].working==1 && p.ingredients[1].working_reachable==0 &&
        p.ingredients[0].new_plots==0 && p.ingredients[1].next_day<0,
        "Neither a new sowing nor an unfinished ration offers an impossible post-cap harvest")
    g.clock=DUSK-1
    p=pantry_plan(&g,.Bread)
    test_require(p.ingredients[1].source==.Producing && p.ingredients[1].next_day==LAST_PLAYABLE_DAY &&
        p.ingredients[1].working_reachable==1,"A ration finishing exactly at the last dusk remains reachable")
    plain:=crop_work_left(&g,{crop=.Wheat})
    amended:=crop_work_left(&g,{crop=.Wheat,fertilized=true})
    g.clock=DUSK-(plain+amended)*0.5
    g.inv[.Fertilizer]=1
    p=pantry_plan(&g,.Bread)
    test_require(p.ingredients[0].source==.Sow_With_Fertilizer && p.ingredients[0].next_day==LAST_PLAYABLE_DAY,
        "A conditional fertilizer-only final harvest remains visible")
    g.inv[.Fertilizer]=0
    test_require(pantry_plan(&g,.Bread).ingredients[0].source==.Too_Late,"Without fertilizer the same last-day sowing is not a viable source")
}

test_market_wallet_capacity :: proc() {
    g:=new_game();g.inv[.Wheat]=3;g.coins=TRADE_COIN_LIMIT-market_quote(.Wheat,1)*2
    before:=g
    v:=market_outlook(&g,.Wheat)
    p:=market_lot_preview(&g,&v)
    test_require(v.days[v.best].day>g.day && p.wallet_day==g.day && p.wallet_payout==p.today_sellable_coins &&
        p.wallet_units==2 && p.best_sellable==1 && p.wallet_payout>p.best_sellable_coins &&
        strings.contains(market_wallet_copy(p,false),"today") && strings.contains(market_wallet_copy(p,true),"hôm nay") && g==before,
        "At the exact purse limit a higher unit quote pays less; show today's attainable best independently")
    g.coins=TRADE_COIN_LIMIT-21
    p=market_lot_preview(&g,&v)
    test_require(p.wallet_day==3 && p.wallet_units==2 && p.wallet_payout==20,
        "The best real-wallet date can be a lower price later; ties choose its earliest day")
    g.coins=TRADE_COIN_LIMIT
    p=market_lot_preview(&g,&v)
    test_require(p.wallet_payout==0 && strings.contains(market_wallet_copy(p,false),"no sale fits"),
        "A full purse has no attainable sale on any date")
    g.coins=0
    p=market_lot_preview(&g,&v)
    test_require(p.wallet_day==v.days[v.best].day && p.wallet_payout==p.best_value && market_wallet_copy(p,false)=="",
        "With ample purse room the real maximum agrees with the gross forecast without redundant warning")
}

bedtime_courier_fixture :: proc()->Game {
    g:=new_game();g.day=ORDER_OPEN_DAY;g.clock=DUSK+20;g.demo_mode=true;g.player=BED_POS
    g.inv={};g.stash={};g.plots={};g.animals={};g.quests={}
    request:=order_offer(&g)
    g.inv[request.item]=request.amount
    g.coins=TRADE_COIN_LIMIT-request.reward
    return g
}

test_bedtime_optional_courier :: proc() {
    g:=bedtime_courier_fixture()
    before:=g
    request:=bedtime_courier(&g)
    test_require(request.status==.Ready && sleep_review_needed(&g) && bedtime_copy(&g).courier!="" &&
        !bedtime_copy(&g).delivery_due && g==before,
        "A deliverable optional Courier alone explains why bedtime asks; it is not counted as an accepted NPC quest")
    g.vi_ui=true
    test_require(strings.contains(bedtime_copy(&g).courier,"tùy chọn"),"Vietnamese bedtime identifies the Courier as optional")
    g.coins+=1
    test_require(!sleep_review_needed(&g) && bedtime_copy(&g).courier=="" && order_offer(&g).status==.Pouch_Full,
        "An individually unclaimable payout one coin over the cap does not add an optional review")
    g=before;g.inv[request.item]-=1
    test_require(!sleep_review_needed(&g) && order_offer(&g).status==.Missing_Stock,
        "An individually short Courier does not intercept sleep")
    g=before;g.order_claim_day=g.day
    test_require(!sleep_review_needed(&g) && order_offer(&g).status==.Claimed,
        "A delivered Courier never prompts a second bedtime review")
    g=before;g.day=LAST_PLAYABLE_DAY
    test_require(bedtime_courier(&g).status==.Unavailable && bedtime_copy(&g).courier=="" && bedtime_copy(&g).final_day,
        "The existing final-day review never promises a Courier reset")
}

test_bedtime_courier_native :: proc() {
    g:=bedtime_courier_fixture()
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.E)
    test_require(s.game.panel==.Sleep_Check && s.game.day==g.day && s.game.inv==g.inv &&
        s.game.order_claim_day==g.order_claim_day,"Native E opens the ready-only optional Courier review without either action")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.None && s.game.day==g.day && s.game.inv==g.inv,
        "Backing out leaves an optional order available to finish")
    qa_press_key(&s,.E)
    qa_press_key(&s,.ENTER)
    test_require(s.game.panel==.None && s.game.day==g.day+1 && s.game.inv==g.inv &&
        s.game.coins==g.coins && s.game.order_claim_day==g.order_claim_day &&
        profile_entry_status(SAVE_FILE,false)==.Missing,
        "Sleep explicitly advances once but never auto-delivers, pays or saves in the demo")
}
