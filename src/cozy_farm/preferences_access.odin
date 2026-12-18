package cozy_farm_runtime

import "core:testing"
import rl "vendor:raylib"

OPTIONS_SAVE_ROW :: 5
OPTIONS_UNDO_ROW :: 6
OPTIONS_COUNT :: 7

Options_UI_State :: struct {
    from_pause, snapshot_known, baseline_known, baseline_on_disk:bool,
    snapshot, baseline:Game_Settings,
}

options_observe_baseline :: proc(s:^Session,value:Game_Settings,known,on_disk:bool) {
    normalized,valid:=settings_normalized(value)
    s.option_ui.baseline=normalized
    s.option_ui.baseline_known=known && valid
    s.option_ui.baseline_on_disk=on_disk && s.option_ui.baseline_known
}

options_open :: proc(s:^Session,from_pause:bool) {
    s.practice.settings_return=false
    s.option_ui.from_pause=from_pause
    s.option_ui.snapshot=options_from_session(s)
    s.option_ui.snapshot_known=true
    s.options_index=0
    s.game.panel=.Options
}

options_close :: proc(s:^Session) {
    if s.game.panel!=.Options {return}
    if s.practice.settings_return && practice_available(s) {practice_open(s)}
    else {s.game.panel=.Pause if s.option_ui.from_pause else .None}
    s.practice.settings_return=false
    s.option_ui.from_pause=false
    s.option_ui.snapshot_known=false
}

options_changed :: proc(s:^Session)->bool {
    current,valid:=settings_normalized(options_from_session(s))
    return !valid || (s.option_ui.baseline_known && s.option_ui.baseline!=current)
}

options_match_saved :: proc(s:^Session)->bool {
    return s.option_ui.baseline_on_disk && !options_changed(s)
}

options_can_undo :: proc(s:^Session)->bool {
    if !s.option_ui.snapshot_known {return false}
    current,valid:=settings_normalized(options_from_session(s))
    snapshot,snapshot_valid:=settings_normalized(s.option_ui.snapshot)
    return valid && snapshot_valid && current!=snapshot
}

options_undo :: proc(s:^Session) {
    if !options_can_undo(s) {return}
    p:=s.option_ui.snapshot
    s.reduced_motion=p.reduced_motion
    s.overview=p.overview
    s.game.high_contrast=p.high_contrast
    s.game.vi_ui=p.vietnamese_ui
    s.diagnostics=p.diagnostics
    // Only settings editable here belong to this undo; the hotbar is
    // part of the persisted comparison, but cannot change inside Options.
    s.settings_saved=options_match_saved(s)
}

options_save_blocked :: proc(s:^Session)->bool {
    if s.game.demo_mode || s.settings_state==.Protected {return true}
    return !s.settings_token.known && (s.settings_state==.Invalid || s.settings_state==.Unsupported_Version)
}

options_file_status_copy :: proc(status:Save_Status)->(en:cstring,vi:string) {
    switch status {
    case .Invalid:
        return "Options file is unreadable. Keep a copy before repairing it.",
            "Tệp tùy chọn bị lỗi. Hãy giữ một bản sao trước khi sửa."
    case .Unsupported_Version:
        return "Options need a newer game build. The original file is unchanged.",
            "Tùy chọn cần bản game mới hơn. Tệp gốc vẫn nguyên."
    case .Protected:
        return "Options file is protected or changed elsewhere. Reopen the game.",
            "Tệp đã đổi hoặc được bảo vệ. Hãy mở lại game."
    case .IO_Error:
        return "Could not access options. Check the folder and try again.",
            "Không thể mở tệp tùy chọn. Hãy kiểm tra thư mục rồi thử lại."
    case .OK,.Missing,.Busy: return "",""
    }
    return "",""
}

options_palette :: proc(contrast:bool)->(paper,text:rl.Color) {
    if contrast {return SCENERY_HC_WHITE,SCENERY_HC_INK}
    return BAG_CREAM,BAG_INK
}

options_row_palette :: proc(selected,contrast:bool)->(paper,text:rl.Color) {
    if contrast {
        if selected {return SCENERY_HC_INK,SCENERY_HC_WHITE}
        return SCENERY_HC_WHITE,SCENERY_HC_INK
    }
    if selected {return BAG_DEEP,BAG_CREAM}
    return BAG_SOFT,BAG_INK
}

// root-odin-test: preferences_file_status_copy_test
preferences_file_status_copy_test :: proc(t:^testing.T) {
    s:=Session{game=new_game()}
    states:=[4]Save_Status{.Invalid,.Unsupported_Version,.Protected,.IO_Error}
    for state,i in states {
        s.settings_state=state
        en,vi:=options_file_status_copy(state)
        testing.expect(t,en!=nil && len(string(en))>0 && len(vi)>0 &&
            vi_supported(vi) && vi_width(vi,15)<=650 && vi_width(string(en),15)<=650 &&
            string(options_status_text(&s))==string(en) && locale_preferences_status(&s)==vi,
            "the selected error is distinct and fits the options panel in both languages")
        for j in 0..<i {
            other_en,other_vi:=options_file_status_copy(states[j])
            testing.expect(t,string(en)!=string(other_en) && vi!=other_vi,"options errors have distinct guidance")
        }
    }
    s.settings_state=.Busy
    busy:=options_status_text(&s)
    s.game.demo_mode=true
    testing.expect(t,string(options_status_text(&s))!=string(busy) &&
        options_save_blocked(&s) && s.settings_state==.Busy,
        "demo help takes precedence without saving or changing the failure state")
}

// root-odin-test: preferences_snapshot_test
preferences_snapshot_test :: proc(t:^testing.T) {
    g:=new_game()
    s:=Session{game=g,pause_index=int(Pause_Choice.Preferences),settings_state=.OK}
    options_observe_baseline(&s,options_from_session(&s),true,true)
    options_open(&s,true)
    testing.expect(t,s.game.panel==.Options && s.options_index==0 && !options_changed(&s) &&
        options_match_saved(&s) && !options_can_undo(&s))
    options_activate(&s,2)
    testing.expect(t,s.game.high_contrast && options_changed(&s) && options_can_undo(&s) && !options_match_saved(&s))
    options_undo(&s)
    testing.expect(t,!s.game.high_contrast &&
        s.game.clock==g.clock && s.game.inv==g.inv && options_match_saved(&s) && !options_can_undo(&s))
    options_close(&s)
    testing.expect(t,s.game.panel==.Pause && s.pause_index==int(Pause_Choice.Preferences))
    s.reduced_motion=true
    testing.expect(t,options_changed(&s) && !options_match_saved(&s),"external F7-equivalent motion change makes persisted copy dirty")
    s.reduced_motion=false
    testing.expect(t,options_match_saved(&s))
    s.settings_state=.Busy
    testing.expect(t,!options_save_blocked(&s))
    s.settings_state=.Protected
    testing.expect(t,options_save_blocked(&s))
    s.settings_state=.OK;s.game.demo_mode=true
    testing.expect(t,options_save_blocked(&s))
}

// root-odin-test: preferences_contrast_layout_test
preferences_contrast_layout_test :: proc(t:^testing.T) {
    r:=rl.Rectangle{122,45,716,510}
    last:=options_row(r,OPTIONS_UNDO_ROW)
    button:=read_panel_close_rect(r)
    paper,ink:=options_palette(true)
    active,active_ink:=options_row_palette(true,true)
    resting,resting_ink:=options_row_palette(false,true)
    testing.expect(t,last.y+last.height<r.y+390 && button.y+button.height<options_row(r,0).y &&
        window_pause_text_contrast(paper,ink)>=7 &&
        window_pause_text_contrast(active,active_ink)>=7 &&
        window_pause_text_contrast(resting,resting_ink)>=7)
}
