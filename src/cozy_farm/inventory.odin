package cozy_farm_runtime
import rl "vendor:raylib"
import "core:fmt"

BAG_CREAM :: rl.Color{244,235,211,255}
BAG_INK :: rl.Color{59,47,42,255}
BAG_DEEP :: rl.Color{43,58,46,255}
BAG_ROWS_PER_PAGE :: 16
BAG_SOFT :: rl.Color{228,219,192,255}
bag_rect :: proc() -> rl.Rectangle {
    return {f32(rl.GetScreenWidth()-622)/2,f32(rl.GetScreenHeight()-474)/2,622,474}
}
bag_slot :: proc(g:^Game,item:Item) -> int {
    if item==.None {return HOTBAR_HANDS_INDEX}
    if g.slot>HOTBAR_HANDS_INDEX && hotbar_at(g,g.slot)==item {return g.slot}
    for i in 1..<len(TOOL_ITEMS) {if item==hotbar_at(g,i) {return i}}
    return -1
}
bag_row :: proc(panel:rl.Rectangle,i:int) -> rl.Rectangle {
    r:=(i-1)%BAG_ROWS_PER_PAGE
    return {panel.x+23+f32(r%2)*295,panel.y+81+f32(r/2)*32,282,29}
}
bag_equip_possible :: proc(item:Item) -> bool {return hotbar_eligible(item)}
bag_close :: proc(panel:rl.Rectangle) -> rl.Rectangle {return {panel.x+566,panel.y+21,33,30}}
bag_page_caption_pos :: proc(panel:rl.Rectangle) -> rl.Vector2 {return {panel.x+24,panel.y+57}}
bag_reset_button :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+516,r.y+407,82,22}}
bag_bind :: proc(s:^Session,i:int,item:Item) {
    if hotbar_assign(&s.game,i,item) {
        s.game.slot=i;s.bag_bind_slot=i;s.game.tool_pin=.None;s.settings_saved=false
        tell(&s.game,"Hotbar slot assigned. Save preferences in F4 to keep the layout.")
    } else {tell(&s.game,"Choose a seed, feed crop or fertilizer and slot 2 through 9.")}
}
bag_reset :: proc(s:^Session) {
    hotbar_reset(&s.game);s.game.tool_pin=.None;s.settings_saved=false;s.bag_bind_slot=0
    tell(&s.game,"Default hotbar restored for this visit.")
}
bag_move_grid :: proc(index,last,horizontal,vertical:int)->int {
    n:=clamp(index,1,last)
    first:=1+((n-1)/BAG_ROWS_PER_PAGE)*BAG_ROWS_PER_PAGE
    page_end:=min(last,first+BAG_ROWS_PER_PAGE-1)
    col:=(n-first)%2
    if horizontal>0 && col==0 && n<page_end {n+=1}
    else if horizontal<0 && col==1 {n-=1}
    vertical_dest:=n+2*vertical
    if vertical_dest>=first && vertical_dest<=page_end {n=vertical_dest}
    return n
}
bag_bind_target :: proc(s:^Session)->int {
    if s.bag_bind_slot>HOTBAR_HANDS_INDEX && s.bag_bind_slot<len(TOOL_ITEMS) {return s.bag_bind_slot}
    return clamp(s.game.slot,1,len(TOOL_ITEMS)-1)
}
bag_move_binding :: proc(s:^Session,delta:int) {
    count:=len(TOOL_ITEMS)-1
    s.bag_bind_slot=1+(bag_bind_target(s)-1+delta+count)%count
}
bag_all_slots :: proc(g:^Game,item:Item)->string {
    if item==.None {return ""}
    found:string
    for i in 1..<len(TOOL_ITEMS) {
        if hotbar_at(g,i)==item {found=fmt.tprintf("%s%s%d",found,", " if len(found)>0 else "",i+1)}
    }
    return found
}
inventory_update :: proc(s:^Session) {
    g:=&s.game
    n:=clamp(int(s.bag_focus),1,len(g.inv)-1)
    if rl.IsKeyPressed(.BACKSPACE) {bag_reset(s);return}

    right,left,down,up:=ui_right(),ui_left(),ui_down(),ui_up()
    navigation:=right || left || down || up
    n=bag_move_grid(n,len(g.inv)-1,int(right)-int(left),int(down)-int(up))
    binding:=pad_hold(.RIGHT_TRIGGER_2)
    if binding {
        delta:=int(pad_press(.RIGHT_TRIGGER_1))-int(pad_press(.LEFT_TRIGGER_1))
        if delta!=0 {
            bag_move_binding(s,delta)
            return
        }
    }
    if rl.IsKeyPressed(.PAGE_UP) || (!binding && pad_press(.LEFT_TRIGGER_1)) {n=max(1,n-BAG_ROWS_PER_PAGE);navigation=true}
    if rl.IsKeyPressed(.PAGE_DOWN) || (!binding && pad_press(.RIGHT_TRIGGER_1)) {n=min(len(g.inv)-1,n+BAG_ROWS_PER_PAGE);navigation=true}
    mouse_wheel:=rl.GetMouseWheelMove()
    if mouse_wheel>0 {n=max(1,n-BAG_ROWS_PER_PAGE);navigation=true}
    if mouse_wheel<0 {n=min(len(g.inv)-1,n+BAG_ROWS_PER_PAGE);navigation=true}
    if frame_mouse_pressed(.LEFT) {
        panel:=bag_rect();point:=rl.GetMousePosition()
        if rl.CheckCollisionPointRec(point,bag_close(panel)) {g.panel=.None;return}
        if rl.CheckCollisionPointRec(point,bag_reset_button(panel)) {bag_reset(s);return}
        first:=1+((n-1)/BAG_ROWS_PER_PAGE)*BAG_ROWS_PER_PAGE
        for i in first..<min(len(g.inv),first+BAG_ROWS_PER_PAGE) {
            if rl.CheckCollisionPointRec(point,bag_row(panel,i)) {n=i;navigation=true;break}
        }
    }
    s.bag_focus=Item(n)
    // Never equip or assign a row selected in this same frame.
    if navigation {return}
    if rl.IsKeyDown(.LEFT_SHIFT) || rl.IsKeyDown(.RIGHT_SHIFT) {
        for key,i in KEY_SLOTS {
            if rl.IsKeyPressed(key) {bag_bind(s,i,s.bag_focus);return}
        }
    }
    if binding && pad_press(.RIGHT_FACE_DOWN) {
        bag_bind(s,bag_bind_target(s),s.bag_focus)
        return
    }
    if ui_accept() {
        slot:=bag_slot(g,s.bag_focus)
        if slot>=0 {
            g.tool_pin=.None;g.slot=slot;g.panel=.None;tell(g,"Selected on your hotbar.")
        } else if bag_equip_possible(s.bag_focus) {
            g.tool_pin=s.bag_focus;g.panel=.None;tell(g,"Equipped from the bag. Number keys return to the hotbar.")
        }
    }
}
item_use :: proc(item:Item) -> cstring {
    if crop:=seed_crop(item); crop!=.None {
        rule:=CROP_RULES[crop]
        if rule.season_required<0 {return "Seeds stall / plant in any season."}
        seasons:=[4]string{"spring","summer","autumn","winter"}
        season:=seasons[rule.season_required]
        if rule.unlock_level<=0 {return fmt.ctprintf("Seeds stall / plant in %s.",season)}
        return fmt.ctprintf("Seeds stall / plant in %s at farm level %d.",season,rule.unlock_level)
    }
    #partial switch item {
    case .None: return ""
    case .Wheat: return "Harvest  /  universal feed, bread and starter deliveries."
    case .Berry: return "Spring harvest  /  bee feed, orders and market."
    case .Melon: return "Summer harvest  /  duck feed, orders and market."
    case .Pumpkin: return "Autumn harvest  /  sheep feed, orders and market."
    case .Egg: return "Henhouse  /  bread, cheese, deliveries and upgrade materials."
    case .Milk: return "Dairy barn  /  cheese, deliveries, market and land upgrades."
    case .Wool: return "Sheep fold  /  wool cake, deliveries and land upgrades."
    case .Duck_Egg: return "Duck pond  /  delivery, market and land upgrades."
    case .Honey: return "Apiary  /  wool cake, delivery and market."
    case .Fertilizer: return "Animal products or Workshop Compost / speed growing crops."
    case .Snow_Turnip: return "Winter rare crop  /  universal food or premium market sale."
    case .Sunflower: return "Summer rare crop  /  feeds hens, ducks and bees."
    case .Moon_Plum: return "Autumn rare crop  /  feeds sheep and bees."
    case .Berry_Tart: return "Workshop artisan recipe / Berries and an egg."
    case .Sunflower_Crunch: return "Workshop artisan recipe / Sunflower, egg and wheat."
    case .Moon_Preserve: return "Workshop artisan recipe / Moon plum and pumpkin."
    case .Bread,.Cheese,.Wool_Cake: return "Workshop  /  sell for value, deliver or save for land upgrades."
    }
    return ""
}
draw_inventory :: proc(s:^Session) {
    g:=&s.game
    w,h:=rl.GetScreenWidth(),rl.GetScreenHeight()
    panel:=bag_rect();x,y:=i32(panel.x),i32(panel.y)
    rl.DrawRectangle(0,0,w,h,{22,30,23,148})
    rl.DrawRectangleRounded(panel,0.08,12,BAG_CREAM)
    rl.DrawText("FARM SATCHEL",x+24,y+22,28,BAG_INK)
    use_pad:=pad_hint_ready()
    search:=bag_search_chip(panel)
    rl.DrawRectangleRounded(search,0.26,7,BAG_DEEP)
    menu_input_draw(bag_find_chip_copy(use_pad),g.vi_ui,search.x+13,
        search.y+(2 if g.vi_ui else 6),i32(search.width)-26,15,BAG_CREAM)
    rl.DrawRectangleRounded(bag_close(panel),0.29,7,BAG_DEEP)
    rl.DrawText("X",x+576,y+26,20,BAG_CREAM)
    equipped:=selected_item(g)
    focus:=Item(clamp(int(s.bag_focus),1,len(g.inv)-1))
    first:=1+((int(focus)-1)/BAG_ROWS_PER_PAGE)*BAG_ROWS_PER_PAGE
    for i in first..<min(len(g.inv),first+BAG_ROWS_PER_PAGE) {
        item:=Item(i);r:=bag_row(panel,i)
        tint:=BAG_SOFT if i%4==1 || i%4==0 else BAG_CREAM
        if item==focus {tint={211,205,166,255}}
        if g.inv[item]==0 && item!=focus {tint={238,229,205,255}}
        rl.DrawRectangleRounded(r,0.27,7,tint)
        if item==equipped {rl.DrawCircle(i32(r.x)+9,i32(r.y)+15,4,{123,160,91,255})}
        label:=item_name(item)
        x_label:=r.x+19
        shift:=item_icon_caption_offset(item,x_label,r.y+6,rl.MeasureText(label,18),192)
        rl.DrawText(label,i32(x_label+shift),i32(r.y)+5,18,BAG_INK)
        slot:=bag_slot(g,item)
        if slot>0 {rl.DrawText(fmt.ctprintf("[%d]",slot+1),i32(r.x)+220,i32(r.y)+7,14,BAG_INK)}
        count:=fmt.ctprintf("%d",g.inv[item])
        rl.DrawText(count,i32(r.x+r.width)-rl.MeasureText(count,18)-12,i32(r.y)+5,18,BAG_INK)
    }
    total_pages:=(len(g.inv)-2)/BAG_ROWS_PER_PAGE+1
    if total_pages>1 {
        page:=bag_page_caption_pos(panel)
        menu_input_draw(bag_page_copy(1+(first-1)/BAG_ROWS_PER_PAGE,total_pages,use_pad),
            g.vi_ui,page.x,page.y-(3 if g.vi_ui else 0),240,16,BAG_INK)
    }
    bindings:=bag_all_slots(g,focus)
    if len(bindings)>0 {
        rl.DrawText(fmt.ctprintf("Assigned keys: %s",bindings),x+24,y+355,14,BAG_DEEP)
    }
    rl.DrawText(item_use(focus),x+24,y+384,16,BAG_INK)
    reset:=bag_reset_button(panel)
    rl.DrawRectangleRounded(reset,0.28,5,BAG_SOFT)
    rl.DrawText("Reset bar",i32(reset.x)+6,i32(reset.y)+3,14,BAG_INK)
    menu_input_draw(bag_assignment_copy(s,focus,use_pad),g.vi_ui, f32(x+24),
        f32(y+(403 if g.vi_ui else 408)),474,14,BAG_DEEP)
    menu_input_draw(bag_equip_copy(g,focus,use_pad),g.vi_ui,f32(x+24),
        f32(y+(432 if g.vi_ui else 438)),574,16,BAG_INK)
}






