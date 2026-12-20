package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

FIELD_PREP_PICKUP_KEY :: rl.KeyboardKey.F
FIELD_PREP_PICKUP_PAD :: rl.GamepadButton.RIGHT_THUMB

field_prep_pickup_entry_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+r.width-270,r.y+53,225,29}
}
field_prep_pickup_confirm_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+r.width-273,r.y+464,232,33}
}
field_prep_pickup_cancel_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+r.width-457,r.y+464,166,33}
}
field_prep_pickup_item_rect :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {
    return {r.x+23+f32(i%2)*435,r.y+136+f32(i/2)*64,418,51}
}

field_prep_pickup_armed :: proc(s:^Session)->bool {
    return s.field_prep.pickup.plan.status==.Ready
}

field_prep_pickup_display_scope :: proc(s:^Session)->bool {
    p:=&s.field_prep
    return s.game.panel==.Field_Prep && p.back==.Chest && p.kept && p.day==s.game.day
}

// Eight visible cards cover all seven crop seeds and fertilizer. Confirm
// cannot act on a nonzero item that review does not have room to show.
field_prep_pickup_review_visible :: proc(plan:Field_Prep_Pickup_Plan)->bool {
    kinds,total:=0,0
    for amount,item in plan.amounts {
        if amount==0 {continue}
        if amount<0 || amount>INV_LIMIT || (item!=.Fertilizer && seed_crop(item)==.None) {return false}
        kinds+=1;total+=amount
    }
    return kinds>0 && kinds<=8 && kinds==plan.kinds && total==plan.total
}

field_prep_pickup_binding :: proc(pad:bool)->string {
    return "R3" if pad else "F"
}

field_prep_pickup_feedback :: proc(s:^Session,status:Field_Prep_Pickup_Status) {
    g:=&s.game
    #partial switch status {
    case .Done:
        tell(g,"Đã lấy đồ từ rương. Chưa gieo hay bón phân." if g.vi_ui else
            "Moved supplies to your bag. Nothing planted or fertilized.")
    case .Stale:
        tell(g,"Số lượng đã đổi. Hãy xem lại; chưa lấy gì." if g.vi_ui else
            "Pickup changed. Review again; nothing moved.")
    }
}

field_prep_pickup_input :: proc(s:^Session,r:rl.Rectangle,at:rl.Vector2,click,armed:bool)->bool {
    if !armed && !field_prep_pickup_display_scope(s) {return false}
    pickup_rect:=field_prep_pickup_confirm_rect(r) if armed else field_prep_pickup_entry_rect(r)
    key:=rl.IsKeyPressed(FIELD_PREP_PICKUP_KEY)
    pad:=pad_press(FIELD_PREP_PICKUP_PAD)
    mouse:=click && rl.CheckCollisionPointRec(at,pickup_rect)
    count:=int(key)+int(pad)+int(mouse)
    review:=&s.field_prep.pickup
    if armed && review.wait_release {
        if count==0 && !rl.IsKeyDown(FIELD_PREP_PICKUP_KEY) && !pad_hold(FIELD_PREP_PICKUP_PAD) &&
            !rl.IsMouseButtonDown(.LEFT) {review.wait_release=false}
        return true
    }
    if count==0 {return armed}
    // Mixed navigation/mark/confirm never works on a hidden/newly focused
    // row. A pointer outside the pressed control cannot be a second source.
    if count!=1 || (click && !mouse) || ui_up() || ui_down() || ui_left() || ui_right() ||
        ui_accept() || rl.IsKeyPressed(.SPACE) || rl.IsKeyPressed(.BACKSPACE) ||
        pad_press(.RIGHT_FACE_UP) {return true}
    if !armed {
        if field_prep_pickup_begin(s)==.Reviewed {
            if field_prep_pickup_review_visible(review.plan) {review.wait_release=true}
            else {
                field_prep_pickup_cancel(s)
                field_prep_pickup_feedback(s,.Stale)
            }
        }
        return true
    }
    if !field_prep_pickup_review_visible(review.plan) {
        field_prep_pickup_cancel(s)
        field_prep_pickup_feedback(s,.Stale)
        return true
    }
    field_prep_pickup_feedback(s,field_prep_pickup_confirm(s))
    return true
}

field_prep_pickup_entry_draw :: proc(s:^Session,r:rl.Rectangle,pad:bool) {
    if !field_prep_pickup_display_scope(s) {return}
    pickup:=field_prep_pickup_plan(s)
    en,vi:="Pickup unavailable","Chưa thể lấy đồ"
    #partial switch pickup.status {
    case .Ready:
        en=fmt.tprintf("Review pickup / %s",field_prep_pickup_binding(pad))
        vi=fmt.tprintf("Xem đồ cần lấy / %s",field_prep_pickup_binding(pad))
    case .Blocked: en,vi="Adjust prep first","Sửa danh sách trước"
    case .Nothing: en,vi="Nothing to take","Không cần lấy đồ"
    case .Remote: en,vi="Move beside the chest","Đến cạnh rương"
    }
    field_prep_button(&s.game,field_prep_pickup_entry_rect(r),en,vi,pickup.status==.Ready)
}

field_prep_pickup_review_draw :: proc(s:^Session,r:rl.Rectangle,ink,shade:rl.Color) {
    g:=&s.game;p:=s.field_prep.pickup.plan
    x,y:=r.x+24,r.y
    button_key:=field_prep_pickup_binding(pad_hint_ready())
    field_draft_text(g.vi_ui,"REVIEW CHEST PICKUP","XEM ĐỒ LẤY TỪ RƯƠNG",x,y+23,775,24,ink)
    read_panel_dismiss_art(field_prep_exit_rect(r),rl.GetMousePosition(),g.high_contrast)
    field_draft_text(g.vi_ui,"Only the items below will move from the chest to your bag.",
        "Chỉ các món dưới đây được chuyển từ rương sang túi.",x,y+65,864,17,ink)
    field_draft_text(g.vi_ui,"No purchase, planting, fertilizing or marking.","Không mua, gieo, bón phân hay đánh dấu.",
        x,y+94,864,15,ink)
    i:=0
    for n,item in p.amounts {
        if n<=0 {continue}
        card:=field_prep_pickup_item_rect(r,i)
        art_round(card.x,card.y,card.width,card.height,0.20,ink)
        art_round(card.x+1,card.y+1,card.width-2,card.height-2,0.20,shade)
        field_draft_text(g.vi_ui,string(item_name(item)),chest_vi_item(item),card.x+13,card.y+17,318,18,ink)
        units:=fmt.tprintf("+%d",n)
        field_draft_text(g.vi_ui,units,units,card.x+349,card.y+16,58,18,ink)
        i+=1
    }
    field_draft_text(g.vi_ui,fmt.tprintf("%d total across %d kinds.",p.total,p.kinds),
        fmt.tprintf("Tổng %d món thuộc %d loại.",p.total,p.kinds),x,y+408,860,18,ink)
    field_prep_button(g,field_prep_pickup_cancel_rect(r),"Cancel","Hủy")
    en:=fmt.tprintf("Take supplies / %s",button_key)
    vi:=fmt.tprintf("Lấy đồ / %s",button_key)
    field_prep_button(g,field_prep_pickup_confirm_rect(r),en,vi,!s.field_prep.pickup.wait_release)
    field_draft_text(g.vi_ui,"Confirm with a new press. Esc / B cancels without moving items.",
        "Bấm lại để xác nhận. Esc / B hủy, không chuyển đồ.",x,y+515,862,14,ink)
}
