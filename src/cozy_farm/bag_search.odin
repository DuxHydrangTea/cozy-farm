package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

bag_search_rect :: proc()->rl.Rectangle {
    return {f32(rl.GetScreenWidth()-780)*0.5,f32(rl.GetScreenHeight()-480)*0.5,780,480}
}
bag_search_row :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {
    return {r.x+26,r.y+143+33*f32(i),728,29}
}
bag_search_choose_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+518,r.y+382,235,39}
}
bag_search_back_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+r.width-62,r.y+20,36,32}
}
bag_search_entry_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+26,r.y+88,728,37}
}
bag_search_clear_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+665,r.y+91,84,31}
}
bag_search_reset_query :: proc(s:^Session) {
    s.bag_query={}
    s.bag_search_index=0
}
bag_search_start :: proc(index,count:int)->int {
    return clamp(index-5,0,max(0,count-7))
}
bag_search_open :: proc(s:^Session) {
    if s.game.panel!=.Inventory {return}
    s.game.panel=.Bag_Search
    s.bag_query={}
    s.bag_search_index=0
}
bag_search_close :: proc(s:^Session) {
    if s.game.panel!=.Bag_Search {return}
    s.game.panel=.Inventory
    s.bag_query={}
    s.bag_search_index=0
}
bag_search_apply :: proc(s:^Session)->bool {
    if s.game.panel!=.Bag_Search {return false}
    list:=bag_search_list(&s.game,bag_search_value(&s.bag_query))
    if s.bag_search_index<0 || s.bag_search_index>=list.count {return false}
    s.bag_focus=list.items[s.bag_search_index]
    bag_search_close(s)
    return true
}
bag_search_update :: proc(s:^Session) {
    if pad_press(.LEFT_TRIGGER_1) {
        bag_search_reset_query(s)
        return
    }
    navigation:=false
    c:=rl.GetCharPressed()
    for c!=0 {
        if bag_search_push(&s.bag_query,i32(c)) {
            s.bag_search_index=0
            navigation=true
        }
        c=rl.GetCharPressed()
    }
    if rl.IsKeyPressed(.BACKSPACE) {
        if rl.IsKeyDown(.LEFT_CONTROL) || rl.IsKeyDown(.RIGHT_CONTROL) {
            bag_search_reset_query(s)
            return
        } else if bag_search_pop(&s.bag_query) {
            s.bag_search_index=0
            navigation=true
        }
    }
    list:=bag_search_list(&s.game,bag_search_value(&s.bag_query))
    s.bag_search_index=clamp(s.bag_search_index,0,max(0,list.count-1))
    wheel:=rl.GetMouseWheelMove()
    if ui_up() || wheel>0 {s.bag_search_index=max(0,s.bag_search_index-1);navigation=true}
    if ui_down() || wheel<0 {s.bag_search_index=min(max(0,list.count-1),s.bag_search_index+1);navigation=true}
    last:=max(0,list.count-1)
    if rl.IsKeyPressed(.HOME) {s.bag_search_index=0;navigation=true}
    if rl.IsKeyPressed(.END) {s.bag_search_index=last;navigation=true}
    if rl.IsKeyPressed(.PAGE_UP) {s.bag_search_index=max(0,s.bag_search_index-7);navigation=true}
    if rl.IsKeyPressed(.PAGE_DOWN) {s.bag_search_index=min(last,s.bag_search_index+7);navigation=true}
    if frame_mouse_pressed(.LEFT) {
        r:=bag_search_rect();p:=rl.GetMousePosition()
        if rl.CheckCollisionPointRec(p,bag_search_back_rect(r)) {bag_search_close(s);return}
        if rl.CheckCollisionPointRec(p,bag_search_clear_rect(r)) {bag_search_reset_query(s);return}
        if navigation {return}
        from:=bag_search_start(s.bag_search_index,list.count)
        for i in 0..<min(7,list.count-from) {
            if rl.CheckCollisionPointRec(p,bag_search_row(r,i)) {s.bag_search_index=from+i;return}
        }
        if rl.CheckCollisionPointRec(p,bag_search_choose_rect(r)) {_=bag_search_apply(s);return}
    }
    if !navigation && ui_accept() {_=bag_search_apply(s)}
}

bag_search_chip :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+361,r.y+21,176,31}
}

test_bag_search_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.inv[.Egg]=3;g.stash[.Snow_Turnip]=15
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.I)
    qa_press_key(&s,.F)
    test_require(s.game.panel==.Bag_Search && bag_search_list(&s.game,"").count==2,
        "F opens Finder in Bag and excludes chest-only stock")
    for ch in "lua mi" {_=bag_search_push(&s.bag_query,i32(ch))}
    test_require(bag_search_list(&s.game,bag_search_value(&s.bag_query)).count==1,
        "Vietnamese unaccented input matches exact wheat seed from stock")
    qa_press_key(&s,.ENTER)
    test_require(s.game.panel==.Inventory && s.bag_focus==.Wheat_Seed && s.game.slot==g.slot &&
        s.game.tool_pin==g.tool_pin,"Enter highlights item in Bag without equipping")
    qa_press_key(&s,.F)
    for ch in "missing" {_=bag_search_push(&s.bag_query,i32(ch))}
    qa_press_key(&s,.ENTER)
    test_require(s.game.panel==.Bag_Search && s.bag_focus==.Wheat_Seed,"no result cannot replace Bag focus")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.Inventory && s.game.inv==g.inv && s.game.stash==g.stash,"cancel returns exact Bag and chest stock")
    chip:=bag_search_chip(bag_rect())
    qa_click_screen(&s,{chip.x+chip.width/2,chip.y+chip.height/2})
    pointer_opened:=s.game.panel==.Bag_Search
    for ch in "missing" {_=bag_search_push(&s.bag_query,i32(ch))}
    no_match:=bag_search_list(&s.game,bag_search_value(&s.bag_query)).count==0
    back:=bag_search_back_rect(bag_search_rect())
    qa_click_screen(&s,{back.x+back.width/2,back.y+back.height/2})
    test_require(pointer_opened && no_match && s.game.panel==.Inventory && s.bag_query.count==0 &&
        s.bag_focus==.Wheat_Seed && s.game.slot==g.slot && s.game.tool_pin==g.tool_pin &&
        s.game.inv==g.inv && s.game.stash==g.stash,
        "Bag Finder pointer opens and cancels empty results without changing Bag focus or equipment")
    for item in Item {if item!=.None {s.game.inv[item]=1}}
    original:=s.game
    bag_search_open(&s)
    last:=bag_search_list(&s.game,"").count-1
    qa_press_key(&s,.END);at_end:=s.bag_search_index==last
    qa_press_key(&s,.PAGE_UP);back_seven:=s.bag_search_index==last-7
    qa_press_key(&s,.HOME);at_home:=s.bag_search_index==0
    qa_press_key(&s,.PAGE_DOWN)
    test_require(at_end && back_seven && at_home && s.bag_search_index==7,
        "Bag Finder jumps to first, last and adjacent result pages")
    s.bag_query=bag_search_normalize("a query")
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.LEFT_CONTROL),0,0,0}})
    qa_press_key(&s,.BACKSPACE)
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.LEFT_CONTROL),0,0,0}})
    cleared:=s.bag_query.count==0
    s.bag_query=bag_search_normalize("another query")
    clear:=bag_search_clear_rect(bag_search_rect())
    qa_click_screen(&s,{clear.x+clear.width/2,clear.y+clear.height/2})
    test_require(cleared && s.bag_query.count==0 && s.bag_search_index==0 &&
        s.game.panel==.Bag_Search && s.game.inv==original.inv && s.game.stash==original.stash &&
        s.game.slot==original.slot && s.game.tool_pin==original.tool_pin,
        "Ctrl+Backspace and pointer clear keep the Finder open and leave equipment untouched")
    test_require(profile_entry_status(SAVE_FILE,false)==.Missing,"search never creates progress")
    fmt.println("QA_TEST_PASS")
}
capture_bag_search :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.inv[.Wheat]=7;g.inv[.Egg]=3;g.inv[.Moon_Plum]=3;g.stash[.Pumpkin]=9
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3.2}
    s.game.panel=.Inventory;bag_search_open(&s)
    qa_render_panel(&s,"qa-bag-search-results.png")
    for ch in "moon" {_=bag_search_push(&s.bag_query,i32(ch))}
    _=bag_search_apply(&s)
    qa_render_panel(&s,"qa-bag-search-highlighted.png")
    bag_search_open(&s)
    for ch in "no match" {_=bag_search_push(&s.bag_query,i32(ch))}
    qa_render_panel(&s,"qa-bag-search-empty.png")
}
