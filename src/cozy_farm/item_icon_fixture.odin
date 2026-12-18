package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

test_item_icon_mapping :: proc() {
    ids:=[12]Item{.Wheat,.Wheat_Seed,.Berry,.Berry_Seed,.Melon,.Pumpkin,.Pumpkin_Seed,.Sunflower,.Sunflower_Seed,.Egg,.Milk,.Cheese}
    origins:=[12]rl.Vector2{{0,48},{16,48},{0,176},{16,176},{96,112},{0,96},{16,96},{0,128},{16,128},{96,16},{112,144},{96,128}}
    found:=0
    for item in Item {
        r,ok:=item_icon_rect(item)
        if !ok {continue}
        found+=1
        test_require(r.width==16 && r.height==16 && r.x+16<=128 && r.y+16<=192 &&
            i32(r.x)%16==0 && i32(r.y)%16==0,"item icon uses a full in-bounds 16 px atlas cell")
    }
    for item,i in ids {
        r,ok:=item_icon_rect(item)
        test_require(ok && r.x==origins[i].x && r.y==origins[i].y,
            "reviewed item identity uses its exact sheet rectangle")
    }
    test_require(found==len(ids),"unverified items never alias another sprite")
}

test_item_icon_ui :: proc(o:Options) {
    test_item_icon_mapping()
    init_screen(o,true,true)
    defer rl.CloseWindow()
    test_require(qa_window_is_hidden(),"optional item-art QA stays on a hidden window")
    present:=item_icon_assets_open()
    fmt.printf("QA_ITEM_ICON_ASSET=%v\n",present)
    defer item_icon_assets_close()
    rl.BeginDrawing()
    rl.ClearBackground(BAG_CREAM)
    test_require(item_icon_draw(.Wheat,3,3)==present &&
        !item_icon_draw(.None,3,3) && !item_icon_draw(.Duck_Egg,3,3),
        "painted icon follows optional presence without posing as another item")
    test_require(item_icon_caption_offset(.Wheat,3,3,120,140)==0 &&
        item_icon_caption_offset(.Wheat,30,3,120,155)==(22 if present else 0),
        "a cramped or missing icon never displaces the full caption")
    rl.EndDrawing()

    g:=new_game();g.demo_mode=true;g.level=4;g.day=4;g.clock=270
    for i in 1..<len(g.inv) {g.inv[Item(i)]=i}
    g.inv[.Wheat]=999
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),bag_focus=.Wheat}
    s.game.panel=.Inventory
    qa_render_panel(&s,"qa-item-icons-bag.png")
    s.game.panel=.Bag_Search;s.game.vi_ui=true;s.game.high_contrast=true
    s.bag_query={};_=bag_search_push(&s.bag_query,'l')
    qa_render_panel(&s,"qa-item-icons-search.png")
    s.game.panel=.Seeds;s.game.area=.Town;s.game.player=STALL_POS[0]+{0,62}
    shop_reset()
    qa_render_panel(&s,"qa-item-icons-seeds.png")
    test_require(trade_row_icon_item(.Seeds,.Wheat_Seed)==.Wheat_Seed &&
        trade_row_icon_item(.Seeds,.Pumpkin_Seed)==.Pumpkin_Seed &&
        trade_row_icon_item(.Seeds,.Wheat)==.None && trade_row_icon_item(.Seeds,.None)==.None &&
        trade_row_icon_item(.Tools,.Wheat_Seed)==.None,
        "seed-shelf icon follows the real seed identity, not barter, basket or upgrades")
    s.game.panel=.Market;s.game.player=STALL_POS[3]+{0,62};s.game.vi_ui=false;s.game.high_contrast=false
    shop_reset()
    qa_render_panel(&s,"qa-item-icons-market.png")
    s.game.panel=.Market_Outlook;s.outlook_item=.Milk;s.game.vi_ui=true
    qa_render_panel(&s,"qa-item-icons-outlook.png")
    test_require(trade_row_icon_item(.Market,.Wheat)==.Wheat &&
        trade_row_icon_item(.Market,.Milk)==.Milk && trade_row_icon_item(.Market,.Wheat_Seed)==.None &&
        trade_row_icon_item(.Market,.None)==.None &&
        market_outlook(&s.game,s.outlook_item).item==.Milk,
        "Market art follows the offered item and the Outlook follows its own focus")
    s.outlook_item=.Melon
    qa_render_panel(&s,"qa-item-icons-melon.png")
    _,seed_matches:=item_icon_rect(.Melon_Seed)
    test_require(market_outlook(&s.game,s.outlook_item).item==.Melon && !seed_matches,
        "the watermelon slice identifies only the harvested Melon, never its seeds")
    s.game.panel=.Chest;s.game.area=.Farm;s.game.player=BED_POS
    s.game.stash[.Egg]=34;s.game.stash[.Berry]=21
    s.chest_deposit=true;s.game.high_contrast=true
    qa_render_panel(&s,"qa-item-icons-chest.png")
    list:=chest_items(&s)
    test_require(s.game.stash[.Egg]==34 && s.game.stash[.Berry]==21 &&
        chest_item_at(&list,0)!=.None,"painting the chest uses stocked items without transferring from either side")
    s.game.panel=.Orders;s.game.area=.Town;s.game.player=STALL_POS[3]+{0,62}
    s.game.day=ORDER_OPEN_DAY;s.game.vi_ui=false
    before:=order_offer(&s.game)
    qa_render_panel(&s,"qa-item-icons-orders.png")
    s.order_breakfast=true;s.game.vi_ui=true
    parcel:=breakfast_parcel(&s.game)
    qa_render_panel(&s,"qa-item-icons-breakfast.png")
    s.order_breakfast=false;s.order_specialty=true
    qa_render_panel(&s,"qa-item-icons-specialty-unchanged.png")
    test_require(before.item==.Wheat && before==order_offer(&s.game) &&
        parcel==breakfast_parcel(&s.game) && s.game.order_claim_day==0 && !s.order_armed,
        "drawing matched order goods leaves both advertised transactions and their claim untouched")
    s.game.panel=.Pantry;s.game.area=.Farm;s.game.player=PROCESS_POS;s.pantry_index=1
    s.game.vi_ui=true;shop_reset()
    qa_render_panel(&s,"qa-item-icons-pantry.png")
    s.game.panel=.Processor;s.game.vi_ui=false
    qa_render_panel(&s,"qa-item-icons-workshop.png")
    s.game.vi_ui=true
    trade_view.panel=.Processor
    recipes:=trade_menu(&s.game,1)
    test_require(recipes.rows[recipes.count-1].variant==.Egg_Free,
        "the focused localized comparison is the actual egg-free recipe")
    trade_focus_select(&trade_view,&recipes,recipes.count-1,s.game.level)
    qa_render_panel(&s,"qa-item-icons-eggfree.png")
    paired_workshop_open(&trade_view.paired)
    qa_render_panel(&s,"qa-item-icons-paired.png")
    test_require(trade_row_icon_item(.Processor,.Cheese)==.Cheese &&
        trade_row_icon_item(.Processor,.Wheat_Seed)==.None &&
        trade_row_icon_item(.Processor,.Bread)==.None,
        "shop art identifies Cheese without relabeling other recipes or seed conversions")
    shop_reset()
    test_require(s.game.inv==g.inv && s.game.coins==g.coins && s.game.slot==g.slot,
        "painting item icons never changes stock, wallet or equipment")
    bar:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    bar.game.panel=.None
    qa_render_panel(&bar,"qa-item-icons-hotbar.png")
    first:=hotbar_assign(&bar.game,1,.Wheat_Seed)
    next:=hotbar_assign(&bar.game,2,.Berry)
    bar.game.vi_ui=true
    qa_render_panel(&bar,"qa-item-icons-hotbar-custom.png")
    bar.game.high_contrast=true
    qa_render_panel(&bar,"qa-item-icons-hotbar-hc-unchanged.png")
    test_require(first && next && hotbar_at(&bar.game,1)==.Wheat_Seed && hotbar_at(&bar.game,2)==.Berry &&
        !hotbar_item_sprite_allowed(.Wheat_Seed,true,false) &&
        hotbar_item_sprite_allowed(.Berry,true,false) &&
        !hotbar_item_sprite_allowed(.Berry,true,true) && bar.game.inv==g.inv,
        "asset hotbar preserves assigned seed initials, high contrast, and exact stock")
    supply_game:=g
    supply_game.panel=.Market;supply_game.area=.Town;supply_game.player=STALL_POS[3]+{0,62}
    supply_game.inv={};supply_game.coins=500;supply_game.high_contrast=true
    supply_game.animals[0]={kind=.Chicken};supply_game.animals[1]={kind=.Duck};supply_game.animals[2]={kind=.Cow}
    supplies:=Session{game=supply_game,camera=fit_camera(supply_game.player,supply_game.player,1)}
    shop_reset()
    supplies.game.day=1
    qa_render_panel(&supplies,"qa-item-icons-supply-eggs.png")
    supplies.game.day=2;supplies.game.vi_ui=true
    qa_render_panel(&supplies,"qa-item-icons-supply-duck-unchanged.png")
    supplies.game.day=3
    qa_render_panel(&supplies,"qa-item-icons-supply-milk.png")
    test_require(market_supply_offer(&supplies.game).item==.Milk && supplies.game.market_supply_day==0 &&
        supplies.game.inv==supply_game.inv && supplies.game.coins==supply_game.coins,
        "drawing a Market supply row does not buy the item or consume the daily stamp")
    chest_scene:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    chest_scene.game.panel=.Chest;chest_scene.game.player=FARM_CHEST_POS
    chest_scene.game.vi_ui=true;chest_scene.game.high_contrast=true
    chest_scene.game.inv={};chest_scene.game.stash={};chest_scene.chest_source_only=true
    chest_scene.game.stash[.Egg]=999
    chest_scene.chest_deposit=false
    qa_render_panel(&chest_scene,"qa-item-icons-transfer-preview.png")
    stocked:=chest_items(&chest_scene)
    selected:=chest_item_at(&stocked,0)
    all_fit:=true
    for item in Item {
        if !storage_valid_item(item) {continue}
        vn:=chest_preview_label(item,true)
        en:=fmt.ctprintf("%s",chest_preview_label(item,false))
        all_fit=all_fit && vi_supported(vn) && vi_width(vn,chest_vi_fit_size(vn,19,250))<=250 &&
            trade_fitted_size(en,250,19)>0
    }
    chest_scene.game.stash[.Milk]=3
    short_list:=chest_items(&chest_scene)
    chest_scene.chest_index=chest_index_for_item(&short_list,.Milk,0)
    short:=chest_item_at(&short_list,chest_scene.chest_index)
    qa_render_panel(&chest_scene,"qa-item-icons-transfer-preview-short.png")
    chest_scene.chest_deposit=true
    empty:=chest_items(&chest_scene)
    test_require(all_fit && selected==.Egg && chest_preview_label(selected,true)=="Xem chuyển: Trứng gà" &&
        short==.Milk && chest_preview_label(short,true)=="Xem chuyển: Sữa" &&
        chest_preview_label(chest_item_at(&empty,0),true)=="XEM TRƯỚC KHI CHUYỂN" &&
        chest_scene.game.stash[.Egg]==999 && chest_scene.game.inv[.Egg]==0,
        "Chest preview identifies the actual source-only row, fits all items, and falls back when empty")
    test_market_outlook_lot_input()
    test_require(qa_window_is_hidden(),"optional item-art QA remained hidden")
    fmt.println("QA_TEST_PASS")
}
