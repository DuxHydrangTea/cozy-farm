package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

test_locale_secondary :: proc() {
    test_locale_care()
    test_locale_chest()
    test_locale_controls()
    test_locale_save_review()
    test_locale_outlook()
    fmt.println("QA_TEST_PASS")
}

capture_locale_secondary :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.vi_ui=true;g.level=3;g.day=15;g.clock=433
    g.player=FARM_CHEST_POS+{0,48};g.inv[.Wheat]=8;g.stash[.Wheat]=31;g.stash[.Berry_Tart]=4
    g.animals[0]={.Chicken,0,1};g.animals[1]={.Duck,54,0.3}
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3.1}
    s.game.panel=.Chest;s.chest_deposit=true;s.chest_qty=1
    qa_render_panel(&s,"qa-vi-chest.png")
    s.game.panel=.Animal_Care;s.care_index=1
    qa_render_panel(&s,"qa-vi-care.png")
    s.game.panel=.Controls;s.control_index=3
    qa_render_panel(&s,"qa-vi-controls.png")
    s.game.panel=.Save_Health;s.save_review_open=true;s.save_health_checked=true
    s.game.demo_mode=false
    s.save_health={primary=.Valid_V5,backup=.Valid_V4,comparable=true,conflict=true,
        primary_detail={valid=true,day=14,level=2,coins=203,planted=9,animals=3,bag_total=22,chest_total=31,claim_day=14},
        backup_detail={valid=true,day=12,level=2,coins=171,planted=7,animals=2,bag_total=19,chest_total=0,claim_day=11}}
    qa_render_panel(&s,"qa-vi-save-compare.png")
    s.game.demo_mode=true
    s.game.area=.Town;s.game.player=STALL_POS[3]+{0,52}
    s.camera=fit_camera(s.game.player,s.game.player,1)
    s.game.panel=.Market_Outlook;s.outlook_item=.Pumpkin
    qa_render_panel(&s,"qa-vi-outlook.png")
}
