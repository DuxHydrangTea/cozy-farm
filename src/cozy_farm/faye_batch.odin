package cozy_farm_runtime

test_faye_batch :: proc() {
    g:=new_game()
    g.panel=.Recipes;g.day=2;g.level=2
    dish:=special_item(&g)
    q:=special_quote(&g)
    empty:=trade_menu(&g,TRADE_BATCH)
    test_require(empty.rows[0].reason!="" && !sell_special(&g,dish,TRADE_BATCH),
        "Faye never buys a batch that exists only in the chest or not at all")
    g.inv[dish]=7;g.stash[dish]=25
    g.coins=TRADE_COIN_LIMIT-2*q-1
    single,batch:=trade_menu(&g,1),trade_menu(&g,TRADE_BATCH)
    snapshot:=g
    test_require(single.rows[0].count==1 && batch.rows[0].count==2 &&
        trade_quote_changed(&g,&batch,.All,0,TRADE_BATCH,{.Recipes,1}) && g==snapshot,
        "Faye's Shift quote observes coin space and requires review when the shown quantity changed")
    test_require(!sell_special(&g,dish,3) && g.inv==snapshot.inv && g.coins==snapshot.coins,
        "oversize Faye sale refuses atomically")
    receipt:=trade_activate_receipt(&g,batch.rows[0])
    test_require(receipt.kind==.Sell && receipt.item==dish && receipt.count==2 &&
        receipt.total==2*q && receipt.unit==q && g.inv[dish]==5 && g.stash[dish]==25 &&
        g.coins==TRADE_COIN_LIMIT-1,
        "Faye batch receipt and actual stock and wallet use the same quoted count")
    g.coins=0
    all:=trade_menu(&g,TRADE_BATCH)
    test_require(all.rows[0].count==TRADE_BATCH && sell_special(&g,dish,TRADE_BATCH) &&
        g.inv[dish]==0 && g.coins==TRADE_BATCH*q,
        "Faye accepts a full five-dish batch when actual stock and coin space permit")
}
