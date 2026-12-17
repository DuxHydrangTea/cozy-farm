package cozy_farm

import "core:fmt"
import rl "vendor:raylib"

chest_rect :: proc()->rl.Rectangle {
    return {f32(rl.GetScreenWidth()-820)*0.5,f32(rl.GetScreenHeight()-515)*0.5,820,515}
}
chest_row :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {
    return {r.x+27,r.y+126+35*f32(i),478,31}
}
chest_action :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+529,r.y+299,258,45}
}
chest_direction_rect :: proc(r:rl.Rectangle,deposit:bool)->rl.Rectangle {
    return {r.x+(529 if deposit else 660),r.y+170,125,34}
}
chest_qty_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+529,r.y+240,258,34}
}
chest_filter_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+79,r.y+50,380,34}
}

chest_open :: proc(s:^Session) {
    if !farm_chest_near(&s.game) {tell(&s.game,"The chest is beside the farmhouse.");return}
    s.game.panel=.Chest
    s.chest_filter=.All;s.chest_index=0;s.chest_qty=0;s.chest_deposit=true;s.chest_review={}
}
chest_units :: proc(s:^Session,item:Item)->int {
    available:=storage_transfer_limit(&s.game,item,s.chest_deposit)
    switch s.chest_qty {
    case 0: return min(1,available)
    case 1: return min(5,available)
    case: return available
    }
}
chest_qty_label :: proc(slot:int)->cstring {
    switch slot {
    case 0: return "1"
    case 1: return "Up to 5"
    case: return "Max"
    }
}

chest_vi_filter :: proc(filter:Storage_Filter)->string {
    switch filter {
    case .All: return "Mọi loại"
    case .Supplies: return "Hạt giống và vật tư"
    case .Crops: return "Nông sản"
    case .Livestock: return "Đồ từ vật nuôi"
    case .Artisan: return "Đồ chế biến"
    }
    return "Mọi loại"
}
chest_vi_item :: proc(item:Item)->string {
    #partial switch item {
    case .Wheat_Seed: return "Hạt lúa mì"
    case .Berry_Seed: return "Hạt quả mọng"
    case .Melon_Seed: return "Hạt dưa"
    case .Pumpkin_Seed: return "Hạt bí ngô"
    case .Snow_Turnip_Seed: return "Hạt củ cải tuyết"
    case .Sunflower_Seed: return "Hạt hướng dương"
    case .Moon_Plum_Seed: return "Hạt mận trăng"
    case .Wheat: return "Lúa mì"
    case .Berry: return "Quả mọng"
    case .Melon: return "Dưa"
    case .Pumpkin: return "Bí ngô"
    case .Snow_Turnip: return "Củ cải tuyết"
    case .Sunflower: return "Hướng dương"
    case .Moon_Plum: return "Mận trăng"
    case .Egg: return "Trứng gà"
    case .Milk: return "Sữa"
    case .Wool: return "Len"
    case .Duck_Egg: return "Trứng vịt"
    case .Honey: return "Mật ong"
    case .Fertilizer: return "Phân bón"
    case .Bread: return "Bánh mì"
    case .Cheese: return "Phô mai"
    case .Wool_Cake: return "Bánh len"
    case .Berry_Tart: return "Bánh tart quả mọng"
    case .Sunflower_Crunch: return "Bánh giòn hướng dương"
    case .Moon_Preserve: return "Mứt mận trăng"
    }
    return string(item_name(item))
}
chest_vi_quantity :: proc(slot:int)->string {
    switch slot {
    case 0: return "1"
    case 1: return "Tối đa 5"
    case: return "Nhiều nhất"
    }
}
chest_vi_direction :: proc(deposit:bool)->string {
    return "Túi sang rương" if deposit else "Rương sang túi"
}
chest_vi_confirm :: proc(amount:int)->string {
    if amount<1 {return "Không chuyển được"}
    return fmt.tprintf("Enter / A: chuyển %d",amount)
}
chest_vi_help :: proc(demo_mode:bool)->[2]string {
    save:="Cần xác nhận để chuyển. F5 lưu rương cùng nông trại."
    if demo_mode {save="Cần xác nhận để chuyển. Đồ cất khi chơi thử không được lưu."}
    return {"Đồ trong rương để riêng. Trồng, chế biến, cho ăn và bán dùng đồ trong túi.",save}
}
chest_vi_fit_size :: proc(text:string,size,width:i32)->i32 {
    fitted:=size
    for fitted>10 && vi_width(text,fitted)>width {fitted-=1}
    return fitted
}
chest_locale_caption :: proc(vi:bool,english:cstring,vietnamese:string,x,y,size,width:i32,color:rl.Color) {
    if !vi {rl.DrawText(english,x,y,size,color);return}
    fit:=chest_vi_fit_size(vietnamese,size,width)
    // vi_draw reserves a strip above the glyph body for the accents. Keep
    // that body level with the original row text/buttons.
    vi_draw(vietnamese,x,y-(fit*39+99)/100-2,fit,color)
}
chest_update :: proc(s:^Session) {
    g:=&s.game
    if !farm_chest_near(g) {g.panel=.None;s.chest_review={};return}
    old_row,old_qty,old_filter,old_direction:=s.chest_index,s.chest_qty,s.chest_filter,s.chest_deposit
    r:=chest_rect();point:=rl.GetMousePosition();click:=rl.IsMouseButtonPressed(.LEFT)
    if rl.IsKeyPressed(.TAB) || pad_press(.RIGHT_TRIGGER_1) || (click && rl.CheckCollisionPointRec(point,chest_filter_rect(r))) {
        n:=int(Storage_Filter.Artisan)+1
        s.chest_filter=Storage_Filter((int(s.chest_filter)+1)%n);s.chest_index=0
    }
    if rl.IsKeyPressed(.Q) || pad_press(.LEFT_TRIGGER_1) || (click && rl.CheckCollisionPointRec(point,chest_qty_rect(r))) {s.chest_qty=(s.chest_qty+1)%3}
    if ui_left() || (click && rl.CheckCollisionPointRec(point,chest_direction_rect(r,true))) {s.chest_deposit=true}
    if ui_right() || (click && rl.CheckCollisionPointRec(point,chest_direction_rect(r,false))) {s.chest_deposit=false}
    list:=storage_list(g,s.chest_filter)
    if list.count<=0 {s.chest_index=0;s.chest_review={};return}
    if ui_up() {s.chest_index=max(0,s.chest_index-1)}
    if ui_down() {s.chest_index=min(list.count-1,s.chest_index+1)}
    s.chest_index=clamp(s.chest_index,0,list.count-1)
    if click {
        start:=clamp(s.chest_index-5,0,max(0,list.count-7))
        for i in 0..<min(7,list.count-start) {
            if rl.CheckCollisionPointRec(point,chest_row(r,i)) {s.chest_index=start+i;break}
        }
    }
    if old_row!=s.chest_index || old_qty!=s.chest_qty || old_filter!=s.chest_filter || old_direction!=s.chest_deposit {s.chest_review={}}
    confirm:=ui_accept() || (click && rl.CheckCollisionPointRec(point,chest_action(r)))
    if !confirm {return}
    item:=list.items[s.chest_index]
    amount:=chest_units(s,item)
    if amount<1 {tell(g,"There is nothing to move, or the destination is full.");return}
    if !chest_review_request(s,item,amount) {return}
    if storage_transfer(g,item,amount,s.chest_deposit) {
        tell(g,"Stored in the chest." if s.chest_deposit else "Returned to the bag.")
    }
}

chest_draw :: proc(s:^Session) {
    g:=&s.game
    vi:=g.vi_ui
    list:=storage_list(g,s.chest_filter)
    r:=chest_rect();x,y:=i32(r.x),i32(r.y)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,169})
    rl.DrawRectangleRounded(r,0.055,12,BAG_CREAM)
    farm_chest_icon(r.x+51,r.y+52,42,g.high_contrast)
    chest_locale_caption(vi,"FARMHOUSE CHEST","RƯƠNG NÔNG TRẠI",x+89,y+25,25,700,BAG_INK)
    rl.DrawRectangleRounded(chest_filter_rect(r),0.23,8,BAG_SOFT)
    chest_locale_caption(vi,fmt.ctprintf("%s  |  Tab / RB: change filter",storage_filter_label(s.chest_filter)),
        fmt.tprintf("%s  |  Tab / RB: đổi nhóm",chest_vi_filter(s.chest_filter)) if vi else "",x+89,y+59,17,354,BAG_DEEP)
    chest_locale_caption(vi,"Item","Mặt hàng",x+42,y+101,17,304,BAG_INK)
    chest_locale_caption(vi,"Bag","Túi",x+360,y+101,17,62,BAG_INK)
    chest_locale_caption(vi,"Chest","Rương",x+435,y+101,17,65,BAG_INK)
    if list.count==0 {
        chest_locale_caption(vi,"No stocked items in this category.","Không có món nào trong nhóm này.",x+40,y+145,17,457,BAG_DEEP)
    }
    idx:=clamp(s.chest_index,0,max(0,list.count-1))
    start:=clamp(idx-5,0,max(0,list.count-7))
    for i in 0..<min(7,list.count-start) {
        j:=start+i;item:=list.items[j];row:=chest_row(r,i);selected:=idx==j
        ink:=BAG_CREAM if selected else BAG_INK
        rl.DrawRectangleRounded(row,0.25,8,BAG_DEEP if selected else BAG_SOFT)
        chest_locale_caption(vi,item_name(item),chest_vi_item(item) if vi else "",x+42,i32(row.y)+7,17,304,ink)
        rl.DrawText(fmt.ctprintf("%d",g.inv[item]),x+360,i32(row.y)+7,17,ink)
        rl.DrawText(fmt.ctprintf("%d",g.stash[item]),x+435,i32(row.y)+7,17,ink)
    }
    rl.DrawRectangleRounded({r.x+515,r.y+126,280,238},0.075,11,BAG_SOFT)
    chest_locale_caption(vi,"TRANSFER PREVIEW","XEM TRƯỚC KHI CHUYỂN",x+530,y+145,19,250,BAG_INK)
    rl.DrawRectangleRounded(chest_direction_rect(r,true),0.25,8,BAG_DEEP if s.chest_deposit else BAG_CREAM)
    rl.DrawRectangleRounded(chest_direction_rect(r,false),0.25,8,BAG_CREAM if s.chest_deposit else BAG_DEEP)
    chest_locale_caption(vi,"Left: Store","Trái: Cất",x+540,y+178,16,103,BAG_CREAM if s.chest_deposit else BAG_INK)
    chest_locale_caption(vi,"Right: Take","Phải: Lấy",x+671,y+178,16,103,BAG_INK if s.chest_deposit else BAG_CREAM)
    chest_locale_caption(vi,"Bag -> Chest" if s.chest_deposit else "Chest -> Bag",
        chest_vi_direction(s.chest_deposit),x+530,y+209,22,250,BAG_DEEP)
    rl.DrawRectangleRounded(chest_qty_rect(r),0.25,8,BAG_CREAM)
    chest_locale_caption(vi,fmt.ctprintf("Quantity %s  |  Q / LB",chest_qty_label(s.chest_qty)),
        fmt.tprintf("Lượng: %s  |  Q / LB",chest_vi_quantity(s.chest_qty)) if vi else "",x+541,y+248,16,232,BAG_INK)
    selected:=list.items[idx] if list.count>0 else Item.None
    amount:=chest_units(s,selected) if list.count>0 else 0
    impact:=chest_transfer_impact(g,selected,amount,s.chest_deposit)
    reviewed:=chest_review_matches(s,selected,amount,impact)
    rl.DrawRectangleRounded(chest_action(r),0.25,8,BAG_DEEP if amount>0 else BAG_CREAM)
    label:cstring="Nothing can be moved"
    if amount>0 {label=fmt.ctprintf("Enter / A: move %d",amount)}
    vlabel:=chest_vi_confirm(amount) if vi else ""
    if impact!={} {
        label="Enter / A: review deposit"
        vlabel="Enter hoặc A: xem lại"
        if reviewed {label="Enter / A again: store";vlabel="Enter hoặc A lần nữa: cất"}
        chest_warning_badge(r.x+43,r.y+378,21,reviewed,g.high_contrast)
        message:=chest_impact_caption(impact.quest_loss,impact.courier_loss,reviewed,vi)
        if vi {vi_draw(message,x+62,y+370,14,BAG_INK)}
        else {rl.DrawText(fmt.ctprintf("%s",message),x+62,y+371,15,BAG_INK)}
    }
    chest_locale_caption(vi,label,vlabel,x+544,y+313,17,228,BAG_CREAM if amount>0 else BAG_INK)
    text:=chest_guide_remarks(g.demo_mode)
    vi_help:=chest_vi_help(g.demo_mode)
    chest_locale_caption(vi,text[0],vi_help[0],x+31,y+398,17,758,BAG_INK)
    chest_locale_caption(vi,text[1],vi_help[1],x+31,y+431,17,758,BAG_DEEP)
    chest_locale_caption(vi,"Up / Down: select  |  999 per item  |  B or Esc: close",
        fmt.tprintf("Lên / Xuống: chọn  |  %d mỗi loại  |  B hoặc Esc: đóng",STASH_ITEM_LIMIT) if vi else "",
        x+31,y+474,16,758,BAG_DEEP)
}

test_locale_chest :: proc() {
    safe:=true
    for item in Item {
        if !storage_valid_item(item) {continue}
        line:=chest_vi_item(item)
        safe=safe && len(line)>0 && vi_supported(line) && vi_width(line,17)<=304
    }
    for filter in Storage_Filter {
        line:=fmt.tprintf("%s  |  Tab / RB: đổi nhóm",chest_vi_filter(filter))
        safe=safe && vi_supported(line) && vi_width(line,chest_vi_fit_size(line,17,354))<=354
    }
    for line in chest_vi_help(false) {
        safe=safe && vi_supported(line) && vi_width(line,chest_vi_fit_size(line,17,758))<=758
    }
    for line in chest_vi_help(true) {
        safe=safe && vi_supported(line) && vi_width(line,chest_vi_fit_size(line,17,758))<=758
    }
    test_require(safe,"Vietnamese chest item, filter and help captions retain supported bounded text")

    g:=new_game()
    g.player=FARM_CHEST_POS
    g.inv[.Wheat]=3
    g.stash[.Wheat]=2
    s:=Session{game=g,chest_qty=1,chest_deposit=true}
    amount:=chest_units(&s,.Wheat)
    test_require(chest_vi_quantity(0)=="1" && chest_vi_quantity(1)=="Tối đa 5" &&
        chest_vi_quantity(2)=="Nhiều nhất" && chest_vi_direction(true)=="Túi sang rương" &&
        amount==3 && chest_vi_confirm(amount)=="Enter / A: chuyển 3" && s.game.inv==g.inv && s.game.stash==g.stash,
        "Vietnamese chest labels distinguish selected quantity from the exact capped transfer")
    s.chest_deposit=false;s.chest_qty=2
    amount=chest_units(&s,.Wheat)
    test_require(chest_vi_direction(false)=="Rương sang túi" && chest_vi_confirm(amount)=="Enter / A: chuyển 2" &&
        chest_vi_confirm(0)=="Không chuyển được" && s.game.inv==g.inv && s.game.stash==g.stash,
        "Vietnamese chest withdrawal and blocked transfer text never change stock")
}
test_chest_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.area=.Town;g.player=FARM_CHEST_POS
    g.inv[.Wheat_Seed]=0;g.inv[.Wheat]=9
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.B)
    test_require(s.game.panel==.None,"Town cannot open farm chest at same coordinates")
    s.game.area=.Farm
    qa_press_key(&s,.B)
    test_require(s.game.panel==.Chest && s.chest_deposit && s.chest_qty==0,"B beside farmhouse opens exact transfer preview")
    test_require(s.game.inv[.Wheat]==9 && s.game.stash[.Wheat]==0,"opening does not transfer stock")
    qa_press_key(&s,.Q)
    test_require(s.chest_qty==1 && chest_units(&s,.Wheat)==5,"Q selects up to five")
    qa_press_key(&s,.ENTER)
    test_require(s.game.inv[.Wheat]==4 && s.game.stash[.Wheat]==5,"Enter deposits five without changing total")
    qa_press_key(&s,.RIGHT)
    qa_press_key(&s,.Q)
    test_require(!s.chest_deposit && s.chest_qty==2 && chest_units(&s,.Wheat)==5,"right and max preview full withdrawal")
    qa_press_key(&s,.ENTER)
    test_require(s.game.inv[.Wheat]==9 && s.game.stash[.Wheat]==0,"explicit withdrawal restores nine bag units")
    qa_press_key(&s,.TAB)
    test_require(s.chest_filter==.Supplies,"Tab changes category")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.None && profile_entry_status(SAVE_FILE,false)==.Missing,"closing does not autosave")
    fmt.println("QA_TEST_PASS")
}
capture_chest :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.player=FARM_CHEST_POS+{10,53};g.clock=183
    g.inv[.Wheat]=12;g.inv[.Egg]=4;g.stash[.Wheat]=50;g.stash[.Berry_Tart]=3
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3}
    qa_render_panel(&s,"qa-chest-world.png")
    chest_open(&s)
    s.chest_qty=1
    qa_render_panel(&s,"qa-chest-store.png")
    s.chest_deposit=false;s.chest_qty=2;s.chest_filter=.Artisan
    qa_render_panel(&s,"qa-chest-take.png")
}
