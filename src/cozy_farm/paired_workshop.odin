package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Paired_Workshop :: struct {
    active,confirm_focus,armed:bool,
    focus,first,second:int,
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
    p^={active=!p.active,first=-1,second=-1}
}

paired_workshop_select :: proc(g:^Game,p:^Paired_Workshop,i:int) {
    if i<0 || i>=len(TRADE_RECIPES) || g.level<TRADE_RECIPES[i].level {return}
    if p.first==i {p.first=p.second;p.second=-1}
    else if p.second==i {p.second=-1}
    else if p.first<0 {p.first=i}
    else {p.second=i}
    p.focus=i
    p.armed=false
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

paired_workshop_step :: proc(g:^Game,p:^Paired_Workshop,r:rl.Rectangle,click:bool,pointer:rl.Vector2,accept:bool) {
    step:=int(ui_down())-int(ui_up())
    if ui_right() {p.confirm_focus=true;return}
    if ui_left() {p.confirm_focus=false;p.armed=false;return}
    if step!=0 {
        p.focus=(p.focus+len(TRADE_RECIPES)+step)%len(TRADE_RECIPES)
        p.confirm_focus=false
        p.armed=false
        return
    }
    if click {
        for i in 0..<len(TRADE_RECIPES) {
            if rl.CheckCollisionPointRec(pointer,paired_workshop_row(r,i)) {
                p.confirm_focus=false
                paired_workshop_select(g,p,i)
                return
            }
        }
        if rl.CheckCollisionPointRec(pointer,paired_workshop_button(r)) {
            p.confirm_focus=true
            paired_workshop_accept(g,p)
        }
    } else if accept {
        if p.confirm_focus {paired_workshop_accept(g,p)} else {paired_workshop_select(g,p,p.focus)}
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

paired_workshop_draw :: proc(g:^Game,p:^Paired_Workshop,r:rl.Rectangle,use_pad:bool) {
    key:="L3" if use_pad else "R"
    b:=paired_workshop_chip(r)
    rl.DrawRectangleRounded(b,0.26,8,BAG_DEEP)
    en,vi:="Pair recipes","Ghép hai mẻ"
    if p.active {en,vi="Single recipes","Mẻ thường"}
    field_draft_text(g.vi_ui,fmt.tprintf("%s / %s",en,key),fmt.tprintf("%s / %s",vi,key),
        b.x+10,b.y+10,b.width-20,15,BAG_CREAM)
    if !p.active {return}
    rl.DrawRectangleRounded({r.x+19,r.y+61,r.width-38,r.height-78},0.07,9,BAG_CREAM)
    field_draft_text(g.vi_ui,"Choose one of each recipe. All ingredients come from your bag.",
        "Chọn mỗi món một mẻ. Chỉ dùng nguyên liệu trong túi.",
        r.x+25,r.y+67,r.width-50,15,BAG_INK)
    for recipe,i in TRADE_RECIPES {
        row:=paired_workshop_row(r,i)
        selected:=p.first==i || p.second==i
        fill:=rl.Color{212,226,181,255} if selected else BAG_SOFT
        if i==p.focus && !p.confirm_focus {
            rl.DrawRectangleRounded({row.x-2,row.y-2,row.width+4,row.height+4},0.22,6,BAG_DEEP)
        }
        rl.DrawRectangleRounded(row,0.22,6,fill)
        if !item_icon_draw(recipe.output,row.x+9,row.y+7) {
            _=art_artisan_icon(recipe.output,row.x+17,row.y+15,BAG_INK)
        }
        field_draft_text(g.vi_ui,string(item_name(recipe.output)),chest_vi_item(recipe.output),
            row.x+42,row.y+9,342,17,BAG_INK)
        en,vi:="Choose","Chọn"
        if selected {en,vi="Selected","Đã chọn"}
        if g.level<recipe.level {
            en,vi=fmt.tprintf("Farm level %d",recipe.level),fmt.tprintf("Cấp trại %d",recipe.level)
        }
        field_draft_text(g.vi_ui,en,vi,row.x+row.width-162,row.y+9,146,14,BAG_INK)
    }
    q:=paired_workshop_quote(g,p.first,p.second)
    en,vi=paired_ingredients_copy(q,false),paired_ingredients_copy(q,true)
    field_draft_text(g.vi_ui,en,vi,r.x+25,r.y+332,r.width-50,15,BAG_INK)
    en,vi=paired_status_copy(q,false),paired_status_copy(q,true)
    field_draft_text(g.vi_ui,en,vi,r.x+25,r.y+365,r.width-50,15,BAG_INK)
    btn:=paired_workshop_button(r)
    if p.confirm_focus {rl.DrawRectangleRounded({btn.x-2,btn.y-2,btn.width+4,btn.height+4},0.25,8,TRADE_AMBER)}
    rl.DrawRectangleRounded(btn,0.25,8,BAG_DEEP)
    en,vi="Review both","Xem lại hai mẻ"
    if p.armed {en,vi="Confirm both","Xác nhận cả hai"}
    field_draft_text(g.vi_ui,en,vi,btn.x+12,btn.y+11,btn.width-24,16,BAG_CREAM)
    field_draft_text(g.vi_ui,"Up/Down: browse | Enter/A: select | Right: review button | Esc/B: close",
        "Lên/xuống: xem | Enter/A: chọn | Phải: nút xem lại | Esc/B: đóng",
        r.x+25,r.y+r.height-40,r.width-50,14,BAG_INK)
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
}
