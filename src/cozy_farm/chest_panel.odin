package cozy_farm_runtime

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

chest_list_mode_rect :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+529,r.y+50,258,34}}
chest_qty_step_rect :: proc(r:rl.Rectangle,step:int)->rl.Rectangle {
    q:=chest_qty_rect(r)
    return {q.x+(224 if step>0 else 5),q.y+3,28,q.height-6}
}
CHEST_PAGE_ROWS :: 7

chest_items :: proc(s:^Session)->Storage_List {
    if s.chest_source_only {return storage_source_list(&s.game,s.chest_filter,s.chest_deposit)}
    return storage_list(&s.game,s.chest_filter)
}
chest_item_at :: proc(list:^Storage_List,i:int)->Item {
    return list.items[clamp(i,0,list.count-1)] if list.count>0 else .None
}
chest_index_for_item :: proc(list:^Storage_List,wanted:Item,fallback:int)->int {
    for item,i in list.items[:list.count] {if item==wanted {return i}}
    return clamp(fallback,0,max(0,list.count-1))
}
chest_page_start :: proc(index,count:int)->int {
    return clamp(index-(CHEST_PAGE_ROWS-2),0,max(0,count-CHEST_PAGE_ROWS))
}
chest_scroll :: proc(index,count,delta:int,first,last:bool)->int {
    if first {return 0}
    if last {return max(0,count-1)}
    return clamp(index+delta,0,max(0,count-1))
}
chest_open :: proc(s:^Session) {
    if !farm_chest_near(&s.game) {tell(&s.game,"The chest is beside the farmhouse.");return}
    s.game.panel=.Chest
    s.chest_filter=.All;s.chest_index=0;s.chest_qty=0;s.chest_exact=0
    s.chest_deposit=true;s.chest_source_only=false;s.chest_review={}
}
chest_wanted :: proc(s:^Session)->int {
    if s.chest_exact>0 {return s.chest_exact}
    switch s.chest_qty {
    case 0: return 1
    case 1: return 5
    case: return max(STASH_ITEM_LIMIT,INV_LIMIT)
    }
}
chest_units :: proc(s:^Session,item:Item)->int {
    return storage_projection(&s.game,item,chest_wanted(s),s.chest_deposit).amount
}
chest_adjust_quantity :: proc(s:^Session,item:Item,delta:int) {
    limit:=storage_transfer_limit(&s.game,item,s.chest_deposit)
    if limit<=0 {return}
    s.chest_exact=clamp(max(1,chest_units(s,item))+delta,1,limit)
}
chest_qty_copy :: proc(s:^Session,vi:bool)->string {
    if s.chest_exact>0 {
        return fmt.tprintf("Chọn %d",s.chest_exact) if vi else fmt.tprintf("Pick %d",s.chest_exact)
    }
    return chest_vi_quantity(s.chest_qty) if vi else string(chest_qty_label(s.chest_qty))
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
    r:=chest_rect();point:=rl.GetMousePosition();click:=frame_mouse_pressed(.LEFT)
    before:=chest_items(s)
    previous:=chest_item_at(&before,s.chest_index)
    old_index:=s.chest_index
    edited:=false
    // Mixed navigation and confirm must wait until the updated quote is displayed.
    if rl.IsKeyPressed(.TAB) || pad_press(.RIGHT_TRIGGER_1) || (click && rl.CheckCollisionPointRec(point,chest_filter_rect(r))) {
        n:=int(Storage_Filter.Artisan)+1
        s.chest_filter=Storage_Filter((int(s.chest_filter)+1)%n)
        s.chest_index=0
        edited=true
    }
    if rl.IsKeyPressed(.S) || (click && rl.CheckCollisionPointRec(point,chest_list_mode_rect(r))) {
        s.chest_source_only=!s.chest_source_only
        edited=true
    }
    if ui_left() || (click && rl.CheckCollisionPointRec(point,chest_direction_rect(r,true))) {
        edited=edited || !s.chest_deposit
        s.chest_deposit=true
    }
    if ui_right() || (click && rl.CheckCollisionPointRec(point,chest_direction_rect(r,false))) {
        edited=edited || s.chest_deposit
        s.chest_deposit=false
    }
    list:=chest_items(s)
    if list.count<=0 {s.chest_index=0;s.chest_review={};return}
    if edited {s.chest_index=chest_index_for_item(&list,previous,s.chest_index)}
    wheel:=int(rl.GetMouseWheelMove())
    delta:=int(ui_down())-int(ui_up())-wheel+
        CHEST_PAGE_ROWS*(int(rl.IsKeyPressed(.PAGE_DOWN))-int(rl.IsKeyPressed(.PAGE_UP)))
    old_view_start:=chest_page_start(old_index,before.count)
    s.chest_index=chest_scroll(s.chest_index,list.count,delta,rl.IsKeyPressed(.HOME),rl.IsKeyPressed(.END))
    if click && !edited {
        for i in 0..<min(CHEST_PAGE_ROWS,list.count-old_view_start) {
            if rl.CheckCollisionPointRec(point,chest_row(r,i)) {
                s.chest_index=old_view_start+i
                edited=true
                break
            }
        }
    }
    if s.chest_index!=old_index {edited=true}
    item:=chest_item_at(&list,s.chest_index)
    plus:=rl.IsKeyPressed(.EQUAL) || rl.IsKeyPressed(.KP_ADD) || (click && rl.CheckCollisionPointRec(point,chest_qty_step_rect(r,1)))
    minus:=rl.IsKeyPressed(.MINUS) || rl.IsKeyPressed(.KP_SUBTRACT) || (click && rl.CheckCollisionPointRec(point,chest_qty_step_rect(r,-1)))
    if plus || minus {
        chest_adjust_quantity(s,item,int(plus)-int(minus))
        edited=true
    } else if rl.IsKeyPressed(.Q) || pad_press(.LEFT_TRIGGER_1) || (click && rl.CheckCollisionPointRec(point,chest_qty_rect(r))) {
        s.chest_exact=0
        s.chest_qty=(s.chest_qty+1)%3
        edited=true
    }
    if edited {
        s.chest_review={}
        return
    }
    confirm:=ui_accept() || (click && rl.CheckCollisionPointRec(point,chest_action(r)))
    if !confirm {return}
    plan:=storage_projection(g,item,chest_wanted(s),s.chest_deposit)
    if plan.amount<1 {
        if plan.status==.Source_Empty {tell(g,"The selected source is empty.")}
        else if plan.status==.Destination_Full {tell(g,"The destination stack is full.")}
        return
    }
    if !chest_review_request(s,item,plan.amount) {return}
    if storage_transfer(g,item,plan.amount,s.chest_deposit) {
        after:=chest_items(s)
        s.chest_index=chest_index_for_item(&after,item,s.chest_index)
        tell(g,"Stored in the chest." if s.chest_deposit else "Returned to the bag.")
    }
}

chest_preview_label :: proc(item:Item,vi:bool)->string {
    if !storage_valid_item(item) {
        return "XEM TRƯỚC KHI CHUYỂN" if vi else "TRANSFER PREVIEW"
    }
    return fmt.tprintf("Xem chuyển: %s",chest_vi_item(item)) if vi else
        fmt.tprintf("Preview: %s",item_name(item))
}

chest_draw_preview_title :: proc(item:Item,vi:bool,x,y:i32) {
    width:i32=250
    label:=chest_preview_label(item,vi)
    if vi {
        size:=chest_vi_fit_size(label,19,width)
        shift:=item_icon_caption_offset(item,f32(x),f32(y)-1,vi_width(label,size),width)
        chest_locale_caption(true,nil,label,x+i32(shift),y,size,width-i32(shift),BAG_INK)
    } else {
        english:=fmt.ctprintf("%s",label)
        size:=trade_fitted_size(english,width,19)
        if size<=0 {return}
        shift:=item_icon_caption_offset(item,f32(x),f32(y),rl.MeasureText(english,size),width)
        rl.DrawText(english,x+i32(shift),y,size,BAG_INK)
    }
}

chest_draw :: proc(s:^Session) {
    g:=&s.game
    vi:=g.vi_ui
    list:=chest_items(s)
    r:=chest_rect();x,y:=i32(r.x),i32(r.y)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,169})
    rl.DrawRectangleRounded(r,0.055,12,BAG_CREAM)
    farm_chest_open_icon(r.x+51,r.y+52,42,g.high_contrast)
    chest_locale_caption(vi,"FARMHOUSE CHEST","RƯƠNG NÔNG TRẠI",x+89,y+25,25,700,BAG_INK)
    rl.DrawRectangleRounded(chest_filter_rect(r),0.23,8,BAG_SOFT)
    chest_locale_caption(vi,fmt.ctprintf("%s  |  Tab / RB: change filter",storage_filter_label(s.chest_filter)),
        fmt.tprintf("%s  |  Tab / RB: đổi nhóm",chest_vi_filter(s.chest_filter)) if vi else "",x+89,y+59,17,354,BAG_DEEP)
    rl.DrawRectangleRounded(chest_list_mode_rect(r),0.23,8,BAG_DEEP if s.chest_source_only else BAG_SOFT)
    chest_locale_caption(vi,"S: source only" if s.chest_source_only else "S: all stocked rows",
        "S: chỉ hiện phía chuyển đi" if s.chest_source_only else "S: hiện cả túi và rương",
        x+541,y+59,15,230,BAG_CREAM if s.chest_source_only else BAG_INK)
    chest_locale_caption(vi,"Item","Mặt hàng",x+42,y+101,17,304,BAG_INK)
    chest_locale_caption(vi,"Bag","Túi",x+360,y+101,17,62,BAG_INK)
    chest_locale_caption(vi,"Chest","Rương",x+435,y+101,17,65,BAG_INK)
    if list.count==0 {
        chest_locale_caption(vi,"No stocked items on this side." if s.chest_source_only else "No stocked items in this category.",
            "Phía chuyển đi chưa có đồ thuộc nhóm này." if s.chest_source_only else "Không có món nào trong nhóm này.",
            x+40,y+145,17,457,BAG_DEEP)
    }
    idx:=clamp(s.chest_index,0,max(0,list.count-1))
    start:=chest_page_start(idx,list.count)
    for i in 0..<min(CHEST_PAGE_ROWS,list.count-start) {
        j:=start+i;item:=list.items[j];row:=chest_row(r,i);selected:=idx==j
        ink:=BAG_CREAM if selected else BAG_INK
        rl.DrawRectangleRounded(row,0.25,8,BAG_DEEP if selected else BAG_SOFT)
        label:=item_name(item)
        label_vi:=chest_vi_item(item) if vi else ""
        width:=vi_width(label_vi,17) if vi else rl.MeasureText(label,17)
        x_label:=f32(x+42)
        shift:=item_icon_caption_offset(item,x_label,row.y+7,width,304)
        chest_locale_caption(vi,label,label_vi,i32(x_label+shift),i32(row.y)+7,17,304-i32(shift),ink)
        rl.DrawText(fmt.ctprintf("%d",g.inv[item]),x+360,i32(row.y)+7,17,ink)
        rl.DrawText(fmt.ctprintf("%d",g.stash[item]),x+435,i32(row.y)+7,17,ink)
    }
    rl.DrawRectangleRounded({r.x+515,r.y+126,280,238},0.075,11,BAG_SOFT)
    selected:=chest_item_at(&list,idx)
    chest_draw_preview_title(selected,vi,x+530,y+145)
    rl.DrawRectangleRounded(chest_direction_rect(r,true),0.25,8,BAG_DEEP if s.chest_deposit else BAG_CREAM)
    rl.DrawRectangleRounded(chest_direction_rect(r,false),0.25,8,BAG_CREAM if s.chest_deposit else BAG_DEEP)
    chest_locale_caption(vi,"Left: Store","Trái: Cất",x+540,y+178,16,103,BAG_CREAM if s.chest_deposit else BAG_INK)
    chest_locale_caption(vi,"Right: Take","Phải: Lấy",x+671,y+178,16,103,BAG_INK if s.chest_deposit else BAG_CREAM)
    chest_locale_caption(vi,"Bag -> Chest" if s.chest_deposit else "Chest -> Bag",
        chest_vi_direction(s.chest_deposit),x+530,y+209,22,250,BAG_DEEP)
    rl.DrawRectangleRounded(chest_qty_rect(r),0.25,8,BAG_CREAM)
    minus,plus:=chest_qty_step_rect(r,-1),chest_qty_step_rect(r,1)
    rl.DrawRectangleRounded(minus,0.20,6,BAG_SOFT)
    rl.DrawRectangleRounded(plus,0.20,6,BAG_SOFT)
    rl.DrawText("-",i32(minus.x)+10,i32(minus.y)+4,17,BAG_INK)
    rl.DrawText("+",i32(plus.x)+9,i32(plus.y)+4,17,BAG_INK)
    qty:=chest_qty_copy(s,vi)
    chest_locale_caption(vi,fmt.ctprintf("%s  |  Q / LB",qty),fmt.tprintf("%s  |  Q / LB",qty),
        x+571,y+248,15,171,BAG_INK)
    plan:=storage_projection(g,selected,chest_wanted(s),s.chest_deposit)
    amount:=plan.amount
    if amount>0 {
        en:=fmt.ctprintf("After: Bag %d | Chest %d",plan.bag_after,plan.chest_after)
        local:=fmt.tprintf("Sau chuyển: túi %d | rương %d",plan.bag_after,plan.chest_after)
        chest_locale_caption(vi,en,local,x+530,y+280,13,251,BAG_DEEP)
    }
    impact:=chest_transfer_impact(g,selected,amount,s.chest_deposit)
    reviewed:=chest_review_matches(s,selected,amount,impact)
    rl.DrawRectangleRounded(chest_action(r),0.25,8,BAG_DEEP if amount>0 else BAG_CREAM)
    label:cstring="Nothing can be moved"
    if amount>0 {label=fmt.ctprintf("Enter / A: move %d",amount)}
    vlabel:=chest_vi_confirm(amount) if vi else ""
    if plan.status==.Source_Empty {label="Source stack is empty";vlabel="Phía chuyển đi đã hết đồ"}
    if plan.status==.Destination_Full {label="Destination stack is full";vlabel="Phía nhận đã đầy"}
    if impact!={} {
        label="Enter / A: review deposit"
        vlabel="Enter hoặc A: xem lại"
        if reviewed {label="Enter / A again: store";vlabel="Enter hoặc A lần nữa: cất"}
        chest_warning_badge(r.x+43,r.y+378,21,reviewed,g.high_contrast)
        message:=chest_impact_caption(impact.quest_loss,impact.courier_loss,reviewed,vi)
        if impact.joint_loss>0 {message=chest_joint_caption(impact.joint_loss,reviewed,vi)}
        field_draft_text(vi,message,message,f32(x+62),f32(y+371),r.width-87,14,BAG_INK)
    }
    chest_locale_caption(vi,label,vlabel,x+544,y+313,17,228,BAG_CREAM if amount>0 else BAG_INK)
    text:=chest_guide_remarks(g.demo_mode)
    vi_help:=chest_vi_help(g.demo_mode)
    chest_locale_caption(vi,text[0],vi_help[0],x+31,y+398,17,758,BAG_INK)
    chest_locale_caption(vi,text[1],vi_help[1],x+31,y+431,17,758,BAG_DEEP)
    chest_locale_caption(vi,"Arrows / wheel / PgUp+PgDn: select  |  +/-: exact amount  |  B or Esc: close",
        "Mũi tên / cuộn / PgUp+PgDn: chọn  |  +/-: chỉnh lượng  |  B hoặc Esc: đóng",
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
    test_chest_precise_ui()
    fmt.println("QA_TEST_PASS")
}
test_chest_precise_ui :: proc() {
    g:=new_game();g.player=FARM_CHEST_POS;g.demo_mode=true;g.inv[.Wheat_Seed]=0;g.inv[.Wheat]=10;g.stash[.Wheat]=3
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.B)
    plus:=chest_qty_step_rect(chest_rect(),1)
    qa_click_screen(&s,{plus.x+10,plus.y+10})
    qa_press_key(&s,.EQUAL)
    test_require(s.chest_exact==3 && chest_units(&s,.Wheat)==3 && s.game.inv==g.inv && s.game.stash==g.stash,
        "real +/- controls preview exactly three units without moving")
    qa_press_key(&s,.ENTER)
    test_require(s.game.inv[.Wheat]==7 && s.game.stash[.Wheat]==6,
        "confirmed custom transfer moves three and only three")
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.RIGHT),0,0,0}})
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.ENTER),0,0,0}})
    qa_tick(&s,0.017)
    test_require(!s.chest_deposit && s.game.inv[.Wheat]==7 && s.game.stash[.Wheat]==6,
        "same-frame direction change and Enter cannot apply an unseen withdrawal")
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.RIGHT),0,0,0}})
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.ENTER),0,0,0}})
    qa_tick(&s,0.017)
    qa_press_key(&s,.ENTER)
    test_require(s.game.inv[.Wheat]==10 && s.game.stash[.Wheat]==3,
        "confirmation on the following frame moves exactly the previewed withdrawal")

    action:=chest_action(chest_rect())
    old:=s.game
    pad_enabled=true;pad_mock=true
    defer {pad_mock=false;pad_frame={}}
    pad_frame={connected=true};pad_frame.pressed[.LEFT_FACE_LEFT]=true
    rl.PlayAutomationEvent({type=QA_MOUSE_POS,params={i32(action.x+10),i32(action.y+10),0,0}})
    rl.PlayAutomationEvent({type=QA_MOUSE_DOWN,params={0,0,0,0}})
    qa_tick(&s,0.017)
    test_require(s.chest_deposit && s.game.inv==old.inv && s.game.stash==old.stash,
        "same-frame pad direction and mouse confirm cannot apply a deposit")
    rl.PlayAutomationEvent({type=QA_MOUSE_UP,params={0,0,0,0}})
    pad_frame={}
    qa_tick(&s,0.017)

    for item in Item {if storage_valid_item(item) {s.game.inv[item]=1}}
    qa_press_key(&s,.S)
    test_require(s.chest_source_only,"S switches the real chest to source rows")
    qa_press_key(&s,.HOME)
    qa_press_key(&s,.PAGE_DOWN)
    test_require(s.chest_index==CHEST_PAGE_ROWS,"chest Page Down shifts the actual selected row by one page")
    qa_press_key(&s,.END)
    list:=chest_items(&s)
    last:=chest_page_start(s.chest_index,list.count)
    r:=chest_row(chest_rect(),0)
    qa_click_screen(&s,{r.x+10,r.y+10})
    test_require(s.chest_index==last &&
        s.game.inv[.Wheat]==1 && s.game.stash[.Wheat]==3,
        "chest click selects the row really visible on the final page without moving stock")
    s.chest_index=chest_index_for_item(&list,.Egg,0)
    before:=s.game
    qa_press_key(&s,.ENTER)
    after:=chest_items(&s)
    test_require(s.game.inv[.Egg]==0 && s.game.stash[.Egg]==before.stash[.Egg]+1 &&
        chest_item_at(&after,s.chest_index)!=.Egg && s.chest_index>=0 && s.chest_index<after.count,
        "exhausting a source-only row keeps a valid new selection and transfers no neighbor")
}
capture_chest :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    if o.qa_farm_structures {
        _=farm_structure_assets_open()
        fmt.printf("QA_CHEST_OPEN_ASSET=%v\n",farm_structure_atlases[.Chest].texture.id!=0)
    }
    defer farm_structure_assets_close()
    g:=new_game();g.player=FARM_CHEST_POS+{10,53};g.clock=183
    g.inv[.Wheat]=12;g.inv[.Egg]=4;g.stash[.Wheat]=50;g.stash[.Berry_Tart]=3
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3}
    qa_render_panel(&s,"qa-chest-world.png")
    if o.qa_farm_structures {
        farm_world_edge_frame(&s.game,farm_world_test_camera(FARM_CHEST_POS,1.5),
            "qa-chest-closed-world.png",false,3)
    }
    chest_open(&s)
    if o.qa_farm_structures {
        test_require(s.game.panel==.Chest && farm_chest_open_world(&s.game),
            "Farm R5 open frame follows successful activation of the existing chest")
        farm_world_edge_frame(&s.game,farm_world_test_camera(FARM_CHEST_POS,1.5),
            "qa-chest-open-world.png",false,3)
    }
    s.chest_qty=1
    qa_render_panel(&s,"qa-chest-store.png")
    s.chest_deposit=false;s.chest_qty=2;s.chest_filter=.Artisan
    qa_render_panel(&s,"qa-chest-take.png")
    s.chest_filter=.All;s.chest_deposit=true;s.chest_source_only=true;s.chest_exact=3
    s.game.vi_ui=true
    list:=chest_items(&s)
    s.chest_index=chest_index_for_item(&list,.Wheat,0)
    qa_render_panel(&s,"qa-chest-exact-source-vi.png")
    s.game.stash[.Wheat]=STASH_ITEM_LIMIT
    qa_render_panel(&s,"qa-chest-full-vi.png")
}
