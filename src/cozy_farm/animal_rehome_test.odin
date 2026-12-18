package cozy_farm_runtime

import "core:strings"
import rl "vendor:raylib"

full_pre_bee_farm :: proc()->(g:Game) {
    g=new_game();g.level=3;g.day=18;g.player=pen_pos(.Chicken)
    kinds:=[4]Beast{.Chicken,.Duck,.Cow,.Sheep}
    for b in kinds {for _ in 0..<beast_capacity(g.level) {_=add_animal(&g,b)}}
    return
}

test_r15_progression :: proc() {
    test_rehome_guards()
    test_rehome_full_to_honey()
    test_r15_end_goal_sources()
    test_r15_roadmap_sources()
    test_r15_vi_pickups()
}

test_rehome_guards :: proc() {
    g:=full_pre_bee_farm()
    b:=Beast.Chicken
    baseline:=g
    token,status:=animal_rehome_preview(&g,b,1)
    test_require(status==.Eligible && token.armed && g==baseline &&
        animal_rehome_status(&g,.Duck,1)==.Invalid,
        "Rehome Preview names one exact species and slot without changing any farm state")
    g.animals[1].feed=beast_feed_seconds(b)
    paid_snapshot:=g
    test_require(animal_rehome_confirm(&g,&token)==.Paid_Ration && !token.armed && g==paid_snapshot,
        "Confirmation rechecks newly paid work, refuses it, and consumes the preview")
    g.animals[1]={kind=b,progress=0.9999}
    _,residue:=animal_rehome_preview(&g,b,1)
    g.animals[1]={kind=b,progress=1}
    _,ready:=animal_rehome_preview(&g,b,1)
    g.animals[1]={kind=b,progress=0.5}
    _,partial:=animal_rehome_preview(&g,b,1)
    g.area=.Town
    _,remote:=animal_rehome_preview(&g,b,2)
    test_require(residue==.Paid_Ration && ready==.Product_Ready && partial==.Partial_Product && remote==.Not_Near,
        "Rehome never offers a paid residue, ready product, partial work, or remote enclosure")
    g=baseline
    token,status=animal_rehome_preview(&g,b,2)
    raw,saved:=save_payload(&g)
    defer if raw!=nil {delete(raw)}
    test_require(status==.Eligible && saved==.OK && save_apply(&g,raw)==.OK &&
        animal_rehome_confirm(&g,&token)==.Stale && g.animals==baseline.animals,
        "Even loading an identical synthetic V5 roster invalidates earlier consent")
    test_require(animal_rehome_confirm(&g,&token)==.Invalid && g.inv==baseline.inv && g.coins==baseline.coins,
        "A stale or already consumed confirmation cannot remove anything or pay coins")
}

test_rehome_full_to_honey :: proc() {
    g:=full_pre_bee_farm()
    test_require(beast_count(&g,.None)==0 && beast_count(&g,.Bee)==0 && !animal_can_add(&g,.Bee),
        "At level three five of each of the first four species really fill all twenty slots before bees")
    g.level=4;g.coins=animal_price(.Bee)
    test_require(animal_reason(&g,.Bee)=="Farm animal cap reached (20)" &&
        land_plan_end_goal(&g)==.Bee_Pen_Full,"A valid full farm originally cannot buy honey-producing bees")
    before:=g
    token,status:=animal_rehome_preview(&g,.Chicken,3)
    test_require(status==.Eligible && animal_rehome_confirm(&g,&token)==.Done &&
        animal_rehome_confirm(&g,&token)==.Invalid && beast_count(&g,.None)==1 &&
        g.inv==before.inv && g.stash==before.stash && g.coins==before.coins,
        "Rehome frees exactly one space, preserves all stock and gold, and cannot be repeated")
    unchanged:=true
    for a,i in g.animals {if i!=3 && a!=before.animals[i] {unchanged=false}}
    test_require(unchanged && g.animals[3]==Animal{} && buy_animal(&g,.Bee) && g.coins==0 &&
        g.animals[3].kind==.Bee && beast_count(&g,.None)==0,
        "The single freed slot purchases one bee at the exact ordinary price without changing the cap")
    g.inv[.Wheat]=1
    farm_animals(&g,.Bee,.Wheat)
    update_animals(&g,beast_feed_seconds(.Bee))
    farm_animals(&g,.Bee)
    raw,status_save:=save_payload(&g);defer if raw!=nil {delete(raw)}
    fresh:=new_game()
    test_require(g.inv[.Wheat]==0 && g.inv[.Honey]==1 && g.inv[.Fertilizer]==1 &&
        status_save==.OK && save_apply(&fresh,raw)==.OK && SAVE_VERSION==6 &&
        fresh.animals==g.animals && fresh.inv==g.inv && !strings.contains(string(raw),"roster_revision"),
        "A full-farm rehome can genuinely produce honey and round-trip through unchanged V5 data")
    test_last_slot_notice()
}

test_last_slot_notice :: proc() {
    g:=full_pre_bee_farm()
    g.animals[4]={};g.coins=animal_price(.Chicken);g.panel=.Animals
    before:=g
    rows:=trade_menu(&g)
    test_require(animal_last_slot_missing(&g,.Chicken)==.Bee &&
        strings.contains(string(rows.rows[0].detail),"no room left for Bee") &&
        strings.contains(string(rows.rows[0].action),"Last slot") && g==before,
        "Affording the twentieth animal warns that the future bee has no remaining space, without blocking a purchase")
    test_require(buy_animal(&g,.Chicken) && g.coins==0 && beast_count(&g,.None)==0 &&
        strings.contains(g.notice,"no room for Bee"),"The successful twentieth purchase keeps the species warning and exact price")
    g=before;g.level=4;g.coins=animal_price(.Bee)
    test_require(animal_last_slot_missing(&g,.Bee)==.None && buy_animal(&g,.Bee) &&
        !strings.contains(g.notice,"no room"),"Purchasing the last unrepresented species does not raise a false cap warning")
}

test_r15_end_goal_sources :: proc() {
    g:=full_pre_bee_farm();g.level=4
    g.stash[.Wool_Cake]=1
    before:=g
    test_require(land_plan_end_goal(&g)==.Fetch_Cake && g==before,
        "An already-made chest Wool Cake bypasses a blocked apiary without moving it")
    g.stash[.Wool_Cake]=0;g.inv[.Honey]=1;g.stash[.Wool]=1
    test_require(land_plan_end_goal(&g)==.Fetch_Wool,"A chest wool source takes priority over pen work")
    g.stash[.Wool]=0;last_sheep:=len(g.animals)-1;g.animals[last_sheep].progress=1
    g.inv[.Fertilizer]=INV_LIMIT
    test_require(land_plan_end_goal(&g)==.Free_Wool_Fertilizer,
        "Ready sheep behind a full fertilizer stack are not offered as collectible")
    g.inv[.Fertilizer]-=1
    test_require(land_plan_end_goal(&g)==.Gather_Wool,"A single open fertilizer slot enables the actual ready wool")
    g.animals={}
    g.coins=animal_price(.Sheep)-1
    test_require(land_plan_end_goal(&g)==.Save_Sheep_Coins,"No sheep and one coin short produce a real purchase blocker")
    g.coins+=1
    test_require(land_plan_end_goal(&g)==.Buy_Sheep,"The exact sheep quote enables a real Wool source")
    g.animals[0]={kind=.Sheep,feed=12}
    test_require(land_plan_end_goal(&g)==.Await_Wool,"A paid sheep ration is recognized without suggesting an extra purchase")
}

test_r15_roadmap_sources :: proc() {
    g:=new_game();g.level=1;g.day=2
    g.inv[.Wheat]=1;g.inv[.Berry]=1;g.inv[.Bread]=2;g.inv[.Duck_Egg]=2
    g.coins=scaled_trade_price(TRADE_UPGRADES[g.level].coins)
    before:=g
    route:=quest_milestone(&g).route
    test_require(route.action==.Compost && route.pin==.Kitchen && route.count==1 &&
        route.blend==.Field_Mulch && g==before,"The matching deed can source two fertilizer from one available Compost batch")
    protected:[Item]int;protected[.Wheat]=1
    test_require(quest_roadmap_compost(&g,2,protected).action==.None,
        "Compost advice never depends on a reserved ingredient")
    g.inv[.Wheat]=order_amount_for(g.day,.Wheat)
    test_require(order_offer(&g).status==.Ready && quest_roadmap_compost(&g,2,{}).action==.None,
        "A ready Courier's exact Wheat reserve is also omitted from Compost opportunities")
    g.inv[.Wheat]+=1
    test_require(quest_roadmap_compost(&g,2,{}).action==.Compost,
        "One extra Wheat permits Compost without consuming the ready Courier amount")
    g.inv[.Wheat]=1
    g.inv[.Fertilizer]=INV_LIMIT-1
    test_require(quest_roadmap_compost(&g,2,{}).action==.None,
        "A two-output batch cannot be recommended with only one fertilizer slot")
    g.inv[.Fertilizer]=0;g.stash[.Fertilizer]=8
    g.area=.Town
    before=g;route=quest_milestone(&g).route
    test_require(route.action==.Fetch_Ingredient && route.pin==.Bed && route.item==.Fertilizer && route.count==2 &&
        g==before,"Roadmap recommends withdrawing only the exact current deed shortage from the chest")
    quest_pin_roadmap(&g,route)
    p,_,active:=quest_waypoint_target(&g)
    g.area=.Farm
    exact,label,local:=quest_waypoint_target(&g)
    _,vi,_:=map_route_copy(&g)
    test_require(active && p==GATE_TOWN && local && exact==FARM_CHEST_POS && string(label)=="Farmhouse chest" &&
        strings.contains(vi,"Rương cạnh nhà") && g.inv==before.inv && g.stash==before.stash,
        "A chest ingredient pin uses the real Town gate then exact farmhouse chest, changing no stock")
    g.inv[.Fertilizer]=INV_LIMIT
    test_require(quest_roadmap_chest(&g,.Fertilizer,2).action==.None,
        "The chest route never promises a transfer into a full matching bag stack")
}

test_r15_vi_pickups :: proc() {
    g:=new_game();g.level=1
    g.plots[0]={crop=.Wheat,growth=1};g.plots[1]={crop=.Berry,growth=1}
    g.inv[.Wheat]=INV_LIMIT
    before:=g
    copy:=vi_farm_brief(&g)
    test_require(strings.contains(copy[1],"ô 2") && !strings.contains(copy[1],"ô 1") && g==before,
        "Vietnamese starter advice prefers the legal Berry pickup over ripe Wheat with a full stack")
    g.inv[.Berry]=INV_LIMIT;g.animals[0]={kind=.Duck,progress=1}
    copy=vi_farm_brief(&g)
    test_require(strings.contains(copy[1],"ao vịt"),"A collectible pen is suggested before today's crop pile that cannot fit")
    g.inv[.Fertilizer]=INV_LIMIT
    copy=vi_farm_brief(&g)
    test_require(strings.contains(copy[1],"Túi đầy phân bón") && locale_farm_glyphs_fit(copy[1],14,690),
        "No collectible row means a specific shared fertilizer blocker instead of a failed action")
}

test_rehome_native :: proc() {
    g:=full_pre_bee_farm()
    g.demo_mode=true;g.level=4;g.panel=.Animal_Care
    g.animals[0].progress=1;g.animals[1].feed=beast_feed_seconds(.Chicken)
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    entry:=care_rehome_chip(care_rect())
    point:=rl.Vector2{entry.x+entry.width*0.5,entry.y+entry.height*0.5}
    runtime_pointer_event(point,true)
    step(&s,0.017,true)
    runtime_pointer_event(point,false)
    qa_tick(&s,0.017)
    test_require(!s.rehome.open && s.game.animals==g.animals,
        "A stale resize click at Rehome cannot open the roster")
    qa_press_key(&s,.H)
    test_require(s.rehome.open && !s.rehome.consent.armed && s.game.animals==g.animals,
        "Real keyboard H enters Rehome as a separate no-action roster")
    qa_press_key(&s,.ENTER)
    test_require(!s.rehome.consent.armed && s.rehome.feedback==.Product_Ready &&
        s.game.animals==g.animals,"Real confirm cannot arm a ready animal")
    row:=care_rehome_row(care_rehome_rect(),2)
    qa_click_screen(&s,{row.x+25,row.y+12})
    qa_press_key(&s,.ENTER)
    test_require(s.rehome.consent.armed && s.rehome.consent.slot==2 && s.game.animals==g.animals,
        "Mouse chooses an idle identity; first Enter only previews the irreversible transfer")
    qa_press_key(&s,.ESCAPE)
    test_require(s.rehome.open && !s.rehome.consent.armed && s.game.animals==g.animals,
        "Cancel returns to roster and keeps the exact animal")
    qa_press_key(&s,.ENTER)
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.F5),0,0,0}})
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.ENTER),0,0,0}})
    qa_tick(&s,0.017)
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.F5),0,0,0}})
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.ENTER),0,0,0}})
    qa_tick(&s,0.017)
    test_require(!s.rehome.consent.armed && s.game.animals==g.animals && profile_entry_status(SAVE_FILE,false)==.Missing,
        "Simultaneous save key and Confirm disarms Rehome without writing or transferring")
    preview:=care_rehome_preview_button(care_rehome_rect())
    qa_click_screen(&s,{preview.x+100,preview.y+16})
    test_require(s.rehome.consent.armed,"The pointer's separate Preview button arms only intent")
    qa_click_screen(&s,{preview.x+100,preview.y+16})
    test_require(!s.rehome.consent.armed && s.game.animals==g.animals,
        "Double-clicking Preview cannot confirm rehome because the targets never overlap")
    qa_press_key(&s,.ENTER)
    _=window_pause_guard(&s,true,false,false)
    test_require(!s.rehome.consent.armed && s.game.animals==g.animals,
        "Window focus loss disarms Rehome consent without changing the selected animal")
    s.window_pause={}
    qa_press_key(&s,.ENTER)
    button:=care_rehome_confirm_button(care_rehome_rect())
    consent_point:=rl.Vector2{button.x+52,button.y+16}
    runtime_pointer_event(consent_point,true)
    step(&s,0.017,true)
    runtime_pointer_event(consent_point,false)
    qa_tick(&s,0.017)
    test_require(!s.rehome.consent.armed && s.game.animals==g.animals,
        "A stale resize click at Confirm disarms and cannot transfer an animal")
    qa_press_key(&s,.ENTER)
    qa_click_screen(&s,consent_point)
    test_require(s.rehome.feedback==.Done && s.game.animals[2].kind==.None &&
        s.game.animals[0]==g.animals[0] && s.game.animals[1]==g.animals[1] &&
        s.game.inv==g.inv && s.game.coins==g.coins && s.game.clock==g.clock &&
        profile_entry_status(SAVE_FILE,false)==.Missing,
        "An intentional second click transfers only the selected idle animal, without payout or save")
    test_rehome_pad(&s)
}

test_rehome_pad :: proc(s:^Session) {
    old_mock,old_pad,old_frame:=pad_mock,pad_enabled,pad_frame
    defer {pad_mock,pad_enabled,pad_frame=old_mock,old_pad,old_frame}
    qa_press_key(s,.ESCAPE)
    pad_mock=true;pad_enabled=true
    pad_frame={connected=true};pad_frame.down[.RIGHT_TRIGGER_2]=true;pad_frame.pressed[.RIGHT_FACE_UP]=true
    qa_tick(s,0.017)
    test_require(s.rehome.open && s.game.panel==.Animal_Care,"RT+Y opens the separate Care roster without opening the bag")
    s.rehome.focus=2
    before:=s.game.animals
    pad_frame={connected=true};pad_frame.down[.RIGHT_FACE_DOWN]=true;pad_frame.pressed[.RIGHT_FACE_DOWN]=true
    qa_tick(s,0.017)
    qa_tick(s,0.017)
    test_require(s.rehome.consent.armed && s.rehome.wait_release && s.game.animals==before,
        "Warming a held or repeated controller A does not confirm the preview")
    pad_frame={connected=true}
    qa_tick(s,0.017)
    pad_frame={connected=true};pad_frame.pressed[.RIGHT_FACE_DOWN]=true;pad_frame.pressed[.RIGHT_FACE_RIGHT]=true
    qa_tick(s,0.017)
    test_require(!s.rehome.consent.armed && s.game.animals==before &&
        profile_entry_status(SAVE_FILE,false)==.Missing,
        "Controller cancel wins over simultaneous Confirm and produces no files")
}

capture_rehome_panels :: proc(s:^Session) {
    g:=full_pre_bee_farm()
    g.demo_mode=true;g.level=4;g.panel=.Animal_Care;g.day=18
    g.animals[0].progress=1;g.animals[1].feed=beast_feed_seconds(.Chicken)
    s.game=g;s.camera=fit_camera(g.player,g.player,1)
    s.rehome={open=true,species=.Chicken,focus=2}
    qa_render_panel(s,"qa-care-rehome-preview.png")
    s.game.vi_ui=true;s.game.high_contrast=true
    s.rehome.consent,s.rehome.feedback=animal_rehome_preview(&s.game,.Chicken,2)
    qa_render_panel(s,"qa-care-rehome-confirm-vi.png")
}
