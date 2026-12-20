package cozy_workday_routes

import "core:math"
import "core:testing"
import farm "../../src/cozy_farm"

@(test)
pickup_then_visit_and_work_a_plot :: proc(t:^testing.T) {
    s:=farm.Session{game=farm.new_game()}
    g:=&s.game;g.player=farm.FARM_CHEST_POS;g.slot=0
    g.inv[.Wheat_Seed]=0;g.stash[.Wheat_Seed]=3
    g.plots[1]={crop=.Berry,growth=1}
    g.plots[2]={crop=.Wheat,growth=0.2}
    s.field_draft.focus=.Wheat;s.field_draft.plots[.Wheat]=1
    testing.expect(t,farm.field_prep_keep(g,&s.field_draft,&s.field_prep))
    g.panel=.Chest
    testing.expect(t,farm.field_prep_entry_scope(&s))
    farm.field_prep_show(&s)
    testing.expect(t,farm.field_prep_pickup_begin(&s)==.Reviewed)
    s.field_prep.pickup.wait_release=false
    testing.expect(t,farm.field_prep_pickup_confirm(&s)==.Done && g.inv[.Wheat_Seed]==1 && g.stash[.Wheat_Seed]==2)
    g.panel=.Farm_Chores;s.chores.filter=.Ready
    g.guide.pin=.Farm_Gate
    old:=g^;old_walk:=s.walk_path
    plan:=farm.farm_chores_visit_plan(g,false)
    testing.expect(t,plan.route.found && plan.mark.target.kind==.Plot && plan.mark.target.index==1)
    if !plan.route.found {return}
    testing.expect(t,farm.farm_chores_visit_apply(&s))
    testing.expect(t,s.chores.marker==plan.mark && g.panel==.None && g.player==old.player &&
        g.clock==old.clock && g.coins==old.coins && g.inv==old.inv && g.stash==old.stash && g.plots==old.plots)
    testing.expect(t,g.guide.pin==.Farm_Gate && s.walk_path==old_walk)
    // Follow the solver's actual segments with collision-aware footsteps.
    // This test drives movement; selecting the job does not move the player.
    for goal in plan.route.points[:plan.route.count] {
        from:=g.player
        steps:=max(1,int(math.sqrt(farm.distance_sq(from,goal))/6)+1)
        for j in 1..=steps {
            p:=goal if j==steps else from+(goal-from)*(f32(j)/f32(steps))
            farm.slide_footstep(g,p-g.player)
        }
        testing.expect(t,farm.distance_sq(g.player,goal)<0.01)
    }
    testing.expect(t,farm.distance_sq(g.player,plan.approach)<0.01 && g.inv==old.inv)
    target:=farm.target_at(g,g.player)
    testing.expect(t,target==plan.mark.target)
    if target!=plan.mark.target {return}
    _=farm.apply_target(&s,target,true)
    testing.expect(t,g.plots[1].crop==.None && g.plots[2]==old.plots[2] && g.inv[.Berry]>old.inv[.Berry])
    testing.expect(t,g.inv[.Wheat_Seed]==1 && g.stash[.Wheat_Seed]==2 && g.coins==old.coins && g.guide.pin==.Farm_Gate)
    farm.farm_chores_prune(&s)
    testing.expect(t,s.chores.marker.target.kind==.None)
    bytes,ok:=farm.save_payload(g);defer delete(bytes)
    fresh:=farm.Session{game=farm.new_game()}
    testing.expect(t,ok==.OK && farm.save_apply(&fresh.game,bytes)==.OK && fresh.game.inv==g.inv &&
        fresh.game.stash==g.stash && fresh.game.plots==g.plots && fresh.chores.marker.target.kind==.None &&
        !fresh.field_prep.kept)
}

@(test)
optional_delivery_is_real_but_disposable :: proc(t:^testing.T) {
    // The ordinary farm cannot launch this giveaway, even with the board flag set.
    real:=farm.Session{game=farm.new_game(),practice_enabled=true}
    real.game.save_profile="orchard-qa";before:=real.game
    farm.practice_launch(&real,.Neighbors)
    testing.expect(t,real.game==before && !real.practice.active)
    s:=farm.Session{game=farm.new_game(),practice_enabled=true}
    s.game.demo_mode=true;s.game.vi_ui=true
    farm.practice_launch(&s,.Neighbors)
    g:=&s.game;offered:=g.quests.records[0][0];start_coins:=g.coins;start_inv:=g.inv
    testing.expect(t,farm.practice_neighbor_active(&s) && offered.status==.Offered && offered.qty>0 && g.inv[offered.item]>=offered.qty)
    farm.npc_open(g,0);farm.quest_action(g,0,0)
    testing.expect(t,g.quests.records[0][0].status==.Active && g.coins==start_coins && g.inv==start_inv)
    farm.quest_close_panel(g);farm.practice_neighbor_finish(&s,.NPC)
    testing.expect(t,s.practice.neighbor_complete && g.quests.records[0][0].status==.Active)
    farm.npc_open(g,0);farm.quest_action(g,0,0)
    testing.expect(t,g.quests.records[0][0].status==.Complete && g.coins==start_coins+offered.reward)
    for item in farm.Item {
        paid:=offered.qty if item==offered.item else 0
        testing.expect(t,g.inv[item]==start_inv[item]-paid)
    }
    paid_coins,paid_inv:=g.coins,g.inv
    farm.quest_action(g,0,0)
    testing.expect(t,g.coins==paid_coins && g.inv==paid_inv)
    farm.practice_launch(&s,.Neighbors)
    testing.expect(t,s.game.coins==start_coins && s.game.inv==start_inv && !s.practice.neighbor_complete &&
        s.game.save_profile=="" && s.game.save_token=={} && s.game.quests.records[0][0].status==.Offered)
    testing.expect(t,real.game==before)
}
