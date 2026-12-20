package collect_fit_market_route

import "core:bytes"
import "core:testing"
import farm "../../src/cozy_farm"

@(private)
mixed_pen :: proc(product_room,compost_room:int)->farm.Session {
    s:=farm.Session{game=farm.new_game(),care_index=0}
    g:=&s.game
    g.day,g.level,g.panel,g.player=3,3,.Animal_Care,farm.pen_pos(.Chicken)
    g.animals={}
    for slot in ([4]int{0,3,6,9}) {g.animals[slot]={kind=.Chicken,progress=1}}
    g.animals[2]={kind=.Chicken,feed=farm.beast_feed_seconds(.Chicken)/2,progress=0.5}
    g.animals[4]={kind=.Duck,progress=1}
    g.inv[.Egg],g.inv[.Fertilizer]=farm.INV_LIMIT-product_room,farm.INV_LIMIT-compost_room
    g.stash[.Egg],g.stash[.Fertilizer]=18,27
    return s
}

@(test)
collect_subset_reload_sell_then_use_original_batch :: proc(t:^testing.T) {
    s:=mixed_pen(2,4);g:=&s.game;before:=g^
    quote:=farm.care_collect_fit_quote(g,.Chicken)
    testing.expect(t,quote.status==.Ready && quote.species==.Chicken && quote.product==.Egg &&
        quote.ready==4 && quote.fit==2 && quote.left==2 && quote.product_room==2 && quote.fertilizer_room==4)
    testing.expect(t,quote.slots[0]==0 && quote.slots[1]==3 && quote.slots[2]==6 && quote.slots[3]==9)
    testing.expect(t,g^==before && s.journey.count==0 && s.pen_fx[.Chicken].kind==.None)
    testing.expect(t,farm.care_collect_fit_apply(&s,quote)==.Done)
    expected:=before.inv
    expected[.Egg]+=2;expected[.Fertilizer]+=2
    expected_animals:=before.animals
    for slot in ([2]int{0,3}) {expected_animals[slot].progress=0}
    testing.expect(t,g.inv==expected && g.animals==expected_animals && g.stash==before.stash && g.quests==before.quests &&
        g.coins==before.coins && g.clock==before.clock && g.plots==before.plots && g.animal_roster_revision==before.animal_roster_revision)
    testing.expect(t,s.pen_fx[.Chicken].kind==.Collected && s.pen_fx[.Chicken].count==2 && s.pen_fx[.Chicken].item==.Egg &&
        s.pen_fx[.Duck].kind==.None && s.journey.count==2)
    logged:[farm.Item]int
    for row in s.journey.rows[:s.journey.count] {
        if row.kind==.Item && row.source==.Farm {logged[row.item]+=row.delta}
    }
    testing.expect(t,logged[.Egg]==2 && logged[.Fertilizer]==2)
    collected:=s
    testing.expect(t,farm.care_collect_fit_apply(&s,quote)!=.Done && s==collected)

    payload,status:=farm.save_payload(g);defer delete(payload)
    fresh:=farm.Session{game=farm.new_game()}
    testing.expect(t,status==.OK && farm.save_apply(&fresh.game,payload)==.OK &&
        fresh.game.inv==expected && fresh.game.stash==before.stash && fresh.game.animals==expected_animals &&
        fresh.pen_fx[.Chicken].kind==.None && fresh.journey.count==0)
    h:=&fresh.game
    h.area,h.panel=.Town,.Market
    price:=farm.sell_price(h,.Egg)
    testing.expect(t,price>0 && farm.sell(h,.Egg,2) && h.coins==before.coins+2*price)
    h.area,h.panel,h.player=.Farm,.None,farm.pen_pos(.Chicken)
    tail_coins:=h.coins
    farm.farm_animals(h,.Chicken,.None,true)
    testing.expect(t,h.inv[.Egg]==farm.INV_LIMIT && h.inv[.Fertilizer]==farm.INV_LIMIT &&
        h.animals[6].progress==0 && h.animals[9].progress==0 &&
        h.animals[2]==before.animals[2] && h.animals[4]==before.animals[4] && h.coins==tail_coins)
}

@(test)
fertilizer_bound_never_falls_through_to_regular_collect :: proc(t:^testing.T) {
    s:=mixed_pen(4,1);g:=&s.game
    before:=g^
    // Existing Shift action still rejects the whole four-animal batch.
    farm.farm_animals(g,.Chicken,.None,true)
    testing.expect(t,g.inv==before.inv && g.animals==before.animals)
    // Selected pen, roster and independent fertilizer cap are all required.
    q:=farm.care_collect_fit_quote(g,.Chicken)
    testing.expect(t,q.fit==1 && q.left==3 && q.product_room==4 && q.fertilizer_room==1)
    old_payload,status:=farm.save_payload(g);defer delete(old_payload)
    s.care_index=1
    testing.expect(t,farm.care_collect_fit_apply(&s,q)!=.Done && g.inv==before.inv && g.animals==before.animals)
    s.care_index=0
    g.animal_roster_revision+=1 // replacing or moving a slot must invalidate the painted identities
    testing.expect(t,farm.care_collect_fit_apply(&s,q)!=.Done && g.inv==before.inv && g.animals==before.animals)
    after_payload,status2:=farm.save_payload(g);defer delete(after_payload)
    testing.expect(t,status==.OK && status2==.OK && bytes.equal(old_payload,after_payload))
    // Ordinary E remains one harvest, not the new action and not select-all.
    farm.farm_animals(g,.Chicken,.None,false)
    testing.expect(t,g.inv[.Fertilizer]==farm.INV_LIMIT && g.inv[.Egg]==before.inv[.Egg]+1 &&
        g.animals[0].progress==0 && g.animals[3].progress==1 && g.animals[6].progress==1 &&
        g.animals[9].progress==1 && g.animals[4]==before.animals[4])
    // Ready animals continue to be protected from rehoming.
    testing.expect(t,farm.animal_rehome_status(g,.Chicken,3)==.Product_Ready &&
        farm.animal_rehome_status(g,.Chicken,2)==.Paid_Ration)
}
