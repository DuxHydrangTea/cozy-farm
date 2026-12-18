package cozy_farm_runtime

import "core:testing"
import rl "vendor:raylib"

pause_guide_open :: proc(s:^Session,vietnamese:bool) {
    if vietnamese {s.game.panel=.Guide_VI}
    else {quest_open_help(&s.game)}
    s.guide_pause_source=s.game.panel
}

pause_guide_active :: proc(s:^Session)->bool {
    p:=s.game.panel
    return p==s.guide_pause_source && (p==.Guide_VI ||
        (p==.Map && (s.game.guide.show_help || s.game.guide.show_roadmap)))
}

pause_guide_prune :: proc(s:^Session) {
    if !pause_guide_active(s) {s.guide_pause_source=.None}
}

pause_guide_return :: proc(s:^Session)->bool {
    origin:=s.guide_pause_source
    if origin!=.Map && origin!=.Guide_VI {return false}
    if s.game.panel!=.None && !pause_guide_active(s) {return false}
    if origin==.Map {quest_close_panel(&s.game)}
    s.guide_pause_source=.None
    s.game.panel=.Pause
    s.pause_index=int(Pause_Choice.Guide)
    return true
}

// root-odin-test: pause_guide_return_test
pause_guide_return_test :: proc(t:^testing.T) {
    s:=Session{game=new_game()}
    s.game.clock=135
    s.game.guide.pin=.Market
    before:=s.game
    s.game.panel=.Pause
    pause_action(&s,.Guide)
    testing.expect(t,s.game.panel==.Map && pause_guide_active(&s) && s.game.guide.show_help &&
        pause_guide_return(&s) && s.game.panel==.Pause && s.pause_index==int(Pause_Choice.Guide) &&
        s.game.clock==before.clock && s.game.guide.pin==before.guide.pin &&
        s.game.inv==before.inv && !s.game.guide.show_help,
        "English guide return preserves pause, current clock, pin, and inventory")
    s.game.vi_ui=true
    pause_action(&s,.Guide)
    hit,ok:=read_panel_dismiss_rect(.Guide_VI,false,960,600)
    point:=rl.Vector2{hit.x+hit.width/2,hit.y+hit.height/2}
    testing.expect(t,s.game.panel==.Guide_VI && ok &&
        read_panel_dismiss_at(&s,true,point,960,600) && s.game.panel==.Pause &&
        s.pause_index==int(Pause_Choice.Guide),
        "Vietnamese guide uses its visible X to return to Pause")
    pause_guide_open(&s,false)
    quest_open_map(&s.game)
    pause_guide_prune(&s)
    testing.expect(t,!pause_guide_return(&s) && s.game.panel==.Map && s.guide_pause_source==.None,
        "switching to the ordinary map intentionally drops the guide origin")
    quest_open_help(&s.game)
    testing.expect(t,!pause_guide_return(&s) && s.game.panel==.Map,
        "ordinary F1 guide has no pause origin")
    s.game.panel=.Guide_VI
    testing.expect(t,read_panel_dismiss_at(&s,true,point,960,600) && s.game.panel==.None,
        "ordinary world V still closes to the world")
}
