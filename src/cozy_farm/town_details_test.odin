package cozy_farm_runtime

import "core:strings"
import "core:fmt"
import rl "vendor:raylib"

test_town_details_pure :: proc() {
    g:=new_game()
    g.day=3;g.coins=10
    g.inv[.Wheat]=4;g.stash[.Wheat]=2
    g.quests.records[0][0]={status=.Active,item=.Wheat,qty=3,reward=20,offer_day=2,deadline=3}
    snapshot:=g
    m:=quest_milestone(&g)
    n:=m.needs[0];bag,row:=roadmap_need_copy(n,false)
    test_require(n.owned==4 && n.held==3 && n.spendable==1 && n.short==3 && n.chest==2 && n.seek==1 &&
        m.route.action==.Deliver && bag=="Bag 4/4 | 3 held for orders | 1 usable" &&
        row=="Short 3 | Chest 2 | Still need 1" && g==snapshot,
        "Roadmap shows order-reserved Wheat, movable Chest stock and the actual unmet deed amount")
    g.quests={}
    g.inv[.Egg]=2;g.coins=scaled_trade_price(TRADE_UPGRADES[0].coins)
    ready:=quest_milestone(&g)
    test_require(ready.route.action==.Upgrade && ready.needs[0].short==0 && ready.needs[0].chest==0,
        "Satisfied deed never suggests withdrawing optional Chest stock")

    g=new_game()
    g.inv[.Berry]=20;g.coins=0
    reserve:[Item]int;reserve[.Berry]=13
    unit:=sell_price(&g,.Berry)
    r:=quest_milestone_surplus(&g,reserve,unit*9)
    sale:=quest_milestone_sale(&g,r,unit*9)
    test_require(r.item==.Berry && r.count==7 && sale.unit==unit && sale.gain==7*unit &&
        sale.remaining==2*unit && sale.bulk==1 && sale.single==2 && g.inv[.Berry]==20,
        "Surplus sale plans one actual five-unit Shift action and two singles without using 13 reserved units")
    g.coins=TRADE_COIN_LIMIT-7*unit;reserve={}
    r=quest_milestone_surplus(&g,reserve,9*unit)
    sale=quest_milestone_sale(&g,r,unit*9)
    test_require(r.count==7 && sale.bulk==2 && sale.single==0 &&
        trade_stock_count(&g,.Berry,TRADE_BATCH,unit)==5 && sell(&g,.Berry,5) &&
        trade_stock_count(&g,.Berry,TRADE_BATCH,unit)==2 && sell(&g,.Berry,2) && g.coins==TRADE_COIN_LIMIT,
        "Pouch-limited final bulk is used only when the real Market count is exactly the remaining two")
    g.coins=TRADE_COIN_LIMIT-unit+1
    test_require(quest_milestone_surplus(&g,reserve,9*unit).action==.None,
        "Trace that even a one-coin pouch shortfall cannot advertise an impossible sale")

    g=full_pre_bee_farm();g.level=4
    a:=town_errand_counter(&g,.Animals)
    test_require(a.status==.Farm_Full && a.capacity==20 && strings.contains(town_errand_advice(&g,.Animals,false),"Rehome"),
        "The full common roster is distinguished from individual pen limits")
    g=new_game()
    for _ in 0..<beast_capacity(g.level) {_=add_animal(&g,.Chicken)}
    a=town_errand_counter(&g,.Animals)
    test_require(a.status==.Pen_Full && beast_count(&g,.None)>0 &&
        strings.contains(town_errand_advice(&g,.Animals,true),"trại còn chỗ"),
        "A full unlocked Chicken pen does not falsely claim a full farm")
    g.animals[0]={};g.coins=animal_price(.Chicken)-1
    test_require(town_errand_counter(&g,.Animals).status==.Coins && town_errand_counter(&g,.Animals).coins==1,
        "With a vacant pen the Animals counter reports the very last required coin")
    g.coins+=1
    test_require(town_errand_counter(&g,.Animals).status==.Ready && town_errand_counter(&g,.Animals).count==1,
        "The exact price opens one eligible unlocked species, not the rest of the locked catalog")

    g=new_game();g.inv[.Wheat]=4;g.inv[.Egg]=1
    price:=scaled_trade_price(TRADE_UPGRADES[0].coins);g.coins=price-1;g.stash[.Egg]=2
    snap:=g
    c:=town_errand_counter(&g,.Tools)
    test_require(c.status==.Coins_And_Materials && c.coins==1 && c.count==1 &&
        c.missing[1]==Trade_Material{item=.Egg,count=1} &&
        town_errand_advice(&g,.Tools,false)=="Need 1 g + 1 Egg" && g==snap,
        "Tools independently reports the last coin and exact missing bag Egg, not the Eggs in Chest")
    g.coins=price
    test_require(town_errand_counter(&g,.Tools).status==.Materials && upgrade_reason(&g)!="",
        "Exact coins do not erase the missing material blocker")
    g.inv[.Egg]+=1;g.coins-=1
    test_require(town_errand_counter(&g,.Tools).status==.Coins && upgrade_reason(&g)!="",
        "An independent coin-only blocker survives after providing all materials")
    g.coins+=1
    test_require(town_errand_counter(&g,.Tools).status==.Ready && upgrade_reason(&g)=="",
        "Tools advice agrees with true character-upgrade eligibility at the exact boundary")
    g.level=4
    test_require(town_errand_counter(&g,.Tools).status==.At_Max,
        "Tools reaching maximum farm level does not invent a deed")

    specials:=[3]Item{.Bread,.Cheese,.Wool_Cake}
    for expected,i in specials {
        g=new_game();g.level=4;g.day=i+1
        q:=special_quote(&g);g.coins=TRADE_COIN_LIMIT-q
        c=town_errand_counter(&g,.Recipes)
        test_require(c.item==expected && c.quote==q && c.status==.Stock,
            "Faye's rotating named special and price match the selected live dish")
        g.stash[expected]=1;snap=g
        c=town_errand_counter(&g,.Recipes)
        test_require(c.status==.Chest && c.pouch_gap==0 && g==snap,
            "A Chest special prompts withdrawing only, without counting it as sellable stock")
        g.inv[expected]=1;g.coins+=1
        c=town_errand_counter(&g,.Recipes)
        test_require(c.status==.Space && c.pouch_gap==1 && sell_special(&g,expected)==false && g.inv[expected]==1,
            "Exactly one coin of missing space blocks the real and previewed special")
        g.coins-=1
        test_require(town_errand_counter(&g,.Recipes).status==.Ready && sell_special(&g,expected) &&
            g.coins==TRADE_COIN_LIMIT && g.stash[expected]==1,
            "With exact pouch room Faye sells the bag item only and pays the previewed quote")
    }
    test_town_closeout_copy()
}

test_town_closeout_copy :: proc() {
    r:=Trade_Receipt{kind=.Stock,beast=.Chicken,blocked_species=.Bee,total=-animal_price(.Chicken),stock=5}
    en,vi:=trade_stock_receipt_copy(r)
    test_require(strings.contains(en,"no room for Bee") && strings.contains(vi,"hết chỗ cho Ong") &&
        locale_farm_glyphs_fit(vi,14,712),"The exact Stock warning remains in a fitted bilingual receipt")
    max_held:=Quest_Milestone_Need{item=.Wheat,required=4,owned=999,held=998,spendable=1,short=3,chest=2,seek=1}
    bag,short:=roadmap_need_copy(max_held,true)
    test_require(locale_farm_glyphs_fit(bag,13,400) && locale_farm_glyphs_fit(short,12,400),
        "Roadmap's real maximum held and owned stock amounts fit the Vietnamese ingredient card")
    for action in Quest_Milestone_Action {
        m:=Quest_Milestone{route={action=action,item=.Sunflower_Crunch,supply=.Moon_Plum_Seed,beast=.Sheep,count=12},
            sale={unit=999,gain=11988,remaining=1000000,bulk=2,single=2}}
        a,b:=roadmap_route_copy(m,true,true)
        test_require(locale_farm_glyphs_fit(a,15,742) && locale_farm_glyphs_fit(b,14,742),
            "Every Roadmap action and exact controller sale breakdown has supported Vietnamese glyphs and rail width")
    }
}

r17_receipt_fixture :: proc()->(g:Game) {
    g=full_pre_bee_farm()
    g.day=18;g.clock=201;g.demo_mode=true;g.animals[4]={};g.coins=animal_price(.Chicken)
    g.area=.Town;g.player=TOWN_START;g.panel=.Animals
    return
}

test_town_details_native :: proc(s:^Session) {
    g:=r17_receipt_fixture()
    shop_reset()
    s.game=g;s.camera=fit_camera(g.player,g.player,1)
    s.journey={}
    row:=trade_row_rect(trade_rect(),0)
    qa_click_screen(s,{row.x+140,row.y+14})
    entries,n:=log_visible(&s.journey)
    price:=animal_price(.Chicken)
    test_require(n==2 && entries[0].kind==.Animal_Arrived && entries[0].beast==.Chicken &&
        entries[0].source==.Trade && entries[0].day==g.day && entries[0].minute==log_minute(&s.game) &&
        entries[1].kind==.Coins && entries[1].delta==-price && s.game.inv==g.inv &&
        trade_view.receipt.blocked_species==.Bee && s.game.coins==0,
        "Actual pointer purchase appends one Stock arrival, one exact debit, and the receipt's original future species")
    qa_click_screen(s,{row.x+140,row.y+14})
    rollup:=journal_day_summary(&s.journey,g.day)
    test_require(rollup.events==2 && rollup.animals_arrived==1 && rollup.coin_out==price &&
        rollup.items.units_in==0 && rollup.items.units_out==0 && trade_view.receipt.blocked_species==.Bee,
        "A refused repeat click cannot reuse the previous successful receipt or duplicate a Stock journal row")
    s.game.area=.Farm;s.game.player=pen_pos(.Chicken);s.game.panel=.Animal_Care
    s.game.animals[0].progress=1
    qa_press_key(s,.H);qa_press_key(s,.ENTER)
    test_require(!s.rehome.consent.armed && s.rehome.feedback==.Product_Ready && s.journey.count==2,
        "Blocked ready animal does not produce any Rehome journal note")
    qa_press_key(s,.DOWN);qa_press_key(s,.ENTER)
    test_require(s.rehome.consent.armed && s.rehome.consent.slot==1 && s.journey.count==2,
        "Preview names the exact idle animal and never writes a journal note")
    qa_press_key(s,.ESCAPE)
    test_require(!s.rehome.consent.armed && s.journey.count==2,"Cancel also leaves the journal byte-identical")
    qa_press_key(s,.ENTER)
    confirm:=care_rehome_confirm_button(care_rehome_rect())
    qa_click_screen(s,{confirm.x+90,confirm.y+15})
    entries,n=log_visible(&s.journey)
    rollup=journal_day_summary(&s.journey,g.day)
    test_require(n==3 && entries[0].kind==.Animal_Rehomed && entries[0].beast==.Chicken &&
        entries[0].source==.Farm && entries[0].day==g.day && entries[0].minute==log_minute(&s.game) &&
        rollup.events==3 && rollup.animals_arrived==1 && rollup.animals_rehomed==1 &&
        rollup.coin_out==price && rollup.coin_in==0 && s.game.coins==0 && s.game.inv==g.inv &&
        s.game.animals[1].kind==.None && s.game.animals[0].progress==1,
        "Only the confirmed exact Rehome appends one species note, with no payout, item mutation, or second debit")
    good:=s.journey
    for _ in 0..<len(s.journey.rows) {qa_tick(s,0.017)}
    test_require(s.journey==good,"Animation frames, released input and old receipts cannot repeat the actual Rehome")
    s.journey.filter=.Farm;entries,n=log_visible(&s.journey)
    test_require(n==1 && entries[0].kind==.Animal_Rehomed,"Farm filter shows farewell, not the earlier purchase")
    s.journey.filter=.Trade;entries,n=log_visible(&s.journey)
    test_require(n==2 && entries[0].kind==.Animal_Arrived,"Trade filter shows the animal arrival with its actual debit")
    encoded,status:=save_payload(&s.game)
    defer if encoded!=nil {delete(encoded)}
    reopened:=Session{game=new_game()}
    test_require(status==.OK && SAVE_VERSION==5 && save_apply(&reopened.game,encoded)==.OK &&
        reopened.journey.count==0 && reopened.game.animals==s.game.animals &&
        !strings.contains(string(encoded),"Animal_Rehomed") && !strings.contains(string(encoded),"Animal_Arrived"),
        "V5 round-trip retains actual roster state but does not serialize journal notes")
    for i in 0..<len(s.journey.rows)-1 {log_entry(&s.journey,{kind=.Item,source=.Farm,item=.Wheat,delta=1,day=g.day,minute=i})}
    rollup=journal_day_summary(&s.journey,g.day)
    test_require(rollup.limited && rollup.animals_arrived==0 && rollup.animals_rehomed==1 && rollup.coin_out==0,
        "The ring independently expires an earlier purchase and debit while retaining the latest rehoming only")
    s.journey=good
}

capture_town_details :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    s:Session
    test_town_details_native(&s)
    purchased:=r17_receipt_fixture();before:=purchased.coins
    receipt:=trade_activate_receipt(&purchased,trade_menu(&purchased).rows[0])
    test_require(receipt.kind==.Stock && receipt.total==-before,"Receipt capture uses the actual purchase path")
    s.game=purchased;s.game.vi_ui=true;s.game.high_contrast=true
    trade_view={panel=.Animals,receipt=receipt}
    qa_render_panel(&s,"qa-town-details-stock-vi.png")
    s.game.panel=.Ledger;s.journey.filter=.All
    qa_render_panel(&s,"qa-town-details-daybook-vi.png")
    journal_summary_open(&s)
    qa_render_panel(&s,"qa-town-details-summary-vi.png")

    g:=full_pre_bee_farm()
    g.day=3;g.level=4;g.demo_mode=true;g.vi_ui=true;g.high_contrast=true
    g.area=.Town;g.player=TOWN_START;g.panel=.Town_Errand
    g.stash[.Wool_Cake]=1
    g.coins=0
    s.game=g;s.town_errand={focus=.Recipes}
    qa_render_panel(&s,"qa-town-details-errand-vi.png")
    s.game.level=3;s.game.day=2;s.game.stash[.Cheese]=1
    s.town_errand.focus=.Tools
    qa_render_panel(&s,"qa-town-details-tools-vi.png")

    g=new_game();g.demo_mode=true;g.day=3;g.vi_ui=true;g.coins=10
    g.inv[.Wheat]=4;g.stash[.Wheat]=2
    g.quests.records[0][0]={status=.Active,item=.Wheat,qty=3,reward=20,offer_day=2,deadline=3}
    quest_open_roadmap(&g)
    s.game=g
    qa_render_panel(&s,"qa-town-details-roadmap-vi.png")

    g=new_game();g.level=1;g.demo_mode=true;g.day=3;g.coins=0
    g.inv[.Berry]=17
    for i in 0..<plot_capacity(g.level) {g.plots[i]={crop=.Berry,growth=0.5}}
    quest_open_roadmap(&g)
    m:=quest_milestone(&g)
    test_require(m.route.action==.Sell && m.sale.bulk==3 && m.sale.single==1,
        "Rendered Roadmap uses a live mixed sale plan rather than spending a spare unit")
    s.game=g
    old_enabled,old_mock,old_frame,old_hint:=pad_enabled,pad_mock,pad_frame,pad_last_hint
    defer {pad_enabled,pad_mock,pad_frame,pad_last_hint=old_enabled,old_mock,old_frame,old_hint}
    pad_enabled,pad_mock,pad_last_hint=true,true,true
    pad_frame={connected=true}
    qa_render_panel(&s,"qa-town-details-market-pad.png")
    s.game.vi_ui=true
    qa_render_panel(&s,"qa-town-details-market-pad-vi.png")
    fmt.println("PASS: Town animal journal, receipts, errands and Roadmap native")
}
