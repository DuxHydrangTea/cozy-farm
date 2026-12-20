// Standalone generated-inventory tests: odin test tests/paired_workshop_batch
package paired_workshop_batch_tests

import "core:testing"
import farm "../../src/cozy_farm"

@(private) workshop :: proc()->(g:farm.Game) {
    g=farm.new_game()
    g.area=.Farm;g.player=farm.PROCESS_POS;g.panel=.Processor
    g.level=3;g.day=11
    g.inv[.Wheat]=7;g.inv[.Egg]=5;g.inv[.Sunflower]=3
    g.stash[.Wheat]=20;g.stash[.Egg]=20;g.stash[.Sunflower]=20
    return
}

@(test)
distinct_imbalanced_quantities_and_legacy_parity :: proc(t:^testing.T) {
    g:=workshop()
    before:=g
    q:=farm.paired_batch_quote(&g,0,4,2,3)
    testing.expect(t,q.status==.Ready && q.counts==[2]int{2,3} &&
        q.outputs==[2]farm.Item{.Bread,.Sunflower_Crunch})
    testing.expect(t,q.needs[.Wheat]==7 && q.needs[.Egg]==5 && q.needs[.Sunflower]==3 &&
        q.produces[.Bread]==2 && q.produces[.Sunflower_Crunch]==3 && g==before)
    old:=farm.paired_workshop_quote(&g,0,4)
    single:=farm.paired_batch_quote(&g,0,4,1,1)
    testing.expect(t,old.status==.Ready && single.status==.Ready && old.needs==single.needs &&
        old.outputs==single.outputs && single.produces[.Bread]==1 && single.produces[.Sunflower_Crunch]==1)
    reverse:=farm.paired_batch_quote(&g,4,0,3,2)
    testing.expect(t,reverse.status==.Ready && reverse.needs==q.needs && reverse.produces==q.produces)
}

@(test)
cofit_outcomes_do_not_borrow_or_reduce :: proc(t:^testing.T) {
    g:=workshop()
    g.inv[.Wheat]=6;g.inv[.Egg]=3
    g.inv[.Bread]=farm.INV_LIMIT-1;g.inv[.Sunflower_Crunch]=farm.INV_LIMIT-2
    q:=farm.paired_batch_quote(&g,0,4,2,3)
    testing.expect(t,q.status==.Short && q.shortages[.Wheat]==1 && q.shortages[.Egg]==2 &&
        q.overflow[.Bread]==1 && q.overflow[.Sunflower_Crunch]==1)
    before:=g
    review:farm.Paired_Batch_Review
    testing.expect(t,farm.paired_batch_begin(&g,&review,0,4,2,3)==.Short &&
        farm.paired_batch_confirm(&g,&review,0,4,2,3)==.Not_Chosen && g==before)
    g.inv[.Wheat]=7;g.inv[.Egg]=5
    testing.expect(t,farm.paired_batch_quote(&g,0,4,2,3).status==.No_Room)
    g.inv[.Bread]-=1
    q=farm.paired_batch_quote(&g,0,4,2,3)
    testing.expect(t,q.status==.No_Room && q.overflow[.Bread]==0 && q.overflow[.Sunflower_Crunch]==1)
    g.inv[.Sunflower_Crunch]-=1
    testing.expect(t,farm.paired_batch_quote(&g,0,4,2,3).status==.Ready)
}

@(test)
one_fresh_release_and_one_commit :: proc(t:^testing.T) {
    g:=workshop()
    g.inv[.Bread]=farm.INV_LIMIT-2;g.inv[.Sunflower_Crunch]=farm.INV_LIMIT-3
    before:=g
    review:farm.Paired_Batch_Review
    testing.expect(t,farm.paired_batch_begin(&g,&review,0,4,2,3)==.Reviewed && review.wait_release && g==before)
    quote:=review.quote
    testing.expect(t,farm.paired_batch_begin(&g,&review,0,4,1,1)==.Reviewed && review.quote==quote && g==before)
    testing.expect(t,farm.paired_batch_confirm(&g,&review,0,4,2,3)==.Reviewed && g==before)
    review.wait_release=false
    testing.expect(t,farm.paired_batch_confirm(&g,&review,0,4,2,3)==.Done)
    expected:=before
    expected.inv[.Wheat]=0;expected.inv[.Egg]=0;expected.inv[.Sunflower]=0
    expected.inv[.Bread]=farm.INV_LIMIT;expected.inv[.Sunflower_Crunch]=farm.INV_LIMIT
    testing.expect(t,g==expected && review==(farm.Paired_Batch_Review{}) &&
        farm.paired_batch_confirm(&g,&review,0,4,2,3)==.Not_Chosen && g==expected)
    g=workshop()
    testing.expect(t,farm.paired_batch_begin(&g,&review,0,4,2,3)==.Reviewed)
    farm.paired_batch_cancel(&review)
    testing.expect(t,farm.paired_batch_confirm(&g,&review,0,4,2,3)==.Not_Chosen && g==workshop())
}

@(test)
stale_recipe_quantities_and_exact_related_state :: proc(t:^testing.T) {
    g:=workshop()
    review:farm.Paired_Batch_Review
    for scenario in 0..<7 {
        g=workshop()
        testing.expect(t,farm.paired_batch_begin(&g,&review,0,4,2,3)==.Reviewed)
        a,b,n,m:=0,4,2,3
        switch scenario {
        case 0: g.inv[.Wheat]+=1 // Remains feasible, but is no longer the reviewed snapshot.
        case 1: g.inv[.Bread]+=1
        case 2: g.level+=1
        case 3: g.player.x+=1 // Still in reach.
        case 4: m=2
        case 5: b=3
        case 6: g.day+=1
        }
        before:=g
        testing.expect(t,farm.paired_batch_confirm(&g,&review,a,b,n,m)==.Stale &&
            g==before && review==(farm.Paired_Batch_Review{}))
    }
    g=workshop()
    testing.expect(t,farm.paired_batch_begin(&g,&review,0,4,2,3)==.Reviewed)
    g.inv[.Berry]=4;g.stash[.Wheat]=19
    review.wait_release=false
    testing.expect(t,farm.paired_batch_confirm(&g,&review,0,4,2,3)==.Done &&
        g.inv[.Berry]==4 && g.stash[.Wheat]==19)
}

@(test)
workshop_reach_distinct_recipes_and_bounds :: proc(t:^testing.T) {
    g:=workshop()
    testing.expect(t,farm.paired_batch_quote(&g,0,0,1,1).status==.Not_Chosen &&
        farm.paired_batch_quote(&g,-1,4,1,1).status==.Not_Chosen)
    testing.expect(t,farm.paired_batch_quote(&g,0,4,0,3).status==.Invalid_Count &&
        farm.paired_batch_quote(&g,0,4,1<<30,3).status==.Invalid_Count &&
        farm.paired_batch_quote(&g,0,4,2,farm.PAIRED_BATCH_MAX+1).status==.Invalid_Count)
    g.level=2
    testing.expect(t,farm.paired_batch_quote(&g,0,4,1,1).status==.Locked)
    g=workshop();g.player=farm.PROCESS_POS+{85,0}
    testing.expect(t,farm.paired_batch_quote(&g,0,4,2,3).status==.Ready)
    review:farm.Paired_Batch_Review
    testing.expect(t,farm.paired_batch_begin(&g,&review,0,4,2,3)==.Reviewed)
    g.player.x+=0.25
    before:=g
    testing.expect(t,farm.paired_batch_confirm(&g,&review,0,4,2,3)==.Stale && g==before &&
        farm.paired_batch_quote(&g,0,4,2,3).status==.Remote)
    g=workshop();g.area=.Town
    testing.expect(t,farm.paired_batch_quote(&g,0,4,2,3).status==.Remote)
    g=workshop();g.panel=.Recipes
    testing.expect(t,farm.paired_batch_quote(&g,0,4,2,3).status==.Remote)
    g=workshop();g.inv[.Wheat]=15;g.inv[.Egg]=10;g.inv[.Sunflower]=5
    q:=farm.paired_batch_quote(&g,0,4,5,5)
    testing.expect(t,q.status==.Ready && q.needs[.Wheat]==15 && q.needs[.Egg]==10 &&
        q.needs[.Sunflower]==5 && q.produces[.Bread]==5 && q.produces[.Sunflower_Crunch]==5)
}
