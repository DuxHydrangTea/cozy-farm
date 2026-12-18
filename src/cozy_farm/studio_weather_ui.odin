package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

studio_weather_cycle :: proc(s:^Session,delta:int) {
    if !s.studio.active {return}
    next:=(clamp(int(s.studio.sky),0,4)+clamp(delta,-1,1)+5)%5
    s.studio.sky=Studio_Weather(next)
}

test_studio_weather_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.day=3;g.clock=211
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.O)
    test_require(s.studio.active && s.studio.sky==.Live &&
        studio_weather_resolve(g.day,s.studio.sky)==weather(g.day),"Studio starts with true calendar weather")
    qa_press_key(&s,.Y)
    test_require(s.studio.sky==.Clear,"Y cycles first to clear preview")
    qa_press_key(&s,.Y)
    test_require(s.studio.sky==.Cloudy,"Y cycles next to cloudy preview")
    qa_press_key(&s,.Y)
    test_require(s.studio.sky==.Rain && s.game.day==g.day && s.game.clock==g.clock &&
        s.game.inv==g.inv && s.game.plots==g.plots,"rain preview leaves simulation and calendar unchanged")
    qa_press_key(&s,.Y)
    qa_press_key(&s,.H)
    test_require(s.studio.sky==.Flurries && !s.studio.overlay,"clean preview can show flurries without overlay")
    qa_press_key(&s,.ESCAPE)
    test_require(!s.studio.active && weather(s.game.day)==weather(g.day) &&
        profile_entry_status(PLAYER_PHOTO_DIRECTORY,true)==.Missing &&
        profile_entry_status(SAVE_FILE,false)==.Missing,"leaving preview creates no screenshot or progress")
    fmt.println("QA_TEST_PASS")
}

capture_studio_weather :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.day=17;g.clock=252
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3.7}
    studio_begin(&s)
    s.studio.overlay=false;s.studio.sky=.Clear
    qa_render_panel(&s,"qa-studio-sky-clear.png")
    s.studio.sky=.Rain
    qa_render_panel(&s,"qa-studio-sky-rain.png")
    s.studio.sky=.Flurries;s.studio.overlay=true
    qa_render_panel(&s,"qa-studio-sky-flurries.png")
}
