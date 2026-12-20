// Standalone unit checks against generated animals and bag: odin test tests/care_collect_fit
package care_collect_fit_tests

import "core:testing"
import farm "../../src/cozy_farm"

@(private) enclosure :: proc()->(s:farm.Session) {
    s.game=farm.new_game()
    g:=&s.game
    g.area=.Farm;g.panel=.Animal_Care;g.player=farm.pen_pos(.Chicken)
    g.level=4;g.day=12;g.clock=110
    g.inv[.Egg]=farm.INV_LIMIT-2;g.inv[.Fertilizer]=farm.INV_LIMIT-2
    g.stash[.Egg]=3;g.stash[.Fertilizer]=4
    g.animals[0]={kind=.Chicken,progress=1}
    g.animals[1]={kind=.Duck,progress=1}
    g.animals[2]={kind=.Chicken}
    g.animals[3]={kind=.Chicken,progress=1}
    g.animals[4]={kind=.Chicken,feed=7,progress=0.85}
    g.animals[6]={kind=.Chicken,progress=1}
    return
}

@(test)
stable_subset_and_real_effects :: proc(t:^testing.T) {
    s:=enclosure()
    s.game.save_feedback.active=true
    before:=s.game
    q:=farm.care_collect_fit_quote(&s.game,.Chicken)
    testing.expect(t,q.status==.Ready && q.product==.Egg && q.ready==3 && q.fit==2 && q.left==1 &&
        q.product_room==2 && q.fertilizer_room==2 && q.slots[0]==0 && q.slots[1]==3 && q.slots[2]==6)
    testing.expect(t,s.game==before && s.journey.count==0 && s.pen_fx[.Chicken].kind==.None)
    testing.expect(t,farm.care_collect_fit_apply(&s,q)==.Done)
    expected:=before
    expected.inv[.Egg]+=2;expected.inv[.Fertilizer]+=2
    expected.animals[0].progress=0;expected.animals[3].progress=0
    // The ordinary tell also logs this receipt in Recent Notices and clears
    // any old save-feedback overlay; assert those exact effects, not a mask.
    receipt:="Collected 2 Egg and 2 fertilizer. 1 still ready."
    farm.tell(&expected,receipt)
    testing.expect(t,s.game==expected && s.game.animals[6].progress==1)
    testing.expect(t,s.game.notice==receipt && s.game.notice_t==3.5 && !s.game.save_feedback.active)
    visible,n:=farm.log_visible(&s.journey)
    eggs,amendment:=0,0
    for i in 0..<n {
        event:=visible[i]
        testing.expect(t,event.kind==.Item && event.source==.Farm && event.day==before.day)
        if event.item==.Egg {eggs+=event.delta}
        if event.item==.Fertilizer {amendment+=event.delta}
    }
    testing.expect(t,n==2 && eggs==2 && amendment==2 &&
        s.pen_fx[.Chicken]==farm.Pen_Fx{.Collected,.Egg,2,farm.PEN_FX_SECONDS})
    no_duplicate:=s.game
    log_snapshot:=s.journey
    testing.expect(t,farm.care_collect_fit_apply(&s,q)==.Stale && s.game==no_duplicate && s.journey==log_snapshot)
}

@(test)
cofit_of_separate_stacks_and_original_actions :: proc(t:^testing.T) {
    s:=enclosure();g:=&s.game
    g.inv[.Egg]=farm.INV_LIMIT
    testing.expect(t,farm.care_collect_fit_quote(g,.Chicken).status==.No_Room)
    g.inv[.Egg]=farm.INV_LIMIT-2;g.inv[.Fertilizer]=farm.INV_LIMIT
    testing.expect(t,farm.care_collect_fit_quote(g,.Chicken).status==.No_Room)
    g.inv[.Fertilizer]=farm.INV_LIMIT-1
    q:=farm.care_collect_fit_quote(g,.Chicken)
    testing.expect(t,q.status==.Ready && q.fit==1 && q.product_room==2 && q.fertilizer_room==1)
    saved:=g^
    farm.farm_animals(g,.Chicken,.None,true)
    testing.expect(t,g.animals==saved.animals && g.inv==saved.inv && g.stash==saved.stash,
        "legacy Shift is still all-or-nothing when only part fits")
    farm.farm_animals(g,.Chicken,.None,false)
    testing.expect(t,g.animals[0].progress==0 && g.animals[3].progress==1 && g.animals[6].progress==1 &&
        g.inv[.Egg]==saved.inv[.Egg]+1 && g.inv[.Fertilizer]==saved.inv[.Fertilizer]+1,
        "legacy single collection still resets the first ready animal")
    g^=saved
    g.inv[.Egg]=farm.INV_LIMIT-3;g.inv[.Fertilizer]=farm.INV_LIMIT-3
    testing.expect(t,farm.care_collect_fit_quote(g,.Chicken).status==.All_Fit)
    farm.farm_animals(g,.Chicken,.None,true)
    testing.expect(t,g.inv[.Egg]==farm.INV_LIMIT && g.inv[.Fertilizer]==farm.INV_LIMIT &&
        g.animals[0].progress==0 && g.animals[3].progress==0 && g.animals[6].progress==0)
}

@(test)
scope_and_exact_reach :: proc(t:^testing.T) {
    s:=enclosure();g:=&s.game
    g.player=farm.pen_pos(.Chicken)+{0,90}
    testing.expect(t,farm.care_collect_fit_quote(g,.Chicken).status==.Ready)
    g.player.y+=0.25
    testing.expect(t,farm.care_collect_fit_quote(g,.Chicken).status==.Remote)
    g.player=farm.pen_pos(.Duck)
    testing.expect(t,farm.care_collect_fit_quote(g,.Chicken).status==.Remote)
    g.player=farm.pen_pos(.Chicken);g.area=.Town
    testing.expect(t,farm.care_collect_fit_quote(g,.Chicken).status==.Remote)
    g.area=.Farm;g.panel=.Ledger
    testing.expect(t,farm.care_collect_fit_quote(g,.Chicken).status==.Unavailable)
    g.panel=.Animal_Care;g.level=0
    testing.expect(t,farm.care_collect_fit_quote(g,.Bee).status==.Locked)
    g.level=4
    g.animals[0].progress=0.9999;g.animals[3].progress=0.6;g.animals[6].progress=0
    testing.expect(t,farm.care_collect_fit_quote(g,.Chicken).status==.Nothing_Ready,
        "paid residue and other unfinished products never become ready")
}

@(test)
stale_quote_never_moves_or_logs_stock :: proc(t:^testing.T) {
    for scenario in 0..<10 {
        s:=enclosure()
        g:=&s.game
        q:=farm.care_collect_fit_quote(g,.Chicken)
        switch scenario {
        case 0: g.animals[0].progress=0.6
        case 1: g.animals[4].feed-=1 // Same capacity and still producing.
        case 2: g.animal_roster_revision+=1
        case 3: g.inv[.Egg]-=1 // Fertilizer is still the limiting stack.
        case 4: g.inv[.Fertilizer]+=1
        case 5: g.player.x+=1 // Even a different position still in reach is a new offer.
        case 6: s.care_index=1
        case 7: s.rehome.open=true
        case 8: s.window_pause.blocked=true
        case 9: g.day+=1
        }
        before:=g^
        testing.expect(t,farm.care_collect_fit_apply(&s,q)==.Stale &&
            g^==before && s.journey.count==0 && s.pen_fx[.Chicken].kind==.None)
    }
    s:=enclosure()
    q:=farm.care_collect_fit_quote(&s.game,.Chicken)
    s.game.inv[.Wheat]=11
    s.game.animals[1].feed=2 // Other species, not part of this pen quote.
    testing.expect(t,farm.care_collect_fit_apply(&s,q)==.Done && s.game.inv[.Wheat]==11 && s.game.animals[1].feed==2)
}
