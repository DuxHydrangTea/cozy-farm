package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

test_locale_start :: proc() {
    test_locale_practice()
    test_locale_orders()
    test_locale_festival()
    test_locale_save_health()
    test_locale_profile_picker()
    fmt.println("QA_TEST_PASS")
}

capture_locale_start :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.vi_ui=true
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3,practice_enabled=true}
    s.game.panel=.Practice
    qa_render_panel(&s,"qa-vi-lesson.png")
    s.practice_enabled=false
    s.game.area=.Town;s.game.player=STALL_POS[3]+{0,54};s.game.day=2;s.game.clock=206
    s.game.inv[.Wheat]=8
    s.camera=fit_camera(s.game.player,s.game.player,1)
    s.game.panel=.Orders;s.order_armed=true
    qa_render_panel(&s,"qa-vi-order.png")
    s.game.day=7;s.game.clock=240;s.game.panel=.Festival
    qa_render_panel(&s,"qa-vi-festival.png")
    s.game.demo_mode=false;s.game.panel=.Save_Health
    s.save_health_checked=true;s.save_health={primary=.Valid_V5,backup=.Valid_V4,comparable=true,conflict=true}
    qa_render_panel(&s,"qa-vi-health.png")
    p:=Profile_Picker{vi_ui=true,catalog=Profile_Catalog{count=1,status=.OK}}
    p.catalog.lengths[0]=6
    for ch,i in "garden" {p.catalog.slugs[0][i]=u8(ch)}
    p.row=1
    for _ in 0..<8 {profile_picker_draw(&p)}
    qa_write_png("qa-vi-picker.png")
}
