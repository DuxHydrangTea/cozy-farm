package cozy_farm_runtime

test_journal_quest_transitions :: proc() {
    g:=new_game();g.demo_mode=true
    npc_update(&g,0)
    s:=Session{game=g}
    before:=log_probe(&s.game)
    _=quest_accept(&s.game,0,0)
    log_change(&s,before,.Quest)
    before=log_probe(&s.game)
    _=quest_accept(&s.game,0,0)
    log_change(&s,before,.Quest)
    out:=journal_day_summary(&s.journey,1)
    test_require(out.accepted==1 && out.events==1 && out.coin_in==0 && out.items.units_out==0,
        "Daybook records acceptance once without cash or bag changes")
    _=quest_accept(&s.game,1,0)
    q:=s.game.quests.records[0][0]
    s.game.clock=505
    before=log_probe(&s.game)
    finish_sleep(&s.game)
    log_change(&s,before,.Farm)
    test_require(journal_day_summary(&s.journey,2).expired==0,"sleep before the deadline records no expiration")
    s.game.coins=Q_COINS_MAX-q.reward;s.game.inv[q.item]=q.qty
    before=log_probe(&s.game)
    delivered:=quest_deliver(&s.game,0,0)
    log_change(&s,before,.Quest)
    s.journey.filter=.Quest
    rows,n:=log_visible(&s.journey)
    out=journal_day_summary(&s.journey,2)
    test_require(delivered && s.game.coins==Q_COINS_MAX && out.delivered==1 && out.coin_in==q.reward &&
        out.items.units_out==q.qty && n==4 && rows[0].kind==.Quest_Delivered && rows[0].neighbor==0,
        "NPC completion records one named event and actual reward/bag delta once")
    s.game.clock=505
    before=log_probe(&s.game)
    finish_sleep(&s.game)
    log_change(&s,before,.Farm)
    before=log_probe(&s.game)
    npc_update(&s.game,0)
    log_change(&s,before,.Farm)
    out=journal_day_summary(&s.journey,3)
    rows,n=log_visible(&s.journey)
    test_require(out.expired==1 && out.coin_in==0 && out.items.units_out==0 && out.rests==1 &&
        rows[0].kind==.Quest_Expired && rows[0].neighbor==1 && n==5,
        "only accepted missed order expires in history, never duplicated on another tick")
}
