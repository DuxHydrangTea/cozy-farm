package cozy_farm_runtime
import rl "vendor:raylib"
import "core:strings"

festival_neighbor_point :: proc(index:int)->rl.Vector2 {
    return FOUNTAIN_POS+{-70,15} if index==0 else FOUNTAIN_POS+{70,15}
}

quest_daily_chest_order :: proc(g:^Game,orders:^Quest_Due_Reserve)->(best:Quest_Daily_Step) {
    for board,npc in g.quests.records {
        for q,slot in board {
            if quest_playable_deadline(q)!=g.day || orders.assigned[npc][slot] ||
                quest_delivery_status(g,q)!=.Bag_Short || g.coins<0 || g.coins>Q_COINS_MAX-q.reward {continue}
            missing:=q.qty-(g.inv[q.item]-orders.reserved[q.item])
            if missing<=0 || missing>g.stash[q.item] || missing>INV_LIMIT-g.inv[q.item] {continue}
            if best.kind==.None || missing<best.count {
                best={kind=.Retrieve_Order,pin=.Bed,item=q.item,count=missing,for_order=true}
            }
        }
    }
    return
}

test_daily_progression_edges :: proc() {
    g:=Game{day=2,clock=DUSK,level=2}
    g.animals[0]={kind=.Chicken,progress=1};g.animals[1]={kind=.Duck,progress=1}
    g.inv[.Fertilizer]=INV_LIMIT-1
    q:=quest_daily_survey(&g)
    test_require(q.available[.Egg]==1 && q.available[.Duck_Egg]==1 && q.blocked_slots==1 && q.blocked[.Fertilizer],
        "Daily Guide counts shared fertilizer once but keeps both single-species choices")
    g.inv[.Egg]=INV_LIMIT;q=quest_daily_survey(&g)
    test_require(q.available[.Egg]==0 && q.available[.Duck_Egg]==1 && q.first_beast==.Duck &&
        q.blocked_slots==1 && q.blocked[.Egg] && !q.blocked[.Fertilizer],
        "a blocked product never monopolizes the last fertilizer slot")

    g=Game{day=2,clock=DUSK,level=1}
    g.quests.records[0][0]={status=.Active,item=.Wheat,qty=2,reward=30,offer_day=1,deadline=2}
    g.inv[.Wheat]=1;g.stash[.Wheat]=1;g.coins=Q_COINS_MAX-30
    before:=g;p:=quest_daily_plan(&g)
    pin,line:=quest_journal_guide(&g)
    test_require(p.now.kind==.Retrieve_Order && p.now.count==1 && p.now.item==.Wheat &&
        pin==.Bed && strings.contains(string(line),"farmhouse chest") &&
        g.inv==before.inv && g.stash==before.stash && g.coins==before.coins && g.quests==before.quests,
        "a due order can recommend retrieving one chest unit without moving it")
    g.coins+=1
    test_require(quest_daily_plan(&g).now.kind!=.Retrieve_Order,"chest route rejects a reward one coin over cap")
    g.coins=Q_COINS_MAX-65
    g.quests.records[1][0]={status=.Active,item=.Wheat,qty=1,reward=35,offer_day=1,deadline=2}
    reserve:=quest_due_reserve(&g)
    test_require(reserve.ready==1 && quest_daily_chest_order(&g,&reserve).kind==.None,
        "chest lookahead does not count stock already reserved to another due order")

    g=Game{day=2,level=1,coins=Q_COINS_MAX}
    g.plots[0]={crop=.Wheat,growth=1};g.inv[.Wheat]=INV_LIMIT;g.stash[.Wheat]=STASH_ITEM_LIMIT-1
    test_require(quest_daily_plan(&g).now.kind==.Store_Surplus && quest_daily_plan(&g).now.item==.Wheat,
        "full wallet plus one chest slot yields a store-one route")
    g.stash[.Wheat]=STASH_ITEM_LIMIT
    test_require(quest_daily_plan(&g).now.kind==.None,"room guidance never suggests a full stash")
    g.stash[.Wheat]-=1;q=quest_daily_survey(&g)
    protect:[Item]int;protect[.Wheat]=INV_LIMIT
    test_require(quest_daily_make_room(&g,&q,protect).kind==.None,"room guidance never stores protected stock")

    g=Game{day=28,clock=DUSK,level=2}
    g.stash[.Berry_Seed]=2;g.stash[.Snow_Turnip_Seed]=3;p=quest_daily_plan(&g)
    test_require(p.morning.kind==.Retrieve_Seed && p.morning.item==.Berry_Seed &&
        g.stash[.Berry_Seed]==2 && g.inv[.Berry_Seed]==0 && g.day==28,
        "tomorrow Guide uses spring eligibility without moving stock")
    g.stash[.Berry_Seed]=0;p=quest_daily_plan(&g)
    test_require(p.morning.kind==.Recovery_Seed && p.morning.item==.Wheat_Seed &&
        g.inv[.Wheat_Seed]==0 && g.stash[.Snow_Turnip_Seed]==3,
        "insolvent dawn can use real community seed despite out-of-season stash")
    g.coins=seed_price(.Wheat_Seed)
    test_require(quest_daily_plan(&g).morning.kind==.Buy_Wheat,"funded wheat still uses the normal purchase route")
}
