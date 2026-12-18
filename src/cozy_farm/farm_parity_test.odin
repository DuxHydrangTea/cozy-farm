package cozy_farm_runtime

import "core:strings"
import rl "vendor:raylib"

test_r13_farm_parity :: proc() {
    test_r13_fertilizer_eta()
    test_r13_pen_state()
    test_r13_pen_batch()
    test_r13_catalog_and_budget()
    test_r13_compost_values()
}

test_r13_fertilizer_eta :: proc() {
    g:=new_game();g.clock=DUSK-50;g.inv[.Fertilizer]=1;g.tool_pin=.Fertilizer
    g.plots[0]={crop=.Wheat,growth=0.3}
    before:=g
    plain:=farm_plot_prompt(&g,0,.None)
    fertilize:=farm_plot_prompt(&g,0,.Fertilizer)
    en:=string(focus_plot_action(&g,0,.Fertilizer))
    vi:=focus_farm_preview_vi(&g,{.Plot,0})
    keyboard:=string(farm_plot_hint(&g,0,.Fertilizer))
    pointer:=string(hud_target_action(&g,{.Plot,0},true,false,.Pointer))
    pad:=string(hud_target_action(&g,{.Plot,0},true,false,.Controller))
    test_require(plain.eta.after_dawn && fertilize.kind==.Fertilize && !fertilize.eta.after_dawn &&
        fertilize.eta.seconds==41 && strings.contains(en,"in 41s") &&
        strings.contains(keyboard,"in 41s") && strings.has_prefix(pointer,"Click ") &&
        strings.has_prefix(pad,"A ") && strings.contains(vi,"Bón phân") &&
        strings.contains(vi,"còn 41 giây") && locale_farm_glyphs_fit(vi,15,404) && g==before,
        "Keyboard, mouse, pad and bilingual Focus predict fertilized work that can beat dusk")
    farm_plot(&g,0,.Fertilizer)
    test_require(g.plots[0].fertilized && g.inv[.Fertilizer]==0,"Applying the predicted fertilizer spends exactly one")
    g.inv[.Fertilizer]=1
    again:=farm_plot_prompt(&g,0,.Fertilizer)
    farm_plot(&g,0,.Fertilizer)
    test_require(again.kind==.Already_Fertilized && g.inv[.Fertilizer]==1 &&
        strings.contains(string(farm_plot_hint(&g,0,.Fertilizer)),"Already fertilized"),
        "Already-fertilized tool hints never promise or spend a second unit")
    update_farm(&g,41)
    test_require(g.plots[0].growth==1,"The real crop reaches ripeness within the displayed fertilizer ETA")
    g=before;g.inv[.Fertilizer]=0
    missing:=farm_plot_prompt(&g,0,.Fertilizer)
    test_require(missing.kind==.Fertilizer_Missing && missing.eta==plain.eta &&
        strings.contains(string(farm_plot_hint(&g,0,.Fertilizer)),"No fertilizer") &&
        focus_farm_preview_vi(&g,{.Plot,0})=="Túi không có phân bón",
        "An empty fertilizer stack presents the blocker and keeps the unamended estimate")
}

test_r13_pen_state :: proc() {
    g:=new_game();g.level=1;g.clock=DUSK
    g.animals[0]={kind=.Duck,progress=0.9999}
    g.animals[1]={kind=.Duck,progress=0.4,feed=45.6}
    before:=g
    p:=farm_pen_prompt(&g,.Duck,.None)
    en:=string(farm_pen_hint(&g,.Duck))
    g.tool_pin=.None
    vi:=focus_farm_preview_vi(&g,{.Pen,int(Beast.Duck)})
    test_require(p.kind==.Producing && p.eta.after_dawn && p.eta.seconds==1 &&
        strings.contains(en,"1s after dawn") && strings.contains(vi,"Trứng vịt") &&
        locale_farm_glyphs_fit(vi,15,404) && g==before,
        "A legacy paid residue is predicted ahead of ordinary rations, not as a million-second wait")
    _=advance_day(&g)
    update_animals(&g,0.001)
    test_require(g.animals[0].progress==1 && g.animals[1].progress<1,
        "The same legacy residue finishes on the first actual daylight step")
    g.animals[0]={kind=.Duck}
    g.tool_pin=.Moon_Plum;g.inv[.Moon_Plum]=1;g.inv[.Melon]=1
    before=g
    p=farm_pen_prompt(&g,.Duck,.Moon_Plum)
    vi=focus_farm_preview_vi(&g,{.Pen,int(Beast.Duck)})
    test_require(p.kind==.Selected_Feed_Blocked && p.busy && p.eta.seconds>1 &&
        strings.has_prefix(string(farm_pen_hint(&g,.Duck,.Moon_Plum)),"Selected feed unavailable") &&
        strings.contains(vi,"không phù hợp") && locale_farm_glyphs_fit(vi,15,404) && g==before,
        "A hungry animal's blocked active feed takes precedence over another animal's pending ETA")
    farm_animals(&g,.Duck,.Moon_Plum)
    test_require(g.animals==before.animals && g.inv==before.inv && g.animals[0].feed==0,
        "Attempting the blocked pen feed does not silently consume another crop")
}

test_r13_pen_batch :: proc() {
    g:=new_game();g.level=1
    for i in 0..<3 {g.animals[i]={kind=.Duck}}
    g.inv[.Wheat]=1;g.inv[.Melon]=1
    old:=g
    batch:=pen_batch_plan(&g,.Duck,.None)
    line:=string(pen_batch_preview(&g,.Duck,.None))
    farm_animals(&g,.Duck,.None,true)
    test_require(batch.count==3 && !batch.enough && strings.contains(line,"2/3") && strings.contains(line,"Short 1") &&
        g.inv==old.inv && g.animals==old.animals,"A short pen feed displays one missing ration and never partially feeds")
    g.inv[.Berry]=1
    line=string(pen_batch_preview(&g,.Duck,.None))
    farm_animals(&g,.Duck,.None,true)
    test_require(strings.contains(line,"Wheat 1, Melon 1 +1 more") && g.inv[.Wheat]==0 &&
        g.inv[.Melon]==0 && g.inv[.Berry]==0 && g.animals[2].feed>0,
        "The batch hint shows the real feed mix in the order of consumption")
    for i in 0..<3 {g.animals[i].progress=1;g.animals[i].feed=0}
    g.inv[.Duck_Egg]=INV_LIMIT-2;g.inv[.Fertilizer]=INV_LIMIT-1
    old=g
    line=string(pen_batch_preview(&g,.Duck,.None))
    farm_animals(&g,.Duck,.None,true)
    test_require(strings.contains(line,"1 Duck egg") && strings.contains(line,"2 fertilizer") &&
        g.inv==old.inv && g.animals==old.animals,
        "Paired batch collection reports both exact deficits and does not mutate either stack")
}

test_r13_catalog_and_budget :: proc() {
    ordered:=[7]int{5,9,12,15,19,28,34}
    seen:[Item]bool
    all:=len(TRADE_SEEDS)==len(CROP_RULES)-1
    for seed,i in TRADE_SEEDS {
        crop:=seed_crop(seed)
        if crop==.None || i>=len(ordered) {all=false;continue}
        rule:=CROP_RULES[crop]
        all=all && !seen[seed] && int(crop)==i+1 && crop_seed(crop)==seed &&
            produce_crop(rule.produce)==crop && pantry_crop(rule.produce)==crop &&
            !feed_crop(seed) && feed_crop(rule.produce) && hotbar_eligible(seed) &&
            seed_price(seed)==scaled_trade_price(ordered[i]) &&
            strings.has_prefix(string(item_use(seed)),"Seeds stall")
        seen[seed]=true
        for day in 1..=(4*DAYS_PER_SEASON) {
            expected:=rule.season_required<0 || season(day)==rule.season_required
            all=all && can_plant_crop(crop,day,rule.unlock_level)==expected
            if rule.unlock_level>0 {all=all && !can_plant_crop(crop,day,rule.unlock_level-1)}
        }
    }
    test_require(all && seed_crop(Item(999))==.None && !feed_crop(.None) && seed_price(.Wheat)==0 &&
        strings.contains(string(item_use(.Snow_Turnip_Seed)),"level 2") &&
        strings.contains(string(item_use(.Fertilizer)),"Workshop Compost"),
        "The shared crop catalog retains exact prices, order, seasons, unlocks, seed/feed reverse lookups and item directions")
    g:=new_game();g.inv={};g.day=7;g.coins=animal_price(.Chicken)
    g.stash[.Melon_Seed]=1
    test_require(trade_seed_budget_low(&g,0),"An empty planned purse cannot rely on an out-of-season chest seed")
    g.stash[.Wheat_Seed]=1
    before:=g
    test_require(!trade_seed_budget_low(&g,0) && g==before,
        "Animal purchase preview respects a legal seed backup without transferring stock")
    test_require(buy_animal(&g,.Chicken) && g.coins==0 && !strings.contains(g.notice,"budget") &&
        g.inv[.Wheat_Seed]==0 && g.stash[.Wheat_Seed]==1 && beast_count(&g,.Chicken)==1,
        "Exact-purse animal purchase uses the same warning model without changing price or seed ownership")
}

test_r13_compost_values :: proc() {
    g:=new_game();g.coins=TRADE_COIN_LIMIT
    g.inv[.Wheat]=12;g.inv[.Berry]=12;g.inv[.Melon]=12;g.inv[.Pumpkin]=12
    all:=true
    for day in 1..=(4*DAYS_PER_SEASON) {
        g.day=day
        before:=g
        for blend in Compost_Blend {
            q:=compost_quote(&g,blend,4)
            rule:=compost_recipe(blend)
            expected:=0
            for material in rule.materials {expected+=4*material.count*market_quote(material.item,g.day)}
            en,vi:=compost_market_copy(q)
            all=all && q.status==.OK && q.input_market_value==expected &&
                q.output_market_value==q.fertilizer_out*market_quote(.Fertilizer,g.day) &&
                q.output_market_value<expected && strings.contains(en,"Market") &&
                locale_farm_glyphs_fit(vi,13,312) && g==before
        }
    }
    test_require(all && locale_farm_glyphs_fit(COMPOST_CONTROLS_VI,14,662),
        "Compost gross comparison is exact across four seasons, unchanged by a full purse, and fits Vietnamese controls")
}

test_compost_input_safety :: proc() {
    old_mock,old_pad,old_frame:=pad_mock,pad_enabled,pad_frame
    defer {pad_mock,pad_enabled,pad_frame=old_mock,old_pad,old_frame}
    g:=new_game();g.demo_mode=true;g.player=PROCESS_POS;g.panel=.Compost
    g.inv[.Wheat]=8;g.inv[.Berry]=8;g.inv[.Melon]=8;g.inv[.Pumpkin]=8
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    rect:=compost_window()
    orchard:=compost_panel_row(rect,1)
    qa_click_screen(&s,{orchard.x+25,orchard.y+20})
    test_require(s.compost_index==1 && s.game.inv==g.inv,"One click on a compost row browses without using ingredients")
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.UP),0,0,0}})
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.ENTER),0,0,0}})
    qa_tick(&s,0.017)
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.UP),0,0,0}})
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.ENTER),0,0,0}})
    qa_tick(&s,0.017)
    test_require(s.compost_index==0 && s.game.inv==g.inv,"Same-frame keyboard navigation plus Confirm only navigates")
    button:=compost_make_button(orchard)
    rl.PlayAutomationEvent({type=QA_MOUSE_POS,params={i32(button.x+25),i32(button.y+10),0,0}})
    rl.PlayAutomationEvent({type=QA_MOUSE_DOWN,params={0,0,0,0}})
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.ENTER),0,0,0}})
    qa_tick(&s,0.017)
    rl.PlayAutomationEvent({type=QA_MOUSE_UP,params={0,0,0,0}})
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.ENTER),0,0,0}})
    qa_tick(&s,0.017)
    test_require(s.compost_index==1 && s.game.inv[.Melon]==7 && s.game.inv[.Pumpkin]==7 &&
        s.game.inv[.Wheat]==8 && s.game.inv[.Fertilizer]==4,
        "A deliberate Make button and simultaneous Enter are one exact orchard batch, not two actions")
    pad_mock=true;pad_enabled=true;pad_frame={connected=true}
    pad_frame.pressed[.LEFT_FACE_UP]=true;pad_frame.pressed[.RIGHT_FACE_DOWN]=true
    old:=s.game.inv
    qa_tick(&s,0.017)
    test_require(s.compost_index==0 && s.game.inv==old,"The controller's simultaneous D-pad and A cannot commit a new row")
    pad_frame={connected=true};pad_frame.pressed[.RIGHT_FACE_DOWN]=true;pad_frame.down[.RIGHT_TRIGGER_2]=true
    qa_tick(&s,0.017)
    pad_frame={connected=true}
    qa_tick(&s,0.017)
    test_require(s.game.inv[.Wheat]==3 && s.game.inv[.Berry]==3 && s.game.inv[.Fertilizer]==14 &&
        s.game.coins==g.coins && s.game.clock==g.clock && profile_entry_status(SAVE_FILE,false)==.Missing,
        "An explicit RT+A cooks at most five batches with exact stock, no coins, no time and no save")
}
