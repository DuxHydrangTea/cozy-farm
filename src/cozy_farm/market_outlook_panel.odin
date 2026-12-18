package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

market_outlook_open :: proc(s:^Session) {
    if s.game.panel!=.Market {return}
    s.outlook_item=market_outlook_selected(&s.game)
    s.outlook_lot_mode=.Whole_Bag
    s.game.panel=.Market_Outlook
}
market_outlook_close :: proc(s:^Session) {
    if s.game.panel!=.Market_Outlook {return}
    s.outlook_lot_mode=.Whole_Bag
    s.game.panel=.Market
}

market_outlook_lot_cycle :: proc(s:^Session) {
    if s.game.panel!=.Market_Outlook {return}
    switch s.outlook_lot_mode {
    case .Whole_Bag: s.outlook_lot_mode=.One
    case .One: s.outlook_lot_mode=.Up_To_Five
    case .Up_To_Five: s.outlook_lot_mode=.Whole_Bag
    }
}
market_outlook_cycle :: proc(s:^Session,delta:int) {
    if s.game.panel!=.Market_Outlook {return}
    items,n:=market_outlook_items()
    if n<1 {return}
    i0:=0
    for item,i in items[:n] {if item==s.outlook_item {i0=i;break}}
    nudge:=clamp(delta,-1,1)
    s.outlook_item=items[(i0+nudge+n)%n]
}
market_outlook_chip :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+r.width-304,r.y+17,136,34}
}

market_outlook_rect :: proc()->rl.Rectangle {
    return {f32(rl.GetScreenWidth()-799)*0.5,f32(rl.GetScreenHeight()-421)*0.5,799,421}
}
market_outlook_arrow :: proc(r:rl.Rectangle,right:bool)->rl.Rectangle {
    return {r.x+(719 if right else 29),r.y+74,51,36}
}
market_outlook_lot_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+r.width-231,r.y+15,160,31}
}

market_outlook_lot_chip_copy :: proc(mode:Market_Outlook_Lot_Mode,vi,use_pad:bool)->string {
    key:="L3" if use_pad else "Q"
    label:string
    switch mode {
    case .Whole_Bag: label="Cả túi" if vi else "Whole bag"
    case .One: label="1 món" if vi else "One item"
    case .Up_To_Five: label="Tối đa 5" if vi else "Up to 5"
    }
    return fmt.tprintf("%s: %s",key,label)
}

market_outlook_draw_lot_chip :: proc(s:^Session,r:rl.Rectangle) {
    b:=market_outlook_lot_rect(r)
    rl.DrawRectangleRounded(b,0.27,8,BAG_DEEP)
    use_pad:=pad_hint_ready()
    en:=market_outlook_lot_chip_copy(s.outlook_lot_mode,false,use_pad)
    vi:=market_outlook_lot_chip_copy(s.outlook_lot_mode,true,use_pad)
    field_draft_text(s.game.vi_ui,en,vi,b.x+10,b.y+8,b.width-20,15,BAG_CREAM)
}

market_outlook_update :: proc(s:^Session) {
    lot_clicked:=frame_mouse_pressed(.LEFT) &&
        rl.CheckCollisionPointRec(rl.GetMousePosition(),market_outlook_lot_rect(market_outlook_rect()))
    if rl.IsKeyPressed(.Q) || pad_press(.LEFT_THUMB) || lot_clicked {
        market_outlook_lot_cycle(s)
        return
    }
    wheel:=rl.GetMouseWheelMove()
    if ui_left() || ui_up() || wheel>0 {market_outlook_cycle(s,-1)}
    else if ui_right() || ui_down() || wheel<0 {market_outlook_cycle(s,1)}
    if frame_mouse_pressed(.LEFT) {
        r:=market_outlook_rect();p:=rl.GetMousePosition()
        if rl.CheckCollisionPointRec(p,market_outlook_arrow(r,false)) {market_outlook_cycle(s,-1)}
        if rl.CheckCollisionPointRec(p,market_outlook_arrow(r,true)) {market_outlook_cycle(s,1)}
    }
}
MARKET_OUTLOOK_VI_TITLE :: "GIÁ BÁN Ở CHỢ"
MARKET_OUTLOOK_VI_SUBTITLE :: "Giá trong 7 ngày, kể cả hôm nay"
MARKET_OUTLOOK_VI_SCOPE :: "Chỉ xem giá. Bán tại chợ; giá này không áp dụng cho đơn giao hàng."
MARKET_OUTLOOK_VI_CONTROLS :: "Mũi tên/D-pad, lăn chuột hoặc nhấp: đổi món. Tab/RB hay Esc/B: về chợ."

market_outlook_item_vi :: proc(item:Item) -> string {
    #partial switch item {
    case .None: return "Không có mặt hàng"
    case .Wheat: return "Lúa mì"
    case .Berry: return "Dâu"
    case .Melon: return "Dưa"
    case .Pumpkin: return "Bí ngô"
    case .Egg: return "Trứng gà"
    case .Duck_Egg: return "Trứng vịt"
    case .Milk: return "Sữa"
    case .Wool: return "Len"
    case .Honey: return "Mật ong"
    case .Fertilizer: return "Phân bón"
    case .Bread: return "Bánh mì"
    case .Cheese: return "Phô mai"
    case .Wool_Cake: return "Bánh len"
    case .Snow_Turnip: return "Củ cải tuyết"
    case .Sunflower: return "Hướng dương"
    case .Moon_Plum: return "Mận trăng"
    case .Berry_Tart: return "Bánh tart dâu"
    case .Sunflower_Crunch: return "Hạt hướng dương giòn"
    case .Moon_Preserve: return "Mứt mận trăng"
    }
    return string(item_name(item))
}

market_outlook_title_vi :: proc(v:^Market_Outlook_View) -> string {
    if v==nil || v.item==.None {return "Không có mặt hàng"}
    return fmt.tprintf("%s | Trong túi: %d",market_outlook_item_vi(v.item),v.bag)
}

market_outlook_caption_vi :: proc(v:^Market_Outlook_View) -> (string,string) {
    if v==nil || v.item==.None || v.count<1 || v.count>len(v.days) || v.best<0 || v.best>=v.count ||
       v.days[v.best].day<1 || v.days[v.best].unit<1 {
        return "Không có giá cho mặt hàng này.","Chọn một mặt hàng bán được để xem giá."
    }
    pick:=v.days[v.best]
    if v.count==1 {return fmt.tprintf("Hôm nay: ngày %d, %d vàng/phần.",pick.day,pick.unit),MARKET_OUTLOOK_VI_SCOPE}
    return fmt.tprintf("Cao nhất: ngày %d, %d vàng/phần. Đồng giá: lấy ngày sớm.",pick.day,pick.unit),
        MARKET_OUTLOOK_VI_SCOPE
}

market_outlook_crop_hint_vi :: proc(g:^Game,item:Item) -> string {
    if g==nil {return ""}
    crop:=pantry_crop(item)
    if crop==.None || sell_price(g,item)<=0 {return ""}
    rule:=CROP_RULES[crop]
    if rule.season_required<0 {return "Gieo quanh năm. Hàng trong túi bán được quanh năm."}
    name:=LOCALE_FARM_SEASONS[rule.season_required]
    if g.level<rule.unlock_level {
        return fmt.tprintf("%s: cần cấp %d để gieo. Hàng trong túi bán quanh năm.",name,rule.unlock_level)
    }
    days:=days_until_crop_season(crop,g.day)
    if days==0 {return fmt.tprintf("%s: đã vào vụ gieo. Hàng trong túi bán quanh năm.",name)}
    if playable_day_after(g.day,days)<0 {return "Không còn vụ gieo. Vẫn có thể bán hàng trong túi."}
    if days==1 {return fmt.tprintf("%s: mai đến vụ gieo. Hàng trong túi bán quanh năm.",name)}
    return fmt.tprintf("%s: %d ngày nữa tới vụ gieo. Hàng trong túi bán quanh năm.",name,days)
}

test_locale_outlook :: proc() {
    g:=new_game()
    g.day=LAST_PLAYABLE_DAY;g.inv[.Sunflower_Crunch]=999
    before:=g
    fits:=vi_supported(MARKET_OUTLOOK_VI_TITLE) && vi_width(MARKET_OUTLOOK_VI_TITLE,24)<=742 &&
        vi_supported(MARKET_OUTLOOK_VI_SUBTITLE) && vi_width(MARKET_OUTLOOK_VI_SUBTITLE,15)<=740 &&
        vi_supported(MARKET_OUTLOOK_VI_CONTROLS) && vi_width(MARKET_OUTLOOK_VI_CONTROLS,15)<=742 &&
        vi_supported("NHẤT") && vi_width("NHẤT",12)<=37 &&
        vi_supported("ĐÚNG MÙA") && vi_width("ĐÚNG MÙA",12)<=88 && vi_width("1000000",12)<=88
    for item in Item {
        if !market_outlook_sellable(item) {continue}
        v:=market_outlook(&g,item)
        title:=market_outlook_title_vi(&v)
        first,second:=market_outlook_caption_vi(&v)
        hint:=market_outlook_crop_hint_vi(&g,item)
        best:=v.days[v.best]
        want:=fmt.tprintf("Hôm nay: ngày %d, %d vàng/phần.",best.day,best.unit)
        fits=fits && first==want && second==MARKET_OUTLOOK_VI_SCOPE &&
            vi_supported(title) && vi_width(title,20)<=598 && vi_supported(first) && vi_width(first,16)<=742 &&
            vi_supported(second) && vi_width(second,15)<=742 && vi_supported(hint) && vi_width(hint,14)<=742
    }
    blank,_:=market_outlook_caption_vi(nil)
    test_require(fits && blank=="Không có giá cho mặt hàng này." &&
        market_outlook_crop_hint_vi(&g,.Egg)=="" && market_outlook_crop_hint_vi(&g,.Wheat)!="" &&
        g.day==before.day && g.clock==before.clock && g.inv==before.inv && g.coins==before.coins,
        "Vietnamese Outlook copy fits every sellable item and preserves final-day quotes without transacting")
}
market_outlook_draw :: proc(s:^Session) {
    g:=&s.game
    v:=market_outlook(g,s.outlook_item)
    r:=market_outlook_rect();x,y:=i32(r.x),i32(r.y)
    preview:=market_lot_preview(g,&v,s.outlook_lot_mode)
    timing,lot:=market_lot_copy(preview,g.vi_ui)
    wallet:=market_wallet_copy(preview,g.vi_ui)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,170})
    rl.DrawRectangleRounded(r,0.052,10,BAG_CREAM)
    if g.vi_ui {
        vi_draw(MARKET_OUTLOOK_VI_TITLE,x+26,y+11,24,BAG_INK)
        vi_draw(timing,x+27,y+46,15,BAG_DEEP)
    } else {
        rl.DrawText("HARVEST MARKET OUTLOOK",x+26,y+19,26,BAG_INK)
        rl.DrawText(fmt.ctprintf("%s",timing),x+27,y+52,17,BAG_DEEP)
    }
    market_outlook_draw_lot_chip(s,r)
    for i in 0..<2 {
        b:=market_outlook_arrow(r,i==1)
        rl.DrawRectangleRounded(b,0.27,8,BAG_DEEP)
        rl.DrawText(">" if i==1 else "<",i32(b.x)+20,i32(b.y)+8,18,BAG_CREAM)
    }
    if g.vi_ui {
        title:=market_outlook_title_vi(&v)
        x_label:=f32(x+101)
        shift:=item_icon_caption_offset(v.item,x_label,f32(y+82),vi_width(title,20),598)
        vi_draw(title,i32(x_label+shift),y+75,20,BAG_INK)
        market_outlook_plot({r.x+26,r.y+120,747,139},&v,g.high_contrast,true)
        field_draft_text(true,lot,lot,f32(x+29),f32(y+269),742,15,BAG_INK)
        first,second:=market_outlook_caption_vi(&v)
        if wallet!="" {field_draft_text(true,wallet,wallet,f32(x+29),f32(y+291),742,14,BAG_INK)}
        vi_draw(first,x+29,y+(310 if wallet!="" else 294),16,BAG_INK)
        vi_draw(second,x+29,y+(333 if wallet!="" else 325),15,BAG_DEEP)
        hint:=market_outlook_crop_hint_vi(g,v.item)
        if hint!="" {vi_draw(hint,x+29,y+351,14,BAG_DEEP)}
        vi_draw(MARKET_OUTLOOK_VI_CONTROLS,x+28,y+386,15,BAG_INK)
        return
    }
    title:=fmt.ctprintf("%s  |  In bag: %d",item_name(v.item),v.bag)
    x_label:=f32(x+101)
    shift:=item_icon_caption_offset(v.item,x_label,f32(y+82),rl.MeasureText(title,22),598)
    rl.DrawText(title,i32(x_label+shift),y+80,22,BAG_INK)
    market_outlook_plot({r.x+26,r.y+120,747,139},&v,g.high_contrast)
    field_draft_text(false,lot,lot,f32(x+29),f32(y+273),742,15,BAG_INK)
    first,second:=market_outlook_caption(&v)
    if wallet!="" {field_draft_text(false,wallet,wallet,f32(x+29),f32(y+294),742,14,BAG_INK)}
    rl.DrawText(first,x+29,y+(316 if wallet!="" else 304),17,BAG_INK)
    rl.DrawText(second,x+29,y+(338 if wallet!="" else 335),16,BAG_DEEP)
    hint:=market_outlook_crop_hint(g,v.item)
    if hint!=nil {rl.DrawText(hint,x+29,y+360,15,BAG_DEEP)}
    rl.DrawText("Arrows / D-pad / wheel / clicks: item  |  Tab / RB or Esc/B: back to Market",x+28,y+395,16,BAG_INK)
}

test_market_outlook_lot_input :: proc() {
    prior_trade:=trade_view
    prior_pad,prior_mock,prior_frame,prior_hint:=pad_enabled,pad_mock,pad_frame,pad_last_hint
    defer {
        trade_view=prior_trade
        pad_enabled,pad_mock,pad_frame,pad_last_hint=prior_pad,prior_mock,prior_frame,prior_hint
    }
    g:=new_game();g.demo_mode=true;g.vi_ui=true;g.day=7;g.area=.Town;g.panel=.Market
    g.player=STALL_POS[3]+{0,52};g.inv[.Wheat]=9
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    trade_view={panel=.Market,show_quotes=true,surplus_only=true,focus=0,key={kind=.Item,item=.Wheat},
        receipt={kind=.Sell,item=.Wheat,count=2}}
    old_trade:=trade_view
    market_outlook_lot_cycle(&s)
    test_require(s.outlook_lot_mode==.Whole_Bag && s.game.panel==.Market,
        "Outlook quantity command outside its panel is inert")
    qa_press_key(&s,.TAB)
    qa_press_key(&s,.Q)
    test_require(s.outlook_lot_mode==.One && s.outlook_item==.Wheat,"Keyboard Q selects one preview unit")
    b:=market_outlook_lot_rect(market_outlook_rect())
    qa_click_screen(&s,{b.x+b.width/2,b.y+b.height/2})
    test_require(s.outlook_lot_mode==.Up_To_Five && s.outlook_item==.Wheat,
        "Clicking the quantity chip changes only the preview amount")
    label:=market_outlook_lot_chip_copy(.Up_To_Five,true,true)
    test_require(vi_supported(label) && vi_width(label,15)<=140,
        "The Vietnamese quantity chip label fits beside the Outlook close control")
    qa_render_panel(&s,"qa-item-icons-outlook-quantity.png")
    pad_enabled=true;pad_mock=true
    qa_pad_simultaneous(&s,.LEFT_THUMB)
    test_require(s.outlook_lot_mode==.Whole_Bag && s.outlook_item==.Wheat,
        "Virtual L3 selects the third quantity mode without changing the item")
    qa_press_key(&s,.Q)
    qa_press_key(&s,.ESCAPE)
    test_require(s.game==g && trade_view==old_trade,"Closing quantity preview preserves live Market and save state")
    qa_press_key(&s,.TAB)
    test_require(s.outlook_lot_mode==.Whole_Bag && s.outlook_item==.Wheat &&
        s.game.coins==g.coins && s.game.inv==g.inv && s.game.stash==g.stash,
        "Reopening Outlook resets lot size without selling or touching either inventory")
}

test_market_outlook_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.day=7;g.area=.Town
    g.inv[.Wheat]=9;g.player=STALL_POS[3]+{0,52}
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    s.game.panel=.Market
    qa_press_key(&s,.TAB)
    test_require(s.game.panel==.Market_Outlook,"Tab from Market opens the sell quote outlook")
    view:=market_outlook(&s.game,s.outlook_item)
    test_require(view.count==7 && view.days[0].day==7 && view.days[6].day==13,"outlook includes today and six dates across seasons")
    qa_press_key(&s,.RIGHT)
    test_require(s.outlook_item!=view.item,"Right changes item without selecting a sale")
    // Raylib 5 automation event 8 is INPUT_MOUSE_WHEEL_MOTION (x,y).
    after_right:=s.outlook_item
    rl.PlayAutomationEvent({type=8,params={0,1,0,0}})
    qa_tick(&s,0.017)
    test_require(s.outlook_item==view.item && s.outlook_item!=after_right &&
        s.game.coins==g.coins && s.game.inv==g.inv,"Mouse wheel browses quotes without placing a sale")
    qa_press_key(&s,.ENTER)
    test_require(s.game.panel==.Market_Outlook && s.game.coins==g.coins && s.game.inv==g.inv && s.game.clock==g.clock,
        "confirm in outlook cannot sell or advance time")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.Market && s.game.inv==g.inv,"Escape returns to ordinary Market without transacting")
    test_require(profile_entry_status(SAVE_FILE,false)==.Missing,"viewing scheduled quotes does not create progress")
    fmt.println("QA_TEST_PASS")
}
capture_market_outlook :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.area=.Town;g.player=STALL_POS[3]+{0,52};g.day=7;g.clock=240
    g.inv[.Berry]=4;g.inv[.Melon]=8;g.inv[.Egg]=5
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=2.9}
    s.game.panel=.Market_Outlook;s.outlook_item=.Berry
    qa_render_panel(&s,"qa-outlook-harvest.png")
    s.outlook_item=.Melon
    qa_render_panel(&s,"qa-outlook-season.png")
    s.outlook_item=.Egg
    qa_render_panel(&s,"qa-outlook-livestock.png")
    s.game.day=LAST_PLAYABLE_DAY-2;s.outlook_item=.Berry
    qa_render_panel(&s,"qa-outlook-three-dates.png")
    s.game.day=LAST_PLAYABLE_DAY;s.game.vi_ui=true
    qa_render_panel(&s,"qa-outlook-final-day-vi.png")
    s.game.day=7
    s.game.coins=TRADE_COIN_LIMIT-market_quote(s.outlook_item,s.game.day)*2
    qa_render_panel(&s,"qa-outlook-actual-wallet-vi.png")
    s.game.vi_ui=false
    qa_render_panel(&s,"qa-outlook-actual-wallet.png")
    s.game.day=1;s.outlook_item=.Wheat;s.game.inv[.Wheat]=3
    s.game.coins=TRADE_COIN_LIMIT-market_quote(.Wheat,1)*2
    qa_render_panel(&s,"qa-outlook-attainable-wallet-en.png")
    s.game.vi_ui=true;s.game.high_contrast=true
    qa_render_panel(&s,"qa-outlook-attainable-wallet-vi.png")
    s.game.coins=TRADE_COIN_LIMIT
    qa_render_panel(&s,"qa-outlook-attainable-wallet-empty-space-vi.png")
}
