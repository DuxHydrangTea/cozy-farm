package cozy_farm_runtime

import "core:strings"
import rl "vendor:raylib"

r16_open_rehome :: proc(s:^Session) {
    qa_press_key(s,.Y)
    test_require(s.game.panel==.Animal_Care,"combined/actual Care hotkey reaches its panel")
    qa_press_key(s,.H)
    test_require(s.rehome.open && s.rehome.species==.Chicken && !s.rehome.consent.armed,
        "combined/actual Care input enters the Chicken rehome roster unarmed")
}
r16_close_rehome :: proc(s:^Session) {
    qa_press_key(s,.ESCAPE)
    test_require(s.game.panel==.Animal_Care && !s.rehome.open,
        "combined/closing the separate roster does not act on an animal")
    qa_press_key(s,.ESCAPE)
    test_require(s.game.panel==.None,"combined/return to ordinary farm input")
}
r16_rehome_start :: proc()->(g:Game) {
    g=new_game();g.level=4;g.day=18;g.clock=DUSK+10
    g.save_profile=R16_REHOMED;g.player=pen_pos(.Chicken)
    g.animals[0]={kind=.Chicken,progress=1}
    g.animals[1]={kind=.Chicken,feed=beast_feed_seconds(.Chicken)}
    g.animals[2]={kind=.Chicken}
    g.animals[4]={kind=.Duck}
    return
}
test_r16_rehome :: proc(o:Options) {
    g:=r16_rehome_start()
    r16_fixture_write(&g)
    path:=R16_REHOMED_PATH
    original,stat:=save_read(path);defer delete(original)
    s:=r16_open_named(o,R16_REHOMED)
    s.camera=fit_camera(s.game.player,s.game.player,1,s.overview)
    test_require(stat==.OK && s.game.animals==g.animals,"combined/real named roster loads from this synthetic V5 only")
    r16_open_rehome(&s)
    r16_click(&s,care_rehome_row(care_rehome_rect(),2))
    qa_press_key(&s,.ENTER)
    test_require(s.rehome.consent.armed && s.rehome.consent.slot==2,
        "combined/explicit Preview arms only the intended idle Chicken")
    old_confirm:=care_rehome_confirm_button(care_rehome_rect())
    stale_point:=r16_resize_click(&s,old_confirm,1004,624)
    test_require(rl.CheckCollisionPointRec(stale_point,care_rehome_confirm_button(care_rehome_rect())) &&
        s.rehome.open && !s.rehome.consent.armed && s.game.animals==g.animals &&
        read_same_save_health(path,original),
        "combined/actual resize plus stale Confirm disarms selection and writes no named progress")
    qa_press_key(&s,.ENTER)
    test_require(s.rehome.consent.armed && s.rehome.consent.slot==2,
        "combined/fresh Preview after resize retains the intended slot")
    s.window_pause.focused=true
    _=window_pause_guard(&s,true,false,false)
    _=window_pause_guard(&s,true,true,true)
    draw_frame(&s)
    test_require(s.window_pause.blocked && !s.rehome.consent.armed && s.game.animals==g.animals &&
        read_same_save_health(path,original),
        "combined/synthetic focus loss and stale activation do not carry rehome consent")
    _=window_pause_guard(&s,true,true,true)
    test_require(!s.window_pause.blocked && !s.rehome.consent.armed,
        "combined/deliberate Resume consumes any stale Confirm instead of reusing consent")
    qa_press_key(&s,.ENTER)
    r16_click(&s,care_rehome_confirm_button(care_rehome_rect()))
    expected:=g.animals
    expected[2]={}
    test_require(s.rehome.feedback==.Done && s.game.animals==expected && s.game.inv==g.inv &&
        s.game.stash==g.stash && s.game.coins==g.coins && read_same_save_health(path,original),
        "combined/new Preview then separate Confirm transfers one animal, with no automatic save or payout")
    r16_close_rehome(&s)
    qa_press_key(&s,.F5)
    persisted:=new_game()
    status:=load_game(&persisted,path)
    when #defined(save_feedback_recent) {
        last,known:=save_feedback_recent(&s.game.save_feedback,0)
        test_require(known && last.kind==.Save_Succeeded,
            "combined/deliberate F5 records actual named save success, not prior Preview")
    }
    named_backup:=R16_REHOMED_PATH+".bak"
    test_require(status==.OK && persisted.animals==expected && persisted.inv==g.inv && persisted.stash==g.stash &&
        persisted.coins==g.coins && read_same_save_health(named_backup,original),
        "combined/V5 disk roster, other animals and previous real fixture backup match exactly after F5")
}
test_r16_rehome_reopen :: proc(o:Options) {
    old:=r16_rehome_start()
    old.animals[2]={}
    s:=r16_open_named(o,R16_REHOMED)
    test_require(s.game.day==old.day && s.game.animals==old.animals && s.game.inv==old.inv &&
        s.game.stash==old.stash && s.game.coins==old.coins && !s.rehome.open &&
        !s.rehome.consent.armed && !s.game.save_locked,
        "combined/independent process keeps only the named V5 roster, not an old confirm or action")
}

r16_open_chores :: proc(s:^Session) {
    qa_press_key(s,.L)
    test_require(s.game.panel==.Ledger,"combined/actual Daybook hotkey opens Ledger")
    qa_press_key(s,.H)
    test_require(s.game.panel==.Farm_Chores,"combined/actual Chores input opens its nested panel")
}
r16_close_chores :: proc(s:^Session) {
    qa_press_key(s,.ESCAPE)
    test_require(s.game.panel==.Ledger,"combined/Chores Back returns to Daybook")
    qa_press_key(s,.L)
    test_require(s.game.panel==.None,"combined/Daybook Back returns to ordinary interaction")
}

test_r16_chores :: proc() {
    g:=new_game();g.demo_mode=true;g.level=4;g.day=10;g.clock=60
    g.coins=animal_price(.Duck)+20;g.player=pen_pos(.Chicken);g.inv[.Wheat]=1
    g.animals[0]={kind=.Chicken,progress=1}
    g.guide.pin=.Market
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    r16_open_chores(&s)
    r16_click(&s,farm_chores_tab(farm_chores_rect(),.Pens))
    qa_press_key(&s,.ENTER)
    marker:=s.chores.marker
    target,valid:=farm_chores_marker_point(&s.game,marker)
    test_require(valid && target==pen_pos(.Chicken) && marker.target==Target{kind=.Pen,index=int(Beast.Chicken)} &&
        s.game.guide.pin==.Market,"combined/real Chores selection marks a ready pen, not an animal-array slot")
    r16_close_chores(&s)
    playtest_key(.E,true)
    qa_tick(&s,0.017)
    playtest_key(.E,false)
    test_require(s.game.animals[0]==Animal{kind=.Chicken} && s.chores.marker.target.kind==.None &&
        s.game.inv[.Egg]==g.inv[.Egg]+1 && s.game.inv[.Fertilizer]==g.inv[.Fertilizer]+1,
        "combined/actual collection prunes the last-product marker on the same gameplay frame")
    qa_tick(&s,0.017)
    r16_open_rehome(&s)
    qa_press_key(&s,.ENTER);qa_press_key(&s,.ENTER)
    test_require(s.rehome.feedback==.Done && s.game.animals[0].kind==.None &&
        s.chores.marker.target.kind==.None,"combined/previously collected Chicken can now be rehomed, still no stale marker")
    r16_close_rehome(&s)

    // Fixture relocation deliberately skips unrelated walking, but the
    // purchase itself goes through the real stall and selection.
    s.game.area=.Town;s.game.player=town_errand_point(.Animals)
    s.camera=fit_camera(s.game.player,s.game.player,1)
    qa_press_key(&s,.E)
    test_require(s.game.panel==.Animals,"combined/actual animal stall opens at its legal approach")
    qa_press_key(&s,.DOWN);qa_press_key(&s,.DOWN);qa_press_key(&s,.ENTER)
    test_require(s.game.animals[0].kind==.Duck && s.game.coins==g.coins-animal_price(.Duck) &&
        s.chores.marker.target.kind==.None,"combined/ordinary exact-price purchase reuses the vacated slot without rebinding its marker")
    qa_press_key(&s,.ESCAPE)
    s.game.area=.Farm;s.game.player=pen_pos(.Duck)
    s.camera=fit_camera(s.game.player,s.game.player,1)
    farm_animals(&s.game,.Duck,.Wheat)
    world_step(&s.game,beast_feed_seconds(.Duck)+1)
    r16_open_chores(&s)
    _,stale:=farm_chores_marker_point(&s.game,marker)
    need:=farm_chores_survey(&s.game)
    test_require(!stale && need.pens[.Duck].ready==1 && s.chores.marker.target.kind==.None &&
        s.chores.pen==.Chicken && s.game.guide.pin==.Market,
        "combined/same slot now ready as another species cannot revive old marker or replace Map pin")
    r16_click(&s,farm_chores_pen_row(farm_chores_rect(),.Duck))
    qa_press_key(&s,.ENTER)
    test_require(s.chores.marker.target==Target{kind=.Pen,index=int(Beast.Duck)} && s.game.guide.pin==.Market,
        "combined/only a new deliberate Duck selection shows its own marker")
}

test_r16_fertilizer :: proc() {
    g:=new_game();g.demo_mode=true;g.day=3;g.player=FARM_CHEST_POS
    g.stash[.Fertilizer]=1;g.animals[0]={kind=.Chicken,progress=1}
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    r16_keep_wheat(&s,2,2)
    before:=field_prep_copy_view(&s.game,&s.field_prep)
    blocked:=g;blocked.inv[.Fertilizer]=INV_LIMIT
    full:=farm_chores_survey(&blocked)
    test_require(before.fertilizer==2 && before.fert_bag==0 && before.fert_fetch==1 && before.fert_short==1 &&
        full.animal_ready==1 && full.animal_collectible==0,
        "combined/Prep distinguishes chest stock, while Chores refuses the paired yield into full fertilizer")
    r16_open_chores(&s)
    live:=farm_chores_survey(&s.game)
    test_require(live.animal_ready==1 && live.animal_collectible==1 &&
        s.game.stash==g.stash && s.game.inv==g.inv,"combined/open live Chores forecasts one ready collect without doing it")
    r16_close_chores(&s)
    qa_press_key(&s,.B);qa_press_key(&s,.RIGHT);qa_press_key(&s,.S)
    only:=chest_items(&s)
    test_require(s.game.panel==.Chest && !s.chest_deposit && only.count==1 &&
        chest_item_at(&only,s.chest_index)==.Fertilizer,
        "combined/real Chest source filter exposes only the one intended fertilizer withdrawal")
    qa_press_key(&s,.ENTER);qa_press_key(&s,.ESCAPE)
    partly:=field_prep_copy_view(&s.game,&s.field_prep)
    test_require(partly.fert_bag==1 && partly.fert_fetch==0 && partly.fert_short==1,
        "combined/withdrawing one fertilizer only changes that precise Prep source")
    s.game.player=pen_pos(.Chicken)
    s.camera=fit_camera(s.game.player,s.game.player,1)
    qa_press_key(&s,.E)
    r16_open_prep_calendar(&s)
    done:=field_prep_copy_view(&s.game,&s.field_prep)
    expected:=g.inv;expected[.Fertilizer]=2;expected[.Egg]+=1
    stash:=g.stash;stash[.Fertilizer]=0
    test_require(done.fert_bag==2 && done.fert_fetch==0 && done.fert_short==0 &&
        s.game.stash==stash && s.game.inv==expected && s.game.coins==g.coins && s.game.plots==g.plots,
        "combined/one explicit collect completes fertilizer planning, without auto-sow, purchase or transfer")
}

test_r16_terminal :: proc(o:Options) {
    g:=new_game();g.save_profile=R16_TERMINAL;g.day=LAST_PLAYABLE_DAY;g.player=BED_POS;g.clock=DUSK+1
    g.plots[0]={crop=.Wheat,growth=0.3}
    g.animals[0]={kind=.Chicken,feed=40,progress=0.25}
    s:=r16_open_named(o,R16_TERMINAL)
    s.game.day=g.day;s.game.player=g.player;s.game.clock=g.clock;s.game.plots=g.plots;s.game.animals=g.animals
    s.camera=fit_camera(s.game.player,s.game.player,1,s.overview)
    r16_keep_wheat(&s,1,0,true)
    path:=R16_TERMINAL_PATH
    r16_open_prep_calendar(&s)
    plan:=field_prep_copy_view(&s.game,&s.field_prep)
    test_require(plan.day==LAST_PLAYABLE_DAY && plan.phase==.Today && plan.blocked &&
        plan.unreachable==1 && plan.basket_units==0,
        "combined/terminal Prep clamps tomorrow and refuses impossible harvest shopping advice")
    r16_leave_prep_calendar(&s)
    r16_open_chores(&s)
    plot:=farm_chores_plot(&s.game,0)
    pen:=care_summary(&s.game,.Chicken)
    test_require(plot.day==-1 && plot.second==-1 && strings.contains(farm_chores_growth_line(&s.game,plot,false),"final day") &&
        pen.next_ready_work>0 && !pen.can_work_today &&
        strings.contains(string(care_date_line(&s.game,pen)),"Not enough daylight"),
        "combined/terminal crop and paid ration disagree with neither Chores nor actual Care")
    r16_close_chores(&s)
    qa_press_key(&s,.E)
    bedtime:=bedtime_copy(&s.game)
    test_require(s.game.day==LAST_PLAYABLE_DAY && bedtime.final_day && s.game.plots==g.plots &&
        s.game.animals==g.animals && profile_entry_status(path,false)==.Missing,
        "combined/actual Bed cannot invent tomorrow, work progress or an automatic profile write")
    qa_press_key(&s,.F5)
    fresh:=new_game()
    test_require(load_game(&fresh,path)==.OK && fresh.day==g.day &&
        fresh.plots==g.plots && fresh.animals==g.animals,
        "combined/only deliberate F5 preserves valid final-day work in the named fixture")
}
