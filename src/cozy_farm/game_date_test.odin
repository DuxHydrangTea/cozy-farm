package cozy_farm_runtime

import "core:strings"
import "core:fmt"

test_playable_day_limits :: proc() {
    test_require(!playable_day(0) && playable_day(1) && playable_day(LAST_PLAYABLE_DAY) &&
        !playable_day(LAST_PLAYABLE_DAY+1) && playable_day_after(1,max(int))==-1 &&
        playable_day_after(LAST_PLAYABLE_DAY,0)==LAST_PLAYABLE_DAY,
        "The save calendar rejects invalid and overflowing offsets, but accepts the final date")
    g:=new_game()
    g.day=LAST_PLAYABLE_DAY-1;g.clock=DUSK
    npc_update(&g,0)
    test_require(quest_offer_deadline(&g,g.quests.records[0][0])==LAST_PLAYABLE_DAY &&
        quest_accept(&g,0,0) && advance_day(&g) && g.day==LAST_PLAYABLE_DAY && g.clock==0,
        "Penultimate offers and one legal advance reach the exact last day")
    npc_update(&g,0)
    before:=g
    test_require(!advance_day(&g) && !quest_accept(&g,0,1) &&
        quest_offer_deadline(&g,g.quests.records[0][1])==0 && g==before,
        "At the day cap neither a new NPC offer nor a second advance can mutate the farm")
    test_final_day_legacy_order()
    test_final_day_planting()
    test_final_day_prices()
    test_final_day_festival_and_weather()
    test_final_day_live_eta()
}

test_final_day_legacy_order :: proc() {
    g:=new_game()
    g.day=LAST_PLAYABLE_DAY;g.clock=DUSK;g.inv[.Wheat]=2
    g.quests.records[0][0]={status=.Active,item=.Wheat,qty=2,reward=40,
        offer_day=LAST_PLAYABLE_DAY,deadline=LAST_PLAYABLE_DAY+1}
    raw,status:=save_payload(&g)
    defer if raw!=nil {delete(raw)}
    loaded:=new_game()
    test_require(status==.OK && save_apply(&loaded,raw)==.OK && loaded.quests==g.quests &&
        loaded.day==LAST_PLAYABLE_DAY && SAVE_VERSION==5,
        "A legacy V5 final-day order with an over-cap deadline still loads verbatim")
    p:=quest_daily_plan(&loaded)
    pin,line:=quest_journal_guide(&loaded)
    test_require(!bedtime_festival_tomorrow(loaded.day) && p.morning.kind==.None &&
        p.orders.ready==1 && p.orders.due==1 && pin==.Mira && strings.contains(string(line),"Final day") &&
        quest_ready_neighbor(&loaded,true)==.Mira,
        "A legacy order appears in today's ready queue, never in a fictitious morning plan")
    test_require(quest_deliver(&loaded,0,0) && loaded.coins==g.coins+40 && loaded.inv[.Wheat]==0 &&
        loaded.quests.records[0][0].closed_day==LAST_PLAYABLE_DAY &&
        loaded.quests.records[0][0].deadline==LAST_PLAYABLE_DAY+1 && save_validate(&loaded),
        "Final-day legacy hand-in still spends and pays exactly once without rewriting its deadline")
}

test_final_day_planting :: proc() {
    g:=new_game()
    g.day=LAST_PLAYABLE_DAY;g.level=4;g.clock=DUSK-62
    g.inv[.Fertilizer]=1;g.inv[.Berry_Seed]=2;g.inv[.Melon_Seed]=2
    cap:=planting_calendar(&g)
    w,b,m:=cap.rows[.Wheat],cap.rows[.Berry],cap.rows[.Melon]
    test_require(cap.days_to_next_season==-1 && w.sow_day==g.day && w.status==.Plant_Now &&
        b.days_until_season==-1 && b.status==.No_Future_Season && b.sow_day==-1 && b.season_last_plant_day==-1 &&
        m.sow_day==g.day && m.season_last_plant_day==g.day,
        "Last day preserves legal wheat and summer sowing without inventing another spring or season")
    test_require(strings.contains(calendar_plan_line(b,true),"Không còn vụ gieo") &&
        locale_farm_glyphs_fit(locale_farm_season_line(&g),17,810) &&
        strings.contains(string(trade_seed_offer_hint(&g,.Berry,{})),"No later"),
        "Calendar and Seeds explain unreachable seasons without a bogus countdown")
    g.level=0;g.clock=DUSK-70
    w=planting_calendar(&g).rows[.Wheat]
    exact,seconds:=planting_maturity(g.day,DUSK-84,84)
    test_require(w.harvest_day==-1 && w.fertilized_harvest_day==g.day && w.fertilizer_saved_seconds==-1 &&
        exact==g.day && seconds==int(DUSK) && strings.contains(calendar_detail_vi(w),"chỉ khi bón phân"),
        "Fertilizer may save the last harvest; exact dusk remains in range")
    draft:=Field_Draft{tomorrow=true}
    draft.plots[.Wheat]=3;draft.fertilized[.Wheat]=1
    g.inv[.Wheat]=INV_LIMIT-1
    before:=g
    v:=field_draft_view(&g,&draft)
    test_require(v.valid && !v.tomorrow && v.day==g.day && v.harvest==1 && v.bag_over==0 &&
        v.rows[.Wheat].early_day==g.day && v.rows[.Wheat].late_day==-1 &&
        strings.contains(field_draft_when(v.rows[.Wheat],false),"fertilized only") && g==before,
        "A mixed final draft shows only the harvest that fits daylight and does not reserve extra bag space")
    g.clock=DUSK
    v=field_draft_view(&g,&draft)
    test_require(v.harvest==0 && field_draft_when(v.rows[.Wheat],false)=="No reachable harvest",
        "Night on the final day cannot promise a harvest for any drafted plot")
    g=Game{day=7};g.stash[.Melon_Seed]=1
    before=g;draft={}
    today:=field_draft_view(&g,&draft)
    draft.tomorrow=true
    next:=field_draft_view(&g,&draft)
    test_require(today.recovery_hint && next.day==8 && !next.recovery_hint && g==before,
        "Tomorrow's recovery uses the new season's plantable chest seeds without moving stock")
}

test_final_day_prices :: proc() {
    g:=new_game()
    g.panel=.Market;g.day=LAST_PLAYABLE_DAY-2;g.inv[.Wheat]=10;g.clock=DUSK
    brief:=market_outlook(&g,.Wheat)
    test_require(brief.count==3 && brief.days[2].day==LAST_PLAYABLE_DAY &&
        brief.days[2].unit==market_quote(.Wheat,LAST_PLAYABLE_DAY) && brief.days[3].day==0,
        "Market prices truncate to three actual reachable dates without modifying their quotes")
    g.day=LAST_PLAYABLE_DAY
    view:=market_outlook(&g,.Wheat)
    lot:=market_lot_preview(&g,&view)
    timing,lot_line:=market_lot_copy(lot,false)
    caption,_:=market_outlook_caption(&view)
    preview:=trade_quote_preview(&g,.Wheat)
    test_require(lot.valid && lot.count==1 && lot.today_value==g.inv[.Wheat]*sell_price(&g,.Wheat) &&
        lot.gain==0 && strings.contains(timing,"Today's quote only") && !strings.contains(lot_line,"waiting") &&
        strings.contains(string(caption),"Today only") && preview.has_yesterday && !preview.has_next &&
        !preview.after_sleep && strings.contains(string(trade_quote_preview_label(preview)),"Final day"),
        "Final Market and lot are read-only, enforce pouch-aware current prices and never recommend waiting")
}

test_final_day_festival_and_weather :: proc() {
    g:=new_game()
    g.day=LAST_PLAYABLE_DAY-2;g.clock=DUSK
    test_require(festival_days_until(&g)==1 && festival_next_day(&g)==LAST_PLAYABLE_DAY-1 &&
        bedtime_festival_tomorrow(g.day),"The last reachable fair remains visible on its eve")
    g.day+=1;g.clock=FESTIVAL_OPEN
    test_require(festival_active(&g) && festival_next_day(&g)==g.day &&
        festival_countdown_minutes(&g)>0,"The last festival still opens at the normal inclusive boundary")
    g.clock=FESTIVAL_CLOSE
    test_require(festival_phase(&g)==.Closed && festival_next_day(&g)==-1 &&
        strings.contains(string(festival_status(&g)),"No later festival") &&
        strings.contains(festival_vi_date(&g),"Không còn"),"The last closing cannot promise a festival outside the supported dates")
    g.day=LAST_PLAYABLE_DAY;g.clock=DUSK;g.vi_ui=true
    buf:[112]byte
    vi:=map_forecast_vi(&g)
    en:=quest_forecast_line(buf[:],g.day,g.clock)
    bedtime:=bedtime_copy(&g)
    test_require(festival_next_day(&g)==-1 && strings.contains(en,"Final day") &&
        !strings.contains(en,"Tomorrow:") && strings.contains(vi,"Ngày cuối") && !strings.contains(vi,"Mai:") &&
        bedtime.final_day && bedtime.festival=="" && locale_farm_glyphs_fit(bedtime.next_day,15,578),
        "Festival, map and bedtime keep today's weather and omit unreachable next-day plans")
}

test_final_day_live_eta :: proc() {
    g:=new_game();g.day=LAST_PLAYABLE_DAY;g.clock=DUSK
    g.plots[0]={crop=.Wheat,growth=0.3}
    g.animals[0]={kind=.Chicken,feed=40,progress=0.25}
    g.inv[.Fertilizer]=1
    n,overflow:=grow_forecast(&g,30)
    copy:=bedtime_copy(&g)
    test_require(n==-1 && !overflow && strings.contains(string(farm_plot_hint(&g,0,.None)),"Not enough daylight") &&
        strings.contains(string(focus_fertilizer_forecast(&g,g.plots[0])),"Not enough daylight") &&
        strings.contains(care_date_line_vi(care_summary(&g,.Chicken),true),"Không còn đủ") &&
        !strings.contains(copy.overnight,"overnight"),"No crop or animal tooltip predicts maturity tomorrow after the last night")
}

test_final_day_bed_save :: proc() {
    // Called only by the existing marker-protected on-disk bed fixture.
    g:=new_game()
    g.save_profile="qa-end-day"
    path:=profile_save_path(&g)
    backup:=fmt.tprintf("%s.bak",path)
    test_require(profile_entry_status(path,false)==.Missing &&
        profile_entry_status(backup,false)==.Missing &&
        load_progress_guarded(&g,path,&g.save_token)==.Missing,
        "Last-day autosave test requires a new named synthetic profile")
    g.day=LAST_PLAYABLE_DAY-1;g.clock=DUSK;g.player=BED_POS
    start_sleep(&g)
    // If design later moves the final festival, accept a legitimate review.
    if g.panel==.Sleep_Check {finish_sleep(&g)}
    fresh:=new_game()
    test_require(g.day==LAST_PLAYABLE_DAY && g.clock==0 &&
        load_progress_guarded(&fresh,path,&fresh.save_token)==.OK &&
        fresh.day==g.day && fresh.clock==0,"Last playable dawn autosaves a valid V5 profile")
    g.clock=DUSK
    start_sleep(&g)
    before:=g
    finish_sleep(&g)
    disk,state:=read_progress_signature(path)
    test_require(g==before && state==.OK && disk==before.save_token &&
        profile_entry_status(backup,false)==.Missing,
        "Rest on the terminal night leaves the exact primary, clock and quests unchanged without a backup")
    g.panel=.None
    test_require(save_current_profile(&g)==.OK &&
        load_progress_guarded(&fresh,path,&fresh.save_token)==.OK && fresh.day==LAST_PLAYABLE_DAY && fresh.clock==DUSK,
        "Manual save remains valid and reopens on the final night")
}
