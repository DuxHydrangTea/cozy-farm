package cozy_farm_runtime

chest_quest_loss :: proc(g: ^Game, item: Item, n: int) -> int {
    if g==nil || n<=0 || n>INV_LIMIT || !storage_valid_item(item) || !has(g,item,n) do return 0
    before := quest_due_reserve(g).ready
    if before<=0 do return 0
    // Preview only the proposed bag change; never touch the chest or quest records.
    preview := g^
    preview.inv[item] -= n
    after := quest_due_reserve(&preview).ready
    return max(0,before-after)
}

chest_quest_loss_fixture :: proc(item: Item, qty, deadline: int) -> Quest_Record {
    return {status=.Active,item=item,qty=qty,reward=qty*10,offer_day=deadline-1,deadline=deadline}
}

test_chest_quest_loss :: proc() {
    g:=Game{day=5,coins=24}
    g.quests.records[0][0]=chest_quest_loss_fixture(.Wheat,2,g.day)
    g.quests.records[0][1]=chest_quest_loss_fixture(.Wheat,3,g.day)
    g.quests.records[1][0]=chest_quest_loss_fixture(.Egg,1,g.day)
    g.inv[.Wheat]=6;g.inv[.Egg]=1;g.stash[.Wheat]=17
    saved:=g
    test_require(quest_due_reserve(&g).ready==3 && chest_quest_loss(&g,.Wheat,1)==0 &&
        chest_quest_loss(&g,.Wheat,2)==1 && chest_quest_loss(&g,.Wheat,5)==2 &&
        chest_quest_loss(&g,.Egg,1)==1,
        "chest quest warning uses jointly deliverable counts rather than individual order stock")
    test_require(g.inv==saved.inv && g.stash==saved.stash && g.quests==saved.quests &&
        g.day==saved.day && g.coins==saved.coins,
        "chest quest warning never transfers goods or changes quests")
    g.inv[.Wheat]=4
    test_require(quest_due_reserve(&g).ready==2 && chest_quest_loss(&g,.Wheat,1)==0 &&
        chest_quest_loss(&g,.Wheat,3)==1,
        "chest quest warning reports only readiness actually lost, not an already short joint order")

    blocked:=Game{day=5,coins=Q_COINS_MAX-1}
    blocked.quests.records[0][0]=chest_quest_loss_fixture(.Berry,3,blocked.day)
    blocked.quests.records[0][1]=chest_quest_loss_fixture(.Milk,1,blocked.day)
    blocked.quests.records[1][0]=chest_quest_loss_fixture(.Egg,1,blocked.day+1)
    blocked.quests.records[1][1]=chest_quest_loss_fixture(.Wheat,1,blocked.day-1)
    blocked.inv[.Berry]=2;blocked.inv[.Milk]=1;blocked.inv[.Egg]=1;blocked.inv[.Wheat]=1
    test_require(quest_due_reserve(&blocked).ready==0 && chest_quest_loss(&blocked,.Berry,1)==0 &&
        chest_quest_loss(&blocked,.Milk,1)==0 && chest_quest_loss(&blocked,.Egg,1)==0 &&
        chest_quest_loss(&blocked,.Wheat,1)==0,
        "chest quest warning ignores already-short, pouch-blocked, future and past orders")
    test_require(chest_quest_loss(nil,.Egg,1)==0 && chest_quest_loss(&g,.None,1)==0 &&
        chest_quest_loss(&g,Item(999),1)==0 && chest_quest_loss(&g,.Wheat,0)==0 &&
        chest_quest_loss(&g,.Wheat,-1)==0 && chest_quest_loss(&g,.Wheat,5)==0,
        "chest quest warning rejects invalid items, amounts and unavailable bag stock")
}

