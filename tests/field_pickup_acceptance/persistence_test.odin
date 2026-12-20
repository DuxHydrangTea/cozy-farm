package field_prep_pickup_acceptance

import "core:testing"
import farm "../../src/cozy_farm"

// No paths or actual saves; use the production V6 serializer and loader with
// a generated farm. Native window/input and disk-reopen runs are separate.
from_chest :: proc(t:^testing.T)->(s:farm.Session) {
    s.game=farm.new_game()
    g:=&s.game
    g.level=2;g.player=farm.FARM_CHEST_POS
    g.inv[.Wheat_Seed]=1;g.inv[.Berry_Seed]=0;g.inv[.Fertilizer]=1
    g.stash[.Wheat_Seed]=6;g.stash[.Berry_Seed]=4;g.stash[.Fertilizer]=3
    // Unrelated high-value stock is deliberately present on both sides.
    g.inv[.Moon_Preserve]=2;g.stash[.Moon_Preserve]=3
    d:=farm.Field_Draft{focus=.Wheat}
    d.plots[.Wheat]=3;d.fertilized[.Wheat]=2;d.plots[.Berry]=2
    testing.expect(t,farm.field_prep_keep(g,&d,&s.field_prep))
    testing.expect(t,farm.field_prep_mark(g,&s.field_prep,.Wheat,false,1))
    g.panel=.Chest
    testing.expect(t,farm.field_prep_entry_scope(&s))
    farm.field_prep_show(&s)
    testing.expect(t,g.panel==.Field_Prep && s.field_prep.back==.Chest)
    return
}

same_payload :: proc(t:^testing.T,g:^farm.Game,previous:[]byte,why:string) {
    payload,status:=farm.save_payload(g);defer delete(payload)
    testing.expect(t,status==.OK && string(payload)==string(previous),why)
}

@(test)
explicit_pickup_survives_save_roundtrip_but_consent_does_not :: proc(t:^testing.T) {
    s:=from_chest(t);g:=&s.game
    before:=g^
    payload,ok:=farm.save_payload(g);defer delete(payload)
    testing.expect(t,ok==.OK)
    p:=farm.field_prep_pickup_plan(&s)
    testing.expect(t,p.status==.Ready && p.kinds==3 && p.total==4 &&
        p.amounts[.Wheat_Seed]==1 && p.amounts[.Berry_Seed]==2 && p.amounts[.Fertilizer]==1)
    testing.expect(t,farm.field_prep_pickup_begin(&s)==.Reviewed)
    same_payload(t,g,payload,"preview changes no persisted state")
    // A restored game never resumes an armed pickup; it needs a new kept list.
    restored:=farm.Session{game=farm.new_game()}
    testing.expect(t,farm.save_apply(&restored.game,payload)==.OK && !restored.field_prep.kept &&
        restored.game.panel==.None && farm.field_prep_pickup_plan(&restored).status!=.Ready)
    testing.expect(t,farm.field_prep_pickup_confirm(&s)!=.Done)
    same_payload(t,g,payload,"opening gesture cannot transfer")
    s.field_prep.pickup.wait_release=false
    testing.expect(t,farm.field_prep_pickup_confirm(&s)==.Done)
    expected:=before
    expected.inv[.Wheat_Seed]+=1;expected.stash[.Wheat_Seed]-=1
    expected.inv[.Berry_Seed]+=2;expected.stash[.Berry_Seed]-=2
    expected.inv[.Fertilizer]+=1;expected.stash[.Fertilizer]-=1
    post,status:=farm.save_payload(g);defer delete(post)
    testing.expect(t,status==.OK)
    same_payload(t,&expected,post,"only the six expected inventory/chest cells changed")
    for item in farm.Item {
        testing.expect(t,g.inv[item]+g.stash[item]==before.inv[item]+before.stash[item],"stock conservation for each item")
    }
    again:=farm.Session{game=farm.new_game()}
    testing.expect(t,farm.save_apply(&again.game,post)==.OK && again.game.inv==expected.inv &&
        again.game.stash==expected.stash && !again.field_prep.kept && again.game.panel==.None)
    testing.expect(t,s.field_prep.done_plain[.Wheat]==1 && s.field_prep.done_amended[.Wheat]==0 &&
        s.field_prep.plan.plots[.Wheat]==3 && s.field_prep.plan.fertilized[.Wheat]==2)
    testing.expect(t,farm.field_prep_pickup_plan(&s).status!=.Ready)
    testing.expect(t,farm.field_prep_pickup_confirm(&s)!=.Done)
    same_payload(t,g,post,"repeat confirm cannot double-transfer")
}

@(test)
reviewed_chest_contribution_is_atomic_not_an_automatic_purchase :: proc(t:^testing.T) {
    s:=from_chest(t);g:=&s.game
    g.stash[.Berry_Seed]=1 // two required, only one currently in the chest
    g.coins=0
    shown:=farm.field_prep_pickup_plan(&s)
    testing.expect(t,shown.status==.Ready && shown.amounts[.Berry_Seed]==1 && shown.total==3)
    testing.expect(t,farm.field_prep_pickup_begin(&s)==.Reviewed)
    // Someone moved the last berry seed before confirm. Do not transfer the
    // other, still valid rows without a fresh review.
    g.stash[.Berry_Seed]=0
    unrelated,ok:=farm.save_payload(g);defer delete(unrelated)
    testing.expect(t,ok==.OK)
    s.field_prep.pickup.wait_release=false
    testing.expect(t,farm.field_prep_pickup_confirm(&s)!=.Done)
    same_payload(t,g,unrelated,"stale row aborts the whole previously reviewed contribution")
    next:=farm.field_prep_pickup_plan(&s)
    testing.expect(t,next.status==.Ready && next.kinds==2 && next.total==2 && next.amounts[.Berry_Seed]==0)
    testing.expect(t,farm.field_prep_pickup_begin(&s)==.Reviewed)
    s.field_prep.pickup.wait_release=false
    testing.expect(t,farm.field_prep_pickup_confirm(&s)==.Done)
    v:=farm.field_prep_copy_view(g,&s.field_prep)
    testing.expect(t,g.coins==0 && g.inv[.Berry_Seed]==0 && v.rows[.Berry].buy==2 &&
        v.seed_fetch==0 && v.fert_fetch==0,"remaining unstocked seeds still require separate player action")
}

@(test)
cancel_then_read_only_origins_and_distance_never_touch_stock :: proc(t:^testing.T) {
    s:=from_chest(t);g:=&s.game
    payload,ok:=farm.save_payload(g);defer delete(payload)
    testing.expect(t,ok==.OK && farm.field_prep_pickup_begin(&s)==.Reviewed)
    farm.field_prep_pickup_cancel(&s)
    testing.expect(t,farm.field_prep_pickup_confirm(&s)!=.Done)
    same_payload(t,g,payload,"cancel leaves both inventories and persistent state alone")
    origins:=[2]farm.Panel{.Calendar,.Seeds}
    for panel in origins {
        s.field_prep.back=panel
        testing.expect(t,farm.field_prep_pickup_begin(&s)!=.Reviewed && farm.field_prep_pickup_confirm(&s)!=.Done)
    }
    same_payload(t,g,payload,"Calendar and town Seeds are not remote chest access")
    s.field_prep.back=.Chest;g.player=farm.FARM_CHEST_POS+{farm.FARM_CHEST_RADIUS+1,0}
    expected,st:=farm.save_payload(g);defer delete(expected)
    testing.expect(t,st==.OK && farm.field_prep_pickup_begin(&s)!=.Reviewed)
    same_payload(t,g,expected,"being outside chest range cannot transfer anything")
}
