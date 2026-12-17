package cozy_farm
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
bag_slot :: proc(item:Item) -> int {
    for tool,i in TOOL_ITEMS {if item==tool {return i}}
    return -1
}
bag_row :: proc(panel:rl.Rectangle,i:int) -> rl.Rectangle {
    r:=(i-1)%BAG_ROWS_PER_PAGE
    return {panel.x+23+f32(r%2)*295,panel.y+81+f32(r/2)*32,282,29}
}
bag_equip_possible :: proc(item:Item) -> bool {return bag_slot(item)>=0 || seed_crop(item)!=.None || feed_crop(item)}
bag_close :: proc(panel:rl.Rectangle) -> rl.Rectangle {return {panel.x+566,panel.y+21,33,30}}
inventory_update :: proc(s:^Session) {
    g:=&s.game
    n:=clamp(int(s.bag_focus),1,len(g.inv)-1)
    if ui_right() {n=min(len(g.inv)-1,n+1)}
    if ui_left() {n=max(1,n-1)}
    if ui_down() {n=min(len(g.inv)-1,n+2)}
    if ui_up() {n=max(1,n-2)}
    if rl.IsKeyPressed(.PAGE_UP) || pad_press(.LEFT_TRIGGER_1) {n=max(1,n-BAG_ROWS_PER_PAGE)}
    if rl.IsKeyPressed(.PAGE_DOWN) || pad_press(.RIGHT_TRIGGER_1) {n=min(len(g.inv)-1,n+BAG_ROWS_PER_PAGE)}
    mouse_wheel:=rl.GetMouseWheelMove()
    if mouse_wheel>0 {n=max(1,n-BAG_ROWS_PER_PAGE)}
    if mouse_wheel<0 {n=min(len(g.inv)-1,n+BAG_ROWS_PER_PAGE)}
    if rl.IsMouseButtonPressed(.LEFT) {
        panel:=bag_rect();point:=rl.GetMousePosition()
        if rl.CheckCollisionPointRec(point,bag_close(panel)) {g.panel=.None;return}
        first:=1+((n-1)/BAG_ROWS_PER_PAGE)*BAG_ROWS_PER_PAGE
        for i in first..<min(len(g.inv),first+BAG_ROWS_PER_PAGE) {
            if rl.CheckCollisionPointRec(point,bag_row(panel,i)) {n=i;break}
        }
    }
    s.bag_focus=Item(n)
    if ui_accept() {
        slot:=bag_slot(s.bag_focus)
        if slot>=0 {
            g.tool_pin=.None;g.slot=slot;g.panel=.None;tell(g,"Selected on your hotbar.")
        } else if bag_equip_possible(s.bag_focus) {
            g.tool_pin=s.bag_focus;g.panel=.None;tell(g,"Equipped from the bag. Number keys return to the hotbar.")
        }
    }
}
item_use :: proc(item:Item) -> cstring {
    switch item {
    case .None: return ""
    case .Wheat_Seed: return "Seeds stall  /  plant in any season."
    case .Berry_Seed: return "Seeds stall  /  plant in spring."
    case .Melon_Seed: return "Seeds stall  /  plant in summer."
    case .Pumpkin_Seed: return "Seeds stall  /  plant in autumn after the first upgrade."
    case .Wheat: return "Harvest  /  universal feed, bread and starter deliveries."
    case .Berry: return "Spring harvest  /  bee feed, orders and market."
    case .Melon: return "Summer harvest  /  duck feed, orders and market."
    case .Pumpkin: return "Autumn harvest  /  sheep feed, orders and market."
    case .Egg: return "Henhouse  /  bread, cheese, deliveries and upgrade materials."
    case .Milk: return "Dairy barn  /  cheese, deliveries, market and land upgrades."
    case .Wool: return "Sheep fold  /  wool cake, deliveries and land upgrades."
    case .Duck_Egg: return "Duck pond  /  delivery, market and land upgrades."
    case .Honey: return "Apiary  /  wool cake, delivery and market."
    case .Fertilizer: return "Collect with animal products  /  speed a growing crop."
    case .Snow_Turnip_Seed: return "Rare seeds stall  /  winter, dairy-barn level."
    case .Sunflower_Seed: return "Rare seeds stall  /  summer, sheepfold level."
    case .Moon_Plum_Seed: return "Rare seeds stall  /  autumn, homestead level."
    case .Snow_Turnip: return "Winter rare crop  /  universal food or premium market sale."
    case .Sunflower: return "Summer rare crop  /  feeds hens, ducks and bees."
    case .Moon_Plum: return "Autumn rare crop  /  feeds sheep and bees."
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
        rl.DrawText(item_name(item),i32(r.x)+19,i32(r.y)+5,18,BAG_INK)
        count:=fmt.ctprintf("%d",g.inv[item])
        rl.DrawText(count,i32(r.x+r.width)-rl.MeasureText(count,18)-12,i32(r.y)+5,18,BAG_INK)
    }
    total_pages:=(len(g.inv)-2)/BAG_ROWS_PER_PAGE+1
    if total_pages>1 {rl.DrawText(fmt.ctprintf("%d/%d  PgUp / PgDn",1+(first-1)/BAG_ROWS_PER_PAGE,total_pages),x+393,y+31,16,BAG_INK)}
    rl.DrawText(item_use(focus),x+24,y+384,16,BAG_INK)
    hint:cstring="Arrows or click: focus   |   I / Esc: close"
    slot:=bag_slot(focus)
    if slot>=0 {hint=fmt.ctprintf("Enter: equip at %d   |   Arrows or click: focus   |   I / Esc: close",slot+1)}
    else if bag_equip_possible(focus) {hint="Enter: equip from bag   |   Arrows or click: focus   |   I / Esc: close"}
    rl.DrawText(hint,x+24,y+432,16,BAG_INK)
}




