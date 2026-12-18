package cozy_farm_runtime

import rl "vendor:raylib"

r16_keep_wheat :: proc(s:^Session,plots,fertilized:int,tomorrow:=false) {
    d:=Field_Draft{focus=.Wheat,tomorrow=tomorrow}
    d.plots[.Wheat]=plots
    d.fertilized[.Wheat]=fertilized
    test_require(field_prep_keep(&s.game,&d,&s.field_prep),
        "combined/production Keep captures only an explicit read-only sow plan")
}
r16_open_prep_calendar :: proc(s:^Session) {
    qa_press_key(s,.C)
    test_require(s.game.panel==.Calendar,"combined/real Calendar input opens before nested Prep")
    qa_press_key(s,.T)
    test_require(s.game.panel==.Field_Prep && s.field_prep.back==.Calendar,
        "combined/real Prep input reopens the kept plan from Calendar")
}
r16_leave_prep_calendar :: proc(s:^Session) {
    qa_press_key(s,.ESCAPE)
    test_require(s.game.panel==.Calendar,"combined/closing Prep returns to Calendar")
    qa_press_key(s,.C)
    test_require(s.game.panel==.None,"combined/Calendar closes without changing the kept plan")
}

test_r16_reload :: proc(o:Options) {
    g:=new_game();g.save_profile=R16_COUPLED;g.day=7;g.coins=143;g.inv[.Wheat_Seed]=1
    r16_fixture_write(&g)
    s:=r16_open_named(o,R16_COUPLED)
    s.camera=fit_camera(s.game.player,s.game.player,1,s.overview)
    r16_keep_wheat(&s,2,0,true)
    early:=field_prep_copy_view(&s.game,&s.field_prep)
    test_require(early.phase==.Future && early.day==8 && early.rows[.Wheat].buy==1,
        "combined/old revision quotes a future plan missing one seed")
    qa_press_key(&s,.F5)
    last,ok:=save_feedback_recent(&s.game.save_feedback,0)
    old_history:=s.game.save_feedback.count
    test_require(ok && last.kind==.Save_Succeeded && old_history>=2,"combined/deliberate F5 records its real outcome")

    g.day=8;g.coins=812;g.inv[.Wheat_Seed]=2
    r16_fixture_write(&g)
    latest,status:=save_read(profile_save_path(&g));defer delete(latest)
    test_require(status==.OK,"combined/only synthetic competing writer revision fingerprinted")
    qa_press_key(&s,.F9)
    load_row,known:=save_feedback_recent(&s.game.save_feedback,0)
    older,has_older:=save_feedback_recent(&s.game.save_feedback,1)
    test_require(s.game.day==8 && s.game.coins==812 && s.game.inv[.Wheat_Seed]==2 && s.field_prep.kept &&
        known && load_row.kind==.Reload_Succeeded && has_older && older.kind==.Save_Succeeded &&
        s.game.save_feedback.count==old_history+1 && s.game.panel==.None,
        "combined/F9 adopts new progress and keeps session history and held Prep without staging writes")
    qa_press_key(&s,.F12)
    qa_press_key(&s,.V)
    test_require(save_feedback_displayed(&s) && s.save_health.primary_detail.day==8,
        "combined/Save Health and Recent Results agree on replaced named revision")
    qa_press_key(&s,.ESCAPE);qa_press_key(&s,.F12)
    r16_open_prep_calendar(&s)
    current:=field_prep_copy_view(&s.game,&s.field_prep)
    test_require(current.phase==.Today && current.day==8 && current.rows[.Wheat].bag==2 &&
        current.rows[.Wheat].buy==0 && read_same_save_health(profile_save_path(&g),latest),
        "combined/actual re-open recomputes kept Prep from replaced stock and date, not cached projection")

    before:=s.field_prep
    history:=s.game.save_feedback
    old_forget:=field_prep_forget_rect(field_prep_rect())
    stale_point:=r16_resize_click(&s,old_forget,1004,624)
    test_require(rl.CheckCollisionPointRec(stale_point,field_prep_forget_rect(field_prep_rect())) &&
        s.game.panel==.Field_Prep && s.field_prep==before && s.game.save_feedback==history &&
        read_same_save_health(profile_save_path(&g),latest),
        "combined/resize stale Forget after reload preserves current agenda, feedback and named revision")
    r16_click(&s,field_prep_forget_rect(field_prep_rect()))
    test_require(s.game.panel==.Calendar && !s.field_prep.kept && s.game.save_feedback==history &&
        read_same_save_health(profile_save_path(&g),latest),
        "combined/fresh Forget only clears this session's plan, not progress or results")
    // Re-keep from the actual Draft after the reverse native resize; the
    // new list deliberately stays held at exit for the fresh-process check.
    qa_press_key(&s,.TAB)
    test_require(s.game.panel==.Field_Draft,"combined/real Draft opens after Forget")
    s.field_draft.focus=.Wheat
    s.field_draft.plots[.Wheat]=2
    old_keep:=field_prep_keep_rect(field_draft_rect())
    stale_keep:=r16_resize_click(&s,old_keep,960,600)
    test_require(rl.CheckCollisionPointRec(stale_keep,field_prep_keep_rect(field_draft_rect())) &&
        s.game.panel==.Field_Draft && !s.field_prep.kept && s.game.save_feedback==history &&
        read_same_save_health(profile_save_path(&g),latest),
        "combined/reverse resize stale Keep cannot create an agenda or rewrite feedback/progress")
    r16_click(&s,field_prep_keep_rect(field_draft_rect()))
    test_require(s.game.panel==.Field_Prep && s.field_prep.kept && s.field_prep.day==8 &&
        read_same_save_health(profile_save_path(&g),latest),
        "combined/fresh Keep leaves a held agenda at exit without serializing it")
}

test_r16_reload_reopen :: proc(o:Options) {
    s:=r16_open_named(o,R16_COUPLED)
    last,known:=save_feedback_recent(&s.game.save_feedback,0)
    test_require(s.game.day==8 && s.game.coins==812 && s.game.inv[.Wheat_Seed]==2 && !s.field_prep.kept &&
        s.game.save_feedback.count==1 && known && last.kind==.Reload_Succeeded &&
        !s.game.save_feedback.history_open && !s.game.save_locked,
        "combined/fresh process reads progress, not prior Prep or prior save-history rows")
}

test_r16_modal_f8 :: proc(o:Options) {
    g:=new_game();g.save_profile=R16_F8_PREP;g.day=6;g.coins=212
    r16_fixture_write(&g,true)
    path,backup:=R16_F8_PRIMARY,R16_F8_BACKUP
    raw,read:=save_read(backup);defer delete(raw)
    test_require(read==.OK && profile_entry_status(path,false)==.Missing,
        "combined/seed an owned, backup-only named fixture")
    s:=r16_open_named(o,R16_F8_PREP)
    s.camera=fit_camera(s.game.player,s.game.player,1,s.overview)
    r16_keep_wheat(&s,1,0)
    qa_press_key(&s,.F8)
    test_require(s.backup_review.valid && s.game.save_feedback.preview_live &&
        profile_entry_status(path,false)==.Missing,
        "combined/first F8 creates only a live review, not the missing primary")
    r16_open_prep_calendar(&s)
    r16_leave_prep_calendar(&s)
    row,valid:=save_feedback_recent(&s.game.save_feedback,0)
    test_require(!s.backup_review.valid && !s.game.save_feedback.preview_live && valid &&
        row.kind==.Backup_Confirm && save_feedback_history_copy(row.kind,false)=="Backup reviewed. No file was written." &&
        save_feedback_display_text(&s.game)==save_feedback_history_copy(row.kind,s.game.vi_ui),
        "combined/Prep history keeps the true read-only review but loses old F8 authorization")
    qa_press_key(&s,.F12);qa_press_key(&s,.V)
    history,visible:=save_feedback_recent(&s.game.save_feedback,0)
    test_require(visible && save_feedback_displayed(&s) && history.kind==.Backup_Confirm &&
        !s.game.save_feedback.preview_live && read_same_save_health(backup,raw),
        "combined/actual Recent Results shows the review row with no live consent or change to backup")
    qa_press_key(&s,.ESCAPE);qa_press_key(&s,.F12)
    qa_press_key(&s,.F8)
    test_require(s.backup_review.valid && s.game.save_feedback.preview_live &&
        profile_entry_status(path,false)==.Missing && read_same_save_health(backup,raw),
        "combined/F8 after Prep is a fresh first check, not a write or a restore")
    when #defined(farm_chores_survey) {
        qa_press_key(&s,.L);qa_press_key(&s,.H)
        test_require(s.game.panel==.Farm_Chores && !s.backup_review.valid &&
            !s.game.save_feedback.preview_live && read_same_save_health(backup,raw),
            "combined/Daybook and Chores likewise cannot carry an armed restore")
        qa_press_key(&s,.ESCAPE);qa_press_key(&s,.L)
        qa_press_key(&s,.F8)
        test_require(s.backup_review.valid && profile_entry_status(path,false)==.Missing &&
            read_same_save_health(backup,raw),"combined/later F8 is still only an explicit review of the same bytes")
    }
}

test_r16_pouch :: proc() {
    g:=new_game();g.demo_mode=true;g.area=.Town;g.player=town_errand_point(.Seeds);g.day=2
    g.inv[.Wheat]=8;g.inv[.Egg]=1;g.inv[.Wheat_Seed]=0
    request:=chest_quest_loss_fixture(.Egg,1,g.day)
    g.quests.records[0][0]=request
    courier:=order_offer(&g)
    g.coins=min(Q_COINS_MAX,TRADE_COIN_LIMIT)-request.reward-courier.reward+1
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    r16_keep_wheat(&s,1,0)
    old:=delivery_cofit(&s.game)
    test_require(old.npc_ready==1 && old.courier.status==.Ready && old.npc_with_courier==0 &&
        old.coin_gap==1 && old.bag_gap==0,
        "combined/C4 fixture is exactly one coin short for both rewards, with distinct sufficient stock")
    qa_press_key(&s,.E)
    test_require(s.game.panel==.Seeds,"combined/actual shop action reaches the pictured Seeds counter")
    // Ordinary gameplay can populate new offers before opening the modal.
    // From this point on, opening Prep and buying a seed may not touch them.
    opened_orders:=s.game.quests
    qa_press_key(&s,.T)
    plan:=field_prep_copy_view(&s.game,&s.field_prep)
    test_require(s.game.panel==.Field_Prep && plan.basket_units==1 && plan.basket_cost==seed_price(.Wheat_Seed) &&
        s.game.coins==g.coins,"combined/Prep quotes one seed but does not spend toward pouch capacity")
    qa_press_key(&s,.ESCAPE)
    qa_press_key(&s,.DOWN)
    qa_press_key(&s,.ENTER)
    qa_press_key(&s,.T)
    new:=delivery_cofit(&s.game)
    plan=field_prep_copy_view(&s.game,&s.field_prep)
    test_require(s.game.panel==.Field_Prep && s.game.inv[.Wheat_Seed]==1 && plan.basket_units==0 &&
        s.game.coins==g.coins-seed_price(.Wheat_Seed) && new.coin_gap==0 && new.npc_with_courier==1 &&
        new.space==old.space+i64(seed_price(.Wheat_Seed)),
        "combined/one real Seed purchase reduces Prep cost and correctly opens joint payout room")
    test_require(s.game.order_claim_day==g.order_claim_day && s.game.quests==opened_orders &&
        s.game.inv[.Wheat]==g.inv[.Wheat] && s.game.inv[.Egg]==g.inv[.Egg],
        "combined/C4 does not automatically choose, reserve, sell, or deliver either order")
}
