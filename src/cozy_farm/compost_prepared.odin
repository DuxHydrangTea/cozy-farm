package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

compost_prepared_yield :: proc(item:Item)->int {
    #partial switch item {
    case .Bread,.Cheese,.Berry_Tart: return 2
    case .Wool_Cake,.Sunflower_Crunch,.Moon_Preserve: return 3
    }
    return 0
}

compost_prepared_status :: proc(g:^Game,item:Item)->Compost_Status {
    count:=compost_prepared_yield(item)
    if g==nil || count==0 || g.panel!=.Compost || !near_compost(g) {return .Invalid_Blend}
    if !has(g,item,1) {return .Insufficient_Stock}
    if g.inv[.Fertilizer]<0 || g.inv[.Fertilizer]>INV_LIMIT-count {return .Destination_Full}
    return .OK
}

compost_prepared_make :: proc(g:^Game,item:Item)->bool {
    status:=compost_prepared_status(g,item)
    if status!=.OK {return false}
    next:=g.inv
    next[item]-=1
    next[.Fertilizer]+=compost_prepared_yield(item)
    g.inv=next
    tell(g,"Prepared dish turned into fertilizer.")
    return true
}

compost_prepared_chip :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+r.width-237,r.y+20,213,32}}
compost_prepared_row :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {return {r.x+24,r.y+95+33*f32(i),r.width-48,28}}
compost_prepared_button :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+r.width-222,r.y+302,198,31}}

compost_prepared_step :: proc(s:^Session,click:bool,p:rl.Vector2,r:rl.Rectangle) {
    n:=len(TRADE_RECIPES)
    i:=clamp(s.compost_dish,0,n-1)
    step:=int(ui_down() || ui_right())-int(ui_up() || ui_left())
    if step!=0 {
        s.compost_dish=(i+n+step)%n
        return
    }
    if click {
        for slot in 0..<n {
            if rl.CheckCollisionPointRec(p,compost_prepared_row(r,slot)) {s.compost_dish=slot;return}
        }
        if !rl.CheckCollisionPointRec(p,compost_prepared_button(r)) {return}
    } else if !ui_accept() {return}
    _=compost_prepared_make(&s.game,TRADE_RECIPES[i].output)
}

compost_prepared_draw_toggle :: proc(s:^Session,r:rl.Rectangle) {
    b:=compost_prepared_chip(r)
    rl.DrawRectangleRounded(b,0.28,8,BAG_DEEP)
    pad:=pad_hint_ready()
    key:="L3" if pad else "R"
    en,vi:="Kitchen scraps","Đồ ăn dư"
    if s.compost_leftovers {en,vi="Crop compost","Ủ nông sản"}
    field_draft_text(s.game.vi_ui,fmt.tprintf("%s / %s",en,key),fmt.tprintf("%s / %s",vi,key),
        b.x+11,b.y+10,b.width-22,16,BAG_CREAM)
}

compost_prepared_draw :: proc(s:^Session,r:rl.Rectangle) {
    g:=&s.game
    vi:=g.vi_ui
    selected:=clamp(s.compost_dish,0,len(TRADE_RECIPES)-1)
    field_draft_text(vi,"Choose a finished dish to recycle. This gives no coins.",
        "Chọn món chế biến dư để ủ. Không nhận xu.",r.x+24,r.y+65,r.width-48,16,BAG_INK)
    for recipe,i in TRADE_RECIPES {
        item:=recipe.output
        b:=compost_prepared_row(r,i)
        pick:=i==selected
        ink:=BAG_CREAM if pick else BAG_INK
        rl.DrawRectangleRounded(b,0.28,7,BAG_DEEP if pick else BAG_SOFT)
        _=art_artisan_icon(item,b.x+15,b.y+14,ink)
        field_draft_text(vi,string(item_name(item)),chest_vi_item(item),b.x+39,b.y+7,238,15,ink)
        field_draft_text(vi,fmt.tprintf("Bag: %d | 1 dish yields %d fertilizer",g.inv[item],compost_prepared_yield(item)),
            fmt.tprintf("Túi: %d | 1 món cho %d phân bón",g.inv[item],compost_prepared_yield(item)),
            b.x+287,b.y+7,b.width-300,14,ink)
    }
    item:=TRADE_RECIPES[selected].output
    status:=compost_prepared_status(g,item)
    b:=compost_prepared_button(r)
    en,local:="Make","Ủ phân"
    if status==.Insufficient_Stock {en,local="No dish in bag","Không có món trong túi"}
    if status==.Destination_Full {en,local="No room in bag","Túi không còn chỗ"}
    rl.DrawRectangleRounded(b,0.28,8,BAG_DEEP if status==.OK else BAG_SOFT)
    field_draft_text(vi,en,local,b.x+11,b.y+10,b.width-22,16,BAG_CREAM if status==.OK else BAG_INK)
    field_draft_text(vi,fmt.tprintf("Fertilizer in bag: %d",g.inv[.Fertilizer]),
        fmt.tprintf("Phân bón trong túi: %d",g.inv[.Fertilizer]),r.x+24,r.y+312,460,16,BAG_INK)
    field_draft_text(vi,"Arrows/D-pad: select | Enter/A/click Make: recycle 1 | Esc/B: close",
        "Mũi tên/D-pad: chọn | Enter/A/bấm Ủ: dùng 1 món | Esc/B: đóng",r.x+24,r.y+371,r.width-48,14,BAG_INK)
}

test_compost_prepared :: proc() {
    g:=new_game();g.panel=.Compost;g.player=PROCESS_POS
    sustainable:=true
    for day in 1..=(DAYS_PER_SEASON*4) {
        for recipe in TRADE_RECIPES {
            item:=recipe.output
            sustainable=sustainable && compost_prepared_yield(item)*market_quote(.Fertilizer,day)<market_quote(item,day)
        }
    }
    test_require(sustainable && compost_prepared_yield(.Bread)==2 && compost_prepared_yield(.Moon_Preserve)==3 &&
        compost_prepared_yield(.Wheat)==0,"prepared compost has distinct yields with no sell-back gain across all seasons")
    g.inv[.Bread]=0;g.stash[.Bread]=2
    before:=g
    test_require(!compost_prepared_make(&g,.Bread) && g==before,"prepared compost never borrows dishes from the chest")
    g.inv[.Moon_Preserve]=1;g.inv[.Fertilizer]=INV_LIMIT-2
    before=g
    test_require(!compost_prepared_make(&g,.Moon_Preserve) && g==before,"prepared compost refuses 3 fertilizer with only 2 slots free")
    g.inv[.Fertilizer]-=1
    test_require(compost_prepared_make(&g,.Moon_Preserve) && g.inv[.Moon_Preserve]==0 &&
        g.inv[.Fertilizer]==INV_LIMIT && g.stash==before.stash && g.coins==before.coins,
        "prepared compost consumes exactly one dish and produces fertilizer only")
    g.inv[.Wheat]=2;g.inv[.Berry]=2;g.inv[.Melon]=2;g.inv[.Pumpkin]=2;g.inv[.Fertilizer]=0
    test_require(compost_make(&g,.Field_Mulch) && compost_make(&g,.Orchard_Compost) && g.inv[.Fertilizer]==6,
        "prepared compost does not change either of the two classic crop recipes")
    g.player.x+=86
    before=g
    test_require(!compost_prepared_make(&g,.Bread) && g==before,"prepared compost cannot run away from the real workshop")
}

test_compost_prepared_ui :: proc() {
    g:=new_game();g.player=PROCESS_POS;g.inv[.Bread]=2;g.inv[.Cheese]=1
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.K)
    qa_press_key(&s,.R)
    qa_press_key(&s,.ENTER)
    test_require(s.compost_leftovers && s.game.inv[.Bread]==1 && s.game.inv[.Fertilizer]==2,
        "native compost enters optional scraps mode and recycles one dish")
    r:=compost_window()
    row:=compost_prepared_row(r,1)
    qa_click_screen(&s,{row.x+6,row.y+6})
    test_require(s.compost_dish==1 && s.game.inv[.Cheese]==1,"native compost mouse selection never consumes a dish")
    make:=compost_prepared_button(r)
    qa_click_screen(&s,{make.x+8,make.y+8})
    test_require(s.game.inv[.Cheese]==0 && s.game.inv[.Fertilizer]==4,"native compost Make clicks consume the selected dish only")
}
