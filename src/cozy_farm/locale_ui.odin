package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

locale_ui_text :: proc(vi:bool, english:cstring, vietnamese:string,x,y,size:i32,color:rl.Color) {
    if vi {vi_draw(vietnamese,x,y,size,color)}
    else {rl.DrawText(english,x,y,size,color)}
}

locale_preferences_status :: proc(s:^Session)->string {
    if s.game.demo_mode {return "Chơi thử: chỉ áp dụng lần này, không đọc hay ghi tùy chọn."}
    switch s.settings_state {
    case .Busy: return "Một cửa sổ Cozy Farm khác đang ghi. Hãy lưu tùy chọn lại."
    case .OK,.Missing:
        if options_match_saved(s) {return "Tùy chọn khớp với bản đã lưu trên máy."}
        if options_changed(s) {return "Đang dùng thay đổi mới; chưa lưu cho lần sau."}
        return "Có hiệu lực ngay. Chọn Lưu tùy chọn để giữ cho lần sau."
    case .Invalid,.Protected,.Unsupported_Version,.IO_Error:
        _,vi:=options_file_status_copy(s.settings_state)
        return vi
    }
    return ""
}

test_localized_ui :: proc(o:Options) {
    test_require(qa_cli_fixture_owned(QA_LOCALIZED_UI_MARKER,QA_LOCALIZED_UI_OWNER) &&
        profile_entry_status(SETTINGS_FILE,false)==.Missing &&
        profile_entry_status(SAVE_FILE,false)==.Missing &&
        profile_entry_status(SAVE_FILE+".bak",false)==.Missing &&
        profile_entry_status(PROFILE_DIRECTORY,true)==.Missing,
        "localized UI replay requires its synthetic marker and unused farm and options paths")
    save_write_fixture_scope()
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game()
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    load_session_options(&s,false)
    test_require(!s.game.vi_ui,"English remains the default with no options")
    qa_press_key(&s,.F4)
    for _ in 0..<4 {qa_press_key(&s,.DOWN)}
    test_require(s.options_index==4,"language is distinct from the save row")
    qa_press_key(&s,.ENTER)
    test_require(s.game.vi_ui && !s.settings_saved,"Vietnamese preview applies immediately without saving")
    test_require(profile_entry_status(SETTINGS_FILE,false)==.Missing,"preview creates no settings file")
    qa_press_key(&s,.DOWN)
    qa_press_key(&s,.ENTER)
    test_require(s.settings_saved && profile_entry_status(SETTINGS_FILE,false)==.OK,"explicit Save Options writes independent preferences")
    fresh:=Session{game=new_game()}
    load_session_options(&fresh,false)
    test_require(fresh.game.vi_ui && profile_entry_status(SAVE_FILE,false)==.Missing,"fresh session loads language without writing farm progress")
    qa_press_key(&s,.UP)
    qa_press_key(&s,.ENTER)
    test_require(!s.game.vi_ui && !s.settings_saved,"switching back previews English without rewriting")
    load_session_options(&fresh,false)
    stamp:=s.settings_token
    prev:=s.game.inv
    qa_press_key(&s,.END);qa_press_key(&s,.ENTER)
    restored:=s.game.vi_ui && s.settings_token==stamp && options_match_saved(&s) && s.game.inv==prev
    hit:=read_panel_close_rect(preferences_rect())
    qa_click_screen(&s,{hit.x+hit.width*0.5,hit.y+hit.height*0.5})
    test_require(fresh.game.vi_ui && restored && s.game.panel==.None,
        "saved Vietnamese preference stays until explicitly changed; Undo refreshes after successful save and X returns to play")
    fmt.println("QA_TEST_PASS")
}

capture_localized_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.day=9;g.clock=218;g.coins=357
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3.4}
    s.game.panel=.Options;s.options_index=4
    qa_render_panel(&s,"qa-locale-options-en.png")
    s.game.vi_ui=true
    qa_render_panel(&s,"qa-locale-options-vi.png")
    s.game.panel=.None
    qa_render_panel(&s,"qa-locale-hud-vi.png")
    s.game.panel=.Pause
    qa_render_panel(&s,"qa-locale-pause-vi.png")
    s.game.area=.Town;s.game.player=TOWN_START;s.camera=fit_camera(s.game.player,s.game.player,1)
    s.game.panel=.Market
    qa_render_panel(&s,"qa-locale-market-vi.png")
    s.game.area=.Farm;s.game.player=FARM_START;s.camera=fit_camera(s.game.player,s.game.player,1)
    s.game.panel=.Calendar
    qa_render_panel(&s,"qa-locale-calendar-vi.png")
}
