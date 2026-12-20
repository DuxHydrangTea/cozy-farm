// Standalone, uses generated in-memory state only: odin test tests/field_prep_pickup_model
package cozy_field_prep_pickup_tests

import "core:testing"
import farm "../../src/cozy_farm"

@(private) field_prep_pickup_fixture :: proc()->(s:farm.Session) {
    s.game=farm.new_game()
    g:=&s.game
    g.day=2;g.level=1;g.player=farm.FARM_CHEST_POS
    g.inv[.Wheat_Seed]=1
    g.inv[.Berry_Seed]=0
    g.inv[.Fertilizer]=1
    g.stash[.Wheat_Seed]=5
    g.stash[.Berry_Seed]=1
    g.stash[.Fertilizer]=7
    g.stash[.Egg]=3
    d:=farm.Field_Draft{focus=.Wheat}
    d.plots[.Wheat],d.plots[.Berry]=3,2
    d.fertilized[.Wheat],d.fertilized[.Berry]=1,2
    if farm.field_prep_keep(g,&d,&s.field_prep) {
        g.panel,s.field_prep.back=.Field_Prep,.Chest
    }
    return
}

@(test)
test_field_prep_pickup_atomic :: proc(t:^testing.T) {
    s:=field_prep_pickup_fixture()
    before,checklist:=s.game,s.field_prep
    q:=farm.field_prep_pickup_plan(&s)
    testing.expect(t,q.status==.Ready && q.kinds==3 && q.total==5)
    testing.expect(t,q.amounts[.Wheat_Seed]==2 && q.amounts[.Berry_Seed]==1 && q.amounts[.Fertilizer]==2)
    testing.expect(t,q.amounts[.Egg]==0 && s.game==before && s.field_prep==checklist)
    testing.expect(t,farm.field_prep_pickup_begin(&s)==.Reviewed && s.game==before)
    testing.expect(t,farm.field_prep_pickup_begin(&s)==.Reviewed && s.field_prep.pickup.plan==q && s.game==before)
    testing.expect(t,s.field_prep.pickup.wait_release &&
        farm.field_prep_pickup_confirm(&s)==.Reviewed && s.game==before)
    s.field_prep.pickup.wait_release=false
    testing.expect(t,farm.field_prep_pickup_confirm(&s)==.Done)
    expected:=before
    for item in farm.Item {
        expected.inv[item]+=q.amounts[item]
        expected.stash[item]-=q.amounts[item]
    }
    v:=farm.field_prep_copy_view(&s.game,&s.field_prep)
    testing.expect(t,s.game==expected && s.field_prep==checklist &&
        v.rows[.Berry].buy==1 && v.rows[.Berry].fetch==0 && v.fert_fetch==0)
    testing.expect(t,farm.field_prep_pickup_confirm(&s)==.Unavailable && s.game==expected &&
        farm.field_prep_pickup_plan(&s).status==.Nothing)
}

@(test)
test_field_prep_pickup_local_scope :: proc(t:^testing.T) {
    s:=field_prep_pickup_fixture()
    g:=&s.game
    g.player=farm.FARM_CHEST_POS+{farm.FARM_CHEST_RADIUS,0}
    testing.expect(t,farm.field_prep_pickup_plan(&s).status==.Ready)
    testing.expect(t,farm.field_prep_pickup_begin(&s)==.Reviewed)
    g.player.x+=0.25
    before:=g^
    testing.expect(t,farm.field_prep_pickup_confirm(&s)==.Stale && g^==before)
    testing.expect(t,farm.field_prep_pickup_plan(&s).status==.Remote)
    g.player=farm.FARM_CHEST_POS
    testing.expect(t,farm.field_prep_pickup_begin(&s)==.Reviewed)
    g.area=.Town;before=g^
    testing.expect(t,farm.field_prep_pickup_plan(&s).status==.Remote &&
        farm.field_prep_pickup_confirm(&s)==.Stale && g^==before)
    g.area=.Farm
    other_panels:=[3]farm.Panel{.Calendar,.Seeds,.Field_Draft}
    for not_the_chest in other_panels {
        s.field_prep.back=not_the_chest
        testing.expect(t,farm.field_prep_pickup_plan(&s).status==.Unavailable)
    }
    s.field_prep.back=.Chest
    s.chest_review.armed=true
    testing.expect(t,farm.field_prep_pickup_plan(&s).status==.Unavailable)
    s.chest_review.armed=false
    g.panel=.Chest
    testing.expect(t,farm.field_prep_pickup_plan(&s).status==.Unavailable)
}

@(test)
test_field_prep_pickup_stale :: proc(t:^testing.T) {
    s:=field_prep_pickup_fixture()
    testing.expect(t,farm.field_prep_pickup_begin(&s)==.Reviewed)
    // Still enough wheat in the chest: identical quoted amounts do not make
    // a new stock snapshot equivalent to the previously presented review.
    s.game.stash[.Wheat_Seed]-=1
    before:=s.game
    testing.expect(t,farm.field_prep_pickup_begin(&s)==.Reviewed &&
        farm.field_prep_pickup_confirm(&s)==.Stale && s.game==before &&
        s.field_prep.pickup.plan.status==.Unavailable)
    testing.expect(t,farm.field_prep_pickup_begin(&s)==.Reviewed)
    testing.expect(t,farm.field_prep_mark(&s.game,&s.field_prep,.Wheat,false,1))
    testing.expect(t,farm.field_prep_pickup_confirm(&s)==.Stale && s.game==before)
    testing.expect(t,farm.field_prep_pickup_begin(&s)==.Reviewed)
    s.game.day+=1
    before=s.game
    testing.expect(t,farm.field_prep_pickup_confirm(&s)==.Stale && s.game==before &&
        farm.field_prep_pickup_plan(&s).phase==.Past)
    s=field_prep_pickup_fixture()
    testing.expect(t,farm.field_prep_pickup_begin(&s)==.Reviewed)
    s.game.inv[.Egg]=1;s.game.stash[.Egg]=23
    s.field_prep.pickup.wait_release=false
    testing.expect(t,farm.field_prep_pickup_confirm(&s)==.Done &&
        s.game.inv[.Egg]==1 && s.game.stash[.Egg]==23)
    s=field_prep_pickup_fixture()
    _=farm.field_prep_pickup_begin(&s)
    farm.field_prep_pickup_cancel(&s)
    testing.expect(t,farm.field_prep_pickup_confirm(&s)==.Unavailable)
}

@(test)
test_field_prep_pickup_feasibility :: proc(t:^testing.T) {
    s:=field_prep_pickup_fixture()
    g:=&s.game
    s.field_prep.plan.plots[.Wheat]=farm.FIELD_DRAFT_CAP
    testing.expect(t,farm.field_prep_pickup_begin(&s)==.Blocked &&
        s.field_prep.pickup.plan.status==.Unavailable)
    s=field_prep_pickup_fixture()
    g.inv[.Fertilizer]=farm.INV_LIMIT+1
    testing.expect(t,farm.field_prep_pickup_plan(&s).status==.Blocked)
    g.inv[.Fertilizer]=farm.INV_LIMIT
    g.inv[.Wheat_Seed]=farm.INV_LIMIT
    q:=farm.field_prep_pickup_plan(&s)
    testing.expect(t,q.status==.Ready && q.amounts[.Wheat_Seed]==0 && q.amounts[.Fertilizer]==0 && q.total==1)
    s=field_prep_pickup_fixture()
    g.day=farm.DAYS_PER_SEASON
    g.inv[.Wheat_Seed]=1
    g.stash[.Melon_Seed]=2
    d:=farm.Field_Draft{tomorrow=true,focus=.Melon}
    d.plots[.Melon]=2
    testing.expect(t,farm.field_prep_keep(g,&d,&s.field_prep))
    s.field_prep.back=.Chest
    future:=farm.field_prep_pickup_plan(&s)
    testing.expect(t,future.phase==.Future && future.status==.Unavailable &&
        farm.field_prep_pickup_begin(&s)==.Unavailable && g.inv[.Melon_Seed]==0 && g.stash[.Melon_Seed]==2)
    g.day+=1
    testing.expect(t,farm.field_prep_pickup_plan(&s).phase==.Today && farm.field_prep_pickup_begin(&s)==.Reviewed)
    s.field_prep.pickup.wait_release=false
    testing.expect(t,farm.field_prep_pickup_confirm(&s)==.Done && g.inv[.Melon_Seed]==2 &&
        g.stash[.Melon_Seed]==0 && g.day==farm.DAYS_PER_SEASON+1)
}
