package cozy_farm_runtime

import "core:fmt"
import "core:strings"
import rl "vendor:raylib"

field_prep_fixture :: proc(vi:=false)->(g:Game,d:Field_Draft) {
    g=new_game();g.demo_mode=true;g.level=1;g.day=7;g.coins=7
    g.inv[.Wheat_Seed]=1;g.stash[.Wheat_Seed]=2;g.inv[.Fertilizer]=1;g.stash[.Fertilizer]=2
    g.vi_ui=vi
    d={focus=.Melon,tomorrow=true}
    d.plots[.Wheat]=4;d.plots[.Melon]=3
    d.fertilized[.Wheat]=2;d.fertilized[.Melon]=2
    return
}

test_field_prep :: proc() {
    g,d:=field_prep_fixture()
    p:Field_Prep
    before,original:=g,d
    v0:=field_prep_copy_view(&g,&p)
    kept:=field_prep_keep(&g,&d,&p)
    v:=field_prep_copy_view(&g,&p)
    test_require(v0.phase==.Empty && kept && p.day==8 && v.phase==.Future && g==before && d==original &&
        p.plan==field_draft_snapshot(d),"Prep is opt-in, copies only draft data and anchors tomorrow to absolute sow day")
    test_require(v.rows[.Wheat].fetch==2 && v.rows[.Wheat].bag==1 && v.rows[.Wheat].buy==1 &&
        v.rows[.Melon].fetch==0 && v.rows[.Melon].buy==3 && v.rows[.Melon].buy_day==8 &&
        strings.contains(field_prep_buy_copy(&g,v,v.rows[.Melon],true),"Ngày 8"),
        "Seed prep caps chest retrieval and lists a separate season-open purchase by name, day and quantity")
    test_require(v.today_cost==seed_price(.Wheat_Seed) && v.later_cost==3*seed_price(.Melon_Seed) &&
        v.today_gap==0 && v.buy_today==1 && v.buy_later==3 && v.basket_units==1 && g==before,
        "Tomorrow's seasonal cost does not make today's one-seed basket appear unaffordable")
    test_require(v.fertilizer==4 && v.fert_bag==1 && v.fert_fetch==2 && v.fert_short==1 &&
        g.stash[.Fertilizer]==2,"Prep distinguishes fertilizer in bag, retrieval and residual shortfall without moving anything")

    g.day=8;g.coins=seed_price(.Melon_Seed)+1
    original_p:=p;before=g
    today:=field_prep_copy_view(&g,&p)
    test_require(today.phase==.Today && today.day==8 && today.buy_later==0 &&
        today.basket_units==1 && today.basket_cost==seed_price(.Melon_Seed) &&
        today.rows[.Melon].basket==1 && today.rows[.Wheat].basket==0 && today.today_gap==today.today_cost-g.coins &&
        g==before && p==original_p,"After dawn the date is due today; the focus-first basket shares one finite coin budget")
    g.inv[.Wheat_Seed]+=g.stash[.Wheat_Seed];g.stash[.Wheat_Seed]=0
    g.inv[.Melon_Seed]=1
    after:=field_prep_copy_view(&g,&p)
    test_require(after.rows[.Wheat].bag==3 && after.rows[.Wheat].fetch==0 &&
        after.rows[.Wheat].buy==1 && after.rows[.Melon].buy==2 && p==original_p,
        "Reopening recomputes remaining goods from the live bag and chest without mutating the kept request")
    g.day=9
    late:=field_prep_copy_view(&g,&p)
    test_require(late.phase==.Past && late.day==8 && late.blocked && late.basket_units==0 && late.today_cost==0 &&
        p==original_p,"Missed prep remains dated and only shows expiry, never moves forward or recommends spending")

    g,d=field_prep_fixture();g.level=0
    d.plots[.Berry]=2;d.plots[.Sunflower]=1
    _=field_prep_keep(&g,&d,&p)
    bad:=field_prep_copy_view(&g,&p)
    test_require(bad.invalid==3 && bad.over==1 && bad.blocked && bad.basket_units==0 &&
        bad.rows[.Berry].status==.Out_Of_Season && bad.rows[.Sunflower].status==.Locked &&
        bad.rows[.Berry].buy==0 && bad.rows[.Sunflower].cost==0,
        "Ineligible or over-capacity drafts advise revision, not a purchase of impossible rows")
    g,d=field_prep_fixture();g.day=LAST_PLAYABLE_DAY;g.clock=DUSK-60
    d=Field_Draft{focus=.Wheat,tomorrow=true};d.plots[.Wheat]=2;d.fertilized[.Wheat]=1
    _=field_prep_keep(&g,&d,&p)
    terminal:=field_prep_copy_view(&g,&p)
    test_require(p.day==LAST_PLAYABLE_DAY && terminal.rows[.Wheat].harvest==1 &&
        terminal.unreachable==1 && terminal.blocked && terminal.basket_units==0 &&
        strings.contains(field_prep_buy_copy(&g,terminal,terminal.rows[.Wheat],false),"1/2"),
        "Final-day prep retains the legal versus fertilized-only harvest distinction and never suggests a doomed buy")
    test_field_prep_progress()
    old:=p
    d={}
    test_require(!field_prep_keep(&g,&d,&p) && p==old,
        "An empty current draft cannot accidentally replace an existing kept prep list")
}

test_field_prep_layout :: proc() {
    r:=field_prep_bounds(960,600);draft:=field_draft_bounds(960,600)
    keep,close:=field_prep_keep_rect(draft),field_draft_close_button(draft)
    last:=field_prep_row_rect(r,6)
    test_require(r.x>=0 && r.x+r.width<=960 && r.y>=0 && r.y+r.height<=600 &&
        keep.x+keep.width<close.x && last.y+last.height<r.y+422 &&
        field_prep_forget_rect(r).x+field_prep_forget_rect(r).width<field_prep_exit_rect(r).x,
        "Prep and keep controls clear dismiss buttons and seven compact checklist rows")
    g,d:=field_prep_fixture(true)
    p:Field_Prep;_=field_prep_keep(&g,&d,&p)
    v:=field_prep_copy_view(&g,&p)
    label:=field_prep_buy_copy(&g,v,v.rows[.Melon],true)
    g.level=4
    fits:=true
    for day in 1..=(4*DAYS_PER_SEASON) {
        g.day=day
        fits=fits && vi_width(locale_farm_season_line(&g),17)<i32(858-190-24-8)
    }
    test_require(vi_supported(label) && vi_width(label,13)<=262 && vi_width("Chuẩn bị gieo / LT",12)<=146 &&
        vi_supported(field_prep_phase_copy(v,true)) && fits,
        "Vietnamese date, seasonal purchase and Calendar subtitle clear the compact prep button")
}

field_prep_qa_click :: proc(s:^Session,r:rl.Rectangle) {
    qa_click_screen(s,{r.x+r.width/2,r.y+r.height/2})
}
field_prep_qa_stale_click :: proc(s:^Session,r:rl.Rectangle) {
    pt:=rl.Vector2{r.x+r.width/2,r.y+r.height/2}
    runtime_pointer_event(pt,true)
    step(s,0.017,true)
    runtime_pointer_event(pt,false)
    qa_tick(s,0.017)
}
test_field_prep_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    old_enabled,old_mock,old_frame:=pad_enabled,pad_mock,pad_frame
    defer {pad_enabled,pad_mock,pad_frame=old_enabled,old_mock,old_frame}
    g,d:=field_prep_fixture(true);g.panel=.Field_Draft
    s:=Session{game=g,field_draft=d,camera=fit_camera(g.player,g.player,1)}
    bytes,st:=save_payload(&g);defer delete(bytes)
    field_prep_qa_stale_click(&s,field_prep_keep_rect(field_draft_rect()))
    test_require(s.game.panel==.Field_Draft && !s.field_prep.kept && s.field_draft==d,
        "A stale pointer over Keep during viewport change cannot retain or open the list")
    field_prep_qa_click(&s,field_prep_keep_rect(field_draft_rect()))
    test_require(s.game.panel==.Field_Prep && s.field_prep.kept && s.field_prep.day==8 && s.field_draft==d,
        "Explicit pointer Keep opens prep and preserves the independent draft")
    kept:=s.field_prep
    field_prep_qa_stale_click(&s,field_prep_forget_rect(field_prep_rect()))
    test_require(s.game.panel==.Field_Prep && s.field_prep==kept,
        "A stale pointer over Forget cannot clear a kept list")
    qa_press_key(&s,.ENTER);qa_press_key(&s,.F5);qa_press_key(&s,.F6);qa_press_key(&s,.F9)
    qa_press_key(&s,.ESCAPE)
    test_require(s.game==g && s.game.panel==.Field_Draft && s.field_draft==d,
        "Confirm and save shortcuts cannot plant, trade or save inside the preview")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.Calendar && s.field_draft=={} && s.field_prep.kept,
        "Closing ordinary draft still discards it, leaving only the explicitly kept prep")
    field_prep_qa_stale_click(&s,field_prep_entry_rect(&s.game))
    test_require(s.game.panel==.Calendar && s.field_prep.kept,
        "A stale Calendar chip click does not open the kept list")
    field_prep_qa_click(&s,field_prep_entry_rect(&s.game))
    test_require(s.game.panel==.Field_Prep && s.field_prep.back==.Calendar,
        "Calendar chip opens the same kept list without re-creating a draft")
    qa_press_key(&s,.ESCAPE)
    s.game.day=8
    s.game.area=.Town;s.game.player=STALL_POS[0]+{0,52};s.game.panel=.Seeds
    baseline:=s.game
    expected,valid:=save_payload(&baseline);defer delete(expected)
    pad_mock=true;pad_enabled=true
    qa_chord_frame(&s,.LEFT_TRIGGER_2)
    opened:=s.game.panel==.Field_Prep && s.field_prep.back==.Seeds
    due:=field_prep_copy_view(&s.game,&s.field_prep).phase==.Today
    qa_chord_frame(&s,.RIGHT_FACE_DOWN)
    controller_marked:=s.field_prep.done_plain[.Melon]==1
    qa_chord_frame(&s,.RIGHT_FACE_UP)
    controller_undone:=s.field_prep.done_plain[.Melon]==0
    qa_chord_frame(&s,.RIGHT_FACE_RIGHT)
    after,code:=save_payload(&s.game);defer delete(after)
    base_copy,original:=save_payload(&g);defer delete(base_copy)
    test_require(opened && due && controller_marked && controller_undone && s.game==baseline && valid==.OK && code==.OK && string(expected)==string(after) &&
        st==.OK && original==.OK && string(bytes)==string(base_copy) && profile_entry_status(SAVE_FILE,false)==.Missing,
        "Seeds controller reopens, explicitly marks and undoes a plot but spends nothing and keeps V5 bytes intact")
    pad_mock=false
    field_prep_qa_click(&s,trade_row_rect(trade_rect(),0))
    qa_press_key(&s,.T)
    updated:=field_prep_copy_view(&s.game,&s.field_prep)
    test_require(s.game.inv[.Wheat_Seed]==baseline.inv[.Wheat_Seed]+1 &&
        s.game.coins==baseline.coins-seed_price(.Wheat_Seed) &&
        s.game.panel==.Field_Prep && updated.rows[.Wheat].buy==0 && updated.rows[.Melon].buy==3,
        "One deliberate native Seed Stand purchase updates remaining prep without automatically buying anything else")
    field_prep_qa_click(&s,field_prep_forget_rect(field_prep_rect()))
    test_require(s.game.panel==.Seeds && !s.field_prep.kept,
        "A fresh settled Forget removes only the session list")
    mark:Field_Prep
    g,d,mark=field_prep_mark_fixture()
    g.panel=.Field_Prep;mark.back=.Calendar
    s={game=g,field_draft=d,field_prep=mark,camera=fit_camera(g.player,g.player,1)}
    baseline=s.game
    row:=field_prep_row_rect(field_prep_rect(),0)
    field_prep_qa_stale_click(&s,field_prep_mark_rect(row,1))
    test_require(s.field_prep.done_plain[.Wheat]==0 && s.game==baseline,
        "Stale resize-frame pointer does not mark the checklist")
    field_prep_qa_click(&s,field_prep_mark_rect(row,1))
    test_require(s.field_prep.done_plain[.Wheat]==1 && s.game==baseline,
        "Settled pointer marks one planned plot without planting")
    qa_press_key(&s,.BACKSPACE)
    test_require(s.field_prep.done_plain[.Wheat]==0 && s.game==baseline,
        "Keyboard undoes the active plot mark without stock movement")
    s.game.day+=1
    archived:=s.field_prep
    field_prep_qa_stale_click(&s,field_prep_clone_rect(field_prep_rect()))
    test_require(s.game.panel==.Field_Prep && s.field_prep==archived,
        "A stale pointer cannot make a fresh scratch draft")
    qa_press_key(&s,.R)
    test_require(s.game.panel==.Field_Draft && s.field_draft.plots[.Wheat]==2 && !s.field_draft.tomorrow &&
        s.field_prep.plan==archived.plan,"Explicit keyboard copy opens only a fresh field draft")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.Field_Prep && s.field_prep==archived && s.field_draft=={},
        "Closing a copied draft returns to the original archived plan unchanged")
    fmt.println("QA_TEST_PASS")
}

capture_field_prep :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g,d:=field_prep_fixture()
    s:=Session{game=g,field_draft=d,camera=fit_camera(g.player,g.player,1),elapsed=2.5}
    s.game.panel=.Field_Draft
    qa_render_panel(&s,"qa-prep-keep.png")
    _=field_prep_keep(&s.game,&s.field_draft,&s.field_prep)
    s.game.panel=.Calendar;s.game.vi_ui=true;s.game.high_contrast=true
    qa_render_panel(&s,"qa-prep-calendar-vi.png")
    s.game.panel=.Field_Prep
    qa_render_panel(&s,"qa-prep-future-vi.png")
    s.game.panel=.Seeds;s.game.area=.Town;s.game.player=STALL_POS[0]+{0,52};s.game.day=8
    s.camera=fit_camera(s.game.player,s.game.player,1)
    qa_render_panel(&s,"qa-prep-seeds-vi.png")
    s.game.panel=.Field_Prep;s.game.vi_ui=false;s.game.high_contrast=false;s.game.day=9
    qa_render_panel(&s,"qa-prep-expired-en.png")
    s.game.vi_ui=true;s.game.high_contrast=true
    qa_render_panel(&s,"qa-prep-expired-vi.png")

    mark:Field_Prep
    g,d,mark=field_prep_mark_fixture()
    g.panel=.Field_Prep;g.vi_ui=true;g.high_contrast=true
    s={game=g,field_draft=d,field_prep=mark,camera=fit_camera(g.player,g.player,1),elapsed=2.5}
    s.game.plots[plot_capacity(s.game.level)-2]={crop=.Wheat,growth=0.2}
    s.game.inv[.Wheat_Seed]=1
    _=field_prep_mark(&s.game,&s.field_prep,.Wheat,false,1)
    qa_render_panel(&s,"qa-prep-explicit-progress-vi.png")
    s.game.vi_ui=false;s.game.high_contrast=false
    qa_render_panel(&s,"qa-prep-explicit-progress-en.png")
    s.game.inv={};s.game.stash={};s.game.plots={};s.game.coins=0
    _=field_prep_keep(&s.game,&s.field_draft,&s.field_prep)
    qa_render_panel(&s,"qa-prep-recovery-quote-en.png")
    s.game.vi_ui=true
    qa_render_panel(&s,"qa-prep-recovery-quote-vi.png")
}
