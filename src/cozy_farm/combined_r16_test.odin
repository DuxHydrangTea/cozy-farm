package cozy_farm_runtime

import "core:fmt"
import "core:strings"
import rl "vendor:raylib"

R16_OWNER :: "cozy-generated-combined-v1"
R16_MARKER :: "qa-combined-fixture.marker"
R16_COUPLED :: "qa-coupled"
R16_REHOMED :: "qa-rehomed"
R16_TERMINAL :: "qa-terminal"
R16_F8_PREP :: "qa-f8-prep"
R16_REHOMED_PATH :: PROFILE_DIRECTORY+"/cozy-"+R16_REHOMED+".json"
R16_TERMINAL_PATH :: PROFILE_DIRECTORY+"/cozy-"+R16_TERMINAL+".json"
R16_F8_PRIMARY :: PROFILE_DIRECTORY+"/cozy-"+R16_F8_PREP+".json"
R16_F8_BACKUP :: R16_F8_PRIMARY+".bak"

r16_scope :: proc(reopen:bool) {
    playtest_scope()
    test_require(read_same_save_health(R16_MARKER,transmute([]byte)string(R16_OWNER)) &&
        profile_entry_status(SAVE_FILE,false)==.Missing,
        "combined/owned generated workspace; no Main profile")
    if !reopen {
        test_require(profile_entry_status(PROFILE_DIRECTORY,true)==.Missing,
            "combined/new fixture begins without a profiles directory")
    }
    opts,_,status:=load_settings(SETTINGS_FILE)
    test_require(status==.OK && opts.vietnamese_ui && opts.high_contrast,
        "combined/generated Vietnamese high-contrast preference only")
}

r16_fixture_write :: proc(g:^Game,backup:=false) {
    test_require(prepare_profile_save(g)==.OK,"combined/create only synthetic profile directory")
    path:=profile_save_path(g)
    dest:=fmt.tprintf("%s.bak",path) if backup else path
    test_require(save_game(g,dest)==.OK,"combined/write the precisely named fixture")
}

r16_open_named :: proc(o:Options,slug:string)->Session {
    options:=o
    options.profile_name=slug
    return launch_session(options)
}

r16_click :: proc(s:^Session,b:rl.Rectangle) {
    qa_click_screen(s,{b.x+b.width/2,b.y+b.height/2})
}
r16_resize :: proc(w,h:i32) {
    rl.SetWindowSize(w,h)
    for _ in 0..<16 {
        rl.PollInputEvents()
        if rl.GetScreenWidth()==w && rl.GetScreenHeight()==h {break}
    }
    test_require(rl.GetScreenWidth()==w && rl.GetScreenHeight()==h,
        "combined/actual native client size changed on isolated Windows desktop")
}
r16_resize_click :: proc(s:^Session,b:rl.Rectangle,w,h:i32)->rl.Vector2 {
    // Keep the coordinate from the old, actually painted window. For these
    // closely spaced sizes the old button center can land inside the new button.
    x,y:=i32(b.x+b.width/2),i32(b.y+b.height/2)
    draw_frame(s)
    r16_resize(w,h)
    rl.PlayAutomationEvent({type=QA_MOUSE_POS,params={x,y,0,0}})
    rl.PlayAutomationEvent({type=QA_MOUSE_DOWN,params={0,0,0,0}})
    step(s,0.017,true)
    draw_frame(s)
    rl.PlayAutomationEvent({type=QA_MOUSE_UP,params={0,0,0,0}})
    qa_tick(s,0.017)
    return {f32(x),f32(y)}
}

test_combined_r16 :: proc(o:Options,which:string) {
    reopen:=strings.has_suffix(which,"-reopen")
    r16_scope(reopen)
    if reopen {
        if which=="reload-reopen" {test_r16_reload_reopen(o)}
        else if which=="rehome-reopen" {test_r16_rehome_reopen(o)}
        else {test_require(false,"combined/unrecognized separate-process fixture")}
    } else {
        init_screen(o,true)
        defer rl.CloseWindow()
        pad_enabled=false
        switch which {
        case "reload": test_r16_reload(o)
        case "rehome": test_r16_rehome(o)
        case "chores": test_r16_chores()
        case "pouch": test_r16_pouch()
        case "fertilizer": test_r16_fertilizer()
        case "modal-f8": test_r16_modal_f8(o)
        case "terminal": test_r16_terminal(o)
        case: test_require(false,"combined/unrecognized fixture workflow")
        }
    }
    test_require(profile_entry_status(SAVE_FILE,false)==.Missing,
        "combined/no generated Main was opened or created")
    fmt.println("QA_TEST_PASS")
}
