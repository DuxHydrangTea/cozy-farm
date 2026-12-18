package cozy_farm_runtime

import "core:fmt"
import "core:strings"
import rl "vendor:raylib"

farm_chores_fixture :: proc()->Game {
    g:=new_game()
    g.level=2;g.day=9;g.clock=DUSK-5;g.player=plot_pos(10)
    g.plots[1],g.plots[9],g.plots[10]={crop=.Wheat,growth=1},{crop=.Berry,growth=1},{crop=.Wheat,growth=1}
    g.plots[11],g.plots[19]={crop=.Melon,growth=1},{crop=.Wheat,growth=1}
    g.plots[12]={crop=.Melon,growth=0.45,fertilized=true}
    g.plots[17]={crop=.Berry,growth=1}
    g.plots[18]={crop=.Melon,growth=1}
    g.plots[35]={crop=.Wheat,growth=1} // Never count phantom data on a locked plot.
    g.animals[0],g.animals[1],g.animals[2]={kind=.Chicken,progress=1},{kind=.Duck,progress=1},{kind=.Cow,progress=0.4}
    g.inv[.Wheat],g.inv[.Berry],g.inv[.Fertilizer]=INV_LIMIT-1,INV_LIMIT,INV_LIMIT-1
    g.stash[.Wheat],g.stash[.Berry]=STASH_ITEM_LIMIT-1,STASH_ITEM_LIMIT
    g.guide.pin=.Field
    return g
}

test_farm_chores :: proc() {
    g:=farm_chores_fixture()
    before:=g
    v:=farm_chores_survey(&g)
    test_require(v.plots[0].state==.Empty && v.plots[12].state==.Growing &&
        v.plots[35]=={state=.Locked,day=-1,second=-1} && v.plots[9].state==.Blocked && v.plots[10].state==.Ready,
        "farm work survey distinguishes all five real states and omits phantom locked crops")
    test_require(v.ready==7 && v.collectible==3 && v.growing==1 && v.blocked==2 &&
        v.crops[.Wheat]=={ready=3,room=1,collectible=1} && v.crops[.Berry].collectible==0,
        "three ripe wheat share one stack slot; other crops count independently")
    test_require(farm_chores_match(.Blocked,.Ready) && !farm_chores_match(.Ready,.Blocked) &&
        farm_chores_match(.Growing,.Growing) && !farm_chores_match(.Locked,.Growing),
        "Ripe includes blocked ripe plants; Blocked excludes individually collectible and locked plots")
    test_require(farm_chores_next_plot(&v,.Growing,10,1,0)==12 &&
        farm_chores_next_plot(&v,.All,8,1,0)==8 && farm_chores_next_plot(&v,.Blocked,10,0,1)==10,
        "arrow navigation crosses matching slots without wrapping rows or silently moving to another status")
    b:=farm_chores_batch(&g,10)
    test_require(b.count==5 && b.tiles=={1,9,10,11,19} && b.items[.Wheat]==3 && b.items[.Berry]==1 &&
        b.items[.Melon]==1 && !b.fits && farm_chores_batch_ids(b)=="02, 10, 11, 12, 20",
        "selected plot uses the exact five cardinal harvest targets and atomic per-item bag limits")
    edge:=farm_chores_batch(&g,17)
    test_require(edge.count==0 && farm_chores_batch(&g,35).count==0 && farm_chores_batch(&g,-1).count==0,
        "row boundary, locked indices and invalid indices never create fictitious batches")
    test_require(farm_chores_space(&g,.Wheat,b.items[.Wheat])=={needed=2,can_store=1} &&
        farm_chores_space(&g,.Berry,b.items[.Berry])=={needed=1,can_store=0} &&
        farm_chores_space(&g,.Melon,b.items[.Melon])=={} &&
        storage_projection(&g,.Wheat,2,true).status==.Unavailable,
        "away from chest, storage potential remains conditional and reports exact partial/full destination room")
    g.player=FARM_CHEST_POS+{FARM_CHEST_RADIUS,0}
    test_require(storage_projection(&g,.Wheat,2,true).amount==1 &&
        farm_chores_space(&g,.Wheat,b.items[.Wheat])=={needed=2,can_store=1},
        "at the real chest boundary, preview agrees with actual storage permissions and capacity")
    test_require(v.pens[.Chicken].collectible==1 && v.pens[.Duck].collectible==1 &&
        v.animal_ready==2 && v.animal_collectible==1 && v.fertilizer_room==1 &&
        v.animal_collectible==farm_dusk_report(&g).animals_collectible,
        "two individually viable pens still have only one shared fertilizer slot")
    g.inv[.Wheat]=INV_LIMIT-3;g.inv[.Berry]=INV_LIMIT-1
    test_require(farm_chores_batch(&g,10).fits,
        "the exact same mixed batch fits as soon as every required stack has enough room")
    g=before
    g.player=(plot_pos(10)+plot_pos(11))*0.5
    test_require(farm_chores_nearest(&g)==10, "nearest eligible uses straight-line distance and lowest index for a tie")
    g.inv[.Wheat]=INV_LIMIT
    test_require(farm_chores_nearest(&g)==11, "nearest eligible skips an equidistant ripe crop with no bag room")
    g.area=.Town
    test_require(farm_chores_nearest(&g)==-1, "nearest is not computed from town coordinates")
    g=before
    p:=farm_chores_plot(&g,12)
    test_require(p.day==g.day+1 && p.remaining>5 && p.second>0 &&
        strings.contains(farm_chores_growth_line(&g,p,true),"Ngày mai") &&
        strings.contains(farm_chores_growth_line(&g,p,false),"Tomorrow"),
        "a fertilized growing plant already in the ground forecasts its remaining daylight after dawn")
    g.level=0;g.day=LAST_PLAYABLE_DAY;g.clock=DUSK-42;g.plots[0]={crop=.Wheat,growth=0.5}
    p=farm_chores_plot(&g,0)
    test_require(p.remaining==42 && p.day==LAST_PLAYABLE_DAY && p.second==int(DUSK) &&
        strings.contains(farm_chores_growth_line(&g,p,false),"20:00"),
        "a crop completing exactly at dusk remains valid on the final playable day")
    g.clock+=0.5
    p=farm_chores_plot(&g,0)
    test_require(p.day<0 && p.second<0 && strings.contains(farm_chores_growth_line(&g,p,true),"ngày cuối"),
        "an actual crop that misses final dusk never gains a fictional tomorrow")
    g=before
    s:=Session{game=g,chores={plot=10,pen=.Duck}}
    farm_chores_toggle_marker(&s)
    point,active:=farm_chores_marker_point(&s.game,s.chores.marker)
    test_require(active && point==plot_pos(10) && s.game==before,
        "explicit marker uses actual plot coordinates without replacing the live map pin or touching progress")
    s.chores.filter=.Growing
    farm_chores_toggle_marker(&s)
    test_require(s.chores.plot==10 && s.chores.marker.target.index==10,
        "a filter does not retarget selection or the existing marker and hidden targets cannot mark")
    s.game.plots[10]={crop=.Melon,growth=0.7}
    farm_chores_prune(&s)
    test_require(s.chores.plot==10 && s.chores.marker.target.kind==.None,
        "a replaced crop clears the marker but never selects the next plot")
    s.chores.filter=.Pens
    farm_chores_toggle_marker(&s)
    point,active=farm_chores_marker_point(&s.game,s.chores.marker)
    test_require(active && point==pen_pos(.Duck) && s.chores.plot==10,
        "pen selection uses its real pen coordinates and retains separate plot focus")
    s.game.animals[1].progress=0
    farm_chores_prune(&s)
    test_require(s.chores.marker.target.kind==.None && s.chores.pen==.Duck,
        "collecting the last ready product clears the pen marker without another selected pen")
    s.game.animals[1].progress=1
    farm_chores_toggle_marker(&s)
    s.game.area=.Town
    farm_chores_prune(&s)
    s.game.area=.Farm
    test_require(s.chores.marker.target.kind==.None && s.game.guide.pin==before.guide.pin,
        "leaving the farm removes only the temporary marker, which does not reappear on return")
    widths:=[2]i32{960,1920}
    for w,h in widths {
        height:i32=600 if h==0 else 1080
        r:=farm_chores_bounds(w,height)
        last:=farm_chores_tile(r,35)
        last_pen:=farm_chores_pen_row(r,.Bee)
        right:=farm_chores_nearest_rect(r)
        clear:=farm_chores_clear_rect(r)
        test_require(r.x>=0 && r.y>=0 && r.x+r.width<=f32(w) && r.y+r.height<=f32(height) &&
            last.x+last.width<r.x+552 && last.y+last.height<r.y+355 &&
            last_pen.y+last_pen.height<r.y+355 && right.x+right.width<r.x+r.width &&
            clear.y+clear.height<r.y+r.height,
            "compact and large work-board controls fit without clipping or grid/sidebar overlap")
    }
    fake_daybook:=rl.Rectangle{156,59,648,482}
    entry:=farm_chores_chip(fake_daybook);summary:=journal_summary_chip(fake_daybook)
    fourth:=log_tab(fake_daybook,3)
    test_require(fourth.x+fourth.width<entry.x && entry.x+entry.width<fake_daybook.x+fake_daybook.width &&
        entry.y>summary.y+summary.height && summary.x+summary.width<log_x(fake_daybook).x,
        "work board entry fits beside filters without obscuring Daybook title, Summary or dismiss target")
}

farm_chores_test_click :: proc(s:^Session,r:rl.Rectangle) {
    qa_click_screen(s,{r.x+r.width*0.5,r.y+r.height*0.5})
}

test_farm_chores_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    old_enabled,old_mock,old_frame:=pad_enabled,pad_mock,pad_frame
    defer {pad_enabled,pad_mock,pad_frame=old_enabled,old_mock,old_frame}
    g:=farm_chores_fixture();g.demo_mode=true;g.panel=.Ledger;g.plots[35]={}
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    sample:=Farm_Chore_Survey{animal_ready=20,animal_collectible=20}
    fits:=true
    modes:=[2]bool{false,true}
    for pad in modes {
        for near in modes {
            vn:=farm_chores_nearest_copy(&g,pad,near,true)
            en:=farm_chores_nearest_copy(&g,pad,near,false)
            fits=fits && locale_farm_glyphs_fit(vn,12,284) && rl.MeasureText(fmt.ctprintf("%s",en),12)<=284
        }
    }
    test_require(fits && locale_farm_glyphs_fit(farm_chores_pens_total(&sample,true),12,286) &&
        locale_farm_glyphs_fit("Mỗi lần thu thêm 1 phân bón.",12,286) &&
        locale_farm_glyphs_fit("Không cộng số thu từng khu.",12,286),
        "native compact controls and the shared fertilizer report cannot disappear due to locale width")
    s.journey.filter=.Trade
    for i in 1..=22 {log_entry(&s.journey,{kind=.Coins,source=.Trade,delta=i,day=g.day})}
    before,stat:=save_payload(&g);defer delete(before)
    draw_frame(&s)
    chip:=farm_chores_chip(log_panel_rect())
    rl.PlayAutomationEvent({type=QA_MOUSE_POS,params={i32(chip.x+10),i32(chip.y+10),0,0}})
    rl.PlayAutomationEvent({type=QA_MOUSE_DOWN,params={0,0,0,0}})
    step(&s,0.017,true)
    draw_frame(&s)
    rl.PlayAutomationEvent({type=QA_MOUSE_UP,params={0,0,0,0}})
    qa_tick(&s,0.017)
    test_require(s.game.panel==.Ledger,"stale absolute Daybook pointer cannot open chores on a resize frame")
    qa_press_key(&s,.H)
    test_require(s.game.panel==.Farm_Chores && s.chores.plot==0 && s.chores.pen==.Chicken,
        "keyboard from the actual Daybook opens a fresh work board")
    qa_press_key(&s,.HOME)
    test_require(s.chores.plot==10 && s.chores.filter==.Ready && s.chores.marker.target.kind==.None,
        "Home chooses the nearest individually collectible crop without marking or harvesting")
    qa_press_key(&s,.ENTER)
    test_require(s.chores.marker.target=={kind=.Plot,index=10} && s.game.guide.pin==.Field,
        "Enter adds a separate temporary marker without replacing the Field pin")
    rect:=farm_chores_rect()
    farm_chores_test_click(&s,farm_chores_tab(rect,.Growing))
    farm_chores_test_click(&s,farm_chores_tile(rect,11))
    test_require(s.chores.filter==.Growing && s.chores.plot==10 && s.chores.marker.target.index==10,
        "pointer filtering and clicking a hidden tile preserve existing focus and marker")
    qa_press_key(&s,.RIGHT)
    test_require(s.chores.plot==12 && s.chores.marker.target.index==10,
        "explicit arrow selects a growing crop without moving the old marker")
    farm_chores_test_click(&s,farm_chores_tab(rect,.Pens))
    farm_chores_test_click(&s,farm_chores_pen_row(rect,.Duck))
    pad_enabled=true;pad_mock=true;pad_frame={connected=true}
    qa_chord_frame(&s,.RIGHT_FACE_DOWN)
    test_require(s.chores.pen==.Duck && s.chores.marker.target=={kind=.Pen,index=int(Beast.Duck)},
        "virtual A marks only the explicitly selected ready pen")
    pad_frame={connected=true}
    pad_frame.pressed[.LEFT_FACE_UP]=true;pad_frame.down[.LEFT_FACE_UP]=true
    pad_frame.pressed[.RIGHT_FACE_DOWN]=true;pad_frame.down[.RIGHT_FACE_DOWN]=true
    qa_tick(&s,0.017)
    pad_frame={connected=true};qa_tick(&s,0.017)
    test_require(s.chores.pen==.Chicken && s.chores.marker.target.index==int(Beast.Duck),
        "D-pad plus A in one replay frame moves selection but never marks the unseen pen")
    qa_chord_frame(&s,.RIGHT_FACE_RIGHT)
    test_require(s.game.panel==.Ledger && s.journey.filter==.Trade,"gamepad B returns to the original Daybook filter")
    pad_frame={connected=true}
    pad_frame.pressed[READ_PANEL_PAD_MOD]=true;pad_frame.down[READ_PANEL_PAD_MOD]=true
    qa_tick(&s,0.017)
    pad_frame.pressed={};pad_frame.pressed[.LEFT_FACE_DOWN]=true;pad_frame.down[.LEFT_FACE_DOWN]=true
    qa_tick(&s,0.017)
    pad_frame={connected=true};qa_tick(&s,0.017)
    test_require(s.game.panel==.Ledger && s.journey.offset==LOG_PAGE_SIZE,
        "a held LT followed by Down still pages the R13 Daybook instead of opening chores")
    qa_chord_frame(&s,FARM_CHORES_ENTRY_PAD,.RIGHT_FACE_DOWN)
    test_require(s.game.panel==.Ledger,"an unrelated RT chord does not accidentally enter chores")
    qa_chord_frame(&s,FARM_CHORES_ENTRY_PAD)
    test_require(s.game.panel==.Farm_Chores && s.chores.filter==.Pens && s.chores.plot==12,
        "fresh lone RT opens retained plot and pen selections")
    qa_chord_frame(&s,.RIGHT_FACE_LEFT)
    test_require(s.chores.marker.target.kind==.None,"gamepad X explicitly clears a marker without invoking Map")
    pad_mock=false
    farm_chores_test_click(&s,farm_chores_tab(rect,.Blocked))
    farm_chores_test_click(&s,farm_chores_tile(rect,9))
    farm_chores_test_click(&s,farm_chores_marker_rect(rect))
    qa_press_key(&s,.F5);qa_press_key(&s,.F6);qa_press_key(&s,.F8);qa_press_key(&s,.F9);qa_press_key(&s,.E)
    test_require(s.game.panel==.Farm_Chores && s.chores.marker.target.index==9 &&
        s.game.plots[9].crop==.Berry && s.game.inv==g.inv && s.game.clock==g.clock,
        "pointer marker and familiar persistence/world keys cannot collect, move time or write behind the board")
    farm_chores_test_click(&s,log_x(rect))
    farm_chores_test_click(&s,farm_chores_chip(log_panel_rect()))
    test_require(s.game.panel==.Farm_Chores && s.chores.plot==9 && s.chores.marker.target.index==9,
        "mouse entry retains blocked plot focus and the exact marker across reopening")
    qa_press_key(&s,.ESCAPE)
    after,result:=save_payload(&s.game);defer delete(after)
    test_require(s.game==g && stat==.OK && result==.OK && string(after)==string(before) &&
        profile_entry_status(SAVE_FILE,false)==.Missing,
        "all preview controls preserve Game, serialized V5 bytes, the live pin, and absent save file")

    // Separate actual gameplay: harvest is bound to world E after closing, not to any preview action.
    s.game.panel=.None;s.game.player=plot_pos(10);s.chores.marker={target={kind=.Plot,index=10},crop=.Wheat}
    qa_press_key(&s,.E)
    test_require(s.game.plots[10].crop==.None && s.game.inv[.Wheat]==INV_LIMIT &&
        s.chores.marker.target.kind==.None && s.game.guide.pin==.Field,
        "only real gameplay changes stock and automatically removes a now-invalid marker")
    test_farm_transplant_ui()
    fmt.println("QA_TEST_PASS")
}

capture_farm_chores :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=farm_chores_fixture();g.demo_mode=true;g.panel=.Farm_Chores;g.plots[35]={}
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),chores={plot=10,pen=.Chicken}}
    qa_render_panel(&s,"qa-chores-batch-en.png")
    s.game.vi_ui=true;s.chores.filter=.Blocked;s.chores.plot=9
    qa_render_panel(&s,"qa-chores-blocked-vi.png")
    s.chores.filter=.Growing;s.chores.plot=12;s.game.day=LAST_PLAYABLE_DAY;s.game.high_contrast=true
    qa_render_panel(&s,"qa-chores-growing-final-vi.png")
    s.game.high_contrast=false;s.chores.filter=.Pens
    pad_enabled=true;pad_mock=true;pad_frame={connected=true}
    qa_chord_frame(&s,.LEFT_FACE_DOWN)
    qa_render_panel(&s,"qa-chores-pens-pad-vi.png")
    pad_mock=false;pad_frame={}
    s.game.day=9;s.game.clock=220;s.game.vi_ui=false;s.game.panel=.None;s.chores.filter=.All;s.chores.plot=10
    qa_render_panel(&s,"qa-chores-world-without-marker.png")
    farm_chores_toggle_marker(&s)
    qa_render_panel(&s,"qa-chores-world-with-both-markers.png")
    s.game.panel=.Ledger;s.game.vi_ui=true
    qa_render_panel(&s,"qa-chores-daybook-entry-vi.png")
}
