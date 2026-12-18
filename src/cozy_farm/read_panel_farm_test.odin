package cozy_farm_runtime

import rl "vendor:raylib"

test_read_panel_farm :: proc() {
    calendar:=rl.Rectangle{51,59,858,482}
    cal_pin:=panel_pin_rect(calendar,panel_pin_reserve_close(.Calendar))
    cal_back:=read_panel_close_rect(calendar)
    test_require(panel_pin_reserve_close(.Calendar) && cal_pin.x+cal_pin.width+10<=cal_back.x &&
        cal_pin.y==cal_back.y && cal_pin.height==cal_back.height,
        "read-panel/farm/Calendar map pin clears mouse close by at least 10 px")

    care:=rl.Rectangle{66,54,828,492}
    care_pin:=panel_pin_rect(care,panel_pin_reserve_close(.Animal_Care))
    care_back:=read_panel_close_rect(care)
    test_require(panel_pin_reserve_close(.Animal_Care) && care_pin.x+care_pin.width+10<=care_back.x &&
        care_pin.y==care_back.y && care_pin.height==care_back.height,
        "read-panel/farm/Animal Care map pin clears mouse close by at least 10 px")

    orders:=rl.Rectangle{85,80,790,440}
    order_pin:=panel_pin_rect(orders,panel_pin_reserve_close(.Orders))
    test_require(!panel_pin_reserve_close(.Orders) && order_pin.x==orders.x+orders.width-175 &&
        order_pin.y==orders.y+20 && order_pin.width==149 && order_pin.height==32,
        "read-panel/farm/Orders retains its original pin hit bounds")

    pantry:=rl.Rectangle{61,62,838,475}
    pantry_pin:=panel_pin_rect(pantry,panel_pin_reserve_close(.Pantry))
    test_require(!panel_pin_reserve_close(.Pantry) && pantry_pin.x==pantry.x+pantry.width-175 &&
        pantry_pin.y==pantry.y+20 && pantry_pin.width==149 && pantry_pin.height==32,
        "read-panel/farm/Pantry retains its original pin hit bounds")
}

read_panel_farm_center :: proc(r:rl.Rectangle)->rl.Vector2 {
    return {r.x+r.width*0.5,r.y+r.height*0.5}
}

// Invoked only by the native replay after the runner initializes raylib.
// The synthetic farm and its pin changes never write to the caller's Session.
test_read_panel_farm_ui :: proc(s:^Session) {
    g:=new_game()
    g.demo_mode=true
    g.day=2
    g.level=2
    g.clock=DUSK+25
    g.plots[0]={.Wheat,0.45,false}
    g.plots[1]={.Wheat,1,false}
    probe:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=s.elapsed}

    probe.game.panel=.Calendar
    cal:=panel_pin_current_rect(&probe)
    qa_click_screen(&probe,read_panel_farm_center(panel_pin_rect(cal,true)))
    cal_pinned:=probe.game.panel==.Calendar && probe.game.guide.pin==.Field &&
        probe.game.guide.roadmap_pin.plot==1
    qa_click_screen(&probe,read_panel_farm_center(read_panel_close_rect(cal)))
    test_require(cal_pinned && probe.game.panel==.None && probe.game.guide.pin==.Field &&
        probe.game.guide.roadmap_pin.plot==1 && probe.game.plots==g.plots && probe.game.inv==g.inv,
        "read-panel/farm/Calendar pointer pins the real field then closes without altering it")

    probe.game.panel=.Animal_Care
    probe.care_index=1
    care:=panel_pin_current_rect(&probe)
    qa_click_screen(&probe,read_panel_farm_center(panel_pin_rect(care,true)))
    care_pinned:=probe.game.panel==.Animal_Care && probe.game.guide.pin==.Pens &&
        probe.game.guide.roadmap_pin.beast==.Duck && probe.care_index==1
    qa_click_screen(&probe,read_panel_farm_center(read_panel_close_rect(care)))
    test_require(care_pinned && probe.game.panel==.None && probe.game.guide.pin==.Pens &&
        probe.game.guide.roadmap_pin.beast==.Duck && probe.game.animals==g.animals && probe.game.inv==g.inv,
        "read-panel/farm/Animal Care pointer pins the selected enclosure then closes without feeding")
}

