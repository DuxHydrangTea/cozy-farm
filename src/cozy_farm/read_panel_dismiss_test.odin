package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

test_read_panel_dismiss_core :: proc() {
    entries:=[6]Panel{.Controls,.Calendar,.Animal_Care,.Guide_VI,.Market_Outlook,.Save_Health}
    safe:=true
    for view in entries {
        outer,ok:=read_panel_bounds(view,false,960,600)
        hit,fit:=read_panel_dismiss_rect(view,false,960,600)
        safe=safe && ok && fit && hit.x+hit.width<=outer.x+outer.width &&
            hit.y+hit.height<=outer.y+outer.height && hit.width==34 && hit.height==32
    }
    test_require(safe,"read-only modal X has an in-panel 34 by 32 hit at the minimum viewport")
    unsupported:=[7]Panel{.None,.Market,.Chest,.Bag_Search,.Ledger_Summary,.Inventory,.Pause}
    skip:=true
    for view in unsupported {
        _,fit:=read_panel_dismiss_rect(view,false,960,600)
        skip=skip && !fit
    }
    test_require(skip,"common read-only X does not intercept the world or established interactive panels")
    outer,_:=read_panel_bounds(.Controls,false,960,600)
    hit:=read_panel_close_rect(outer)
    s:=Session{game=new_game(),control_index=2}
    s.game.panel=.Controls
    at:=rl.Vector2{hit.x+17,hit.y+16}
    before:=s.game
    test_require(!read_panel_dismiss_at(&s,false,at,960,600) && s.game==before &&
        !read_panel_dismiss_at(&s,true,{at.x-100,at.y},960,600) && s.game==before,
        "unpressed or outside reference X leaves the reference and game unchanged")
    test_require(read_panel_dismiss_at(&s,true,at,960,600) && s.game.panel==.None &&
        s.control_index==2 && s.game.inv==before.inv && s.game.coins==before.coins && s.game.clock==before.clock,
        "reference X restores the world without changing remembered category, inventory, coins or time")
}

read_panel_qa_click :: proc(s:^Session) {
    hit,ok:=read_panel_dismiss_rect(s.game.panel,s.save_review_open,rl.GetScreenWidth(),rl.GetScreenHeight())
    if !ok {panic("read-panel QA fixture has no visible close button")}
    qa_click_screen(s,{hit.x+hit.width*0.5,hit.y+hit.height*0.5})
}

test_read_panel_dismiss_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.clock=175
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.F)
    r:=controls_rect()
    qa_click_screen(&s,{r.x+80,r.y+62})
    test_require(s.game.panel==.Controls,"click in reference body does not dismiss or act in the world")
    read_panel_qa_click(&s)
    test_require(s.game.panel==.None && s.game.inv==g.inv && s.game.plots==g.plots,
        "native click on Controls X returns to farm without planting or changing the bag")
    qa_press_key(&s,.V)
    r=vi_guide_scale_rect(vi_guide_rect())
    qa_click_screen(&s,{r.x+30,r.y+12})
    test_require(s.game.panel==.Guide_VI && s.vi_large,"moved guide size toggle remains independently clickable")
    read_panel_qa_click(&s)
    test_require(s.game.panel==.None && s.vi_large,"native guide X closes Guide but retains large text for reopening")
    s.game.panel=.Market
    qa_press_key(&s,.TAB)
    read_panel_qa_click(&s)
    test_require(s.game.panel==.Market && s.game.coins==g.coins && s.game.inv==g.inv,
        "native Market Outlook X returns specifically to Market without buying or selling")
    s.game.panel=.Save_Health;s.save_review_open=false
    read_panel_qa_click(&s)
    test_require(s.game.panel==.None && !s.save_review_open,"native Save Health X closes the short read-only panel")
    s.game.panel=.Save_Health;s.save_review_open=true
    read_panel_qa_click(&s)
    test_require(s.game.panel==.None && !s.save_review_open,"native Save Health X closes comparison and returns to the farm")
    test_read_panel_farm_ui(&s)
    test_require(profile_entry_status(SAVE_FILE,false)==.Missing,"all read-only mouse exits created no progress in the isolated directory")
    fmt.println("QA_TEST_PASS")
}

capture_read_panel_dismiss :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.clock=175
    s:=Session{game=g,elapsed=2.25,camera=fit_camera(g.player,g.player,1)}
    s.game.panel=.Controls
    qa_render_panel(&s,"qa-read-close-controls.png")
    s.game.panel=.Calendar;s.game.vi_ui=true
    qa_render_panel(&s,"qa-read-close-calendar.png")
    s.game.panel=.Guide_VI;s.game.high_contrast=true;s.vi_large=true
    qa_render_panel(&s,"qa-read-close-guide.png")
    s.game.panel=.Market_Outlook;s.outlook_item=.Wheat
    qa_render_panel(&s,"qa-read-close-market.png")
    s.game.panel=.Save_Health;s.save_review_open=true
    qa_render_panel(&s,"qa-read-close-save.png")
}
