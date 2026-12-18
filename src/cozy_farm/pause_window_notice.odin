package cozy_farm_runtime

import "core:testing"
import "core:fmt"
import rl "vendor:raylib"

PAUSE_WINDOW_NOTICE_SECONDS :: f32(3.8)

pause_window_record_outcome :: proc(s:^Session,allowed:bool) {
    s.pause_window_notice=PAUSE_WINDOW_NOTICE_SECONDS if !allowed && s.game.panel==.Pause &&
        !s.studio.active else 0
}

pause_window_notice_step :: proc(s:^Session,dt:f32) {
    if s.game.panel!=.Pause || s.studio.active {s.pause_window_notice=0;return}
    if dt>0 && dt<1e8 {s.pause_window_notice=max(0,s.pause_window_notice-dt)}
}

pause_window_notice_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    top:=r.y-34
    if top<4 {top=r.y+59}
    return {r.x+26,top,r.width-52,28}
}

pause_window_notice_draw :: proc(s:^Session,r:rl.Rectangle) {
    if s.pause_window_notice<=0 {return}
    box:=pause_window_notice_rect(r)
    paper,ink:=options_row_palette(true,s.game.high_contrast)
    art_round(box.x,box.y,box.width,box.height,0.34,paper)
    label:=borderless_refused_copy(s.game.vi_ui)
    if s.game.vi_ui {
        size:=map_vi_size(label,i32(box.width)-18,15)
        vi_draw(label,i32(box.x+(box.width-f32(vi_width(label,size)))*0.5),i32(box.y)+3,size,ink)
    } else {art_center(fmt.ctprintf("%s",label),box.x+box.width/2,box.y+7,14,ink)}
}

// root-odin-test: pause_window_refusal_spec_test
pause_window_refusal_spec_test :: proc(t:^testing.T) {
    s:=Session{game=new_game(),photo_requested=true,commit_ui={notices_open=true,
        receipt_visible=true,receipt=.Save_Demo}}
    s.game.panel=.Pause
    pause_window_record_outcome(&s,false)
    pause_window_notice_step(&s,1)
    testing.expect(t,s.pause_window_notice>0 && s.game.panel==.Pause &&
        s.commit_ui.notices_open && s.commit_ui.receipt_visible && s.commit_ui.receipt==.Save_Demo &&
        s.photo_requested,"a refusal has its own read-only timer and cannot replace save or capture state")
    mini:=rl.Rectangle{170,40,620,519}
    box:=pause_window_notice_rect(mini)
    testing.expect(t,box.y>=0 && box.y+box.height<mini.y &&
        vi_supported(borderless_refused_copy(true)) &&
        vi_width(borderless_refused_copy(true),map_vi_size(borderless_refused_copy(true),i32(box.width)-18,15))<=
            i32(box.width)-18,"compact notice stays outside Pause controls and fits accented text")
    pause_window_notice_step(&s,10)
    testing.expect(t,s.pause_window_notice==0)
    pause_window_record_outcome(&s,false)
    pause_window_record_outcome(&s,true)
    testing.expect(t,s.pause_window_notice==0,"successful F11 removes the preceding refusal")
    s.studio.active=true
    pause_window_record_outcome(&s,false)
    testing.expect(t,s.pause_window_notice==0,"Studio retains its independent F11 feedback")
    s.studio.active=false
    s.game.panel=.None
    pause_window_record_outcome(&s,false)
    testing.expect(t,s.pause_window_notice==0,"world retains the normal HUD notification")
}
