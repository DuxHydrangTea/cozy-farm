package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Paired_Workshop :: struct {
    active,confirm_focus,armed:bool,
    focus,first,second:int,
    first_count,second_count:int,
    batch_review:Paired_Batch_Review,
    feedback:Paired_Batch_Status,
}

Paired_Status :: enum { Not_Chosen, Remote, Locked, Short, No_Room, Ready }
Paired_Quote :: struct {status:Paired_Status,needs:[Item]int,outputs:[2]Item}

paired_workshop_quote :: proc(g:^Game,a,b:int)->(q:Paired_Quote) {
    if g==nil || a<0 || b<0 || a>=len(TRADE_RECIPES) || b>=len(TRADE_RECIPES) || a==b {return}
    if g.panel!=.Processor || !near_compost(g) {q.status=.Remote;return}
    indices:=[2]int{a,b}
    for i,k in indices {
        recipe:=TRADE_RECIPES[i]
        if g.level<recipe.level {q.status=.Locked;return}
        q.outputs[k]=recipe.output
        for m in recipe.materials {
            if m.item!=.None {q.needs[m.item]+=m.count}
        }
    }
    for item in Item {
        if q.needs[item]>0 && !has(g,item,q.needs[item]) {q.status=.Short;return}
    }
    for item in q.outputs {
        if g.inv[item]<0 || g.inv[item]>=INV_LIMIT {q.status=.No_Room;return}
    }
    q.status=.Ready
    return
}

paired_workshop_make :: proc(g:^Game,a,b:int)->bool {
    q:=paired_workshop_quote(g,a,b)
    if q.status!=.Ready {return false}
    next:=g.inv
    for item in Item {next[item]-=q.needs[item]}
    for output in q.outputs {next[output]+=1}
    g.inv=next
    tell(g,"Both workshop batches are ready.")
    return true
}

paired_workshop_open :: proc(p:^Paired_Workshop) {
    p^={active=!p.active,first=-1,second=-1,first_count=1,second_count=1}
}

paired_workshop_select :: proc(g:^Game,p:^Paired_Workshop,i:int) {
    if i<0 || i>=len(TRADE_RECIPES) || g.level<TRADE_RECIPES[i].level {return}
    if p.first==i {
        p.first,p.first_count=p.second,paired_workshop_count(p.second_count)
        p.second,p.second_count=-1,1
    } else if p.second==i {p.second,p.second_count=-1,1}
    else if p.first<0 {p.first,p.first_count=i,1}
    else {p.second,p.second_count=i,1}
    p.focus=i
    paired_workshop_cancel_batch(p)
}

paired_workshop_accept :: proc(g:^Game,p:^Paired_Workshop) {
    q:=paired_workshop_quote(g,p.first,p.second)
    if q.status!=.Ready {p.armed=false;return}
    if !p.armed {p.armed=true;return}
    p.armed=false
    _=paired_workshop_make(g,p.first,p.second)
}

paired_workshop_chip :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+r.width-256,r.y+18,190,32}}
paired_workshop_row :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {return {r.x+25,r.y+90+38*f32(i),r.width-50,31}}
paired_workshop_button :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+r.width-264,r.y+397,238,35}}

paired_workshop_confirm_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+25,r.y+397,238,35}
}

paired_workshop_qty_rect :: proc(row:rl.Rectangle,more:bool)->rl.Rectangle {
    return {row.x+row.width-(39 if more else 167),row.y+3,29,25}
}

paired_workshop_count :: proc(n:int)->int {return clamp(n,1,PAIRED_BATCH_MAX)}

paired_workshop_cancel_batch :: proc(p:^Paired_Workshop) {
    paired_batch_cancel(&p.batch_review)
    p.armed=false
    p.feedback=.Not_Chosen
}

paired_workshop_adjust :: proc(p:^Paired_Workshop,i,step:int)->bool {
    if i<0 || step==0 {return false}
    count:^int
    if p.first==i {count=&p.first_count}
    else if p.second==i {count=&p.second_count}
    else {return false}
    n:=paired_workshop_count(count^)
    next:=clamp(n+clamp(step,-1,1),1,PAIRED_BATCH_MAX)
    if n==next {return false}
    count^=next
    p.focus=i;p.confirm_focus=false
    paired_workshop_cancel_batch(p)
    return true
}

paired_workshop_batch_quote :: proc(g:^Game,p:^Paired_Workshop)->Paired_Batch_Quote {
    return paired_batch_quote(g,p.first,p.second,paired_workshop_count(p.first_count),paired_workshop_count(p.second_count))
}

// A review with a hidden/unrenderable item must never authorize a transaction.
paired_workshop_quote_visible :: proc(q:Paired_Batch_Quote)->bool {
    ingredients:=0
    for n,item in q.needs {
        if n<0 || (n>0 && item==.None) {return false}
        if n>0 {ingredients+=1}
    }
    if ingredients<1 || ingredients>6 {return false}
    if q.outputs[0]==q.outputs[1] {return false}
    for item,i in q.outputs {
        if item==.None || q.counts[i]<1 || q.counts[i]>PAIRED_BATCH_MAX || q.produces[item]!=q.counts[i] {return false}
    }
    for n,item in q.produces {
        if n<0 || (n>0 && item!=q.outputs[0] && item!=q.outputs[1]) {return false}
    }
    return true
}

paired_workshop_run_review :: proc(g:^Game,p:^Paired_Workshop) {
    if !p.armed {
        status:=paired_batch_begin(g,&p.batch_review,p.first,p.second,
            paired_workshop_count(p.first_count),paired_workshop_count(p.second_count))
        p.feedback=status
        p.armed=status==.Reviewed && paired_workshop_quote_visible(p.batch_review.quote)
        if !p.armed {paired_batch_cancel(&p.batch_review)}
        return
    }
    if !paired_workshop_quote_visible(p.batch_review.quote) {
        paired_workshop_cancel_batch(p);p.feedback=.Stale;return
    }
    p.feedback=paired_batch_confirm(g,&p.batch_review,p.first,p.second,
        paired_workshop_count(p.first_count),paired_workshop_count(p.second_count))
    p.armed=p.feedback==.Reviewed
    if p.feedback==.Done || p.feedback==.Stale {p.confirm_focus=false}
}

paired_workshop_step :: proc(g:^Game,p:^Paired_Workshop,r:rl.Rectangle,click:bool,pointer:rl.Vector2,accept:bool) {
    up,down,left,right:=ui_up(),ui_down(),ui_left(),ui_right()
    less:=rl.IsKeyPressed(.MINUS) || rl.IsKeyPressed(.KP_SUBTRACT) || pad_press(.LEFT_TRIGGER_1)
    more:=rl.IsKeyPressed(.EQUAL) || rl.IsKeyPressed(.KP_ADD) || pad_press(.RIGHT_TRIGGER_1)
    edits:=int(up)+int(down)+int(left)+int(right)+int(less)+int(more)
    if p.armed {
        if left || (click && rl.CheckCollisionPointRec(pointer,paired_workshop_button(r))) {
            paired_workshop_cancel_batch(p);p.confirm_focus=false;return
        }
        if p.batch_review.wait_release {
            if !accept && !ui_accept_held() && !click && !rl.IsMouseButtonDown(.LEFT) && edits==0 {
                p.batch_review.wait_release=false
            }
            return
        }
        if edits!=0 || (click && (accept || ui_accept_held())) {return}
        if (click && rl.CheckCollisionPointRec(pointer,paired_workshop_confirm_rect(r))) || (!click && accept) {
            paired_workshop_run_review(g,p)
        }
        return
    }
    // Never change focus or quantity and approve the hidden result within one event frame.
    if edits>1 || (edits>0 && (click || accept || ui_accept_held())) || (click && (accept || ui_accept_held())) {return}
    if right {p.confirm_focus=true;return}
    if left {p.confirm_focus=false;return}
    if up || down {
        p.focus=(p.focus+len(TRADE_RECIPES)+int(down)-int(up))%len(TRADE_RECIPES)
        p.confirm_focus=false
        return
    }
    if more || less {
        if !p.confirm_focus {_=paired_workshop_adjust(p,p.focus,int(more)-int(less))}
        return
    }
    if click {
        for i in 0..<len(TRADE_RECIPES) {
            row:=paired_workshop_row(r,i)
            if !rl.CheckCollisionPointRec(pointer,row) {continue}
            selected:=p.first==i || p.second==i
            if selected && rl.CheckCollisionPointRec(pointer,paired_workshop_qty_rect(row,false)) {
                _=paired_workshop_adjust(p,i,-1);return
            }
            if selected && rl.CheckCollisionPointRec(pointer,paired_workshop_qty_rect(row,true)) {
                _=paired_workshop_adjust(p,i,1);return
            }
            p.confirm_focus=false
            paired_workshop_select(g,p,i)
            return
        }
        if rl.CheckCollisionPointRec(pointer,paired_workshop_button(r)) {
            p.confirm_focus=true
            paired_workshop_run_review(g,p)
        }
    } else if accept {
        if p.confirm_focus {paired_workshop_run_review(g,p)} else {paired_workshop_select(g,p,p.focus)}
    }
}

paired_ingredients_copy :: proc(q:Paired_Quote,vi:bool)->string {
    out:=""
    for item in Item {
        if q.needs[item]<1 {continue}
        label:=chest_vi_item(item) if vi else string(item_name(item))
        out=fmt.tprintf("%s%s%d %s",out," + " if out!="" else "",q.needs[item],label)
    }
    return out
}

paired_status_copy :: proc(q:Paired_Quote,vi:bool)->string {
    switch q.status {
    case .Not_Chosen: return "Chọn hai món khác nhau." if vi else "Select two different recipes."
    case .Remote: return "Đến sát xưởng để làm." if vi else "Stand by the workshop."
    case .Locked: return "Chưa mở khóa cả hai món." if vi else "Both recipes must be unlocked."
    case .Short: return "Thiếu nguyên liệu trong túi." if vi else "Not enough ingredients in the bag."
    case .No_Room: return "Túi thiếu chỗ cho một món." if vi else "The bag has no room for one output."
    case .Ready: return "Sẵn sàng làm trọn hai món." if vi else "Ready to craft both dishes together."
    }
    return ""
}

paired_workshop_theme :: proc(high:bool)->(ink,paper,card,selection:rl.Color) {
    if high {return SCENERY_HC_INK,SCENERY_HC_WHITE,SCENERY_HC_WHITE,SCENERY_HC_WHITE}
    return BAG_INK,BAG_CREAM,BAG_SOFT,{212,226,181,255}
}

paired_workshop_control :: proc(g:^Game,r:rl.Rectangle,en,vi:string,active,focus:bool) {
    ink,paper,card,_:=paired_workshop_theme(g.high_contrast)
    if focus {art_round(r.x-3,r.y-3,r.width+6,r.height+6,0.24,TRADE_AMBER if !g.high_contrast else ink)}
    art_round(r.x,r.y,r.width,r.height,0.25,ink)
    if !active {art_round(r.x+1,r.y+1,r.width-2,r.height-2,0.25,card)}
    field_draft_text(g.vi_ui,en,vi,r.x+9,r.y+8,r.width-17,14,paper if active else ink)
}

paired_workshop_quote_item_rect :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {
    return {r.x+25+f32(i%2)*367,r.y+203+f32(i/2)*47,353,37}
}

paired_workshop_feedback_copy :: proc(q:Paired_Batch_Quote,feedback:Paired_Batch_Status,vi:bool)->string {
    if feedback==.Done {return "Đã làm cả hai mẻ; đồ đã ở trong túi." if vi else "Crafted both quantities. Outputs are in your bag."}
    if feedback==.Stale {return "Nguyên liệu hoặc túi đã đổi. Xem lại; chưa làm gì." if vi else "The quote changed. Review again; nothing crafted."}
    for n,item in q.shortages {
        if n<=0 {continue}
        return fmt.tprintf("Thiếu %d %s trong túi.",n,chest_vi_item(item)) if vi else
            fmt.tprintf("Bag needs %d more %s.",n,item_name(item))
    }
    for n,item in q.overflow {
        if n<=0 {continue}
        return fmt.tprintf("Cần thêm %d chỗ cho %s.",n,chest_vi_item(item)) if vi else
            fmt.tprintf("Free room for %d more %s.",n,item_name(item))
    }
    #partial switch q.status {
    case .Not_Chosen: return "Chọn hai công thức khác nhau." if vi else "Select two different recipes."
    case .Remote: return "Đến sát xưởng để làm." if vi else "Stand beside the workshop to craft."
    case .Locked: return "Cần mở khóa cả hai công thức." if vi else "Both recipes must be unlocked."
    case .Ready: return "Sẵn sàng xem nguyên liệu và số món." if vi else "Ready to review shared ingredients and both outputs."
    case .No_Room: return "Túi chưa đủ chỗ." if vi else "Not enough bag space."
    case .Short: return "Túi thiếu nguyên liệu." if vi else "Not enough ingredients in your bag."
    }
    return ""
}

paired_workshop_batch_draw :: proc(g:^Game,p:^Paired_Workshop,r:rl.Rectangle,use_pad:bool) {
    q:=p.batch_review.quote
    ink,_,card,selected:=paired_workshop_theme(g.high_contrast)
    field_draft_text(g.vi_ui,"REVIEW WORKSHOP BATCHES","XEM TRƯỚC HAI MẺ XƯỞNG",r.x+25,r.y+70,r.width-50,21,ink)
    field_draft_text(g.vi_ui,"Receive both outputs","Nhận cả hai món",r.x+25,r.y+105,r.width-50,15,ink)
    for item,i in q.outputs {
        b:=paired_workshop_quote_item_rect(r,i)
        b.y=r.y+128
        art_round(b.x,b.y,b.width,b.height,0.18,ink)
        art_round(b.x+1,b.y+1,b.width-2,b.height-2,0.18,selected)
        en:=fmt.tprintf("+%d  %s",q.counts[i],item_name(item))
        vi:=fmt.tprintf("+%d  %s",q.counts[i],chest_vi_item(item))
        field_draft_text(g.vi_ui,en,vi,b.x+11,b.y+10,b.width-22,16,ink)
    }
    field_draft_text(g.vi_ui,"Use these exact ingredients from your bag","Dùng đúng các nguyên liệu dưới đây trong túi",
        r.x+25,r.y+178,r.width-50,15,ink)
    offset:=0
    for n,item in q.needs {
        if n<=0 {continue}
        b:=paired_workshop_quote_item_rect(r,offset);offset+=1
        art_round(b.x,b.y,b.width,b.height,0.18,ink)
        art_round(b.x+1,b.y+1,b.width-2,b.height-2,0.18,card)
        en:=fmt.tprintf("-%d  %s",n,item_name(item))
        vi:=fmt.tprintf("-%d  %s",n,chest_vi_item(item))
        field_draft_text(g.vi_ui,en,vi,b.x+11,b.y+10,b.width-22,16,ink)
    }
    field_draft_text(g.vi_ui,"Both craft together or neither. No coins or chest items are used.",
        "Làm cả hai cùng lúc hoặc không làm. Không dùng xu hay đồ trong rương.",
        r.x+25,r.y+359,r.width-50,15,ink)
    paired_workshop_control(g,paired_workshop_confirm_rect(r),
        "Craft both / A" if use_pad else "Craft both / Enter",
        "Làm cả hai / A" if use_pad else "Làm cả hai / Enter",!p.batch_review.wait_release,true)
    paired_workshop_control(g,paired_workshop_button(r),"Cancel review","Hủy xem trước",false,false)
    field_draft_text(g.vi_ui,"Press again to confirm | Left: cancel review | Esc/B: close",
        "Bấm lại để làm | Trái: hủy xem trước | Esc/B: đóng",
        r.x+25,r.y+r.height-40,r.width-50,14,ink)
}

paired_workshop_draw :: proc(g:^Game,p:^Paired_Workshop,r:rl.Rectangle,use_pad:bool) {
    key:="L3" if use_pad else "R"
    b:=paired_workshop_chip(r)
    en,vi:="Pair recipes","Ghép hai công thức"
    if p.active {en,vi="Single recipes","Công thức lẻ"}
    paired_workshop_control(g,b,fmt.tprintf("%s / %s",en,key),fmt.tprintf("%s / %s",vi,key),true,false)
    if !p.active {return}
    ink,paper,card,selection:=paired_workshop_theme(g.high_contrast)
    art_round(r.x+19,r.y+61,r.width-38,r.height-78,0.07,paper)
    if p.armed && paired_workshop_quote_visible(p.batch_review.quote) {
        paired_workshop_batch_draw(g,p,r,use_pad)
        return
    }
    field_draft_text(g.vi_ui,"Choose two recipes, then set quantities (1-5 each).",
        "Chọn hai công thức, rồi đặt số mẻ (1 đến 5 mỗi món).",
        r.x+25,r.y+66,r.width-50,15,ink)
    for recipe,i in TRADE_RECIPES {
        row:=paired_workshop_row(r,i)
        selected:=p.first==i || p.second==i
        focus:=i==p.focus && !p.confirm_focus
        width:=f32(3 if focus else 1)
        art_round(row.x,row.y,row.width,row.height,0.22,ink)
        art_round(row.x+width,row.y+width,row.width-2*width,row.height-2*width,0.22,selection if selected else card)
        if !item_icon_draw(recipe.output,row.x+9,row.y+7) {
            _=art_artisan_icon(recipe.output,row.x+17,row.y+15,ink)
        }
        baseline:=row.y+(5 if g.vi_ui else 9)
        field_draft_text(g.vi_ui,string(item_name(recipe.output)),chest_vi_item(recipe.output),row.x+42,baseline,342,17,ink)
        if selected {
            n:=paired_workshop_count(p.first_count if p.first==i else p.second_count)
            left,right:=paired_workshop_qty_rect(row,false),paired_workshop_qty_rect(row,true)
            paired_workshop_control(g,left,"-","-",n>1,false)
            paired_workshop_control(g,right,"+","+",n<PAIRED_BATCH_MAX,false)
            field_draft_text(g.vi_ui,fmt.tprintf("Qty %d",n),fmt.tprintf("Số mẻ %d",n),
                left.x+39,baseline,right.x-left.x-48,14,ink)
        } else {
            en,vi="Choose","Chọn"
            if g.level<recipe.level {en,vi=fmt.tprintf("Farm level %d",recipe.level),fmt.tprintf("Cấp trại %d",recipe.level)}
            field_draft_text(g.vi_ui,en,vi,row.x+row.width-162,baseline,146,14,ink)
        }
    }
    q:=paired_workshop_batch_quote(g,p)
    field_draft_text(g.vi_ui,paired_workshop_feedback_copy(q,p.feedback,false),paired_workshop_feedback_copy(q,p.feedback,true),
        r.x+25,r.y+346,r.width-50,16,ink)
    btn:=paired_workshop_button(r)
    paired_workshop_control(g,btn,"Review both","Xem lại cả hai",q.status==.Ready,p.confirm_focus)
    field_draft_text(g.vi_ui,
        "D-pad: browse | A: choose | LB/RB: quantity | Right: review | B: close" if use_pad else
            "Up/Down: browse | Enter: choose | +/-: quantity | Right: review | Esc: close",
        "D-pad: xem | A: chọn | LB/RB: số mẻ | Phải: xem trước | B: đóng" if use_pad else
            "Lên/xuống: xem | Enter: chọn | +/-: số mẻ | Phải: xem trước | Esc: đóng",
        r.x+25,r.y+r.height-40,r.width-50,14,ink)
}

test_paired_workshop :: proc() {
    g:=new_game();g.panel=.Processor;g.player=PROCESS_POS;g.level=3
    g.inv[.Wheat]=3;g.inv[.Egg]=1;g.inv[.Sunflower]=1
    g.stash[.Egg]=9
    p:=Paired_Workshop{}
    paired_workshop_open(&p)
    paired_workshop_select(&g,&p,0);paired_workshop_select(&g,&p,4)
    q:=paired_workshop_quote(&g,p.first,p.second)
    before:=g
    test_require(q.needs[.Egg]==2 && q.needs[.Wheat]==3 && q.needs[.Sunflower]==1 && q.status==.Short &&
        !paired_workshop_make(&g,0,4) && g==before,"paired workshop sums overlapping ingredients and cannot borrow the missing egg")
    g.inv[.Egg]=2;g.inv[.Sunflower_Crunch]=INV_LIMIT
    before=g
    test_require(!paired_workshop_make(&g,0,4) && g==before,"paired workshop one full result stack prevents both crafts")
    g.inv[.Sunflower_Crunch]=0
    before=g
    paired_workshop_accept(&g,&p)
    test_require(p.armed && g==before,"paired workshop first review remains inert")
    paired_workshop_select(&g,&p,4)
    test_require(!p.armed && p.second==-1,"paired workshop changing the recipe choice disarms")
    paired_workshop_select(&g,&p,4)
    paired_workshop_accept(&g,&p);paired_workshop_accept(&g,&p)
    test_require(g.inv[.Bread]==1 && g.inv[.Sunflower_Crunch]==1 && g.inv[.Wheat]==0 && g.inv[.Egg]==0 &&
        g.inv[.Sunflower]==0 && g.stash==before.stash && g.coins==before.coins && !p.armed,
        "paired workshop confirmation yields one of each, with one atomic ingredient debit")
    g.inv[.Milk]=2
    test_require(craft(&g,.Cheese,1,.Egg_Free) && g.inv[.Cheese]==1 && g.inv[.Milk]==0,
        "the existing alternate single recipe remains available independently of paired workshop")
}

test_paired_workshop_ui :: proc() {
    shop_reset()
    defer shop_reset()
    g:=new_game();g.panel=.Processor;g.player=PROCESS_POS;g.level=3
    g.inv[.Wheat]=3;g.inv[.Egg]=2;g.inv[.Sunflower]=1
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.R)
    qa_press_key(&s,.ENTER)
    row:=paired_workshop_row(trade_rect(),4)
    qa_click_screen(&s,{row.x+9,row.y+9})
    qa_press_key(&s,.RIGHT)
    qa_press_key(&s,.ENTER)
    test_require(trade_view.paired.armed && s.game.inv==g.inv,"native paired workshop selects with keyboard/mouse and reviews both before spending")
    qa_press_key(&s,.ENTER)
    test_require(s.game.inv[.Bread]==1 && s.game.inv[.Sunflower_Crunch]==1 && s.game.inv[.Egg]==0,
        "native paired workshop creates both outputs only after fresh confirmation")
    test_paired_workshop_quantities_ui()
}

test_paired_workshop_quantities_ui :: proc() {
    shop_reset()
    defer shop_reset()
    g:=new_game();g.demo_mode=true;g.player=PROCESS_POS;g.level=3
    g.inv[.Wheat]=7;g.inv[.Egg]=5;g.inv[.Sunflower]=3;g.stash[.Wheat]=2
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.E);qa_press_key(&s,.R)
    qa_press_key(&s,.ENTER);qa_press_key(&s,.EQUAL)
    for _ in 0..<4 {qa_press_key(&s,.DOWN)}
    qa_press_key(&s,.ENTER);qa_press_key(&s,.EQUAL);qa_press_key(&s,.EQUAL)
    qa_press_key(&s,.RIGHT);qa_press_key(&s,.ENTER)
    p:=&trade_view.paired;q:=p.batch_review.quote
    test_require(s.game.panel==.Processor && p.armed && q.counts=={2,3} &&
        q.needs[.Wheat]==7 && q.needs[.Egg]==5 && q.needs[.Sunflower]==3 &&
        s.game.inv==g.inv && s.game.stash==g.stash,
        "native Workshop opens through E and reviews unequal quantities without spending shared ingredients")
    qa_press_key(&s,.ENTER)
    test_require(!p.armed && s.game.inv[.Bread]==2 && s.game.inv[.Sunflower_Crunch]==3 &&
        s.game.inv[.Wheat]==0 && s.game.inv[.Egg]==0 && s.game.inv[.Sunflower]==0 &&
        s.game.stash==g.stash && s.game.coins==g.coins && profile_entry_status(SAVE_FILE,false)==.Missing,
        "native Workshop confirms 2 Bread + 3 Sunflower Crunch exactly once with no coin, chest or save change")
}
