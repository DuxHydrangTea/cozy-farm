package workshop_market_route

import "core:bytes"
import "core:testing"
import farm "../../src/cozy_farm"

@(private)
at_workshop :: proc()->farm.Game {
    g:=farm.new_game()
    g.day,g.level,g.panel,g.player=3,3,.Processor,farm.PROCESS_POS
    g.inv[.Wheat],g.inv[.Egg],g.inv[.Sunflower]=7,5,3
    g.inv[.Bread],g.inv[.Sunflower_Crunch]=0,0
    g.stash[.Egg],g.stash[.Sunflower]=17,6
    return g
}

@(test)
workshop_outputs_survive_reopen_and_sell :: proc(t:^testing.T) {
    g:=at_workshop();original:=g
    r:farm.Paired_Batch_Review
    quote:=farm.paired_batch_quote(&g,0,4,2,3)
    testing.expect(t,quote.status==.Ready && quote.outputs==[2]farm.Item{.Bread,.Sunflower_Crunch})
    testing.expect(t,quote.needs[.Wheat]==7 && quote.needs[.Egg]==5 && quote.needs[.Sunflower]==3)
    testing.expect(t,farm.paired_batch_begin(&g,&r,0,4,2,3)==.Reviewed && g==original)
    testing.expect(t,farm.paired_batch_confirm(&g,&r,0,4,2,3)==.Reviewed && g==original)
    r.wait_release=false
    testing.expect(t,farm.paired_batch_confirm(&g,&r,0,4,2,3)==.Done)
    expected:=original.inv
    expected[.Wheat],expected[.Egg],expected[.Sunflower]=0,0,0
    expected[.Bread],expected[.Sunflower_Crunch]=2,3
    testing.expect(t,g.inv==expected && g.stash==original.stash && g.coins==original.coins &&
        g.plots==original.plots && g.animals==original.animals && g.quests==original.quests)
    paid:=g
    testing.expect(t,farm.paired_batch_confirm(&g,&r,0,4,2,3)!=.Done && g==paid)

    // A generated payload, not a live save: reopen into a clean game and use
    // the ordinary Market sale. This proves outputs enter the actual economy.
    payload,status:=farm.save_payload(&g);defer delete(payload)
    fresh:=farm.new_game()
    testing.expect(t,status==.OK && farm.save_apply(&fresh,payload)==.OK)
    testing.expect(t,fresh.inv==expected && fresh.stash==g.stash && fresh.coins==g.coins && fresh.quests==g.quests)
    fresh.area,fresh.panel=.Town,.Market
    unit_price:=farm.sell_price(&fresh,.Sunflower_Crunch)
    testing.expect(t,unit_price>0 && farm.sell(&fresh,.Sunflower_Crunch,2))
    expected[.Sunflower_Crunch]=1
    testing.expect(t,fresh.inv==expected && fresh.stash==original.stash && fresh.coins==g.coins+2*unit_price)
}

@(test)
rejected_review_never_leaks_into_a_save_payload :: proc(t:^testing.T) {
    g:=at_workshop()
    g.inv[.Egg]=4 // One short; the chest has 17 spare eggs.
    g.inv[.Bread]=farm.INV_LIMIT-2;g.inv[.Sunflower_Crunch]=farm.INV_LIMIT-3
    before,status:=farm.save_payload(&g);defer delete(before)
    r:farm.Paired_Batch_Review
    q:=farm.paired_batch_quote(&g,0,4,2,3)
    testing.expect(t,q.status==.Short && q.shortages[.Egg]==1 && q.overflow[.Bread]==0 && q.overflow[.Sunflower_Crunch]==0)
    testing.expect(t,farm.paired_batch_begin(&g,&r,0,4,2,3)==.Short)
    testing.expect(t,farm.paired_batch_confirm(&g,&r,0,4,2,3)!=.Done)
    after,status2:=farm.save_payload(&g);defer delete(after)
    testing.expect(t,status==.OK && status2==.OK && bytes.equal(before,after))

    g.inv[.Egg]=5 // Both outputs exactly fit; arm but never apply on preview.
    testing.expect(t,farm.paired_batch_begin(&g,&r,0,4,2,3)==.Reviewed)
    farm.paired_batch_cancel(&r)
    snapshot:=g
    testing.expect(t,farm.paired_batch_confirm(&g,&r,0,4,2,3)!=.Done && g==snapshot)
    testing.expect(t,farm.paired_batch_begin(&g,&r,0,4,2,3)==.Reviewed)
    g.inv[.Sunflower_Crunch]+=1 // One output no longer fits.
    changed:=g;r.wait_release=false
    testing.expect(t,farm.paired_batch_confirm(&g,&r,0,4,2,3)==.Stale && g==changed)
    blocked:=farm.paired_batch_quote(&g,0,4,2,3)
    testing.expect(t,blocked.status==.No_Room && blocked.overflow[.Sunflower_Crunch]==1)
    g.inv[.Sunflower_Crunch]-=1
    testing.expect(t,farm.paired_batch_confirm(&g,&r,0,4,2,3)!=.Done)
    testing.expect(t,farm.paired_batch_begin(&g,&r,0,4,2,3)==.Reviewed)
    r.wait_release=false
    testing.expect(t,farm.paired_batch_confirm(&g,&r,0,4,2,3)==.Done)
    testing.expect(t,g.inv[.Bread]==farm.INV_LIMIT && g.inv[.Sunflower_Crunch]==farm.INV_LIMIT &&
        g.inv[.Wheat]==0 && g.inv[.Egg]==0 && g.inv[.Sunflower]==0 && g.stash[.Egg]==17)
}

@(test)
default_pair_matches_the_original_two_recipe_economy :: proc(t:^testing.T) {
    pair:=at_workshop();singles:=pair
    r:farm.Paired_Batch_Review
    testing.expect(t,farm.paired_batch_begin(&pair,&r,0,4,1,1)==.Reviewed)
    r.wait_release=false
    testing.expect(t,farm.paired_batch_confirm(&pair,&r,0,4,1,1)==.Done)
    testing.expect(t,farm.craft(&singles,.Bread) && farm.craft(&singles,.Sunflower_Crunch))
    testing.expect(t,pair.inv==singles.inv && pair.stash==singles.stash && pair.coins==singles.coins)
}
